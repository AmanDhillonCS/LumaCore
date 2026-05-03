import SwiftUI

/// Buffer bar + overlaid normalized performance lines under the transport controls.
struct AnalysisBottomChartsRail: View {
    @ObservedObject var session: VideoSessionManager

    @State private var showBufferedRangesBar = true
    @State private var showBufferAhead = true
    @State private var showBitrate = true
    @State private var showDroppedFrames = false

    private var anyLineMetric: Bool {
        showBufferAhead || showBitrate || showDroppedFrames
    }

    var body: some View {
        Group {
            if session.player != nil {
                if let diag = session.playbackDiagnostics {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Playback charts")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer(minLength: 8)
                            Button("All") { selectAllLayers() }
                                .controlSize(.small)
                            Button("None") { clearAllLayers() }
                                .controlSize(.small)
                        }

                        HStack(alignment: .top, spacing: 12) {
                            Toggle("Buffer bar", isOn: $showBufferedRangesBar)
                                .controlSize(.small)
                            Toggle("Buffer ahead", isOn: $showBufferAhead)
                                .controlSize(.small)
                            Toggle("Bitrate", isOn: $showBitrate)
                                .controlSize(.small)
                            Toggle("Dropped frames", isOn: $showDroppedFrames)
                                .controlSize(.small)
                        }
                        .font(.caption)

                        Text("Overlaid lines use a 0–1 scale each (buffer ≈45 s, bitrate ≈20 Mbps, drops ≈400 frames cap) so different units can sit on one graph.")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)

                        if showBufferedRangesBar {
                            BufferedRangesBar(
                                duration: session.duration,
                                currentTime: session.currentTime,
                                ranges: diag.bufferedRanges
                            )
                        }

                        if anyLineMetric {
                            AnalysisPlaybackOverlayChart(
                                points: session.performanceTimeline,
                                currentTime: session.currentTime,
                                duration: session.duration,
                                showBufferAhead: showBufferAhead,
                                showBitrate: showBitrate,
                                showDroppedFrames: showDroppedFrames
                            )
                            overlayLegendRow
                        } else {
                            Text("Turn on Buffer ahead, Bitrate, and/or Dropped frames to see overlaid lines.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(.thinMaterial)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                } else {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Collecting playback stats…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(.thinMaterial)
                    )
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                }
            }
        }
    }

    private func selectAllLayers() {
        showBufferedRangesBar = true
        showBufferAhead = true
        showBitrate = true
        showDroppedFrames = true
    }

    private func clearAllLayers() {
        showBufferedRangesBar = false
        showBufferAhead = false
        showBitrate = false
        showDroppedFrames = false
    }

    private var overlayLegendRow: some View {
        HStack(spacing: 14) {
            if showBufferAhead {
                legendSwatch(color: Color.accentColor, title: "Buffer ahead")
            }
            if showBitrate {
                legendSwatch(color: .blue, title: "Bitrate")
            }
            if showDroppedFrames {
                legendSwatch(color: .orange, title: "Dropped")
            }
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
    }

    private func legendSwatch(color: Color, title: String) -> some View {
        HStack(spacing: 6) {
            Capsule()
                .fill(color.opacity(0.9))
                .frame(width: 14, height: 3)
            Text(title)
        }
    }
}
