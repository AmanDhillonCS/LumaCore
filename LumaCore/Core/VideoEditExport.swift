import AVFoundation
import Foundation

enum VideoEditExportError: LocalizedError {
    case noVideoTrack
    case exportFailed(String)

    var errorDescription: String? {
        switch self {
        case .noVideoTrack:
            return "No video track found in the file."
        case .exportFailed(let reason):
            return reason
        }
    }
}

enum VideoEditExport {

    /// Exports a sub-range of a video file.
    static func exportTrimmedVideo(
        sourceURL: URL,
        destinationURL: URL,
        startSeconds: Double,
        endSeconds: Double,
        preset: String = AVAssetExportPresetHighestQuality
    ) async throws {
        let asset = AVURLAsset(url: sourceURL)
        guard let exportSession = AVAssetExportSession(asset: asset, presetName: preset) else {
            throw VideoEditExportError.exportFailed("Could not create export session.")
        }

        let duration = try await asset.load(.duration)
        let total = CMTimeGetSeconds(duration)
        let start = max(0, min(startSeconds, total))
        let end = max(start + 0.05, min(endSeconds, total))
        let range = CMTimeRange(
            start: CMTime(seconds: start, preferredTimescale: 60_000),
            duration: CMTime(seconds: end - start, preferredTimescale: 60_000)
        )

        exportSession.timeRange = range
        try await runExport(exportSession, to: destinationURL, fileType: .mp4)
    }

    /// Concatenates videos sequentially (video track only for broad compatibility).
    static func exportJoinedVideo(
        sourceURLs: [URL],
        destinationURL: URL,
        preset: String = AVAssetExportPresetHighestQuality
    ) async throws {
        guard !sourceURLs.isEmpty else {
            throw VideoEditExportError.exportFailed("Add at least one clip.")
        }

        let composition = AVMutableComposition()
        guard let compVideo = composition.addMutableTrack(
            withMediaType: .video,
            preferredTrackID: kCMPersistentTrackID_Invalid
        ) else {
            throw VideoEditExportError.exportFailed("Could not create composition.")
        }

        var cursor = CMTime.zero

        for url in sourceURLs {
            let asset = AVURLAsset(url: url)
            let videoTracks = try await asset.loadTracks(withMediaType: .video)
            guard let vTrack = videoTracks.first else { continue }
            let vRange = try await vTrack.load(.timeRange)
            try compVideo.insertTimeRange(vRange, of: vTrack, at: cursor)
            cursor = CMTimeAdd(cursor, vRange.duration)
        }

        guard CMTimeGetSeconds(cursor) > 0.05 else {
            throw VideoEditExportError.noVideoTrack
        }

        guard let exportSession = AVAssetExportSession(asset: composition, presetName: preset) else {
            throw VideoEditExportError.exportFailed("Could not create export session.")
        }

        try await runExport(exportSession, to: destinationURL, fileType: .mp4)
    }

    private static func runExport(
        _ session: AVAssetExportSession,
        to url: URL,
        fileType: AVFileType
    ) async throws {
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        session.outputURL = url
        session.outputFileType = fileType

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            session.exportAsynchronously {
                switch session.status {
                case .completed:
                    continuation.resume()
                case .failed:
                    let msg = session.error?.localizedDescription ?? "Export failed"
                    continuation.resume(throwing: VideoEditExportError.exportFailed(msg))
                case .cancelled:
                    continuation.resume(throwing: VideoEditExportError.exportFailed("Export cancelled."))
                default:
                    continuation.resume(throwing: VideoEditExportError.exportFailed("Export ended unexpectedly."))
                }
            }
        }
    }
}
