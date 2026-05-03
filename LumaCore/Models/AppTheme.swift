import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable {
    case sunset
    case moonlight
    case neonNoir
    case emberstorm

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sunset: return "Sunset"
        case .moonlight: return "Moonlight"
        case .neonNoir: return "Neon Noir"
        case .emberstorm: return "Emberstorm"
        }
    }

    var tint: Color {
        switch self {
        case .sunset: return Color(red: 0.93, green: 0.42, blue: 0.62)
        case .moonlight: return Color(red: 0.49, green: 0.62, blue: 0.95)
        case .neonNoir: return Color(red: 0.32, green: 0.95, blue: 0.76)
        case .emberstorm: return Color(red: 0.95, green: 0.48, blue: 0.30)
        }
    }

    var hubGradientTop: Color {
        switch self {
        case .sunset: return Color(red: 0.39, green: 0.18, blue: 0.31).opacity(0.40)
        case .moonlight: return Color(red: 0.16, green: 0.20, blue: 0.41).opacity(0.42)
        case .neonNoir: return Color(red: 0.06, green: 0.34, blue: 0.31).opacity(0.45)
        case .emberstorm: return Color(red: 0.46, green: 0.17, blue: 0.06).opacity(0.42)
        }
    }

    var hubGradientBottom: Color {
        switch self {
        case .sunset: return Color(red: 0.09, green: 0.07, blue: 0.15).opacity(0.96)
        case .moonlight: return Color(red: 0.05, green: 0.08, blue: 0.17).opacity(0.97)
        case .neonNoir: return Color(red: 0.03, green: 0.09, blue: 0.10).opacity(0.97)
        case .emberstorm: return Color(red: 0.11, green: 0.07, blue: 0.06).opacity(0.97)
        }
    }
}
