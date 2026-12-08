import CoreGraphics
import OdometryCore

/// Fixed, equal-scale mapping from world meters to the map view.
///
/// Positive world y is up. The fitted bounds come from both complete trajectories,
/// so the viewport does not move when the playback time changes.
struct MapViewport {
    var minX: Double
    var maxY: Double
    var scale: CGFloat
    var offsetX: CGFloat
    var offsetY: CGFloat

    func screenPoint(x: Double, y: Double) -> CGPoint {
        CGPoint(
            x: offsetX + CGFloat(x - minX) * scale,
            y: offsetY + CGFloat(maxY - y) * scale
        )
    }

    func screenPoint(_ pose: Pose) -> CGPoint {
        screenPoint(x: pose.xMeters, y: pose.yMeters)
    }

    static func fitting(samples: [TrajectorySample], in size: CGSize, padding: CGFloat) -> MapViewport? {
        guard !samples.isEmpty, size.width > 2, size.height > 2 else { return nil }
        var minX = Double.greatestFiniteMagnitude
        var maxX = -Double.greatestFiniteMagnitude
        var minY = Double.greatestFiniteMagnitude
        var maxY = -Double.greatestFiniteMagnitude
        for sample in samples {
            include(sample.estimated, minX: &minX, maxX: &maxX, minY: &minY, maxY: &maxY)
            include(sample.reference, minX: &minX, maxX: &maxX, minY: &minY, maxY: &maxY)
        }
        guard minX.isFinite, minY.isFinite else { return nil }

        let inset = min(padding, min(size.width, size.height) / 4)
        let usableWidth = size.width - inset * 2
        let usableHeight = size.height - inset * 2
        guard usableWidth > 1, usableHeight > 1 else { return nil }

        let spanX = max(maxX - minX, 1e-6)
        let spanY = max(maxY - minY, 1e-6)
        let scale = min(usableWidth / CGFloat(spanX), usableHeight / CGFloat(spanY))
        let drawnWidth = CGFloat(spanX) * scale
        let drawnHeight = CGFloat(spanY) * scale
        return MapViewport(
            minX: minX,
            maxY: maxY,
            scale: scale,
            offsetX: (size.width - drawnWidth) / 2,
            offsetY: (size.height - drawnHeight) / 2
        )
    }

    private static func include(
        _ pose: Pose,
        minX: inout Double,
        maxX: inout Double,
        minY: inout Double,
        maxY: inout Double
    ) {
        minX = min(minX, pose.xMeters)
        maxX = max(maxX, pose.xMeters)
        minY = min(minY, pose.yMeters)
        maxY = max(maxY, pose.yMeters)
    }
}
