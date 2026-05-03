import SwiftUI
import AppKit

struct ContentView: View {
    @StateObject private var session = VideoSessionManager()
    @State private var inspectorWidth: CGFloat = 360
    @State private var dragStartInspectorWidth: CGFloat?
    @State private var isResizingInspector = false

    private let inspectorMinWidth: CGFloat = 320
    private let inspectorMaxWidth: CGFloat = 560

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                Group {
                    if let player = session.player {
                        VideoPlayerContainerView(player: player)
                    } else {
                        EmptyPlayerView(session: session)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                PlaybackControlsView(session: session)

                Divider()

                if !session.thumbnails.isEmpty {
                    ThumbnailStripView(
                        thumbnails: session.thumbnails,
                        currentTime: session.currentTime,
                        frameCount: session.thumbnailFrameCount,
                        onChangeFrameCount: { count in
                            session.setThumbnailFrameCount(count)
                        },
                        onSelect: { seconds in
                            session.seek(to: seconds)
                        }
                    )
                        .frame(height: 160)
                        .background(.clear)
                }
            }
            .background(Color.accentColor.opacity(0.04))

            ZStack {
                Divider()
                Rectangle()
                    .fill(isResizingInspector ? Color.accentColor.opacity(0.35) : .clear)
                    .frame(width: 10)
            }
            .frame(width: 10)
            .contentShape(Rectangle())
            .onHover { inside in
                if inside {
                    NSCursor.resizeLeftRight.set()
                } else if !isResizingInspector {
                    NSCursor.arrow.set()
                }
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if dragStartInspectorWidth == nil {
                            dragStartInspectorWidth = inspectorWidth
                            isResizingInspector = true
                            NSCursor.resizeLeftRight.set()
                        }
                        let base = dragStartInspectorWidth ?? inspectorWidth
                        let proposed = base - value.translation.width
                        inspectorWidth = min(inspectorMaxWidth, max(inspectorMinWidth, proposed))
                    }
                    .onEnded { _ in
                        dragStartInspectorWidth = nil
                        isResizingInspector = false
                        NSCursor.arrow.set()
                    }
            )
            .help("Drag to resize inspector")

            InspectorPlaceholderView(
                session: session,
                panelWidth: inspectorWidth,
                onResetLayout: {
                    inspectorWidth = 360
                }
            )
                .frame(width: inspectorWidth)
        }
        .frame(minWidth: 1100, minHeight: 700)
    }
}

#Preview {
    ContentView()
}
