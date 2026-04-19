import SwiftUI

extension TimelineMarkerKind {
    /// Distinct but restrained colors for list + timeline ticks.
    var stripeColor: Color {
        switch self {
        case .bookmark: return Color.accentColor
        case .note: return Color(red: 0.2, green: 0.45, blue: 0.85)
        case .issue: return Color(red: 0.9, green: 0.45, blue: 0.12)
        case .cut: return Color(red: 0.55, green: 0.28, blue: 0.75)
        }
    }
}
