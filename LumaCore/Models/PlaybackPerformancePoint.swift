import Foundation

struct PlaybackPerformancePoint: Identifiable, Equatable {
    let id = UUID()
    let sampledAt: Date
    let playbackTime: Double
    let bufferAheadSeconds: Double
    let indicatedBitrateMbps: Double?
    let observedBitrateMbps: Double?
    let droppedFrames: Int?
}
