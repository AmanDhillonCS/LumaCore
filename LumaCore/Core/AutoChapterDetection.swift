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
}
