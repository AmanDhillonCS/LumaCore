import UniformTypeIdentifiers

/// UTTypes for local video import across analysis, trim/join, and GIF flows.
enum SupportedVideoImporterTypes {
    static var openPanelVideoTypes: [UTType] {
        let base: [UTType] = [
            .movie,
            .mpeg4Movie,
            .quickTimeMovie,
            .mpeg2TransportStream,
            .avi,
        ]
        let extensions = [
            "mkv", "webm", "m4v", "mpg", "mpeg", "m2ts", "mts", "mp4",
            "3gp", "3g2", "wmv", "flv", "ogv", "ts", "vob", "divx",
        ]
        let fromExt = extensions.compactMap { UTType(filenameExtension: $0) }
        var seen = Set<String>()
        var out: [UTType] = []
        for t in base + fromExt {
            let id = t.identifier
            if seen.insert(id).inserted {
                out.append(t)
            }
        }
        return out
    }
}
