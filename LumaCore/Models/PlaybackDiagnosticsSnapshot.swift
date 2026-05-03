import Foundation

struct PlaybackDiagnosticsSnapshot: Equatable {
    var itemStatusDescription: String
    var failureDescription: String?
    var isPlaybackLikelyToKeepUp: Bool
    var isPlaybackBufferEmpty: Bool
    /// Seconds of media buffered ahead of the current playhead (0 if unknown / none).
    var bufferAheadSeconds: Double
    /// Buffered ranges in timeline seconds, clamped to known duration.
    var bufferedRanges: [ClosedRange<Double>]
    /// From AVPlayerItemAccessLog when available.
    var droppedVideoFrames: Int?
    /// From AVPlayerItemAccessLog when available.
    var indicatedBitrateMbps: Double?
    /// From AVPlayerItemAccessLog when available (measured throughput).
    var observedBitrateMbps: Double?
}
