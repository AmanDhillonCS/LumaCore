import SwiftUI
import AVFoundation

struct InspectorPlaceholderView: View {
    @ObservedObject var session: VideoSessionManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Inspector")
                    .font(.title2)
                    .bold()

                HStack {
                    Label("File", systemImage: "doc.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    Spacer()
                    
                    Text(session.fileInfo?.fileName ?? "No file loaded")
                        .font(.body)
                }
                Text("Asset Loaded: \(session.asset == nil ? "No" : "Yes")")
                Text("Duration: \(session.fileInfo?.durationText ?? "—")")
                Text("Resolution: \(session.fileInfo?.resolutionText ?? "—")")
                Text("Codec: \(session.fileInfo?.codecText ?? "—")")
                Text("FPS: \(session.fileInfo?.fpsText ?? "—")")

                Divider()
                    .padding(.vertical, 4)

                Text("Playback")
                    .font(.headline)

                if let diag = session.playbackDiagnostics {
                    LabeledContent("Item status") {
                        Text(diag.itemStatusDescription)
                            .multilineTextAlignment(.trailing)
                    }
                    if let failure = diag.failureDescription {
                        LabeledContent("Item error") {
                            Text(failure)
                                .foregroundStyle(.red)
                                .font(.caption)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                    LabeledContent("Likely to keep up") {
                        Text(diag.isPlaybackLikelyToKeepUp ? "Yes" : "No")
                            .foregroundStyle(diag.isPlaybackLikelyToKeepUp ? Color.primary : Color.orange)
                    }
                    LabeledContent("Buffer empty") {
                        Text(diag.isPlaybackBufferEmpty ? "Yes" : "No")
                            .foregroundStyle(diag.isPlaybackBufferEmpty ? Color.orange : Color.primary)
                    }
                    LabeledContent("Buffered ahead") {
                        Text(String(format: "%.1f s", diag.bufferAheadSeconds))
                            .monospacedDigit()
                    }
                } else {
                    Text("Load a video to see live playback diagnostics.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Divider()
                    .padding(.vertical, 4)

                Text("Tracks")
                    .font(.headline)

                if session.tracks.isEmpty {
                    Text("No tracks loaded")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(session.tracks) { track in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(track.type)
                                .font(.subheadline)
                                .bold()

                            Text(track.description)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.bottom, 6)
                    }
                }

                if let errorMessage = session.errorMessage {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        
                        Text(errorMessage)
                            .font(.caption)
                    }
                    .padding()
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(8)
                }

                Spacer()
            }
            .padding()
        }
        .frame(width: 280, alignment: .topLeading)
        .background(.regularMaterial)
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Color.accentColor.opacity(0.85))
                .frame(width: 3)
                .allowsHitTesting(false)
        }
    }
}

#Preview {
    InspectorPlaceholderView(session: VideoSessionManager())
}
