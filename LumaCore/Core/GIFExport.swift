import AVFoundation
import Foundation
import ImageIO
import UniformTypeIdentifiers
import AppKit

enum GIFExportError: LocalizedError {
    case couldNotCreateDestination
    case noFrames
    case imageGenerationFailed
    case finalizeFailed(String)

    var errorDescription: String? {
        switch self {
        case .couldNotCreateDestination:
            return "Could not create the GIF file."
        case .noFrames:
            return "No frames could be extracted from the video."
        case .imageGenerationFailed:
            return "Failed to generate one or more frames."
        case .finalizeFailed(let reason):
            return "GIF encoding failed: \(reason)"
        }
    }
}

enum GIFExport {
    struct Configuration: Sendable {
        /// Longest edge in pixels (maintains aspect ratio).
        var maxEdgePixels: CGFloat = 480
        /// Target frames per second in the GIF (sampled from the video).
        var framesPerSecond: Double = 8
        /// Cap on GIF length (seconds).
        var maxDurationSeconds: Double = 600
        /// Upper bound on frame count (safety valve; export may cap further).
        var maxFrameCount: Int = 2400
    }

    struct Report: Sendable {
        let requestedFrames: Int
        let exportedFrames: Int
        let durationSeconds: Double
        let delayPerFrameSeconds: Double
        let didCapFrames: Bool
    }

    /// Hard safety cap to avoid huge RAM spikes during ImageIO finalize.
    private static let hardFrameCap = 2400

    static func plannedFrameCount(
        durationSeconds: Double,
        framesPerSecond: Double,
        configuration: Configuration
    ) -> (frames: Int, requested: Int, didCap: Bool) {
        let duration = max(0.0001, durationSeconds)
        let requested = max(2, Int(ceil(duration * framesPerSecond)))
        let capped = min(configuration.maxFrameCount, hardFrameCap, requested)
        return (frames: max(2, capped), requested: requested, didCap: capped < requested)
    }

    static func effectiveDelayPerFrame(
        durationSeconds: Double,
        exportedFrames: Int,
        requestedFrames: Int,
        framesPerSecond: Double
    ) -> Double {
        guard exportedFrames > 0 else { return max(1.0 / 60.0, 1.0 / framesPerSecond) }
        if exportedFrames < requestedFrames {
            // Preserve overall GIF duration when we had to drop frames.
            return durationSeconds / Double(exportedFrames)
        }
        return 1.0 / framesPerSecond
    }

    @discardableResult
    static func exportVideoToGIF(
        sourceURL: URL,
        destinationURL: URL,
        configuration: Configuration = Configuration(),
        onProgress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> Report {
        let asset = AVURLAsset(url: sourceURL)
        let duration = try await asset.load(.duration)
        var durationSeconds = CMTimeGetSeconds(duration)
        guard durationSeconds.isFinite, durationSeconds > 0 else {
            throw GIFExportError.noFrames
        }
        durationSeconds = min(durationSeconds, configuration.maxDurationSeconds)

        let (exportedFrames, requestedFrames, didCap) = plannedFrameCount(
            durationSeconds: durationSeconds,
            framesPerSecond: configuration.framesPerSecond,
            configuration: configuration
        )

        let delay = effectiveDelayPerFrame(
            durationSeconds: durationSeconds,
            exportedFrames: exportedFrames,
            requestedFrames: requestedFrames,
            framesPerSecond: configuration.framesPerSecond
        )

        let step = durationSeconds / Double(max(exportedFrames - 1, 1))

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        let halfStep = CMTime(seconds: step * 0.5, preferredTimescale: 60_000)
        generator.requestedTimeToleranceBefore = halfStep
        generator.requestedTimeToleranceAfter = halfStep
        defer {
            generator.cancelAllCGImageGeneration()
        }

        let maxEdge = configuration.maxEdgePixels

        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }

        // Pass 0 for frame count when unknown — lets ImageIO accept streaming adds.
        guard let dest = CGImageDestinationCreateWithURL(
            destinationURL as CFURL,
            UTType.gif.identifier as CFString,
            0,
            nil
        ) else {
            throw GIFExportError.couldNotCreateDestination
        }

        let gifProps: [String: Any] = [
            kCGImagePropertyGIFDictionary as String: [
                kCGImagePropertyGIFLoopCount as String: 0
            ]
        ]
        CGImageDestinationSetProperties(dest, gifProps as CFDictionary)

        for index in 0..<exportedFrames {
            try Task.checkCancellation()
            let t = min(Double(index) * step, durationSeconds - 0.0005)
            let time = CMTime(seconds: t, preferredTimescale: 60_000)
            let cgImage = try await image(at: time, generator: generator, maxEdge: maxEdge)
            try Task.checkCancellation()
            try addFrame(cgImage, to: dest, delaySeconds: delay)
            let p = Double(index + 1) / Double(exportedFrames)
            onProgress?(p)
        }

        try Task.checkCancellation()

        guard CGImageDestinationFinalize(dest) else {
            throw GIFExportError.finalizeFailed("ImageIO could not finalize the GIF (often due to memory pressure or an invalid output path).")
        }

        onProgress?(1.0)

        return Report(
            requestedFrames: requestedFrames,
            exportedFrames: exportedFrames,
            durationSeconds: durationSeconds,
            delayPerFrameSeconds: delay,
            didCapFrames: didCap
        )
    }

    private static func addFrame(_ image: CGImage, to dest: CGImageDestination, delaySeconds: Double) throws {
        let delay = max(1.0 / 240.0, delaySeconds)
        let frameProps: [String: Any] = [
            kCGImagePropertyGIFDictionary as String: [
                kCGImagePropertyGIFUnclampedDelayTime as String: delay,
                kCGImagePropertyGIFDelayTime as String: delay
            ]
        ]
        CGImageDestinationAddImage(dest, image, frameProps as CFDictionary)
    }

    private static func image(
        at time: CMTime,
        generator: AVAssetImageGenerator,
        maxEdge: CGFloat
    ) async throws -> CGImage {
        try await withCheckedThrowingContinuation { continuation in
            generator.generateCGImageAsynchronously(for: time) { cgImage, _, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let cgImage else {
                    continuation.resume(throwing: GIFExportError.imageGenerationFailed)
                    return
                }
                let scaled = Self.scaleIfNeeded(cgImage, maxEdge: maxEdge)
                continuation.resume(returning: scaled)
            }
        }
    }

    private static func scaleIfNeeded(_ image: CGImage, maxEdge: CGFloat) -> CGImage {
        let w = CGFloat(image.width)
        let h = CGFloat(image.height)
        let longest = max(w, h)
        guard longest > maxEdge, longest > 0 else { return image }

        let scale = maxEdge / longest
        let nw = max(1, Int((w * scale).rounded()))
        let nh = max(1, Int((h * scale).rounded()))

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: nw,
            height: nh,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return image
        }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: nw, height: nh))
        return ctx.makeImage() ?? image
    }
}
