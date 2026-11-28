#if os(iOS)
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Следит за пальцем на объемлющей прокрутке, не мешая ни прокрутке, ни нажатиям на строки
struct TouchObserver: UIViewRepresentable {
    /// Вызывается с да при первом касании и с нет, когда отпущен последний палец
    let onTouch: (Bool) -> Void

    /// Создаёт невидимую вью, которая вешает распознаватель на прокрутку
    func makeUIView(context: Context) -> TouchAnchorView {
        let view = TouchAnchorView()
        view.isUserInteractionEnabled = false
        view.recognizer.onTouch = self.onTouch

        return view
    }

    /// Обновляет замыкание касаний
    func updateUIView(_ view: TouchAnchorView, context: Context) {
        view.recognizer.onTouch = self.onTouch
    }
}

/// Невидимая вью внутри прокрутки, при попадании в окно вешает распознаватель на неё
final class TouchAnchorView: UIView {
    /// Распознаватель касаний прокрутки
    let recognizer = TouchRecognizer()

    /// Ищет ближайшую прокрутку среди родителей и вешает на неё распознаватель один раз
    override func didMoveToWindow() {
        super.didMoveToWindow()

        guard self.recognizer.view == nil else {
            return
        }

        var parent = self.superview

        while let view = parent, (view is UIScrollView) == false {
            parent = view.superview
        }

        parent?.addGestureRecognizer(self.recognizer)
    }
}

/// Распознаватель, который никогда не срабатывает, а только сообщает о пальце на вью
final class TouchRecognizer: UIGestureRecognizer, UIGestureRecognizerDelegate {
    /// Вызывается с да при первом касании и с нет, когда отпущен последний палец
    var onTouch: ((Bool) -> Void)?

    /// Сообщено ли касание, нет снова сообщается при сбросе
    private var isTouchReported = false

    /// Создаёт распознаватель, который не отменяет и не задерживает касания вью
    init() {
        super.init(target: nil, action: nil)
        self.cancelsTouchesInView = false
        self.delaysTouchesEnded = false
        self.delegate = self
    }

    /// Сообщает о первом касании
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)

        guard self.isTouchReported == false else {
            return
        }

        self.isTouchReported = true
        self.onTouch?(true)
    }

    /// Завершает слежение, когда отпущен последний палец
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesEnded(touches, with: event)
        self.failIfLifted(event)
    }

    /// Завершает слежение, когда система отменила последнее касание
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesCancelled(touches, with: event)
        self.failIfLifted(event)
    }

    /// Сообщает об отпускании при любом сбросе, в том числе вынужденном
    override func reset() {
        super.reset()

        guard self.isTouchReported else {
            return
        }

        self.isTouchReported = false
        self.onTouch?(false)
    }

    /// Работает вместе с прокруткой и нажатиями, никого не вытесняя
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        return true
    }
}

// MARK: - Помощники

private extension TouchRecognizer {
    /// Проваливает распознавание, когда на вью не осталось пальцев, это ведёт к сбросу
    func failIfLifted(_ event: UIEvent) {
        let touches = event.touches(for: self) ?? []
        let isLifted = touches.allSatisfy { touch in
            return touch.phase == UITouch.Phase.ended || touch.phase == UITouch.Phase.cancelled
        }

        guard isLifted else {
            return
        }

        self.state = UIGestureRecognizer.State.failed
    }
}
#endif
