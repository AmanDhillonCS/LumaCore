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
    @Published private(set) var thumbnailFrameCount: Int = 6
    @Published private(set) var annotations: [TimelineAnnotation] = []
    @Published private(set) var performanceTimeline: [PlaybackPerformancePoint] = []
    @Published var errorMessage: String? = nil
    @Published var isScrubbing: Bool = false
    @Published private(set) var playbackDiagnostics: PlaybackDiagnosticsSnapshot?

    private var diagnosticsCancellable: AnyCancellable?
    private var thumbnailRegenerationTask: Task<Void, Never>?
    /// Throttles live preview seeks while the user drags the timeline slider.
    private var lastPreviewScrubMono: TimeInterval = 0

    func loadVideo(from url: URL) {
        stopPlaybackDiagnosticsUpdates()
        thumbnailRegenerationTask?.cancel()
        lastPreviewScrubMono = 0
        selectedVideoURL = url
        fileInfo = nil
        tracks = []
        annotations = []
        performanceTimeline = []
        errorMessage = nil
        asset = nil
        player = nil
        
        Task {
            let didAccess = url.startAccessingSecurityScopedResource()
            defer {
                if didAccess {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            let asset = AVURLAsset(url: url)
            let playerItem = AVPlayerItem(asset: asset)
            let player = AVPlayer(playerItem: playerItem)
            self.asset = asset
            self.player = player
            let duration = try? await asset.load(.duration)
            self.duration = CMTimeGetSeconds(duration ?? .zero)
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
        }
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

    func setThumbnailFrameCount(_ count: Int) {
        let clamped = max(3, min(24, count))
        guard clamped != thumbnailFrameCount else { return }
        thumbnailFrameCount = clamped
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

        let snapshot = PlaybackDiagnosticsSnapshot(
            itemStatusDescription: statusText,
            failureDescription: failure,
            isPlaybackLikelyToKeepUp: item.isPlaybackLikelyToKeepUp,
            isPlaybackBufferEmpty: item.isPlaybackBufferEmpty,
            bufferAheadSeconds: ahead,
            bufferedRanges: ranges,
            droppedVideoFrames: droppedFrames,
            indicatedBitrateMbps: indicatedBitrateMbps
        )

        if snapshot != playbackDiagnostics {
            playbackDiagnostics = snapshot
        }

        appendPerformancePoint(
            playbackTime: currentTime,
            bufferAheadSeconds: ahead,
            indicatedBitrateMbps: indicatedBitrateMbps,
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
        droppedFrames: Int?
    ) {
        guard playbackTime.isFinite, playbackTime >= 0 else { return }
        let point = PlaybackPerformancePoint(
            sampledAt: Date(),
            playbackTime: playbackTime,
            bufferAheadSeconds: bufferAheadSeconds,
            indicatedBitrateMbps: indicatedBitrateMbps,
            droppedFrames: droppedFrames
        )

        if let last = performanceTimeline.last {
            // Ignore exact duplicates while paused or unchanged.
            if abs(last.playbackTime - point.playbackTime) < 0.0001,
               abs(last.bufferAheadSeconds - point.bufferAheadSeconds) < 0.0001,
               last.indicatedBitrateMbps == point.indicatedBitrateMbps,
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
