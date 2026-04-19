import Foundation

struct TimelineAnnotation: Identifiable, Equatable {
    let id: UUID
    var timeSeconds: Double
    var label: String

    init(id: UUID = UUID(), timeSeconds: Double, label: String) {
        self.id = id
        self.timeSeconds = timeSeconds
        self.label = label
    }
}
