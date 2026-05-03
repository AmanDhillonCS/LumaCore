import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable {
    case sunset
    case moonlight
    case neonNoir
    case emberstorm
    case forest
    case aurora
    case roseGold
    case graphite

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sunset: return "Sunset"
        case .moonlight: return "Moonlight"
        case .neonNoir: return "Neon Noir"
        case .emberstorm: return "Emberstorm"
        case .forest: return "Forest"
        case .aurora: return "Aurora"
        case .roseGold: return "Rose Gold"
        case .graphite: return "Graphite"
        }
    }

    var tint: Color {
        switch self {
        case .sunset: return Color(red: 0.93, green: 0.42, blue: 0.62)
        case .moonlight: return Color(red: 0.49, green: 0.62, blue: 0.95)
        case .neonNoir: return Color(red: 0.32, green: 0.95, blue: 0.76)
        case .emberstorm: return Color(red: 0.95, green: 0.48, blue: 0.30)
        case .forest: return Color(red: 0.38, green: 0.82, blue: 0.52)
        case .aurora: return Color(red: 0.62, green: 0.38, blue: 0.98)
        case .roseGold: return Color(red: 0.92, green: 0.58, blue: 0.68)
        case .graphite: return Color(red: 0.58, green: 0.64, blue: 0.72)
        }
    }

    var hubGradientTop: Color {
        switch self {
        case .sunset: return Color(red: 0.39, green: 0.18, blue: 0.31).opacity(0.40)
        case .moonlight: return Color(red: 0.16, green: 0.20, blue: 0.41).opacity(0.42)
        case .neonNoir: return Color(red: 0.06, green: 0.34, blue: 0.31).opacity(0.45)
        case .emberstorm: return Color(red: 0.46, green: 0.17, blue: 0.06).opacity(0.42)
        case .forest: return Color(red: 0.10, green: 0.32, blue: 0.22).opacity(0.48)
        case .aurora: return Color(red: 0.22, green: 0.12, blue: 0.42).opacity(0.46)
        case .roseGold: return Color(red: 0.38, green: 0.22, blue: 0.28).opacity(0.40)
        case .graphite: return Color(red: 0.14, green: 0.16, blue: 0.20).opacity(0.50)
        }
    }

    var hubGradientBottom: Color {
        switch self {
        case .sunset: return Color(red: 0.09, green: 0.07, blue: 0.15).opacity(0.96)
        case .moonlight: return Color(red: 0.05, green: 0.08, blue: 0.17).opacity(0.97)
        case .neonNoir: return Color(red: 0.03, green: 0.09, blue: 0.10).opacity(0.97)
        case .emberstorm: return Color(red: 0.11, green: 0.07, blue: 0.06).opacity(0.97)
        case .forest: return Color(red: 0.04, green: 0.10, blue: 0.08).opacity(0.97)
        case .aurora: return Color(red: 0.05, green: 0.08, blue: 0.14).opacity(0.97)
        case .roseGold: return Color(red: 0.12, green: 0.07, blue: 0.09).opacity(0.97)
        case .graphite: return Color(red: 0.06, green: 0.07, blue: 0.09).opacity(0.98)
        }
    }
}
