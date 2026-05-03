import Foundation

enum AppPreferenceKey {
    static let thumbnailFrameCount = "lumaCore.thumbnailFrameCount"
    static let defaultMarkerKind = "lumaCore.defaultMarkerKind"
    static let inspectorPanelWidth = "lumaCore.inspectorPanelWidth"
    static let autoChapterThreshold = "lumaCore.autoChapterThreshold"
    static let autoChapterSpacing = "lumaCore.autoChapterSpacing"
    static let theme = "lumaCore.theme"
}

enum ThumbnailPreferences {
    static let minFrames = 3
    static let maxFrames = 24
    static let `default` = 6

    static func clampedFrameCount(_ value: Int) -> Int {
        max(minFrames, min(maxFrames, value))
    }
}
