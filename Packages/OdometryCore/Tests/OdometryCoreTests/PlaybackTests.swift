import XCTest
@testable import OdometryCore

final class PlaybackTests: XCTestCase {
    func testLookupUsesIrregularTimestamps() throws {
        let samples = irregularSamples()
        let cursor = try XCTUnwrap(PlaybackLookup.cursor(in: samples, at: 0.4))

        XCTAssertEqual(cursor.lowerIndex, 1)
        XCTAssertEqual(cursor.upperIndex, 2)
        XCTAssertEqual(cursor.fraction, 0.75, accuracy: 1e-12)
        XCTAssertEqual(cursor.clampedTimeSeconds, 0.4, accuracy: 1e-12)

        let exact = try XCTUnwrap(PlaybackLookup.cursor(in: samples, at: 0.5))
        XCTAssertEqual(exact.lowerIndex, 2)
        XCTAssertEqual(exact.fraction, 0, accuracy: 1e-12)

        let later = try XCTUnwrap(PlaybackLookup.cursor(in: samples, at: 1.25))
        XCTAssertEqual(later.lowerIndex, 2)
        XCTAssertEqual(later.upperIndex, 3)
        XCTAssertEqual(later.fraction, 0.5, accuracy: 1e-12)
    }

    func testLookupClampsOutsideTheRun() throws {
        let samples = irregularSamples()

        let before = try XCTUnwrap(PlaybackLookup.cursor(in: samples, at: -1))
        XCTAssertEqual(before.lowerIndex, 0)
        XCTAssertNil(before.upperIndex)
        XCTAssertEqual(before.clampedTimeSeconds, 0, accuracy: 1e-12)

        let after = try XCTUnwrap(PlaybackLookup.cursor(in: samples, at: 9))
        XCTAssertEqual(after.lowerIndex, 3)
        XCTAssertNil(after.upperIndex)
        XCTAssertEqual(after.clampedTimeSeconds, 2, accuracy: 1e-12)

        XCTAssertNil(PlaybackLookup.cursor(in: [], at: 0))
    }

    func testInterpolationFollowsIrregularTimestampMidpoint() throws {
        let samples = [
            make(time: 0.5, estimatedX: 0, referenceX: 10),
            make(time: 2.0, estimatedX: 3, referenceX: 16),
        ]
        let state = try XCTUnwrap(PoseInterpolation.state(in: samples, at: 1.25))
        XCTAssertEqual(state.timeSeconds, 1.25, accuracy: 1e-12)
        XCTAssertEqual(state.estimated.xMeters, 1.5, accuracy: 1e-12)
        XCTAssertEqual(state.reference.xMeters, 13, accuracy: 1e-12)
    }

    func testYawInterpolationTakesTheShortPath() {
        let start = Pose(xMeters: 0, yMeters: 0, yawRadians: 170 * .pi / 180)
        let end = Pose(xMeters: 2, yMeters: 4, yawRadians: -170 * .pi / 180)

        let unchanged = PoseInterpolation.pose(from: start, to: end, fraction: 0)
        XCTAssertEqual(unchanged.yawRadians, start.yawRadians, accuracy: 1e-12)
        XCTAssertEqual(unchanged.xMeters, 0, accuracy: 1e-12)

        let midpoint = PoseInterpolation.pose(from: start, to: end, fraction: 0.5)
        XCTAssertEqual(midpoint.xMeters, 1, accuracy: 1e-12)
        XCTAssertEqual(midpoint.yMeters, 2, accuracy: 1e-12)
        XCTAssertEqual(midpoint.yawRadians, .pi, accuracy: 1e-6)

        let finished = PoseInterpolation.pose(from: start, to: end, fraction: 1)
        XCTAssertEqual(finished.xMeters, 2, accuracy: 1e-12)
        XCTAssertEqual(finished.yawDegrees, -170, accuracy: 1e-6)
    }

    func testPlaybackAdvancesByElapsedTimeAndSpeed() {
        let normal = PlaybackTiming.advance(time: 1.0, elapsedSeconds: 0.4, speed: 0.5, end: 22.8)
        XCTAssertEqual(normal.timeSeconds, 1.2, accuracy: 1e-12)
        XCTAssertFalse(normal.reachedEnd)

        let fast = PlaybackTiming.advance(time: 6.5, elapsedSeconds: 0.1, speed: 2, end: 22.8)
        XCTAssertEqual(fast.timeSeconds, 6.7, accuracy: 1e-12)
        XCTAssertFalse(fast.reachedEnd)

        let finished = PlaybackTiming.advance(time: 22.6, elapsedSeconds: 0.5, speed: 1, end: 22.8)
        XCTAssertEqual(finished.timeSeconds, 22.8, accuracy: 1e-12)
        XCTAssertTrue(finished.reachedEnd)
    }

    private func irregularSamples() -> [TrajectorySample] {
        [0.0, 0.1, 0.5, 2.0].map { make(time: $0, estimatedX: $0, referenceX: $0) }
    }

    private func make(time: Double, estimatedX: Double, referenceX: Double) -> TrajectorySample {
        TrajectorySample(
            timeSeconds: time,
            estimated: Pose(xMeters: estimatedX, yMeters: 0, yawRadians: 0),
            reference: Pose(xMeters: referenceX, yMeters: 0, yawRadians: 0)
        )
    }
}
