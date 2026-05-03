import SwiftUI

struct RootView: View {
    @EnvironmentObject private var session: VideoSessionManager
    @State private var route: AppRoute = .hub
    @AppStorage(AppPreferenceKey.theme) private var themeRawValue: String = AppTheme.sunset.rawValue

    private var selectedTheme: AppTheme {
        AppTheme(rawValue: themeRawValue) ?? .sunset
    }

    var body: some View {
        Group {
            switch route {
            case .hub:
                FeatureHubView(
                    selectedTheme: selectedTheme,
                    onThemeSelected: { theme in
                        themeRawValue = theme.rawValue
                    },
                    onSelect: { route = $0 }
                )
            case .analysis:
                ContentView(onHome: { route = .hub })
            case .gifExport:
                GIFExportView {
                    route = .hub
                }
            case .trimJoin:
                TrimJoinView {
                    route = .hub
                }
            }
        }
        .frame(minWidth: 1100, minHeight: 700)
        .onReceive(NotificationCenter.default.publisher(for: .lumaSwitchToAnalysis)) { _ in
            route = .analysis
        }
        .onReceive(NotificationCenter.default.publisher(for: .lumaSwitchToHub)) { _ in
            route = .hub
        }
    }
}

#Preview {
    RootView()
        .environmentObject(VideoSessionManager())
}
