import AVFoundation
import Foundation
import ImageIO
import UniformTypeIdentifiers
import AppKit

enum GIFExportError: LocalizedError {
    case couldNotCreateDestination
    case noFrames
    case imageGenerationFailed

    var errorDescription: String? {
        switch self {
        case .couldNotCreateDestination:
            return "Could not create the GIF file."
        case .noFrames:
            return "No frames could be extracted from the video."
        case .imageGenerationFailed:
            return "Failed to generate one or more frames."
        }
    }
}

enum GIFExport {
    struct Configuration: Sendable {
        /// Longest edge in pixels (maintains aspect ratio).
        var maxEdgePixels: CGFloat = 480
        /// Target frames per second in the GIF (sampled from source).
        var framesPerSecond: Double = 8
        /// Cap on GIF length (seconds). Set from UI to source duration by default.
        var maxDurationSeconds: Double = 600
        /// Upper bound on frame count to keep file size reasonable.
        var maxFrameCount: Int = 900
    }

    static func exportVideoToGIF(
        sourceURL: URL,
        destinationURL: URL,
        configuration: Configuration = Configuration()
    ) async throws {
        let asset = AVURLAsset(url: sourceURL)
        let duration = try await asset.load(.duration)
        var durationSeconds = CMTimeGetSeconds(duration)
        guard durationSeconds.isFinite, durationSeconds > 0 else {
            throw GIFExportError.noFrames
        }
        durationSeconds = min(durationSeconds, configuration.maxDurationSeconds)

        let totalFrames = min(
            configuration.maxFrameCount,
            max(2, Int(ceil(durationSeconds * configuration.framesPerSecond)))
        )
        let step = durationSeconds / Double(max(totalFrames - 1, 1))

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        let maxEdge = configuration.maxEdgePixels

        var images: [CGImage] = []
        images.reserveCapacity(totalFrames)

        for index in 0..<totalFrames {
            let t = min(Double(index) * step, durationSeconds - 0.001)
            let time = CMTime(seconds: t, preferredTimescale: 60_000)
            let cgImage = try await image(at: time, generator: generator, maxEdge: maxEdge)
            images.append(cgImage)
        }

        guard !images.isEmpty else { throw GIFExportError.noFrames }

        try writeAnimatedGIF(images: images, to: destinationURL, delayPerFrame: 1.0 / configuration.framesPerSecond)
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

    private static func writeAnimatedGIF(images: [CGImage], to url: URL, delayPerFrame: Double) throws {
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }

        guard let dest = CGImageDestinationCreateWithURL(
            url as CFURL,
            UTType.gif.identifier as CFString,
            images.count,
            nil
        ) else {
            throw GIFExportError.couldNotCreateDestination
        }

        let loopCount = 0
        let gifProps: [String: Any] = [
            kCGImagePropertyGIFDictionary as String: [
                kCGImagePropertyGIFLoopCount as String: loopCount
            ]
        ]
        CGImageDestinationSetProperties(dest, gifProps as CFDictionary)

        let delay = max(0.02, delayPerFrame)
        let frameProps: [String: Any] = [
            kCGImagePropertyGIFDictionary as String: [
                kCGImagePropertyGIFDelayTime as String: delay
            ]
        ]

        for img in images {
            CGImageDestinationAddImage(dest, img, frameProps as CFDictionary)
        }

        guard CGImageDestinationFinalize(dest) else {
            throw GIFExportError.couldNotCreateDestination
        }
    }
}
