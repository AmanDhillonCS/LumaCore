import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct GIFExportView: View {
    let onBack: () -> Void

    @State private var sourceURL: URL?
    @State private var isExporting = false
    @State private var inlineError: String?
    @State private var maxEdge: Double = 480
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
                    Slider(value: $maxEdge, in: 240...720, step: 40) {
                        Text("Size")
                    } minimumValueLabel: {
                        Text("Small").font(.caption2)
                    } maximumValueLabel: {
                        Text("Large").font(.caption2)
                    }
                    Text("Max width / height: \(Int(maxEdge)) px")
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
            }
            .formStyle(.grouped)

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
            HStack(spacing: 12) {
                Button {
                    onBack()
                } label: {
                    Label("Home", systemImage: "chevron.backward")
                }
                .buttonStyle(.bordered)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.title2)
                        .fontWeight(.semibold)
                    Text(subtitle)
                        .font(.caption)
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
        } catch {
            inlineError = error.localizedDescription
        }
    }
}
