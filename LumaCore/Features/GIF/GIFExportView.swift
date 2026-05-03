import SwiftUI
import AppKit
import AVFoundation
import UniformTypeIdentifiers

struct GIFExportView: View {
    let onBack: () -> Void

    @State private var sourceURL: URL?
    @State private var isExporting = false
    @State private var inlineError: String?
    @State private var exportInfo: String?
    @State private var maxEdge: Double = 900
    @State private var fps: Double = 8
    @State private var sourceDurationSeconds: Double?
    @State private var sourceResolution: CGSize?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            hubNavigationBar(
                title: "To GIF",
                subtitle: "Convert with your selected quality and FPS."
            )

            Form {
                Section {
                    HStack {
                        Text(sourceURL?.lastPathComponent ?? "No file chosen")
                            .foregroundStyle(sourceURL == nil ? .secondary : .primary)
                            .lineLimit(1)
                        Spacer()
                        Button("Choose Video…") { pickVideo() }
                    }
                } header: {
                    Text("Source")
                }

                Section {
                    Slider(value: $maxEdge, in: 320...2000, step: 80) {
                        Text("Quality")
                    } minimumValueLabel: {
                        Text("320").font(.caption2)
                    } maximumValueLabel: {
                        Text("2000").font(.caption2)
                    }
                    Text("Quality (pixels): up to \(Int(maxEdge)) px on the longest edge")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Slider(value: $fps, in: 4...60, step: 1) {
                        Text("FPS")
                    } minimumValueLabel: {
                        Text("4").font(.caption2)
                    } maximumValueLabel: {
                        Text("60").font(.caption2)
                    }
                    Text("Frames per second in the GIF (sampled from the video). Higher FPS can significantly increase file size.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Quality")
                }

                if let estimate = expectedOutputEstimate {
                    Section("Expected Output Size") {
                        estimateRow("Duration", value: String(format: "%.1f s", estimate.durationSeconds))
                        estimateRow("Resolution", value: "\(Int(estimate.width)) × \(Int(estimate.height)) px")
                        estimateRow("Frames", value: "~\(estimate.frameCount)")
                        estimateRow("Expected size", value: "\(readableBytes(estimate.estimatedBytes)) (\(estimate.estimatedBytes.formatted()) bytes)")
                        Text("Estimate only — final size depends on visual complexity, color changes, and motion.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    Button {
                        Task { await exportGIF() }
                    } label: {
                        if isExporting {
                            ProgressView()
                                .controlSize(.small)
                                .frame(maxWidth: .infinity)
                        } else {
                            Text("Export GIF…")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(sourceURL == nil || isExporting)
                }

                if let exportInfo {
                    Section("Last Export Size") {
                        Text(exportInfo)
                            .font(.body)
                    }
                }
            }
            .formStyle(.grouped)
            .font(.title3)

            if let inlineError {
                Text(inlineError)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.horizontal)
                    .padding(.bottom, 8)
            }

            Spacer(minLength: 0)
        }
        .frame(minWidth: 520, minHeight: 480)
    }

    private func hubNavigationBar(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 12) {
                Button {
                    onBack()
                } label: {
                    Label("Home", systemImage: "chevron.backward")
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 30, weight: .semibold))
                        .fontWeight(.semibold)
                    Text(subtitle)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
        }
        .padding()
        .background(.bar)
    }

    private func pickVideo() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie, .mpeg4Movie, .quickTimeMovie, .avi]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        sourceURL = url
        inlineError = nil
        exportInfo = nil
        Task {
            await loadSourceMetadata(from: url)
        }
    }

    private func exportGIF() async {
        guard let src = sourceURL else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.gif]
        let base = src.deletingPathExtension().lastPathComponent
        panel.nameFieldStringValue = "\(base).gif"
        guard panel.runModal() == .OK, let out = panel.url else { return }

        isExporting = true
        inlineError = nil
        defer { isExporting = false }

        let access = src.startAccessingSecurityScopedResource()
        defer {
            if access {
                src.stopAccessingSecurityScopedResource()
            }
        }

        var config = GIFExport.Configuration()
        config.maxEdgePixels = CGFloat(maxEdge)
        config.framesPerSecond = fps
        let exportDuration = max(0.1, sourceDurationSeconds ?? config.maxDurationSeconds)
        config.maxDurationSeconds = exportDuration

        do {
            let report = try await GIFExport.exportVideoToGIF(sourceURL: src, destinationURL: out, configuration: config)
            let attrs = try? FileManager.default.attributesOfItem(atPath: out.path)
            let bytes = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
            let capNote = report.didCapFrames ? " (frames capped for stability)" : ""
            exportInfo =
                "Saved \(out.lastPathComponent)\n\(bytes.formatted()) bytes (\(readableBytes(bytes)))\n\(report.exportedFrames) frames • \(String(format: "%.3f", report.delayPerFrameSeconds))s per frame\(capNote)\nQuality up to \(Int(maxEdge)) px • requested \(String(format: "%.0f", fps)) fps"
        } catch {
            inlineError = error.localizedDescription
        }
    }

    private func readableBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }

    private var expectedOutputEstimate: (
        durationSeconds: Double,
        width: CGFloat,
        height: CGFloat,
        frameCount: Int,
        estimatedBytes: Int64
    )? {
        guard
            let sourceDurationSeconds,
            let sourceResolution,
            sourceDurationSeconds > 0
        else { return nil }

        let duration = sourceDurationSeconds
        var cfg = GIFExport.Configuration()
        cfg.framesPerSecond = fps
        cfg.maxEdgePixels = CGFloat(maxEdge)
        cfg.maxDurationSeconds = duration
        let plan = GIFExport.plannedFrameCount(
            durationSeconds: duration,
            framesPerSecond: fps,
            configuration: cfg
        )
        let frameCount = plan.frames
        let scaled = scaledResolution(for: sourceResolution, maxEdge: maxEdge)
        let pixelCount = max(1.0, Double(scaled.width * scaled.height))
        // Heuristic: GIF entropy and palette compression vary wildly; this stays conservative.
        let entropyFactor = 0.075 + min(0.08, fps / 400.0)
        let estimatedBytes = Int64(pixelCount * Double(frameCount) * entropyFactor)

        return (
            durationSeconds: duration,
            width: scaled.width,
            height: scaled.height,
            frameCount: frameCount,
            estimatedBytes: estimatedBytes
        )
    }

    @ViewBuilder
    private func estimateRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .monospacedDigit()
        }
    }

    private func scaledResolution(for source: CGSize, maxEdge: Double) -> CGSize {
        let w = max(1, source.width)
        let h = max(1, source.height)
        let longest = max(w, h)
        guard longest > maxEdge else { return CGSize(width: w, height: h) }
        let scale = maxEdge / longest
        return CGSize(width: (w * scale).rounded(), height: (h * scale).rounded())
    }

    private func loadSourceMetadata(from url: URL) async {
        let access = url.startAccessingSecurityScopedResource()
        defer {
            if access {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let asset = AVURLAsset(url: url)
        do {
            let duration = try await asset.load(.duration)
            let seconds = CMTimeGetSeconds(duration)
            let tracks = try await asset.loadTracks(withMediaType: .video)
            let resolution: CGSize?
            if let track = tracks.first {
                let natural = try await track.load(.naturalSize)
                resolution = CGSize(width: abs(natural.width), height: abs(natural.height))
            } else {
                resolution = nil
            }

            await MainActor.run {
                sourceDurationSeconds = seconds.isFinite ? seconds : nil
                sourceResolution = resolution
            }
        } catch {
            await MainActor.run {
                sourceDurationSeconds = nil
                sourceResolution = nil
            }
        }
    }
}
