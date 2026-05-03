import Foundation

enum ProjectDocumentError: LocalizedError {
    case unsupportedFormat(Int)
    case noMediaReference
    case mediaNotFound(String)
    case bookmarkStaleOrInvalid

    var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let version):
            return "This project uses format version \(version), which is newer than this build supports."
        case .noMediaReference:
            return "This project does not reference a media file."
        case .mediaNotFound(let path):
            return "Media file not found at \(path)."
        case .bookmarkStaleOrInvalid:
            return "The saved media bookmark is no longer valid. Open the video again and save a new project."
        }
    }
}

/// On-disk project bundle: video bookmark, markers, and session UI preferences.
struct LumaProjectDocument: Codable, Equatable {
    static let currentFormatVersion = 1

    var formatVersion: Int
    var savedAt: Date
    var videoBookmarkData: Data?
    var videoPathFallback: String?
    var markers: [ProjectMarker]
    var thumbnailFrameCount: Int
    var inspectorPanelWidth: Double?
    var defaultMarkerKind: String?

    init(
        formatVersion: Int = LumaProjectDocument.currentFormatVersion,
        savedAt: Date = Date(),
        videoBookmarkData: Data?,
        videoPathFallback: String?,
        markers: [ProjectMarker],
        thumbnailFrameCount: Int,
        inspectorPanelWidth: Double?,
        defaultMarkerKind: String?
    ) {
        self.formatVersion = formatVersion
        self.savedAt = savedAt
        self.videoBookmarkData = videoBookmarkData
        self.videoPathFallback = videoPathFallback
        self.markers = markers
        self.thumbnailFrameCount = ThumbnailPreferences.clampedFrameCount(thumbnailFrameCount)
        self.inspectorPanelWidth = inspectorPanelWidth
        self.defaultMarkerKind = defaultMarkerKind
    }
}

struct ProjectMarker: Codable, Equatable {
    var id: UUID
    var timeSeconds: Double
    var label: String
    var kind: String
}

extension ProjectMarker {
    init(from annotation: TimelineAnnotation) {
        id = annotation.id
        timeSeconds = annotation.timeSeconds
        label = annotation.label
        kind = annotation.kind.rawValue
    }

    func asAnnotation() -> TimelineAnnotation {
        let resolvedKind = TimelineMarkerKind(rawValue: kind) ?? .bookmark
        return TimelineAnnotation(id: id, timeSeconds: timeSeconds, label: label, kind: resolvedKind)
    }
}

extension LumaProjectDocument {
    static func encodeToJSON(_ document: LumaProjectDocument) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(document)
    }

    static func decodeFromJSON(_ data: Data) throws -> LumaProjectDocument {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(LumaProjectDocument.self, from: data)
    }
}
