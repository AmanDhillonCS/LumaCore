import Foundation

struct AutoChapterDetection {
    struct Configuration: Sendable {
        var sampleIntervalSeconds: Double = 1.0
        var minimumChapterSpacingSeconds: Double = 2.0
        var differenceThreshold: Double = 0.17
        var maxChapters: Int = 120
    }

    static func detectChapterSampleIndices(
        signatures: [[Double]],
        threshold: Double,
        minimumSpacingSamples: Int
    ) -> [Int] {
        guard signatures.count > 2 else { return [] }
        var output: [Int] = []
        var lastAccepted = 0

        for i in 1..<signatures.count {
            let diff = meanAbsoluteDifference(signatures[i - 1], signatures[i])
            if diff >= threshold, i - lastAccepted >= max(1, minimumSpacingSamples) {
                output.append(i)
                lastAccepted = i
            }
        }
        return output
    }

    static func meanAbsoluteDifference(_ a: [Double], _ b: [Double]) -> Double {
        guard !a.isEmpty, a.count == b.count else { return 0 }
        var acc = 0.0
        for idx in 0..<a.count {
            acc += abs(a[idx] - b[idx])
        }
        return acc / Double(a.count)
    }

    static func chapterRanges(
        durationSeconds: Double,
        chapterStartTimes: [Double]
    ) -> [ClosedRange<Double>] {
        guard durationSeconds.isFinite, durationSeconds > 0 else { return [] }
        var starts = chapterStartTimes
            .filter { $0.isFinite && $0 >= 0 && $0 < durationSeconds }
            .sorted()
        starts = starts.reduce(into: []) { partial, value in
            if let last = partial.last, abs(last - value) < 0.0001 {
                return
            }
            partial.append(value)
        }
        if starts.first != 0 {
            starts.insert(0, at: 0)
        }
        guard !starts.isEmpty else { return [] }

        var ranges: [ClosedRange<Double>] = []
        for i in 0..<starts.count {
            let start = starts[i]
            let end = (i + 1 < starts.count) ? starts[i + 1] : durationSeconds
            if end - start >= 0.05 {
                ranges.append(start...end)
            }
        }
        return ranges
    }
}
