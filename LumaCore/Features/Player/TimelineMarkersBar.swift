import SwiftUI

/// Thin strip under the timeline showing marker positions and the playhead; tap to seek.
struct TimelineMarkersBar: View {
    let duration: Double
    let playhead: Double
    let annotations: [TimelineAnnotation]
    var enabled: Bool
    var onSeek: (Double) -> Void

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            let d = (duration > 0 && duration.isFinite) ? duration : 0

            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.secondary.opacity(0.18))

                ForEach(annotations) { annotation in
                    Capsule()
                        .fill(annotation.kind.stripeColor.opacity(0.92))
                        .frame(width: 3, height: 11)
                        .offset(x: width * fraction(annotation.timeSeconds, duration: d) - 1.5)
                }

                Rectangle()
                    .fill(Color.primary.opacity(0.75))
                    .frame(width: 2, height: 14)
                    .offset(x: width * fraction(playhead, duration: d) - 1)
            }
            .frame(height: 14)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onEnded { value in
                        guard enabled, d > 0 else { return }
                        let ratio = max(0, min(1, value.location.x / width))
                        onSeek(ratio * d)
                    }
            )
            .allowsHitTesting(enabled && d > 0)
        }
        .frame(height: 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Timeline markers")
        .accessibilityHint(enabled && duration > 0 ? "Tap to seek" : "")
    }

    private func fraction(_ seconds: Double, duration: Double) -> CGFloat {
        guard duration > 0 else { return 0 }
        return CGFloat(max(0, min(1, seconds / duration)))
    }
}
