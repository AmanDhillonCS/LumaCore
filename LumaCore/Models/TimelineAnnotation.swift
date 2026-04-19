import Foundation

enum TimelineMarkerKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case bookmark
    case note
    case issue
    case cut

    var id: String { rawValue }

    var menuTitle: String {
        switch self {
        case .bookmark: return "Bookmark"
        case .note: return "Note"
        case .issue: return "Issue"
        case .cut: return "Cut"
        }
    }

    var defaultLabel: String {
        switch self {
        case .bookmark: return "Marker"
        case .note: return "Note"
        case .issue: return "Issue"
        case .cut: return "Cut"
        }
    }
}

struct TimelineAnnotation: Identifiable, Equatable {
    let id: UUID
    var timeSeconds: Double
    var label: String
    var kind: TimelineMarkerKind

    init(id: UUID = UUID(), timeSeconds: Double, label: String, kind: TimelineMarkerKind = .bookmark) {
        self.id = id
        self.timeSeconds = timeSeconds
        self.label = label
        self.kind = kind
    }
}
