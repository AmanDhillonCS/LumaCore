import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct AnalysisWorkspaceChrome: View {
    let onHome: () -> Void
    @ObservedObject var session: VideoSessionManager

    @State private var streamURLText: String = ""

    private let cardCornerRadius: CGFloat = 14

    private var hasLoadedMedia: Bool {
        session.player != nil || session.selectedVideoURL != nil
    }

    private var trimmedStream: String {
        streamURLText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Button {
                onHome()
            } label: {
                Label("Home", systemImage: "chevron.backward")
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .help("Back to LumaCore home")

            mediaSourceCard

            Spacer(minLength: 8)

            Button("Close") {
                streamURLText = ""
                session.endMediaSession()
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(!hasLoadedMedia)
            .help("Unload the current file or stream.")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.bar)
    }

    /// Single card: local file + stream URL (what you asked for).
    private var mediaSourceCard: some View {
        HStack(alignment: .center, spacing: 14) {
            Button {
                openVideoPanel()
            } label: {
                Label("Video file", systemImage: "folder.badge.plus")
            }
            .buttonStyle(.borderedProminent)
            .labelStyle(.titleAndIcon)
            .controlSize(.large)
            .help("Choose a video file from disk (many formats supported).")

            Divider()
                .frame(height: 28)

            HStack(spacing: 10) {
                Image(systemName: "link")
                    .font(.body.weight(.medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 18)

                TextField("https://… (.m3u8, .mp4, …)", text: $streamURLText)
                    .textFieldStyle(.roundedBorder)
                    .frame(minWidth: 220, maxWidth: 520)
                    .controlSize(.large)
                    .onSubmit { session.loadVideo(fromRemoteURLString: streamURLText) }
                    .help("Direct http(s) media URL. Channel pages (Twitch, YouTube, …) will not work.")

                Button("Load") {
                    session.loadVideo(fromRemoteURLString: streamURLText)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(trimmedStream.isEmpty)
                .help("Load the pasted stream URL.")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background {
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .fill(.ultraThinMaterial)
        }
        .overlay {
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
    }

    private func openVideoPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = SupportedVideoImporterTypes.openPanelVideoTypes
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = "Choose a video file for analysis."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        streamURLText = ""
        session.loadVideo(from: url)
    }
}
