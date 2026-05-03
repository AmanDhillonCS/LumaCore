//
//  LumaCoreTests.swift
//  LumaCoreTests
//

import Testing
import Foundation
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

    /// Project files can omit media entirely (markers + prefs export).
    @Test func projectDocumentEncodesMarkersWithoutMediaReference() throws {
        let doc = LumaProjectDocument(
            videoBookmarkData: nil,
            videoPathFallback: nil,
            markers: [
                ProjectMarker(id: UUID(), timeSeconds: 1, label: "A", kind: "bookmark")
            ],
            thumbnailFrameCount: 8,
            inspectorPanelWidth: nil,
            defaultMarkerKind: "note"
        )
        let data = try LumaProjectDocument.encodeToJSON(doc)
        let decoded = try LumaProjectDocument.decodeFromJSON(data)
        #expect(decoded.videoBookmarkData == nil)
        #expect(decoded.videoPathFallback == nil)
        #expect(decoded.markers.count == 1)
        #expect(decoded.defaultMarkerKind == "note")
    }

    @Test func autoChapterDetectorFindsLargeTransitions() {
        let dark = Array(repeating: 0.05, count: 16)
        let bright = Array(repeating: 0.95, count: 16)
        let signatures = [dark, dark, bright, bright, dark]
        let indices = AutoChapterDetection.detectChapterSampleIndices(
            signatures: signatures,
            threshold: 0.25,
            minimumSpacingSamples: 1
        )
        #expect(indices == [2, 4])
    }

    @Test func autoChapterDetectorRespectsMinimumSpacing() {
        let a = Array(repeating: 0.1, count: 16)
        let b = Array(repeating: 0.9, count: 16)
        let signatures = [a, b, a, b, a]
        let indices = AutoChapterDetection.detectChapterSampleIndices(
            signatures: signatures,
            threshold: 0.2,
            minimumSpacingSamples: 2
        )
        #expect(indices == [2, 4])
    }

    @Test func chapterRangesIncludeZeroAndDurationEnd() {
        let ranges = AutoChapterDetection.chapterRanges(
            durationSeconds: 12,
            chapterStartTimes: [3, 8]
        )
        #expect(ranges.count == 3)
        #expect(ranges[0].lowerBound == 0)
        #expect(ranges[0].upperBound == 3)
        #expect(ranges[2].lowerBound == 8)
        #expect(ranges[2].upperBound == 12)
    }

    @Test func chapterRangesIgnoreDuplicateStarts() {
        let ranges = AutoChapterDetection.chapterRanges(
            durationSeconds: 10,
            chapterStartTimes: [0, 0, 2, 2, 7]
        )
        #expect(ranges.count == 3)
        #expect(ranges[0].lowerBound == 0)
        #expect(ranges[0].upperBound == 2)
        #expect(ranges[1].lowerBound == 2)
        #expect(ranges[1].upperBound == 7)
        #expect(ranges[2].lowerBound == 7)
        #expect(ranges[2].upperBound == 10)
    }
}
