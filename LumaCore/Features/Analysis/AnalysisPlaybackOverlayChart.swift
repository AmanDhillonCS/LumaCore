import SwiftUI
import Charts

/// Multiple playback metrics drawn on one normalized 0…1 Y scale so lines can overlap.
struct AnalysisPlaybackOverlayChart: View {
    let points: [PlaybackPerformancePoint]
    let currentTime: Double
    let duration: Double
    let showBufferAhead: Bool
    let showBitrate: Bool
    let showDroppedFrames: Bool

    private let chartHeight: CGFloat = 112

    var body: some View {
        Group {
            if chartPoints.isEmpty {
                Text("Play to collect samples.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(height: chartHeight, alignment: .center)
            } else {
                Chart {
                    if showBufferAhead {
                        ForEach(chartPoints) { point in
                            if let y = normalizedBuffer(point) {
                                LineMark(
                                    x: .value("Time", point.playbackTime),
                                    y: .value("Norm", y)
                                )
                                .interpolationMethod(.catmullRom)
                                .foregroundStyle(Color.accentColor.opacity(0.9))
                            }
                        }
                    }
                    if showBitrate {
                        ForEach(chartPoints) { point in
                            if let y = normalizedBitrate(point) {
                                LineMark(
                                    x: .value("Time", point.playbackTime),
                                    y: .value("Norm", y)
                                )
                                .interpolationMethod(.catmullRom)
                                .foregroundStyle(Color.blue.opacity(0.85))
                            }
                        }
                    }
                    if showDroppedFrames {
                        ForEach(chartPoints) { point in
                            if let y = normalizedDropped(point) {
                                LineMark(
                                    x: .value("Time", point.playbackTime),
                                    y: .value("Norm", y)
                                )
                                .interpolationMethod(.catmullRom)
                                .foregroundStyle(Color.orange.opacity(0.85))
                            }
                        }
                    }

                    RuleMark(x: .value("Current", currentTime))
                        .foregroundStyle(.secondary.opacity(0.45))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
                .chartXScale(domain: 0...max(duration, 1))
                .chartYScale(domain: 0...1)
                .chartYAxis {
                    AxisMarks(values: [0, 0.5, 1]) {
                        AxisGridLine()
                        AxisValueLabel().font(.caption2)
                    }
                }
                .chartXAxis {
                    AxisMarks(position: .bottom) {
                        AxisGridLine()
                        AxisTick()
                        AxisValueLabel().font(.caption2)
                    }
                }
                .frame(height: chartHeight)
                .chartLegend(.hidden)
            }
        }
    }

    private var chartPoints: [PlaybackPerformancePoint] {
        let sorted = points.sorted { $0.playbackTime < $1.playbackTime }
        var buckets: [Int: PlaybackPerformancePoint] = [:]
        for p in sorted {
            let key = Int((p.playbackTime * 2).rounded())
            buckets[key] = p
        }
        return buckets.keys.sorted().compactMap { buckets[$0] }
    }

    private func normalizedBuffer(_ p: PlaybackPerformancePoint) -> Double? {
        let v = p.bufferAheadSeconds
        guard v.isFinite, v >= 0 else { return nil }
        return min(1, v / 45)
    }

    private func normalizedBitrate(_ p: PlaybackPerformancePoint) -> Double? {
        let m = max(p.observedBitrateMbps ?? 0, p.indicatedBitrateMbps ?? 0)
        guard m > 0, m.isFinite else { return nil }
        return min(1, m / 20)
    }

    private func normalizedDropped(_ p: PlaybackPerformancePoint) -> Double? {
        guard let d = p.droppedFrames, d >= 0 else { return nil }
        return min(1, Double(d) / 400)
    }
}
