import SwiftUI
import AVFoundation
import AppKit
import UniformTypeIdentifiers

struct InspectorPlaceholderView: View {
    @ObservedObject var session: VideoSessionManager
    let panelWidth: CGFloat
    let onResetLayout: () -> Void

    @State private var markerLabel: String = ""
    @AppStorage(AppPreferenceKey.defaultMarkerKind) private var defaultMarkerKindRaw: String = TimelineMarkerKind.bookmark.rawValue
    @State private var markerSearchText: String = ""
    @State private var markerFilter: MarkerFilter = .all
    @State private var markerSort: MarkerSort = .timeAscending
    @State private var editingMarkerID: UUID?
    @State private var editingLabel: String = ""
    @State private var editingKind: TimelineMarkerKind = .bookmark
    @State private var showAutoSettings = false
    @AppStorage(AppPreferenceKey.autoChapterThreshold) private var autoChapterThreshold: Double = 0.17
    @AppStorage(AppPreferenceKey.autoChapterSpacing) private var autoChapterSpacing: Double = 2.0

    private var isCompactPanel: Bool { panelWidth < 390 }

    private var markerKindBinding: Binding<TimelineMarkerKind> {
        Binding(
            get: { TimelineMarkerKind(rawValue: defaultMarkerKindRaw) ?? .bookmark },
            set: { defaultMarkerKindRaw = $0.rawValue }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                headerRow
                metadataCard
                playbackCard
                chaptersCard
                markersCard
                tracksCard

                if let errorMessage = session.errorMessage {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text(errorMessage)
                            .font(.caption)
                    }
                    .padding(10)
                    .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                }
            }
            .padding(12)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(.regularMaterial)
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Color.accentColor.opacity(0.85))
                .frame(width: 3)
                .allowsHitTesting(false)
        }
    }

    private var headerRow: some View {
        HStack {
            Text("Inspector")
                .font(.title2)
                .fontWeight(.semibold)
            Spacer()
            Button {
                onResetLayout()
            } label: {
                Image(systemName: "arrow.left.and.right.square")
            }
            .buttonStyle(.borderless)
            .help("Reset inspector width")
        }
    }

    private var metadataCard: some View {
        InspectorCard(title: "Media") {
            InspectorRow(label: "File", value: session.fileInfo?.fileName ?? "No file loaded")
            InspectorRow(label: "Asset Loaded", value: session.asset == nil ? "No" : "Yes")
            InspectorRow(label: "Duration", value: session.fileInfo?.durationText ?? "—")
            InspectorRow(label: "Resolution", value: session.fileInfo?.resolutionText ?? "—")
            InspectorRow(label: "Codec", value: session.fileInfo?.codecText ?? "—")
            InspectorRow(label: "FPS", value: session.fileInfo?.fpsText ?? "—")
        }
    }

    private var playbackCard: some View {
        InspectorCard(title: "Playback") {
            if let diag = session.playbackDiagnostics {
                InspectorRow(label: "Item status", value: diag.itemStatusDescription)
                if let failure = diag.failureDescription {
                    InspectorRow(label: "Item error", value: failure, valueColor: .red)
                }
                InspectorRow(label: "Likely to keep up", value: diag.isPlaybackLikelyToKeepUp ? "Yes" : "No")
                InspectorRow(label: "Buffer empty", value: diag.isPlaybackBufferEmpty ? "Yes" : "No")
                InspectorRow(label: "Buffered ahead", value: String(format: "%.1f s", diag.bufferAheadSeconds), monospaced: true)
                if let dropped = diag.droppedVideoFrames {
                    InspectorRow(label: "Dropped frames", value: "\(dropped)", monospaced: true)
                }
                if let mbps = diag.indicatedBitrateMbps, mbps.isFinite, mbps > 0 {
                    InspectorRow(label: "Indicated bitrate", value: String(format: "%.2f Mbps", mbps), monospaced: true)
                }
                BufferedRangesBar(
                    duration: session.duration,
                    currentTime: session.currentTime,
                    ranges: diag.bufferedRanges
                )
                .padding(.top, 2)

                PerformanceTimelineChartView(
                    points: session.performanceTimeline,
                    currentTime: session.currentTime,
                    duration: session.duration
                )
                .padding(.top, 4)
            } else {
                Text("Load a video to see live playback diagnostics.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var markersCard: some View {
        InspectorCard(title: "Markers") {
            HStack {
                Spacer()
                Menu("Export…") {
                    Button("Export JSON…") { exportMarkersJSON() }
                    Button("Export CSV…") { exportMarkersCSV() }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(session.annotations.isEmpty)
            }

            Text("Add marker")
                .font(.caption)
                .foregroundStyle(.secondary)

            if isCompactPanel {
                VStack(alignment: .leading, spacing: 8) {
                    markerTypePicker
                    markerLabelField
                    addMarkerButton
                }
                .controlSize(.small)
            } else {
                HStack(spacing: 8) {
                    markerTypePicker.frame(width: 110)
                    markerLabelField
                    addMarkerButton
                }
                .controlSize(.small)
            }

            Text("Find markers")
                .font(.caption)
                .foregroundStyle(.secondary)

            if isCompactPanel {
                VStack(alignment: .leading, spacing: 8) {
                    markerSearchField
                    HStack(spacing: 8) {
                        markerFilterPicker
                        markerSortPicker
                    }
                }
                .controlSize(.small)
            } else {
                HStack(spacing: 8) {
                    markerSearchField
                    markerFilterPicker.frame(width: 95)
                    markerSortPicker.frame(width: 95)
                }
                .controlSize(.small)
            }

            if session.annotations.isEmpty {
                Text("No markers yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if filteredAnnotations.isEmpty {
                Text("No markers match your search.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(filteredAnnotations) { annotation in
                        markerRow(annotation)
                        if annotation.id != filteredAnnotations.last?.id {
                            Divider().opacity(0.35)
                        }
                    }
                }
                .padding(8)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }

    private var chaptersCard: some View {
        InspectorCard(title: "Auto Chapters") {
            HStack(spacing: 8) {
                Button {
                    session.generateAutoChapters()
                } label: {
                    if session.isGeneratingAutoChapters {
                        ProgressView()
                            .controlSize(.small)
                            .frame(width: 92)
                    } else {
                        Text("Generate")
                            .frame(width: 92)
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(session.player == nil || session.isGeneratingAutoChapters)

                Button("Settings") {
                    showAutoSettings.toggle()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .popover(isPresented: $showAutoSettings) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Sensitivity")
                            .font(.caption.bold())
                        Slider(value: $autoChapterThreshold, in: 0.08...0.35, step: 0.01)
                        Text(String(format: "Threshold %.2f", autoChapterThreshold))
                            .font(.caption2)
                            .foregroundStyle(.secondary)

                        Divider()
                        Text("Minimum spacing")
                            .font(.caption.bold())
                        Slider(value: $autoChapterSpacing, in: 0.5...8.0, step: 0.5)
                        Text(String(format: "%.1f seconds", autoChapterSpacing))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(8)
                    .frame(width: 220)
                }

                Spacer()

                Button("Clear") { session.clearAutoChapters() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(session.autoChapterAnnotations.isEmpty || session.isGeneratingAutoChapters)
            }

            HStack(spacing: 8) {
                Button("Export Scenes…") {
                    session.exportAutoChapterClipsUsingPanel()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(session.autoChapterAnnotations.isEmpty || session.isExportingAutoChapterClips)

                Button("Export CSV…") {
                    session.exportAutoChapterCSVUsingPanel()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(session.autoChapterAnnotations.isEmpty)
            }

            if session.autoChapterAnnotations.isEmpty {
                Text("No auto chapters yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(session.autoChapterAnnotations) { chapter in
                        Button {
                            session.seek(toAnnotation: chapter)
                        } label: {
                            HStack(spacing: 8) {
                                Text(PlaybackTimeFormatter.controlBarString(forSeconds: chapter.timeSeconds))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                Text(chapter.label)
                                    .font(.caption)
                                Spacer()
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func markerRow(_ annotation: TimelineAnnotation) -> some View {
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

                        Button("Cancel") { cancelEditing() }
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

            Menu {
                Button("Seek") { session.seek(toAnnotation: annotation) }
                Button("Edit") { beginEditing(annotation) }
                Button("Delete", role: .destructive) {
                    session.removeAnnotation(id: annotation.id)
                    if editingMarkerID == annotation.id { cancelEditing() }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .foregroundStyle(.secondary)
            }
            .menuStyle(.borderlessButton)
        }
        .padding(.vertical, 6)
    }

    private var tracksCard: some View {
        InspectorCard(title: "Tracks") {
            if session.tracks.isEmpty {
                Text("No tracks loaded")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(session.tracks) { track in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(track.type)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        Text(track.description)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.bottom, 4)
                }
            }
        }
    }

    private var markerTypePicker: some View {
        Picker("Type", selection: markerKindBinding) {
            ForEach(TimelineMarkerKind.allCases) { kind in
                Text(kind.menuTitle).tag(kind)
            }
        }
        .pickerStyle(.menu)
        .disabled(session.player == nil)
    }

    private var markerLabelField: some View {
        TextField("Label (optional)", text: $markerLabel)
            .textFieldStyle(.roundedBorder)
            .disabled(session.player == nil)
    }

    private var addMarkerButton: some View {
        Button("Add") {
            session.addAnnotationAtCurrentTime(label: markerLabel, kind: markerKindBinding.wrappedValue)
            markerLabel = ""
        }
        .buttonStyle(.borderedProminent)
        .tint(markerKindBinding.wrappedValue.stripeColor)
        .disabled(session.player == nil)
    }

    private var markerSearchField: some View {
        TextField("Search", text: $markerSearchText)
            .textFieldStyle(.roundedBorder)
    }

    private var markerFilterPicker: some View {
        Picker("Filter", selection: $markerFilter) {
            ForEach(MarkerFilter.allCases) { filter in
                Text(filter.title).tag(filter)
            }
        }
        .pickerStyle(.menu)
    }

    private var markerSortPicker: some View {
        Picker("Sort", selection: $markerSort) {
            ForEach(MarkerSort.allCases) { sort in
                Text(sort.title).tag(sort)
            }
        }
        .pickerStyle(.menu)
    }

    private var filteredAnnotations: [TimelineAnnotation] {
        let filtered = session.annotations.filter { annotation in
            let matchesType = markerFilter.matches(annotation.kind)
            let matchesSearch = markerSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || annotation.label.localizedCaseInsensitiveContains(markerSearchText)
            return matchesType && matchesSearch
        }
        return markerSort.sorted(filtered)
    }

    private func exportMarkersJSON() {
        guard let data = session.markersExportJSONData() else { return }
        presentSavePanel(data: data, filenameSuffix: "markers.json", allowedTypes: [.json])
    }

    private func exportMarkersCSV() {
        guard let data = session.markersExportCSVData() else { return }
        presentSavePanel(data: data, filenameSuffix: "markers.csv", allowedTypes: [.plainText])
    }

    private func presentSavePanel(data: Data, filenameSuffix: String, allowedTypes: [UTType]) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = allowedTypes
        panel.canCreateDirectories = true
        let base = (session.fileInfo?.fileName as NSString?)?.deletingPathExtension ?? "markers"
        panel.nameFieldStringValue = "\(base)-\(filenameSuffix)"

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

private struct InspectorCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
            content
        }
        .padding(10)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
}

private struct InspectorRow: View {
    let label: String
    let value: String
    var valueColor: Color = .primary
    var monospaced: Bool = false

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value)
                .font(monospaced ? .caption.monospacedDigit() : .caption)
                .foregroundStyle(valueColor)
                .multilineTextAlignment(.trailing)
        }
    }
}

#Preview {
    InspectorPlaceholderView(session: VideoSessionManager(), panelWidth: 360, onResetLayout: {})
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

private enum MarkerSort: String, CaseIterable, Identifiable {
    case timeAscending
    case timeDescending
    case labelAscending

    var id: String { rawValue }

    var title: String {
        switch self {
        case .timeAscending: return "Time ↑"
        case .timeDescending: return "Time ↓"
        case .labelAscending: return "Label A-Z"
        }
    }

    func sorted(_ annotations: [TimelineAnnotation]) -> [TimelineAnnotation] {
        switch self {
        case .timeAscending:
            return annotations.sorted { $0.timeSeconds < $1.timeSeconds }
        case .timeDescending:
            return annotations.sorted { $0.timeSeconds > $1.timeSeconds }
        case .labelAscending:
            return annotations.sorted { $0.label.localizedCaseInsensitiveCompare($1.label) == .orderedAscending }
        }
    }
}
