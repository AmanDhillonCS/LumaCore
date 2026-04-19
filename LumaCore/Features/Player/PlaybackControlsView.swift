import SwiftUI

struct PlaybackControlsView: View {
    @ObservedObject var session: VideoSessionManager

    @State private var sliderValue: Double = 0
    @State private var isDragging = false

    var body: some View {
        VStack(spacing: 8) {
            Slider(
                value: $sliderValue,
                in: 0...(session.duration > 0 ? session.duration : 1),
                onEditingChanged: { editing in
                    isDragging = editing
                    session.isScrubbing = editing

                    if editing {
                        sliderValue = session.currentTime
                    } else {
                        session.seek(to: sliderValue)
                    }
                }
            )

            HStack {
                Button {
                    session.togglePlayPause()
                } label: {
                    Image(systemName: session.isPlaying ? "pause.fill" : "play.fill")
                }

                Text("\(format(isDragging ? sliderValue : session.currentTime)) / \(format(session.duration))")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()
            }
        }
        .padding()
        .onChange(of: session.currentTime) { _, newValue in
            if !isDragging {
                sliderValue = newValue
            }
        }
        .onAppear {
            sliderValue = session.currentTime
        }
    }

    private func format(_ seconds: Double) -> String {
        guard seconds.isFinite else { return "--:--" }
        let total = Int(seconds)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
