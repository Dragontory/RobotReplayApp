/// Where a playback time falls among irregularly spaced samples.
public struct PlaybackCursor: Equatable, Sendable {
    /// Last sample at or before the clamped playback time.
    public var lowerIndex: Int
    /// Next sample when the time lies strictly inside the run and is not the final sample.
    public var upperIndex: Int?
    /// Fraction of timestamp time from `lowerIndex` to `upperIndex`, in [0, 1). Zero when there is no upper sample.
    public var fraction: Double
    /// Requested time clamped to the first and last sample timestamps.
    public var clampedTimeSeconds: Double

    public init(lowerIndex: Int, upperIndex: Int?, fraction: Double, clampedTimeSeconds: Double) {
        self.lowerIndex = lowerIndex
        self.upperIndex = upperIndex
        self.fraction = fraction
        self.clampedTimeSeconds = clampedTimeSeconds
    }
}

public enum PlaybackLookup {
    /// Locates `timeSeconds` by sample timestamp, not by a fixed sample period.
    ///
    /// Times before the first sample clamp to that sample. Times after the last
    /// sample clamp to the final sample. An empty list returns nil.
    public static func cursor(in samples: [TrajectorySample], at timeSeconds: Double) -> PlaybackCursor? {
        guard let first = samples.first, let last = samples.last else {
            return nil
        }
        if timeSeconds <= first.timeSeconds {
            return PlaybackCursor(
                lowerIndex: 0,
                upperIndex: nil,
                fraction: 0,
                clampedTimeSeconds: first.timeSeconds
            )
        }
        if timeSeconds >= last.timeSeconds {
            return PlaybackCursor(
                lowerIndex: samples.count - 1,
                upperIndex: nil,
                fraction: 0,
                clampedTimeSeconds: last.timeSeconds
            )
        }

        var lower = 0
        var upper = samples.count - 1
        while lower + 1 < upper {
            let mid = lower + (upper - lower) / 2
            if samples[mid].timeSeconds <= timeSeconds {
                lower = mid
            } else {
                upper = mid
            }
        }

        let start = samples[lower].timeSeconds
        let end = samples[upper].timeSeconds
        let span = end - start
        let fraction = span > 0 ? (timeSeconds - start) / span : 0
        return PlaybackCursor(
            lowerIndex: lower,
            upperIndex: upper,
            fraction: fraction,
            clampedTimeSeconds: timeSeconds
        )
    }
}

public enum PoseInterpolation {
    /// Linear position and shortest-path yaw. `fraction` is clamped to [0, 1].
    public static func pose(from start: Pose, to end: Pose, fraction: Double) -> Pose {
        let clamped = min(max(fraction, 0), 1)
        let deltaYaw = Angle.signedDelta(from: start.yawRadians, to: end.yawRadians)
        return Pose(
            xMeters: start.xMeters + (end.xMeters - start.xMeters) * clamped,
            yMeters: start.yMeters + (end.yMeters - start.yMeters) * clamped,
            yawRadians: Angle.wrap(start.yawRadians + deltaYaw * clamped)
        )
    }

    /// Pose at `timeSeconds`, interpolated in timestamp time between neighboring samples.
    public static func state(in samples: [TrajectorySample], at timeSeconds: Double) -> TrajectorySample? {
        guard let cursor = PlaybackLookup.cursor(in: samples, at: timeSeconds) else {
            return nil
        }
        let lower = samples[cursor.lowerIndex]
        guard let upperIndex = cursor.upperIndex else {
            return TrajectorySample(
                timeSeconds: cursor.clampedTimeSeconds,
                estimated: lower.estimated,
                reference: lower.reference
            )
        }
        let upper = samples[upperIndex]
        return TrajectorySample(
            timeSeconds: cursor.clampedTimeSeconds,
            estimated: pose(from: lower.estimated, to: upper.estimated, fraction: cursor.fraction),
            reference: pose(from: lower.reference, to: upper.reference, fraction: cursor.fraction)
        )
    }
}

public struct PlaybackStep: Equatable, Sendable {
    public var timeSeconds: Double
    public var reachedEnd: Bool

    public init(timeSeconds: Double, reachedEnd: Bool) {
        self.timeSeconds = timeSeconds
        self.reachedEnd = reachedEnd
    }
}

public enum PlaybackTiming {
    /// Moves playback forward by wall-clock `elapsedSeconds` multiplied by `speed`.
    ///
    /// The result is a timestamp in the same clock as the CSV, so irregular sample
    /// spacing stays correct. Reaching `end` clamps there and reports that playback should stop.
    public static func advance(time: Double, elapsedSeconds: Double, speed: Double, end: Double) -> PlaybackStep {
        let next = time + elapsedSeconds * speed
        if next >= end {
            return PlaybackStep(timeSeconds: end, reachedEnd: true)
        }
        return PlaybackStep(timeSeconds: next, reachedEnd: false)
    }
}
