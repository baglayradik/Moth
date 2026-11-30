/// Format the log is exported to
public enum LogExportFormat: Sendable {
    /// Self-contained HTML page with filters and search
    case html

    /// One JSON entry per line, handy for scripts
    case jsonl
}
