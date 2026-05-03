import SwiftUI
import AppKit
import AVFoundation
import UniformTypeIdentifiers

struct TrimJoinView: View {
    let onBack: () -> Void

    enum Tab: String, CaseIterable {
        case trim = "Trim"
        case join = "Join"
    }

    @State private var tab: Tab = .trim

    @State private var trimURL: URL?
    @State private var trimDuration: Double = 1
    @State private var trimStart: Double = 0
    @State private var trimEnd: Double = 1
    @State private var trimBusy = false
    @State private var trimError: String?

    @State private var joinItems: [JoinClip] = []
    @State private var joinBusy = false
    @State private var joinError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            hubNavigationBar(
                title: "Trim & Join",
                subtitle: "Trim exports a new MP4 from a time range. Join places clips back-to-back (video tracks)."
            )

            Picker("", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { t in
                    Text(t.rawValue).tag(t)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.bottom, 8)

            Group {
                switch tab {
                case .trim:
                    trimForm
                case .join:
                    joinForm
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            Spacer(minLength: 0)
        }
        .frame(minWidth: 560, minHeight: 520)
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

    private var trimForm: some View {
        Form {
            Section {
                HStack {
                    Text(trimURL?.lastPathComponent ?? "No file chosen")
                        .foregroundStyle(trimURL == nil ? .secondary : .primary)
                        .lineLimit(1)
                    Spacer()
                    Button("Choose Video…") { pickTrimVideo() }
                }
            } header: {
                Text("Source")
            }

            if trimURL != nil {
                Section {
                    HStack {
                        Text("Start")
                        Slider(value: $trimStart, in: 0...trimDuration)
                        Text(formatSeconds(trimStart))
                            .font(.caption.monospacedDigit())
                            .frame(width: 52, alignment: .trailing)
                    }
                    HStack {
                        Text("End")
                        Slider(value: $trimEnd, in: 0...trimDuration)
                        Text(formatSeconds(trimEnd))
                            .font(.caption.monospacedDigit())
                            .frame(width: 52, alignment: .trailing)
                    }
                    Text("Source duration \(formatSeconds(trimDuration)). Export uses the earlier time as in and the later as out.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Range")
                }

                Section {
                    Button {
                        Task { await runTrimExport() }
                    } label: {
                        if trimBusy {
                            ProgressView().controlSize(.small).frame(maxWidth: .infinity)
                        } else {
                            Text("Export trimmed MP4…").frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(trimBusy)
                }
            }

            if let trimError {
                Section {
                    Text(trimError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var joinForm: some View {
        Form {
            Section {
                Button("Add clips…") { addJoinClips() }
                if joinItems.isEmpty {
                    Text("Add two or more videos in the order they should play.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(joinItems.enumerated()), id: \.element.id) { index, item in
                            HStack(spacing: 8) {
                                Text(item.url.lastPathComponent)
                                    .lineLimit(1)
                                Spacer(minLength: 8)
                                Button {
                                    moveJoinClip(from: index, by: -1)
                                } label: {
                                    Image(systemName: "arrow.up")
                                }
                                .disabled(index == 0)
                                .buttonStyle(.borderless)
                                Button {
                                    moveJoinClip(from: index, by: 1)
                                } label: {
                                    Image(systemName: "arrow.down")
                                }
                                .disabled(index == joinItems.count - 1)
                                .buttonStyle(.borderless)
                                Button(role: .destructive) {
                                    joinItems.remove(at: index)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.borderless)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .frame(minHeight: 120)
                }
            } header: {
                Text("Clips (drag to reorder)")
            }

            Section {
                Button {
                    Task { await runJoinExport() }
                } label: {
                    if joinBusy {
                        ProgressView().controlSize(.small).frame(maxWidth: .infinity)
                    } else {
                        Text("Export joined MP4…").frame(maxWidth: .infinity)
                    }
                }
                .disabled(joinItems.count < 2 || joinBusy)
            }

            if let joinError {
                Section {
                    Text(joinError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func pickTrimVideo() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = SupportedVideoImporterTypes.openPanelVideoTypes
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        trimURL = url
        trimError = nil
        Task {
            await loadTrimDuration(url)
        }
    }

    private func loadTrimDuration(_ url: URL) async {
        let asset = AVURLAsset(url: url)
        guard let d = try? await asset.load(.duration) else { return }
        let seconds = CMTimeGetSeconds(d)
        guard seconds.isFinite, seconds > 0 else { return }
        await MainActor.run {
            trimDuration = seconds
            trimStart = 0
            trimEnd = seconds
        }
    }

    private func runTrimExport() async {
        guard let src = trimURL else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.mpeg4Movie]
        panel.nameFieldStringValue = "\(src.deletingPathExtension().lastPathComponent)-trim.mp4"
        guard panel.runModal() == .OK, let out = panel.url else { return }

        trimBusy = true
        trimError = nil
        defer { trimBusy = false }

        let access = src.startAccessingSecurityScopedResource()
        defer {
            if access {
                src.stopAccessingSecurityScopedResource()
            }
        }

        let lo = min(trimStart, trimEnd)
        let hi = max(trimStart, trimEnd)

        do {
            try await VideoEditExport.exportTrimmedVideo(
                sourceURL: src,
                destinationURL: out,
                startSeconds: lo,
                endSeconds: max(lo + 0.05, hi)
            )
        } catch {
            trimError = error.localizedDescription
        }
    }

    private func addJoinClips() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = SupportedVideoImporterTypes.openPanelVideoTypes
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            joinItems.append(JoinClip(url: url))
        }
        joinError = nil
    }

    private func runJoinExport() async {
        guard joinItems.count >= 2 else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.mpeg4Movie]
        panel.nameFieldStringValue = "joined.mp4"
        guard panel.runModal() == .OK, let out = panel.url else { return }

        joinBusy = true
        joinError = nil
        defer { joinBusy = false }

        let urls = joinItems.map(\.url)
        var scoped: [URL] = []
        for u in urls {
            if u.startAccessingSecurityScopedResource() {
                scoped.append(u)
            }
        }
        defer {
            for u in scoped {
                u.stopAccessingSecurityScopedResource()
            }
        }

        do {
            try await VideoEditExport.exportJoinedVideo(sourceURLs: urls, destinationURL: out)
        } catch {
            joinError = error.localizedDescription
        }
    }

    private func formatSeconds(_ s: Double) -> String {
        String(format: "%.2fs", s)
    }

    private func moveJoinClip(from index: Int, by delta: Int) {
        let next = index + delta
        guard joinItems.indices.contains(next) else { return }
        joinItems.swapAt(index, next)
    }
}

private struct JoinClip: Identifiable {
    let id = UUID()
    let url: URL
}
