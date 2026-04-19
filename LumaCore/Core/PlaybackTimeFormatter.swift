import Foundation

enum PlaybackTimeFormatter {
    /// Formats a non-negative time for the control bar. Uses `H:MM:SS` when an hour or longer, otherwise `M:SS` / `MM:SS` style via `%d:%02d`.
    static func controlBarString(forSeconds seconds: Double) -> String {
        guard seconds.isFinite else { return "—" }
        let total = Int(max(0, seconds).rounded(.down))
        if total >= 3600 {
            let h = total / 3600
            let m = (total % 3600) / 60
            let s = total % 60
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        let m = total / 60
        let s = total % 60
        return String(format: "%d:%02d", m, s)
    }
}
