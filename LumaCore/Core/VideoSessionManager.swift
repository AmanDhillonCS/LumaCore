//
//  VideoSessionManager.swift
//  LumaCore
//
//  Created by Aman Dhillon on 2026-04-03.
//

import Foundation
import AVFoundation
import Combine
import AppKit
import UniformTypeIdentifiers

@MainActor
final class VideoSessionManager: ObservableObject {
    @Published var selectedVideoURL: URL? = nil
    @Published var asset: AVAsset? = nil
    @Published var player: AVPlayer? = nil
    @Published var isPlaying: Bool = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var fileInfo: VideoFileInfo? = nil
    @Published var tracks: [TrackInfo] = []
    @Published var thumbnails: [ThumbnailItem] = []
    @Published private(set) var thumbnailFrameCount: Int
    @Published private(set) var annotations: [TimelineAnnotation] = []
    @Published private(set) var performanceTimeline: [PlaybackPerformancePoint] = []
    @Published var errorMessage: String? = nil
    @Published var isScrubbing: Bool = false
    @Published private(set) var playbackDiagnostics: PlaybackDiagnosticsSnapshot?
    @Published private(set) var isGeneratingAutoChapters: Bool = false
    @Published private(set) var isExportingAutoChapterClips: Bool = false

    var autoChapterAnnotations: [TimelineAnnotation] {
        annotations
            .filter(isAutoChapterMarker)
            .sorted { $0.timeSeconds < $1.timeSeconds }
    }

    private var diagnosticsCancellable: AnyCancellable?
    private var thumbnailRegenerationTask: Task<Void, Never>?
    /// Throttles live preview seeks while the user drags the timeline slider.
    private var lastPreviewScrubMono: TimeInterval = 0
    /// Security-scoped bookmark for the loaded file (used when saving a project).
    private var selectedVideoBookmarkData: Data?

    init() {
        let stored = UserDefaults.standard.integer(forKey: AppPreferenceKey.thumbnailFrameCount)
        let initial: Int
        if stored == 0 {
            initial = ThumbnailPreferences.default
        } else {
            initial = ThumbnailPreferences.clampedFrameCount(stored)
        }
        _thumbnailFrameCount = Published(initialValue: initial)
    }

    /// Clears the current file or stream, markers, thumbnails, and diagnostics so you can load another source.
    func endMediaSession() {
        clearLoadedMediaAndApplyMarkersOnly([])
    }

    /// Loads an http(s) stream (e.g. HLS `.m3u8`) for analysis and quality readouts.
    func loadVideo(fromRemoteURLString raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Enter a stream URL."
            return
        }
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased() else {
            errorMessage = "That URL is not valid."
            return
        }
        guard scheme == "http" || scheme == "https" else {
            errorMessage = "Only http and https streams are supported."
            return
        }
        if let message = Self.validationMessageIfWatchPageOnly(url) {
            errorMessage = message
            return
        }
        loadVideo(from: url)
    }

    /// Watch-site “open in browser” links are HTML, not media. AVPlayer needs a direct playlist or file URL.
    private static func validationMessageIfWatchPageOnly(_ url: URL) -> String? {
        let host = url.host?.lowercased() ?? ""
        let absolute = url.absoluteString.lowercased()
        let path = url.path.lowercased()

        if absolute.contains(".m3u8") || absolute.contains(".mpd") {
            return nil
        }

        if host.contains("twitch.tv") {
            return "That Twitch URL is a web page (the channel in a browser), not a stream file. LumaCore needs a direct playlist URL, usually ending in .m3u8. Twitch does not publish those for third-party apps from a channel link alone—use Open Video… for a recording or VOD file, or paste an .m3u8 from a source you control."
        }

        if host.contains("youtube.com") || host.contains("youtu.be") {
            if path.contains("/watch") || path.contains("/live") || path.contains("/shorts/") || host.contains("youtu.be") {
                return "YouTube watch or share links are web pages, not direct streams. Use Open Video… for a file, or paste a direct HLS/media URL from a source that exposes one."
            }
        }

        if host.contains("vimeo.com"), path.hasPrefix("/") {
            let isDigits = path.split(separator: "/").first.map { $0.allSatisfy(\.isNumber) } ?? false
            if isDigits, !absolute.contains("m3u8") {
                return "Vimeo watch pages are not direct stream URLs. Use a direct .m3u8 or media link if your account provides one, or Open Video… for a file."
            }
        }

        return nil
    }

    func loadVideo(from url: URL, restoreMarkers: [TimelineAnnotation]? = nil) {
        stopPlaybackDiagnosticsUpdates()
        thumbnailRegenerationTask?.cancel()
        lastPreviewScrubMono = 0
        selectedVideoURL = url
        selectedVideoBookmarkData = nil
        fileInfo = nil
        tracks = []
        annotations = []
        performanceTimeline = []
        errorMessage = nil
        asset = nil
        player = nil
        isPlaying = false
        
        Task {
            let isRemoteStream = ["http", "https"].contains(url.scheme?.lowercased() ?? "")
            let didAccess = url.startAccessingSecurityScopedResource()
            defer {
                if didAccess {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            if didAccess {
                selectedVideoBookmarkData = try? url.bookmarkData(
                    options: [.withSecurityScope],
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                )
            } else if !isRemoteStream {
                selectedVideoBookmarkData = try? url.bookmarkData(
                    options: [],
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                )
            }

            let asset: AVURLAsset
            if isRemoteStream {
                asset = AVURLAsset(
                    url: url,
                    options: [AVURLAssetPreferPreciseDurationAndTimingKey: false]
                )
            } else {
                asset = AVURLAsset(url: url)
            }
            let playerItem = AVPlayerItem(asset: asset)
            if isRemoteStream {
                playerItem.preferredForwardBufferDuration = 8
            }
            let player = AVPlayer(playerItem: playerItem)
            self.asset = asset
            self.player = player
            let duration = try? await asset.load(.duration)
            let rawSeconds = CMTimeGetSeconds(duration ?? .zero)
            self.duration = rawSeconds.isFinite && rawSeconds > 0 ? rawSeconds : 0
            // ~30 Hz keeps the slider in sync with playback without hammering SwiftUI.
            let interval = CMTime(seconds: 1.0 / 30.0, preferredTimescale: 60_000)

            player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
                guard let self else { return }
                let seconds = CMTimeGetSeconds(time)
                if !self.isScrubbing {
                    self.currentTime = seconds
                }
            }
            
            await loadMetadata(from: asset, url: url)
            await loadTracks(from: asset)
            await loadThumbnails(from: asset)

            startPlaybackDiagnosticsUpdates()

            if let restoreMarkers {
                let sorted = restoreMarkers.sorted { $0.timeSeconds < $1.timeSeconds }
                annotations = sorted
            }
        }
    }

    /// Writes the current session to JSON via a save panel.
    func saveProjectUsingSavePanel() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        let baseName = (fileInfo?.fileName ?? "Session").replacingOccurrences(of: "/", with: "-")
        panel.nameFieldStringValue = "\(baseName).luma.json"
        panel.message = "Saves markers and layout. Includes a security-scoped link to the video when one is loaded."
        let response = panel.runModal()
        guard response == .OK, let url = panel.url else { return }
        do {
            let data = try encodedProjectFileData()
            try data.write(to: url, options: [.atomic])
        } catch {
            errorMessage = "Could not save project: \(error.localizedDescription)"
        }
    }

    /// Opens a JSON project from disk and restores media + markers when possible.
    func openProjectUsingOpenPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = "Open a Luma project (.json)."
        let response = panel.runModal()
        guard response == .OK, let url = panel.url else { return }
        do {
            let data = try Data(contentsOf: url)
            try applyProjectDocument(data: data)
        } catch {
            errorMessage = "Could not open project: \(error.localizedDescription)"
        }
    }

    func encodedProjectFileData() throws -> Data {
        let markers = annotations.map(ProjectMarker.init(from:))
        let inspectorRaw = UserDefaults.standard.double(forKey: AppPreferenceKey.inspectorPanelWidth)
        let inspectorPanelWidth: Double? = inspectorRaw > 0 ? inspectorRaw : nil
        let defaultKind = UserDefaults.standard.string(forKey: AppPreferenceKey.defaultMarkerKind)

        let pathFallback = selectedVideoURL.map { u -> String in
            if u.isFileURL { return u.path }
            return u.absoluteString
        }
        let doc = LumaProjectDocument(
            videoBookmarkData: selectedVideoBookmarkData,
            videoPathFallback: pathFallback,
            markers: markers,
            thumbnailFrameCount: thumbnailFrameCount,
            inspectorPanelWidth: inspectorPanelWidth,
            defaultMarkerKind: defaultKind
        )
        return try LumaProjectDocument.encodeToJSON(doc)
    }

    func applyProjectDocument(data: Data) throws {
        let doc = try LumaProjectDocument.decodeFromJSON(data)
        guard doc.formatVersion <= LumaProjectDocument.currentFormatVersion else {
            throw ProjectDocumentError.unsupportedFormat(doc.formatVersion)
        }

        UserDefaults.standard.set(doc.thumbnailFrameCount, forKey: AppPreferenceKey.thumbnailFrameCount)
        if let w = doc.inspectorPanelWidth, w > 0 {
            UserDefaults.standard.set(w, forKey: AppPreferenceKey.inspectorPanelWidth)
        }
        if let kind = doc.defaultMarkerKind {
            UserDefaults.standard.set(kind, forKey: AppPreferenceKey.defaultMarkerKind)
        }

        setThumbnailFrameCount(doc.thumbnailFrameCount)

        NotificationCenter.default.post(name: .lumaSwitchToAnalysis, object: nil)

        let restoredMarkers = doc.markers.map { $0.asAnnotation() }
        let hadMediaReference =
            doc.videoBookmarkData != nil
            || !(doc.videoPathFallback?.isEmpty ?? true)

        do {
            let mediaURL = try Self.resolveMediaURL(from: doc)
            loadVideo(from: mediaURL, restoreMarkers: restoredMarkers)
        } catch let error as ProjectDocumentError {
            switch error {
            case .noMediaReference:
                clearLoadedMediaAndApplyMarkersOnly(restoredMarkers)
                if !restoredMarkers.isEmpty {
                    errorMessage = "Restored markers and preferences. Use Browse Files to attach video."
                }
            case .bookmarkStaleOrInvalid, .mediaNotFound:
                offerVideoRelink(restoredMarkers: restoredMarkers, hadMediaReference: hadMediaReference)
            case .unsupportedFormat:
                throw error
            }
        }
    }

    /// Clears the player and keeps only marker state (e.g. markers-only project or relink cancelled).
    private func clearLoadedMediaAndApplyMarkersOnly(_ markers: [TimelineAnnotation]) {
        stopPlaybackDiagnosticsUpdates()
        thumbnailRegenerationTask?.cancel()
        lastPreviewScrubMono = 0
        selectedVideoURL = nil
        selectedVideoBookmarkData = nil
        asset = nil
        player = nil
        fileInfo = nil
        tracks = []
        thumbnails = []
        performanceTimeline = []
        playbackDiagnostics = nil
        duration = 0
        currentTime = 0
        isPlaying = false
        isScrubbing = false
        errorMessage = nil
        let sorted = markers.sorted { $0.timeSeconds < $1.timeSeconds }
        annotations = sorted
    }

    private func offerVideoRelink(restoredMarkers: [TimelineAnnotation], hadMediaReference: Bool) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = SupportedVideoImporterTypes.openPanelVideoTypes
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message =
            hadMediaReference
            ? "The project's video is missing or has moved. Choose the media file to reload, or Cancel to keep markers only."
            : "Choose a media file to continue."

        let response = panel.runModal()
        if response == .OK, let url = panel.url {
            loadVideo(from: url, restoreMarkers: restoredMarkers)
            errorMessage = nil
        } else {
            clearLoadedMediaAndApplyMarkersOnly(restoredMarkers)
            if restoredMarkers.isEmpty {
                errorMessage = "Could not locate the project's video."
            } else {
                errorMessage =
                    "Restored \(restoredMarkers.count) markers without video. Use Browse Files when you're ready."
            }
        }
    }

    private static func resolveMediaURL(from doc: LumaProjectDocument) throws -> URL {
        if let data = doc.videoBookmarkData {
            var stale = false
            guard let url = try? URL(
                resolvingBookmarkData: data,
                options: [.withSecurityScope],
                relativeTo: nil,
                bookmarkDataIsStale: &stale
            ) else {
                throw ProjectDocumentError.bookmarkStaleOrInvalid
            }
            guard FileManager.default.fileExists(atPath: url.path) else {
                throw ProjectDocumentError.mediaNotFound(url.path)
            }
            return url
        }
        if let path = doc.videoPathFallback, !path.isEmpty {
            let lower = path.lowercased()
            if lower.hasPrefix("http://") || lower.hasPrefix("https://") {
                guard let remote = URL(string: path) else {
                    throw ProjectDocumentError.mediaNotFound(path)
                }
                return remote
            }
            guard FileManager.default.fileExists(atPath: path) else {
                throw ProjectDocumentError.mediaNotFound(path)
            }
            return URL(fileURLWithPath: path)
        }
        throw ProjectDocumentError.noMediaReference
    }
    
    func togglePlayPause() {
        guard let player else { return }

        if isPlaying {
            player.pause()
        } else {
            player.play()
        }

        isPlaying.toggle()
    }
    
    func seek(to seconds: Double) {
        guard let player else { return }

        let time = CMTime(seconds: seconds, preferredTimescale: 600)
        player.seek(to: time)
    }

    /// Coarse, throttled seeks while the slider is dragged so picture roughly follows the thumb.
    func previewScrubDuringDrag(to seconds: Double) {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastPreviewScrubMono >= 0.1 else { return }
        lastPreviewScrubMono = now

        guard let player, isScrubbing else { return }

        let time = CMTime(seconds: seconds, preferredTimescale: 600)
        let loose = CMTime(seconds: 2, preferredTimescale: 1)
        player.seek(to: time, toleranceBefore: loose, toleranceAfter: loose)
    }

    /// Ends a scrub: keep `isScrubbing` true until the seek finishes so the playhead observer does not fight the slider.
    func endScrubbing(at seconds: Double) {
        guard let player else {
            isScrubbing = false
            return
        }

        let time = CMTime(seconds: seconds, preferredTimescale: 600)
        let tolerance = CMTime(seconds: 0.05, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: tolerance, toleranceAfter: tolerance) { [weak self] finished in
            Task { @MainActor in
                guard let self else { return }
                self.isScrubbing = false
                if finished {
                    self.currentTime = CMTimeGetSeconds(time)
                } else if let item = self.player?.currentItem {
                    self.currentTime = CMTimeGetSeconds(item.currentTime())
                }
            }
        }
    }

    func addAnnotationAtCurrentTime(label raw: String, kind: TimelineMarkerKind) {
        guard player != nil else { return }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = trimmed.isEmpty ? kind.defaultLabel : trimmed
        var next = annotations
        next.append(TimelineAnnotation(timeSeconds: currentTime, label: label, kind: kind))
        next.sort { $0.timeSeconds < $1.timeSeconds }
        annotations = next
    }

    /// Pretty-printed JSON of markers for the loaded session (nil if encoding fails).
    func markersExportJSONData() -> Data? {
        struct Row: Codable {
            let timeSeconds: Double
            let label: String
            let kind: String
        }
        struct Root: Codable {
            let exportedAt: Date
            let sourceFileName: String?
            let durationSeconds: Double?
            let markers: [Row]
        }
        let rows = annotations.map { Row(timeSeconds: $0.timeSeconds, label: $0.label, kind: $0.kind.rawValue) }
        let root = Root(
            exportedAt: Date(),
            sourceFileName: fileInfo?.fileName,
            durationSeconds: duration > 0 && duration.isFinite ? duration : nil,
            markers: rows
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try? encoder.encode(root)
    }

    /// UTF-8 CSV export for markers (nil if encoding fails).
    func markersExportCSVData() -> Data? {
        var lines: [String] = ["timeSeconds,label,kind"]
        for marker in annotations {
            let escapedLabel = marker.label.replacingOccurrences(of: "\"", with: "\"\"")
            let quoted = "\"\(escapedLabel)\""
            lines.append(String(format: "%.3f,%@,%@", marker.timeSeconds, quoted, marker.kind.rawValue))
        }
        return lines.joined(separator: "\n").data(using: .utf8)
    }

    func removeAnnotation(id: UUID) {
        annotations.removeAll { $0.id == id }
    }

    func updateAnnotation(id: UUID, label raw: String, kind: TimelineMarkerKind) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = trimmed.isEmpty ? kind.defaultLabel : trimmed
        guard let idx = annotations.firstIndex(where: { $0.id == id }) else { return }
        var next = annotations
        next[idx].label = label
        next[idx].kind = kind
        annotations = next
    }

    func generateAutoChapters() {
        guard let asset else {
            errorMessage = "Load a video before generating chapters."
            return
        }
        guard !isGeneratingAutoChapters else { return }

        isGeneratingAutoChapters = true
        errorMessage = nil

        Task {
            defer { isGeneratingAutoChapters = false }
            do {
                let durationTime = try await asset.load(.duration)
                let totalSeconds = CMTimeGetSeconds(durationTime)
                guard totalSeconds.isFinite, totalSeconds > 1 else {
                    errorMessage = "Video is too short for chapter detection."
                    return
                }

                let config = autoChapterConfiguration()
                let sampleInterval = max(0.4, config.sampleIntervalSeconds)
                let sampleCount = max(2, Int(ceil(totalSeconds / sampleInterval)) + 1)
                let generator = AVAssetImageGenerator(asset: asset)
                generator.appliesPreferredTrackTransform = true

                var signatures: [[Double]] = []
                signatures.reserveCapacity(sampleCount)

                for sampleIndex in 0..<sampleCount {
                    let second = min(Double(sampleIndex) * sampleInterval, max(0, totalSeconds - 0.001))
                    let time = CMTime(seconds: second, preferredTimescale: 60_000)
                    guard let cgImage = await generateCGImage(generator: generator, time: time) else { continue }
                    signatures.append(frameSignature(from: cgImage))
                }

                guard signatures.count > 2 else {
                    errorMessage = "Could not sample enough frames for chapter detection."
                    return
                }

                let minSpacingSamples = Int(ceil(config.minimumChapterSpacingSeconds / sampleInterval))
                let cutIndices = chooseAutoChapterCutIndices(
                    signatures: signatures,
                    minimumSpacingSamples: max(1, minSpacingSamples),
                    configuredThreshold: config.differenceThreshold
                )

                let chapterTimes = cutIndices
                    .prefix(config.maxChapters)
                    .map { Double($0) * sampleInterval }
                    .filter { $0 < totalSeconds }

                applyAutoChapterMarkers(times: chapterTimes)
                let count = chapterTimes.count + 1 // includes Scene 1 at time zero
                errorMessage = chapterTimes.isEmpty
                    ? "Generated 1 chapter (no strong cuts found)."
                    : "Generated \(count) chapters."
            } catch {
                errorMessage = "Auto chapter generation failed: \(error.localizedDescription)"
            }
        }
    }

    func clearAutoChapters() {
        annotations.removeAll(where: isAutoChapterMarker)
    }

    func exportAutoChapterClipsUsingPanel() {
        guard let sourceURL = selectedVideoURL, duration > 0, duration.isFinite else {
            errorMessage = "Load a video first."
            return
        }
        guard !isExportingAutoChapterClips else { return }

        let chapterTimes = autoChapterStartTimes()
        let ranges = AutoChapterDetection.chapterRanges(
            durationSeconds: duration,
            chapterStartTimes: chapterTimes
        )
        guard !ranges.isEmpty else {
            errorMessage = "No chapters available to export."
            return
        }

        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = "Choose a folder for scene clip exports."
        guard panel.runModal() == .OK, let folder = panel.url else { return }

        isExportingAutoChapterClips = true
        errorMessage = "Exporting scenes…"

        Task {
            defer { isExportingAutoChapterClips = false }
            let didAccess = sourceURL.startAccessingSecurityScopedResource()
            defer {
                if didAccess { sourceURL.stopAccessingSecurityScopedResource() }
            }

            let base = sourceURL.deletingPathExtension().lastPathComponent
            do {
                for (idx, range) in ranges.enumerated() {
                    let clipName = String(format: "%@-scene-%02d.mp4", base, idx + 1)
                    let output = folder.appendingPathComponent(clipName)
                    try await VideoEditExport.exportTrimmedVideo(
                        sourceURL: sourceURL,
                        destinationURL: output,
                        startSeconds: range.lowerBound,
                        endSeconds: range.upperBound
                    )
                    errorMessage = "Exporting scenes… \(idx + 1)/\(ranges.count)"
                }
                errorMessage = "Exported \(ranges.count) scene clips."
            } catch {
                errorMessage = "Scene export failed: \(error.localizedDescription)"
            }
        }
    }

    func exportAutoChapterCSVUsingPanel() {
        let chapters = autoChapterAnnotations
        guard !chapters.isEmpty else {
            errorMessage = "Generate chapters first."
            return
        }
        guard let data = autoChapterCSVData() else {
            errorMessage = "Failed to prepare chapter CSV."
            return
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText, .plainText]
        let base = (fileInfo?.fileName as NSString?)?.deletingPathExtension ?? "chapters"
        panel.nameFieldStringValue = "\(base)-chapters.csv"
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            try data.write(to: url, options: .atomic)
            errorMessage = "Exported chapter CSV."
        } catch {
            errorMessage = "Could not save chapter CSV: \(error.localizedDescription)"
        }
    }

    func setThumbnailFrameCount(_ count: Int) {
        let clamped = ThumbnailPreferences.clampedFrameCount(count)
        guard clamped != thumbnailFrameCount else { return }
        thumbnailFrameCount = clamped
        UserDefaults.standard.set(clamped, forKey: AppPreferenceKey.thumbnailFrameCount)
        guard let asset else { return }

        thumbnailRegenerationTask?.cancel()
        thumbnailRegenerationTask = Task { @MainActor in
            // Debounce slider drags to avoid excessive image generation churn.
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard !Task.isCancelled else { return }
            await loadThumbnails(from: asset)
        }
    }

    func seek(toAnnotation annotation: TimelineAnnotation) {
        seek(to: annotation.timeSeconds)
    }

    /// Seeks relative to `currentTime`, clamped to at least zero and to `duration` when it is known and positive.
    func skip(by seconds: Double) {
        guard player != nil else { return }
        var target = currentTime + seconds
        target = max(0, target)
        if duration > 0, duration.isFinite {
            target = min(duration, target)
        }
        seek(to: target)
    }
    
    private func loadMetadata(from asset: AVAsset, url: URL) async {
        do {
            let duration = try await asset.load(.duration)
            let videoTracks = try await asset.loadTracks(withMediaType: .video)
            
            guard let firstVideoTrack = videoTracks.first else {
                errorMessage = "No video track found"
                return
            }
            
            let naturalSize = try await firstVideoTrack.load(.naturalSize)
            let frameRate = try await firstVideoTrack.load(.nominalFrameRate)
            
            let codecText = await extractCodecName(from: firstVideoTrack)
            
            let seconds = CMTimeGetSeconds(duration)
            let durationText = formatDuration(seconds)
            let resolutionText = "\(Int(naturalSize.width)) × \(Int(naturalSize.height))"
            let fpsText = frameRate > 0 ? String(format: "%.2f fps", frameRate) : "—"
            
            fileInfo = VideoFileInfo(
                fileName: url.lastPathComponent,
                durationText: durationText,
                resolutionText: resolutionText,
                fpsText: fpsText,
                codecText: codecText
            )
            
        } catch {
            errorMessage = "Failed to load video metadata: \(error.localizedDescription)"
        }
    }
    
    private func loadTracks(from asset: AVAsset) async {
        var loadedTracks: [TrackInfo] = []
        
        do {
            let videoTracks = try await asset.loadTracks(withMediaType: .video)
            let audioTracks = try await asset.loadTracks(withMediaType: .audio)
            let subtitleTracks = try await asset.loadTracks(withMediaType: .subtitle)
            let textTracks = try await asset.loadTracks(withMediaType: .text)
            
            for track in videoTracks {
                let naturalSize = try await track.load(.naturalSize)
                let frameRate = try await track.load(.nominalFrameRate)
                let codec = await extractCodecName(from: track)
                
                let description = "\(codec) • \(Int(naturalSize.width))×\(Int(naturalSize.height)) • \(String(format: "%.2f", frameRate)) fps"
                loadedTracks.append(TrackInfo(type: "Video", description: description))
            }
            
            for track in audioTracks {
                let language = await extractLanguage(from: track)
                loadedTracks.append(TrackInfo(type: "Audio", description: language))
            }
            
            for track in subtitleTracks {
                let language = await extractLanguage(from: track)
                loadedTracks.append(TrackInfo(type: "Subtitle", description: language))
            }
            
            for track in textTracks {
                let language = await extractLanguage(from: track)
                loadedTracks.append(TrackInfo(type: "Text", description: language))
            }
            
            tracks = loadedTracks
        } catch {
            errorMessage = "Failed to load track information: \(error.localizedDescription)"
        }
        
    }
    
    private func loadThumbnails(from asset: AVAsset) async {
        do {
            if Task.isCancelled { return }
            let duration = try await asset.load(.duration)
            let totalSeconds = CMTimeGetSeconds(duration)
            
            guard totalSeconds.isFinite, totalSeconds > 0 else {
                return
            }
            
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            
            let thumbnailCount = max(2, thumbnailFrameCount)
            var generated: [ThumbnailItem] = []

     
            for index in 0..<thumbnailCount {
                if Task.isCancelled { return }
                let progress = Double(index) / Double(thumbnailCount - 1)
                let seconds = totalSeconds * progress
                let time = CMTime(seconds: seconds, preferredTimescale: 600)

                if let image = await generateImage(generator: generator, time: time) {
                    let item = ThumbnailItem(
                        timeSeconds: seconds,
                        timeText: formatDuration(seconds),
                        image: image
                    )
                    generated.append(item)
                }
            }

            thumbnails = generated
        } catch {
            errorMessage = "Failed to generate thumbnails: \(error.localizedDescription)"
        }
    }
    
    private func generateImage(
        generator: AVAssetImageGenerator,
        time: CMTime
    ) async -> NSImage? {
        
        await withCheckedContinuation { continuation in
            generator.generateCGImageAsynchronously(for: time) { cgImage, _, error in
                
                if let cgImage {
                    let nsImage = NSImage(cgImage: cgImage, size: .zero)
                    continuation.resume(returning: nsImage)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func generateCGImage(
        generator: AVAssetImageGenerator,
        time: CMTime
    ) async -> CGImage? {
        await withCheckedContinuation { continuation in
            generator.generateCGImageAsynchronously(for: time) { cgImage, _, _ in
                continuation.resume(returning: cgImage)
            }
        }
    }

    private func frameSignature(from image: CGImage) -> [Double] {
        let width = 16
        let height = 16
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        let bitsPerComponent = 8
        var raw = [UInt8](repeating: 0, count: height * bytesPerRow)

        guard let context = CGContext(
            data: &raw,
            width: width,
            height: height,
            bitsPerComponent: bitsPerComponent,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return []
        }

        context.interpolationQuality = .low
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        var output: [Double] = []
        output.reserveCapacity(width * height)
        for px in stride(from: 0, to: raw.count, by: bytesPerPixel) {
            let r = Double(raw[px]) / 255.0
            let g = Double(raw[px + 1]) / 255.0
            let b = Double(raw[px + 2]) / 255.0
            // Luma-like signal, robust enough for scene-cut spikes.
            output.append((0.299 * r) + (0.587 * g) + (0.114 * b))
        }
        return output
    }

    private func applyAutoChapterMarkers(times: [Double]) {
        var next = annotations
        next.removeAll(where: isAutoChapterMarker)
        let sceneStartTimes = [0.0] + times
        for (idx, second) in sceneStartTimes.enumerated() {
            let chapter = TimelineAnnotation(
                timeSeconds: second,
                label: "Scene \(idx + 1)",
                kind: .cut
            )
            next.append(chapter)
        }
        next.sort { $0.timeSeconds < $1.timeSeconds }
        annotations = next
    }

    private func isAutoChapterMarker(_ annotation: TimelineAnnotation) -> Bool {
        annotation.kind == .cut && annotation.label.hasPrefix("Scene ")
    }

    private func autoChapterStartTimes() -> [Double] {
        autoChapterAnnotations.map(\.timeSeconds)
    }

    private func autoChapterConfiguration() -> AutoChapterDetection.Configuration {
        var config = AutoChapterDetection.Configuration()
        let threshold = UserDefaults.standard.double(forKey: AppPreferenceKey.autoChapterThreshold)
        if threshold > 0 {
            config.differenceThreshold = max(0.05, min(0.6, threshold))
        }
        let spacing = UserDefaults.standard.double(forKey: AppPreferenceKey.autoChapterSpacing)
        if spacing > 0 {
            config.minimumChapterSpacingSeconds = max(0.5, min(12, spacing))
        }
        return config
    }

    private func chooseAutoChapterCutIndices(
        signatures: [[Double]],
        minimumSpacingSamples: Int,
        configuredThreshold: Double
    ) -> [Int] {
        let candidates = [configuredThreshold, 0.14, 0.12, 0.10, 0.08]
        for raw in candidates {
            let threshold = max(0.05, min(0.6, raw))
            let result = AutoChapterDetection.detectChapterSampleIndices(
                signatures: signatures,
                threshold: threshold,
                minimumSpacingSamples: minimumSpacingSamples
            )
            if !result.isEmpty {
                return result
            }
        }
        return []
    }

    private func autoChapterCSVData() -> Data? {
        let chapters = autoChapterAnnotations
        guard !chapters.isEmpty else { return nil }
        var lines = ["index,timeSeconds,label"]
        for (index, chapter) in chapters.enumerated() {
            let escaped = chapter.label.replacingOccurrences(of: "\"", with: "\"\"")
            lines.append(String(format: "%d,%.3f,\"%@\"", index + 1, chapter.timeSeconds, escaped))
        }
        return lines.joined(separator: "\n").data(using: .utf8)
    }
    
    private func extractLanguage(from track: AVAssetTrack) async -> String {
        if let languageCode = try? await track.load(.languageCode) {
            return languageCode
        }
        
        if let extendedLanguageTag = try? await track.load(.extendedLanguageTag) {
            return extendedLanguageTag
        }
        
        return "Unknown"
    }
    
    private func extractCodecName(from track: AVAssetTrack) async -> String {
        guard let formatDescriptions = try? await track.load(.formatDescriptions),
              let formatDescription = formatDescriptions.first else {
            return "Unknown"
        }
        
        let description = formatDescription
        let mediaSubType = CMFormatDescriptionGetMediaSubType(description)
        
        switch mediaSubType {
        case kCMVideoCodecType_H264:
            return "H.264"
        case kCMVideoCodecType_HEVC:
            return "HEVC"
        case kCMVideoCodecType_AppleProRes422:
            return "Apple ProRes 422"
        case kCMVideoCodecType_AppleProRes4444:
            return "Apple ProRes 4444"
        case kCMVideoCodecType_JPEG:
            return "JPEG"
        default:
            return fourCharCodeToString(mediaSubType)
        }
    }
    
    private func fourCharCodeToString(_ code: FourCharCode) -> String {
        let characters: [CChar] = [
            CChar((code >> 24) & 0xff),
            CChar((code >> 16) & 0xff),
            CChar((code >> 8) & 0xff),
            CChar(code & 0xff),
            0
        ]
        
        return String(cString: characters)
    }
    
    private func formatDuration(_ seconds: Double) -> String {
        guard seconds.isFinite else { return "—" }
        
        let totalSeconds = Int(seconds)
        let minutes = totalSeconds / 60
        let remainingSeconds = totalSeconds % 60
        
        return String(format: "%02d:%02d", minutes, remainingSeconds)
    }

    private func startPlaybackDiagnosticsUpdates() {
        stopPlaybackDiagnosticsUpdates()
        refreshPlaybackDiagnostics()
        diagnosticsCancellable = Timer.publish(every: 0.45, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.refreshPlaybackDiagnostics()
            }
    }

    private func stopPlaybackDiagnosticsUpdates() {
        diagnosticsCancellable?.cancel()
        diagnosticsCancellable = nil
        playbackDiagnostics = nil
    }

    private func refreshPlaybackDiagnostics() {
        guard let item = player?.currentItem else {
            playbackDiagnostics = nil
            return
        }

        let statusText: String
        switch item.status {
        case .unknown:
            statusText = "Unknown"
        case .readyToPlay:
            statusText = "Ready to play"
        case .failed:
            statusText = "Failed"
        @unknown default:
            statusText = "Other"
        }

        let failure = item.error?.localizedDescription
        let ahead = bufferAheadSeconds(for: item, playhead: currentTime)
        let ranges = normalizedBufferedRanges(for: item)
        let access = item.accessLog()?.events.last
        let droppedFrames = access.map { Int($0.numberOfDroppedVideoFrames) }
        let indicatedBitrateMbps = access.map { $0.indicatedBitrate / 1_000_000.0 }
        let observedRaw = access?.observedBitrate ?? 0
        let observedBitrateMbps: Double? = observedRaw > 0 ? observedRaw / 1_000_000.0 : nil

        let snapshot = PlaybackDiagnosticsSnapshot(
            itemStatusDescription: statusText,
            failureDescription: failure,
            isPlaybackLikelyToKeepUp: item.isPlaybackLikelyToKeepUp,
            isPlaybackBufferEmpty: item.isPlaybackBufferEmpty,
            bufferAheadSeconds: ahead,
            bufferedRanges: ranges,
            droppedVideoFrames: droppedFrames,
            indicatedBitrateMbps: indicatedBitrateMbps,
            observedBitrateMbps: observedBitrateMbps
        )

        if snapshot != playbackDiagnostics {
            playbackDiagnostics = snapshot
        }

        appendPerformancePoint(
            playbackTime: currentTime,
            bufferAheadSeconds: ahead,
            indicatedBitrateMbps: indicatedBitrateMbps,
            observedBitrateMbps: observedBitrateMbps,
            droppedFrames: droppedFrames
        )
    }

    /// Approximate contiguous buffered duration ahead of `playhead` seconds.
    private func bufferAheadSeconds(for item: AVPlayerItem, playhead: Double) -> Double {
        let ranges = item.loadedTimeRanges
        guard !ranges.isEmpty else { return 0 }

        var best: Double = 0
        for value in ranges {
            let tr = value.timeRangeValue
            let start = CMTimeGetSeconds(tr.start)
            let end = start + CMTimeGetSeconds(tr.duration)
            if playhead + 0.02 >= start, playhead < end + 0.02 {
                best = max(best, end - playhead)
            }
        }
        return max(0, best)
    }

    private func normalizedBufferedRanges(for item: AVPlayerItem) -> [ClosedRange<Double>] {
        let maxDuration = duration > 0 && duration.isFinite ? duration : nil
        var output: [ClosedRange<Double>] = []
        for value in item.loadedTimeRanges {
            let tr = value.timeRangeValue
            let start = CMTimeGetSeconds(tr.start)
            let end = start + CMTimeGetSeconds(tr.duration)
            guard start.isFinite, end.isFinite, end > start else { continue }
            let low = max(0, start)
            let high = maxDuration.map { min($0, end) } ?? end
            guard high > low else { continue }
            output.append(low...high)
        }
        return output.sorted { $0.lowerBound < $1.lowerBound }
    }

    private func appendPerformancePoint(
        playbackTime: Double,
        bufferAheadSeconds: Double,
        indicatedBitrateMbps: Double?,
        observedBitrateMbps: Double?,
        droppedFrames: Int?
    ) {
        guard playbackTime.isFinite, playbackTime >= 0 else { return }
        let point = PlaybackPerformancePoint(
            sampledAt: Date(),
            playbackTime: playbackTime,
            bufferAheadSeconds: bufferAheadSeconds,
            indicatedBitrateMbps: indicatedBitrateMbps,
            observedBitrateMbps: observedBitrateMbps,
            droppedFrames: droppedFrames
        )

        if let last = performanceTimeline.last {
            // Ignore exact duplicates while paused or unchanged.
            if abs(last.playbackTime - point.playbackTime) < 0.0001,
               abs(last.bufferAheadSeconds - point.bufferAheadSeconds) < 0.0001,
               last.indicatedBitrateMbps == point.indicatedBitrateMbps,
               last.observedBitrateMbps == point.observedBitrateMbps,
               last.droppedFrames == point.droppedFrames {
                return
            }
        }

        performanceTimeline.append(point)
        if performanceTimeline.count > 1500 {
            performanceTimeline.removeFirst(performanceTimeline.count - 1500)
        }
    }
}
