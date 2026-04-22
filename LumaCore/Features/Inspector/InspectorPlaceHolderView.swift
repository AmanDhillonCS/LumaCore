import SwiftUI
import AVFoundation
import AppKit
import UniformTypeIdentifiers

struct InspectorPlaceholderView: View {
    @ObservedObject var session: VideoSessionManager
    @State private var markerLabel: String = ""
    @State private var markerKind: TimelineMarkerKind = .bookmark
    @State private var markerSearchText: String = ""
    @State private var markerFilter: MarkerFilter = .all
    @State private var editingMarkerID: UUID?
    @State private var editingLabel: String = ""
    @State private var editingKind: TimelineMarkerKind = .bookmark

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

                Text("Markers")
                    .font(.headline)

                Picker("Type", selection: $markerKind) {
                    ForEach(TimelineMarkerKind.allCases) { kind in
                        Text(kind.menuTitle).tag(kind)
                    }
                }
                .pickerStyle(.menu)
                .disabled(session.player == nil)

                TextField("Label", text: $markerLabel)
                    .textFieldStyle(.roundedBorder)
                    .disabled(session.player == nil)

                HStack(spacing: 8) {
                    Button("Add at current time") {
                        session.addAnnotationAtCurrentTime(label: markerLabel, kind: markerKind)
                        markerLabel = ""
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(markerKind.stripeColor)
                    .disabled(session.player == nil)

                    Button("Export JSON…") {
                        exportMarkersJSON()
                    }
                    .buttonStyle(.bordered)
                    .tint(.accentColor)
                    .disabled(session.annotations.isEmpty)
                }
                .controlSize(.small)

                HStack(spacing: 8) {
                    TextField("Search markers", text: $markerSearchText)
                        .textFieldStyle(.roundedBorder)

                    Picker("Filter", selection: $markerFilter) {
                        ForEach(MarkerFilter.allCases) { filter in
                            Text(filter.title).tag(filter)
                        }
                    }
                    .pickerStyle(.menu)
                }

                if session.annotations.isEmpty {
                    Text("No markers yet.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if filteredAnnotations.isEmpty {
                    Text("No markers match this filter.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(filteredAnnotations) { annotation in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Circle()
                                .fill(annotation.kind.stripeColor)
                                .frame(width: 8, height: 8)
                                .accessibilityHidden(true)

                            if editingMarkerID == annotation.id {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 6) {
                                        Text(PlaybackTimeFormatter.controlBarString(forSeconds: annotation.timeSeconds))
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)

                                        TextField("Label", text: $editingLabel)
                                            .textFieldStyle(.roundedBorder)
                                    }

                                    HStack(spacing: 6) {
                                        Picker("Kind", selection: $editingKind) {
                                            ForEach(TimelineMarkerKind.allCases) { kind in
                                                Text(kind.menuTitle).tag(kind)
                                            }
                                        }
                                        .pickerStyle(.menu)

                                        Button("Save") {
                                            session.updateAnnotation(id: annotation.id, label: editingLabel, kind: editingKind)
                                            cancelEditing()
                                        }
                                        .buttonStyle(.borderedProminent)
                                        .controlSize(.mini)

                                        Button("Cancel") {
                                            cancelEditing()
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            } else {
                                Button {
                                    session.seek(toAnnotation: annotation)
                                } label: {
                                    HStack(spacing: 6) {
                                        Text(PlaybackTimeFormatter.controlBarString(forSeconds: annotation.timeSeconds))
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                        Text(annotation.label)
                                            .font(.caption)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(.plain)
                            }

                            if editingMarkerID != annotation.id {
                                Button {
                                    beginEditing(annotation)
                                } label: {
                                    Image(systemName: "pencil")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.borderless)
                                .help("Edit marker")
                            }

                            Button {
                                session.removeAnnotation(id: annotation.id)
                                if editingMarkerID == annotation.id {
                                    cancelEditing()
                                }
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                            .help("Remove marker")
                        }
                        .padding(.vertical, 2)
                    }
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

    private var filteredAnnotations: [TimelineAnnotation] {
        session.annotations.filter { annotation in
            let matchesType = markerFilter.matches(annotation.kind)
            let matchesSearch = markerSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || annotation.label.localizedCaseInsensitiveContains(markerSearchText)
            return matchesType && matchesSearch
        }
    }

    private func exportMarkersJSON() {
        guard let data = session.markersExportJSONData() else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        let base = (session.fileInfo?.fileName as NSString?)?.deletingPathExtension ?? "markers"
        panel.nameFieldStringValue = "\(base)-markers.json"

        let parent = NSApp.keyWindow ?? NSApp.windows.first
        if let window = parent {
            panel.beginSheetModal(for: window) { response in
                guard response == .OK, let url = panel.url else { return }
                try? data.write(to: url, options: .atomic)
            }
        } else if panel.runModal() == .OK, let url = panel.url {
            try? data.write(to: url, options: .atomic)
        }
    }

    private func beginEditing(_ annotation: TimelineAnnotation) {
        editingMarkerID = annotation.id
        editingLabel = annotation.label
        editingKind = annotation.kind
    }

    private func cancelEditing() {
        editingMarkerID = nil
        editingLabel = ""
        editingKind = .bookmark
    }
}

#Preview {
    InspectorPlaceholderView(session: VideoSessionManager())
}

private enum MarkerFilter: String, CaseIterable, Identifiable {
    case all
    case bookmark
    case note
    case issue
    case cut

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "All"
        case .bookmark: return "Bookmark"
        case .note: return "Note"
        case .issue: return "Issue"
        case .cut: return "Cut"
        }
    }

    func matches(_ kind: TimelineMarkerKind) -> Bool {
        switch self {
        case .all: return true
        case .bookmark: return kind == .bookmark
        case .note: return kind == .note
        case .issue: return kind == .issue
        case .cut: return kind == .cut
        }
    }
}
