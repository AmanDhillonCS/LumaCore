import SwiftUI

struct ContentView: View {
    @StateObject private var session = VideoSessionManager()

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                Group {
                    if let player = session.player {
                        VideoPlayerContainerView(player: player)
                        PlaybackControlsView(session: session)
                    } else {
                        EmptyPlayerView(session: session)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                Divider()

                if !session.thumbnails.isEmpty {
                    ThumbnailStripView(thumbnails: session.thumbnails)
                        .frame(height: 130)
                        .background(.background)
                }
            }

            Divider()

            InspectorPlaceholderView(session: session)
        }
        .frame(minWidth: 1100, minHeight: 700)
    }
}

#Preview {
    ContentView()
}
