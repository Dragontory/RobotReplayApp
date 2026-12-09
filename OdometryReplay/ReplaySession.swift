import Foundation
import Observation
import OdometryCore
import UniformTypeIdentifiers

enum PlaybackSpeed: Double, CaseIterable, Identifiable {
    case half = 0.5
    case normal = 1
    case double = 2

    var id: Double { rawValue }

    var label: String {
        switch self {
        case .half: "0.5×"
        case .normal: "1×"
        case .double: "2×"
        }
    }

    var accessibilityName: String {
        switch self {
        case .half: "0.5 times"
        case .normal: "1 times"
        case .double: "2 times"
        }
    }
}

enum ErrorChartMetric: String, CaseIterable, Identifiable {
    case position
    case heading

    var id: String { rawValue }

    var title: String {
        switch self {
        case .position: "Position"
        case .heading: "Heading"
        }
    }

    var axisLabel: String {
        switch self {
        case .position: "m"
        case .heading: "deg"
        }
    }

    func value(_ sample: TrajectorySample) -> Double {
        switch self {
        case .position: sample.error.positionMeters
        case .heading: sample.error.headingDegrees
        }
    }
}

@MainActor
@Observable
final class ReplaySession {
    var samples: [TrajectorySample]
    var playbackTime: Double
    var isPlaying = false
    var speed: PlaybackSpeed = .normal
    var metric: ErrorChartMetric = .position
    var sourceName: String
    var importError: String?
    private var lastTick: Date?

    init(samples: [TrajectorySample], sourceName: String) {
        self.samples = samples
        self.sourceName = sourceName
        playbackTime = samples.first?.timeSeconds ?? 0
    }

    var startTime: Double { samples.first?.timeSeconds ?? 0 }
    var endTime: Double { samples.last?.timeSeconds ?? startTime }

    var timeRange: ClosedRange<Double> {
        if endTime > startTime {
            return startTime...endTime
        }
        return startTime...(startTime + 0.001)
    }

    var currentState: TrajectorySample? {
        PoseInterpolation.state(in: samples, at: playbackTime)
    }

    var canPlay: Bool { endTime > startTime }

    func togglePlay() {
        if isPlaying {
            pause()
            return
        }
        guard canPlay else { return }
        if playbackTime >= endTime - 1e-9 {
            playbackTime = startTime
        }
        lastTick = nil
        isPlaying = true
    }

    func pause() {
        isPlaying = false
        lastTick = nil
    }

    func restart() {
        pause()
        playbackTime = startTime
    }

    func scrub(to time: Double) {
        pause()
        playbackTime = min(max(time, startTime), endTime)
    }

    func tick(at date: Date) {
        guard isPlaying else {
            lastTick = nil
            return
        }
        let previous = lastTick
        lastTick = date
        guard let previous else { return }
        let elapsed = date.timeIntervalSince(previous)
        guard elapsed > 0, elapsed < 0.5 else { return }
        let step = PlaybackTiming.advance(
            time: playbackTime,
            elapsedSeconds: elapsed,
            speed: speed.rawValue,
            end: endTime
        )
        playbackTime = step.timeSeconds
        if step.reachedEnd {
            pause()
            playbackTime = endTime
        }
    }

    func loadDemo() {
        do {
            adopt(try SampleRun.load(), sourceName: "Demo run")
        } catch {
            importError = String(describing: error)
        }
    }

    func importFile(at url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                url.stopAccessingSecurityScopedResource()
            }
        }
        let text: String
        do {
            text = try String(contentsOf: url, encoding: .utf8)
        } catch {
            importError = "This file could not be read as UTF-8. Export the CSV as UTF-8 and try again."
            return
        }
        do {
            adopt(try TrajectoryCSV.parse(text), sourceName: url.lastPathComponent)
        } catch {
            importError = String(describing: error)
        }
    }

    static var csvTypes: [UTType] {
        var types: [UTType] = [.commaSeparatedText, .plainText]
        if let csv = UTType(filenameExtension: "csv") {
            types.insert(csv, at: 0)
        }
        return types
    }

    private func adopt(_ loaded: [TrajectorySample], sourceName: String) {
        pause()
        samples = loaded
        self.sourceName = sourceName
        playbackTime = loaded.first?.timeSeconds ?? 0
        importError = nil
    }
}
