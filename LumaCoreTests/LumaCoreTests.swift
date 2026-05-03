//
//  LumaCoreTests.swift
//  LumaCoreTests
//

import Testing
@testable import LumaCore

struct LumaCoreTests {

    @Test func thumbnailFrameCountClamping() {
        #expect(ThumbnailPreferences.clampedFrameCount(1) == ThumbnailPreferences.minFrames)
        #expect(ThumbnailPreferences.clampedFrameCount(2) == ThumbnailPreferences.minFrames)
        #expect(ThumbnailPreferences.clampedFrameCount(3) == 3)
        #expect(ThumbnailPreferences.clampedFrameCount(12) == 12)
        #expect(ThumbnailPreferences.clampedFrameCount(24) == 24)
        #expect(ThumbnailPreferences.clampedFrameCount(99) == ThumbnailPreferences.maxFrames)
    }

    @Test func projectDocumentJSONRoundtrip() throws {
        let markerID = UUID()
        let doc = LumaProjectDocument(
            videoBookmarkData: nil,
            videoPathFallback: "/Movies/sample.mov",
            markers: [
                ProjectMarker(id: markerID, timeSeconds: 12.5, label: "Beat drop", kind: "note")
            ],
            thumbnailFrameCount: 10,
            inspectorPanelWidth: 420,
            defaultMarkerKind: "issue"
        )

        let data = try LumaProjectDocument.encodeToJSON(doc)
        let decoded = try LumaProjectDocument.decodeFromJSON(data)

        #expect(decoded.formatVersion == doc.formatVersion)
        #expect(decoded.videoPathFallback == doc.videoPathFallback)
        #expect(decoded.markers.count == 1)
        #expect(decoded.markers[0].id == markerID)
        #expect(decoded.markers[0].timeSeconds == 12.5)
        #expect(decoded.thumbnailFrameCount == 10)
        #expect(decoded.inspectorPanelWidth == 420)
        #expect(decoded.defaultMarkerKind == "issue")
    }

    @Test func projectMarkerMapsUnknownKindToBookmark() {
        let marker = ProjectMarker(id: UUID(), timeSeconds: 0, label: "?", kind: "not-a-real-kind")
        let annotation = marker.asAnnotation()
        #expect(annotation.kind == .bookmark)
    }

    @Test func projectMarkerRoundtripsAnnotationKinds() {
        let original = TimelineAnnotation(timeSeconds: 42, label: "Cut here", kind: .cut)
        let exported = ProjectMarker(from: original)
        let restored = exported.asAnnotation()
        #expect(restored.id == original.id)
        #expect(restored.timeSeconds == original.timeSeconds)
        #expect(restored.label == original.label)
        #expect(restored.kind == original.kind)
    }
}
