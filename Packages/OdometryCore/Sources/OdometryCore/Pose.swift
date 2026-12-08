/// A planar pose.
///
/// `xMeters` increases to the right, `yMeters` increases up, and `yawRadians`
/// is measured counterclockwise from +x.
public struct Pose: Equatable, Sendable {
    public var xMeters: Double
    public var yMeters: Double
    public var yawRadians: Double

    public init(xMeters: Double, yMeters: Double, yawRadians: Double) {
        self.xMeters = xMeters
        self.yMeters = yMeters
        self.yawRadians = yawRadians
    }

    public var yawDegrees: Double {
        yawRadians * 180 / .pi
    }
}

/// Estimated pose and simulated reference pose at one timestamp.
public struct TrajectorySample: Equatable, Sendable {
    public var timeSeconds: Double
    public var estimated: Pose
    public var reference: Pose

    public init(timeSeconds: Double, estimated: Pose, reference: Pose) {
        self.timeSeconds = timeSeconds
        self.estimated = estimated
        self.reference = reference
    }

    public var error: PoseError {
        PoseError.between(estimated: estimated, reference: reference)
    }
}

/// Disagreement between an estimated pose and the simulated reference.
public struct PoseError: Equatable, Sendable {
    /// Euclidean distance between the two positions, in meters.
    public var positionMeters: Double
    /// Estimated yaw minus reference yaw, wrapped to (-π, π].
    public var headingRadians: Double

    public init(positionMeters: Double, headingRadians: Double) {
        self.positionMeters = positionMeters
        self.headingRadians = headingRadians
    }

    public var headingDegrees: Double {
        headingRadians * 180 / .pi
    }

    public static func between(estimated: Pose, reference: Pose) -> PoseError {
        let dx = estimated.xMeters - reference.xMeters
        let dy = estimated.yMeters - reference.yMeters
        return PoseError(
            positionMeters: (dx * dx + dy * dy).squareRoot(),
            headingRadians: Angle.signedDelta(from: reference.yawRadians, to: estimated.yawRadians)
        )
    }
}

public enum Angle {
    /// Wraps `radians` into (-π, π].
    public static func wrap(_ radians: Double) -> Double {
        let twoPi = 2 * Double.pi
        var wrapped = radians.truncatingRemainder(dividingBy: twoPi)
        if wrapped <= -.pi {
            wrapped += twoPi
        } else if wrapped > .pi {
            wrapped -= twoPi
        }
        return wrapped
    }

    /// Shortest signed angle `end - start`, in (-π, π].
    public static func signedDelta(from start: Double, to end: Double) -> Double {
        wrap(end - start)
    }
}
