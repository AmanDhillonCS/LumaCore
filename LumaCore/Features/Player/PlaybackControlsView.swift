import SwiftUI

struct PlaybackControlsView: View {
    @ObservedObject var session: VideoSessionManager

    @State private var sliderValue: Double = 0
    @State private var isDragging = false

    private var hasMedia: Bool { session.player != nil }

    private var sliderUpperBound: Double {
        if session.duration > 0, session.duration.isFinite {
            return session.duration
        }
        return max(sliderValue, 1)
    }

    var body: some View {
        VStack(spacing: 8) {
            Slider(
                value: $sliderValue,
                in: 0...sliderUpperBound,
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
            .disabled(!hasMedia)

            HStack(spacing: 12) {
                Button {
                    session.skip(by: -10)
                } label: {
                    Image(systemName: "gobackward.10")
                }
                .help("Back 10 seconds")

                Button {
                    session.togglePlayPause()
                } label: {
                    Image(systemName: session.isPlaying ? "pause.fill" : "play.fill")
                }
                .help(session.isPlaying ? "Pause" : "Play")

                Button {
                    session.skip(by: 10)
                } label: {
                    Image(systemName: "goforward.10")
                }
                .help("Forward 10 seconds")

                Text(timeLabel)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)

                Spacer()
            }
            .disabled(!hasMedia)
        }
        .padding()
        .onChange(of: session.currentTime) { _, newValue in
            if !isDragging {
                sliderValue = newValue
            }
        }
        .onChange(of: session.player) { _, _ in
            sliderValue = session.currentTime
        }
        .onAppear {
            sliderValue = session.currentTime
        }
    }

    private var timeLabel: String {
        let current = isDragging ? sliderValue : session.currentTime
        let a = PlaybackTimeFormatter.controlBarString(forSeconds: current)
        if hasMedia, session.duration > 0, session.duration.isFinite {
            let b = PlaybackTimeFormatter.controlBarString(forSeconds: session.duration)
            return "\(a) / \(b)"
        }
        if hasMedia {
            return "\(a) / —"
        }
        return "\(a) / \(PlaybackTimeFormatter.controlBarString(forSeconds: 0))"
    }
}
