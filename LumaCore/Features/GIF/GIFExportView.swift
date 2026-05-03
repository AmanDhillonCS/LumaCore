import SwiftUI
import AppKit
import AVFoundation
import UniformTypeIdentifiers

struct GIFExportView: View {
    let onBack: () -> Void

    @State private var sourceURL: URL?
    @State private var isExporting = false
    @State private var exportTask: Task<Void, Never>?
    @State private var exportProgress: Double = 0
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
                            .disabled(isExporting)
                    }
                } header: {
                    Text("Source")
                }

                Section {
                    Slider(value: $fps, in: 4...60, step: 1) {
                        Text("FPS")
                    } minimumValueLabel: {
                        Text("4").font(.caption2)
                    } maximumValueLabel: {
                        Text("60").font(.caption2)
                    }
                    .disabled(isExporting)
                    Text("Quality = motion smoothness (frames sampled per second). Higher FPS increases work and usually increases file size.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Quality")
                }

                Section {
                    Slider(value: $maxEdge, in: 320...2000, step: 80) {
                        Text("Resolution")
                    } minimumValueLabel: {
                        Text("320").font(.caption2)
                    } maximumValueLabel: {
                        Text("2000").font(.caption2)
                    }
                    .disabled(isExporting)
                    Text("Resolution = max pixels on the longest edge (aspect ratio preserved).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Resolution")
                }

                if let estimate = expectedOutputEstimate {
                    Section("Expected Output Size") {
                        estimateRow("Duration", value: String(format: "%.1f s", estimate.durationSeconds))
                        estimateRow("Resolution", value: "\(Int(estimate.width)) × \(Int(estimate.height)) px")
                        estimateRow("Frames", value: "~\(estimate.frameCount)")
                        estimateRow("Expected size", value: "~\(readableBytes(estimate.estimatedBytes))")
                        Text("Estimate only — final size depends on visual complexity, color changes, and motion.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    HStack(spacing: 10) {
                        Button {
                            exportTask?.cancel()
                            exportTask = Task { await exportGIF() }
                        } label: {
                            Text("Export GIF…")
                                .frame(maxWidth: .infinity)
                        }
                        .disabled(sourceURL == nil || isExporting)

                        if isExporting {
                            Button("Cancel") {
                                exportTask?.cancel()
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    if isExporting {
                        ProgressView(value: exportProgress, total: 1.0) {
                            Text("Converting to GIF…")
                        } currentValueLabel: {
                            Text("\(Int((exportProgress * 100).rounded()))%")
                                .monospacedDigit()
                        }
                        .progressViewStyle(.linear)
                    }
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
                .disabled(isExporting)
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
        exportProgress = 0
        inlineError = nil
        defer {
            isExporting = false
            exportProgress = 0
            exportTask = nil
        }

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
            let report = try await GIFExport.exportVideoToGIF(
                sourceURL: src,
                destinationURL: out,
                configuration: config,
                onProgress: { value in
                    Task { @MainActor in
                        exportProgress = value
                    }
                }
            )
            let attrs = try? FileManager.default.attributesOfItem(atPath: out.path)
            let bytes = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
            let capNote = report.didCapFrames ? " (frames capped for stability)" : ""
            exportInfo =
                "Saved \(out.lastPathComponent)\n\(readableBytes(bytes))\n\(report.exportedFrames) frames • \(String(format: "%.3f", report.delayPerFrameSeconds))s per frame\(capNote)\nResolution up to \(Int(maxEdge)) px • \(String(format: "%.0f", fps)) fps"
        } catch {
            if error is CancellationError {
                try? FileManager.default.removeItem(at: out)
                inlineError = nil
            } else {
                inlineError = error.localizedDescription
            }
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
