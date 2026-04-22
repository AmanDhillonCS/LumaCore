import SwiftUI
import Charts

struct PerformanceTimelineChartView: View {
    let points: [PlaybackPerformancePoint]
    let currentTime: Double
    let duration: Double
    @State private var metric: TimelineMetric = .bufferAhead

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Performance Timeline")
                    .font(.headline)
                Spacer()
                Picker("Metric", selection: $metric) {
                    ForEach(TimelineMetric.allCases) { m in
                        Text(m.title).tag(m)
                    }
                }
                .pickerStyle(.menu)
                .frame(width: 140)
            }

            if chartPoints.isEmpty {
                Text("Play the video to collect timeline samples.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Chart {
                    ForEach(chartPoints) { point in
                        if let y = metric.value(for: point) {
                            LineMark(
                                x: .value("Time", point.playbackTime),
                                y: .value(metric.title, y)
                            )
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(metric.color)
                        }
                    }

                    RuleMark(x: .value("Current", currentTime))
                        .foregroundStyle(.secondary.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
                .chartXScale(domain: 0...max(duration, 1))
                .frame(height: 150)
            }
        }
    }

    /// Merge close playback positions to keep lines smooth when the player is paused/seeking.
    private var chartPoints: [PlaybackPerformancePoint] {
        let sorted = points.sorted { $0.playbackTime < $1.playbackTime }
        var buckets: [Int: PlaybackPerformancePoint] = [:]
        for p in sorted {
            let key = Int((p.playbackTime * 2).rounded()) // 0.5s buckets
            buckets[key] = p
        }
        return buckets.keys.sorted().compactMap { buckets[$0] }
    }
}

private enum TimelineMetric: String, CaseIterable, Identifiable {
    case bufferAhead
    case bitrate
    case droppedFrames

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bufferAhead: return "Buffer Ahead"
        case .bitrate: return "Bitrate (Mbps)"
        case .droppedFrames: return "Dropped Frames"
        }
    }

    var color: Color {
        switch self {
        case .bufferAhead: return .accentColor
        case .bitrate: return .blue
        case .droppedFrames: return .orange
        }
    }

    func value(for point: PlaybackPerformancePoint) -> Double? {
        switch self {
        case .bufferAhead:
            return point.bufferAheadSeconds
        case .bitrate:
            return point.indicatedBitrateMbps
        case .droppedFrames:
            return point.droppedFrames.map(Double.init)
        }
    }
}
