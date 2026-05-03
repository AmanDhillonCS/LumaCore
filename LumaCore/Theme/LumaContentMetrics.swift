import SwiftUI

/// Shared readable sizes for forms and tools. Apply screen-by-screen; GIF was first.
enum LumaContentMetrics {
    /// Primary reading size inside grouped forms.
    static let formBody: Font = .body
    /// Secondary lines under sliders and controls.
    static let formHelp: Font = .callout
    /// Section titles in `Form` (Source, Quality, …).
    static let sectionHeader: Font = .title3.weight(.semibold)
    /// Min/max numeric labels on sliders (FPS, px range).
    static let sliderEndpoint: Font = .title3.monospacedDigit()
    /// Short label in the slider’s leading slot (e.g. “FPS”).
    static let sliderTrackLabel: Font = .headline
    /// Key/value rows (estimates, inspector-style lines).
    static let rowLabel: Font = .body
    static let rowValue: Font = .body.monospacedDigit()
    /// Primary actions in tool screens (Export, Choose…).
    static let toolControlSize: ControlSize = .large
}
