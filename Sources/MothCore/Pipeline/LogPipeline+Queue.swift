import Foundation

extension LogPipeline {
    /// Очередь заготовок записей и команд, команда идёт после всех записей, поставленных до неё
    struct Queue: Sendable {
        /// Ожидающие заготовки, начиная с номера head
        private var drafts: [Draft] = []

        /// Номер первой ожидающей заготовки, место до него освобождается при сжатии
        private var head = Int.zero

        /// Команды по порядку вместе с числом записей, поставленных до каждой
        private var commands: [(command: Command, entriesBefore: Int)] = []

        /// Сколько записей поставлено за всё время
        private var enqueuedCount = Int.zero

        /// Сколько записей забрано или выброшено за всё время
        private var takenCount = Int.zero

        /// Сколько записей выброшено с прошлого отчёта
        private var droppedCount = Int.zero

        /// Ставит заготовку записи, сверх лимита выбрасывает самую старую ожидающую
        mutating func append(_ draft: @escaping Draft, limit: Int) {
            self.drafts.append(draft)
            self.enqueuedCount += 1

            guard self.drafts.count - self.head > limit else {
                return
            }

            self.head += 1
            self.takenCount += 1
            self.droppedCount += 1
            self.compactIfNeeded()
        }

        /// Ставит команду после всех уже поставленных записей
        mutating func append(_ command: Command) {
            self.commands.append((command: command, entriesBefore: self.enqueuedCount))
        }

        /// Следующая работа: пачка записей, отчёт о потерях или команда, без работы nil
        mutating func next(batchLimit: Int) -> Work? {
            let waiting = self.drafts.count - self.head
            let beforeCommand = (self.commands.first?.entriesBefore ?? self.enqueuedCount)
                - self.takenCount
            let count = min(waiting, beforeCommand, batchLimit)

            if count > .zero {
                let batch = Array(self.drafts[self.head..<(self.head + count)])
                self.head += count
                self.takenCount += count
                self.compactIfNeeded()

                return Work.entries(batch)
            }

            // Отчёт идёт до команды, чтобы барьер после переполнения уже видел его
            if self.droppedCount > .zero {
                let dropped = self.droppedCount
                self.droppedCount = .zero

                return Work.dropped(dropped)
            }

            guard self.commands.isEmpty == false else {
                return nil
            }

            return Work.command(self.commands.removeFirst().command)
        }

        /// Забирает все команды, которые уже некому выполнить
        mutating func removeAllCommands() -> [Command] {
            let commands = self.commands.map { item in return item.command }
            self.commands.removeAll()

            return commands
        }
    }

    /// Работа потребителя очереди
    enum Work: Sendable {
        /// Пачка заготовок записей
        case entries([Draft])

        /// Отчёт о числе выброшенных записей
        case dropped(Int)

        /// Управляющая команда
        case command(Command)
    }

    /// Заготовка записи, тяжёлые части которой собирает потребитель очереди
    typealias Draft = @Sendable () -> LogEntry
}

// MARK: - Сжатие

private extension LogPipeline.Queue {
    /// Освобождает место забранных заготовок, когда оно занимает больше половины массива
    mutating func compactIfNeeded() {
        guard self.head > self.drafts.count / 2 else {
            return
        }

        self.drafts.removeFirst(self.head)
        self.head = .zero
    }
}
