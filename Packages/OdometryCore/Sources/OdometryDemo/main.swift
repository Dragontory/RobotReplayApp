import Foundation
import OdometryCore

private enum CLIError: Error, CustomStringConvertible {
    case usage
    case outsideRange(requested: Double, start: Double, end: Double)

    var description: String {
        switch self {
        case .usage:
            return """
            Usage: OdometryDemo <time_s>
                   OdometryDemo --time <time_s>

            Loads the bundled sample run and prints the estimated pose, the simulated
            reference pose, and the odometry error at that timestamp.

            Example:
              OdometryDemo 6.7
            """
        case .outsideRange(let requested, let start, let end):
            return "Time \(format(requested)) s is outside the bundled run (\(format(start)) s to \(format(end)) s). Choose a timestamp in that range."
        }
    }
}

do {
    try run(CommandLine.arguments)
} catch {
    FileHandle.standardError.write(Data((String(describing: error) + "\n").utf8))
    exit(1)
}

private func run(_ arguments: [String]) throws {
    let time = try parseTime(arguments)
    let samples = try SampleRun.load()
    let start = samples[0].timeSeconds
    let end = samples[samples.count - 1].timeSeconds
    guard time >= start, time <= end else {
        throw CLIError.outsideRange(requested: time, start: start, end: end)
    }
    guard let state = PoseInterpolation.state(in: samples, at: time) else {
        throw CLIError.usage
    }
    let error = state.error
    print("time_s: \(format(state.timeSeconds))")
    print(poseLine("estimated_pose", state.estimated))
    print(poseLine("reference_pose (simulated)", state.reference))
    print("position_error_m: \(format(error.positionMeters))")
    print("heading_error_rad: \(format(error.headingRadians))")
    print("heading_error_deg: \(format(error.headingDegrees))")
}

private func parseTime(_ arguments: [String]) throws -> Double {
    let args = Array(arguments.dropFirst().filter { $0 != "--" })
    let raw: String?
    if args.count == 1 {
        raw = args[0]
    } else if args.count == 2, args[0] == "--time" {
        raw = args[1]
    } else {
        raw = nil
    }
    guard let raw, let time = Double(raw), time.isFinite else {
        throw CLIError.usage
    }
    return time
}

private func poseLine(_ label: String, _ pose: Pose) -> String {
    "\(label): x=\(format(pose.xMeters)) m, y=\(format(pose.yMeters)) m, yaw=\(format(pose.yawRadians)) rad (\(format(pose.yawDegrees)) deg)"
}

private func format(_ value: Double) -> String {
    String(format: "%.6f", value)
}
