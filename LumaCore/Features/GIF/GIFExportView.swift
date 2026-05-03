import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct GIFExportView: View {
    let onBack: () -> Void

    @State private var sourceURL: URL?
    @State private var isExporting = false
    @State private var inlineError: String?
    @State private var exportInfo: String?
    @State private var maxEdge: Double = 900
    @State private var fps: Double = 8

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            hubNavigationBar(
                title: "To GIF",
                subtitle: "Shorter clips work best. Export caps length and frame count to keep files small."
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

                    Slider(value: $fps, in: 4...15, step: 1) {
                        Text("FPS")
                    } minimumValueLabel: {
                        Text("4").font(.caption2)
                    } maximumValueLabel: {
                        Text("15").font(.caption2)
                    }
                    Text("Frames per second in the GIF (sampled from the video).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Quality")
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

        do {
            try await GIFExport.exportVideoToGIF(sourceURL: src, destinationURL: out, configuration: config)
            let attrs = try? FileManager.default.attributesOfItem(atPath: out.path)
            let bytes = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
            exportInfo = "Saved \(out.lastPathComponent) • \(bytes.formatted()) bytes (\(readableBytes(bytes))) • quality \(Int(maxEdge))px • \(Int(fps)) fps"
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
}
