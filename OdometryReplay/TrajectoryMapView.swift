import Foundation
import OdometryCore
import SwiftUI

struct TrajectoryMapView: View {
    var samples: [TrajectorySample]
    var playbackTime: Double

    private let estimatedColor = Color(red: 0.90, green: 0.42, blue: 0.12)
    private let referenceColor = Color(red: 0.13, green: 0.40, blue: 0.78)

    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { context, size in
                guard let viewport = MapViewport.fitting(samples: samples, in: size, padding: 28) else {
                    return
                }
                drawPath(context: &context, viewport: viewport, poses: samples.map(\.reference), color: referenceColor, width: 2, opacity: 0.28, dashed: true)
                drawPath(context: &context, viewport: viewport, poses: samples.map(\.estimated), color: estimatedColor, width: 2, opacity: 0.28, dashed: false)
                drawPath(context: &context, viewport: viewport, poses: traveled(\.reference), color: referenceColor, width: 3.5, opacity: 1, dashed: true)
                drawPath(context: &context, viewport: viewport, poses: traveled(\.estimated), color: estimatedColor, width: 3.5, opacity: 1, dashed: false)
                if let state = PoseInterpolation.state(in: samples, at: playbackTime) {
                    drawMarker(state.reference, color: referenceColor, viewport: viewport, context: &context)
                    drawMarker(state.estimated, color: estimatedColor, viewport: viewport, context: &context)
                }
            }
            .accessibilityHidden(true)

            legend
                .padding(12)
        }
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Trajectory map at \(timeText). Solid orange is the estimate. Dashed blue is the simulated reference. Bright strokes are the path already traveled.")
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 6) {
            legendRow("Estimated", color: estimatedColor, dashed: false)
            legendRow("Reference (simulated)", color: referenceColor, dashed: true)
            Text("Bright lines are the path through \(timeText).")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Legend. Estimated path is solid orange. Simulated reference is dashed blue. Bright lines are the path through \(timeText).")
    }

    private func legendRow(_ title: String, color: Color, dashed: Bool) -> some View {
        HStack(spacing: 8) {
            Canvas { context, size in
                var path = Path()
                let y = size.height / 2
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                let dash: [CGFloat] = dashed ? [5, 4] : []
                context.stroke(
                    path,
                    with: .color(color),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: dash)
                )
            }
            .frame(width: 36, height: 10)
            Text(title)
                .font(.caption.weight(.medium))
        }
    }

    private var timeText: String {
        String(format: "%.3f seconds", playbackTime)
    }

    private func traveled(_ pose: (TrajectorySample) -> Pose) -> [Pose] {
        var poses = samples.filter { $0.timeSeconds <= playbackTime }.map(pose)
        guard let state = PoseInterpolation.state(in: samples, at: playbackTime) else {
            return poses
        }
        let current = pose(state)
        if let last = poses.last, samePosition(last, current) {
            return poses
        }
        poses.append(current)
        return poses
    }

    private func samePosition(_ lhs: Pose, _ rhs: Pose) -> Bool {
        abs(lhs.xMeters - rhs.xMeters) < 1e-7 && abs(lhs.yMeters - rhs.yMeters) < 1e-7
    }

    private func drawPath(
        context: inout GraphicsContext,
        viewport: MapViewport,
        poses: [Pose],
        color: Color,
        width: CGFloat,
        opacity: Double,
        dashed: Bool
    ) {
        guard poses.count >= 2 else { return }
        var path = Path()
        path.move(to: viewport.screenPoint(poses[0]))
        for pose in poses.dropFirst() {
            path.addLine(to: viewport.screenPoint(pose))
        }
        let dash: [CGFloat] = dashed ? [8, 6] : []
        context.stroke(
            path,
            with: .color(color.opacity(opacity)),
            style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round, dash: dash)
        )
    }

    private func drawMarker(_ pose: Pose, color: Color, viewport: MapViewport, context: inout GraphicsContext) {
        let origin = viewport.screenPoint(pose)
        func offset(forward: CGFloat, left: CGFloat) -> CGPoint {
            let yaw = pose.yawRadians
            let dx = forward * CGFloat(cos(yaw)) - left * CGFloat(sin(yaw))
            let dy = forward * CGFloat(sin(yaw)) + left * CGFloat(cos(yaw))
            return CGPoint(x: origin.x + dx, y: origin.y - dy)
        }

        var arrow = Path()
        arrow.move(to: offset(forward: 16, left: 0))
        arrow.addLine(to: offset(forward: -9, left: 7))
        arrow.addLine(to: offset(forward: -9, left: -7))
        arrow.closeSubpath()
        context.stroke(arrow, with: .color(.white), style: StrokeStyle(lineWidth: 3, lineJoin: .round))
        context.fill(arrow, with: .color(color))

        let dot = Path(ellipseIn: CGRect(x: origin.x - 2.5, y: origin.y - 2.5, width: 5, height: 5))
        context.fill(dot, with: .color(.white))
    }
}
