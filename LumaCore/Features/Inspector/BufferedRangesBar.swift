import SwiftUI

/// Compact timeline bar for showing loaded/buffered ranges and current playhead.
struct BufferedRangesBar: View {
    let duration: Double
    let currentTime: Double
    let ranges: [ClosedRange<Double>]

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            let d = max(duration, 0.001)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.secondary.opacity(0.18))

                ForEach(Array(ranges.enumerated()), id: \.offset) { _, range in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.accentColor.opacity(0.55))
                        .frame(width: widthFor(range: range, totalWidth: width, duration: d), height: 10)
                        .offset(x: xOffsetFor(range.lowerBound, totalWidth: width, duration: d))
                }

                Rectangle()
                    .fill(Color.primary.opacity(0.8))
                    .frame(width: 2, height: 12)
                    .offset(x: xOffsetFor(currentTime, totalWidth: width, duration: d) - 1)
            }
            .frame(height: 12)
        }
        .frame(height: 12)
        .accessibilityLabel("Buffered timeline")
    }

    private func xOffsetFor(_ seconds: Double, totalWidth: CGFloat, duration: Double) -> CGFloat {
        let clamped = max(0, min(duration, seconds))
        return totalWidth * CGFloat(clamped / duration)
    }

    private func widthFor(range: ClosedRange<Double>, totalWidth: CGFloat, duration: Double) -> CGFloat {
        let low = max(0, min(duration, range.lowerBound))
        let high = max(0, min(duration, range.upperBound))
        return totalWidth * CGFloat((high - low) / duration)
    }
}
