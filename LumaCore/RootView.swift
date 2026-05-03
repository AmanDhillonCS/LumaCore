import SwiftUI

struct RootView: View {
    @EnvironmentObject private var session: VideoSessionManager
    @State private var route: AppRoute = .hub

    var body: some View {
        Group {
            switch route {
            case .hub:
                FeatureHubView { route = $0 }
            case .analysis:
                ContentView()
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
