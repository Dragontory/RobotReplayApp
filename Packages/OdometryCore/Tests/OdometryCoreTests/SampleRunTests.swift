import XCTest
@testable import OdometryCore

final class SampleRunTests: XCTestCase {
    func testBundledRunCoversTheScriptedRoute() throws {
        XCTAssertEqual(SampleRun.trackWidthMeters, 0.35)
        XCTAssertEqual(SampleRun.leftWheelMeasurementScale, 1.02)
        XCTAssertEqual(SampleRun.rightWheelMeasurementScale, 0.99)

        let samples = try SampleRun.load()
        XCTAssertEqual(samples.count, 457)
        XCTAssertEqual(samples[0].timeSeconds, 0, accuracy: 1e-9)
        XCTAssertEqual(samples[0].error.positionMeters, 0, accuracy: 1e-9)
        XCTAssertEqual(samples.last?.timeSeconds ?? -1, 22.8, accuracy: 1e-9)

        var previous = -1.0
        for sample in samples {
            XCTAssertGreaterThan(sample.timeSeconds, previous)
            previous = sample.timeSeconds
        }

        let finished = try XCTUnwrap(samples.last).error
        XCTAssertEqual(finished.positionMeters, 1.557674, accuracy: 1e-6)
        XCTAssertEqual(finished.headingDegrees, -36.833363, accuracy: 1e-6)
    }

    func testFirstLeftTurnAtSixPointSevenSeconds() throws {
        let samples = try SampleRun.load()
        let state = try XCTUnwrap(PoseInterpolation.state(in: samples, at: 6.7))
        let error = state.error

        XCTAssertEqual(state.timeSeconds, 6.7, accuracy: 1e-9)
        XCTAssertEqual(state.reference.xMeters, 2.4, accuracy: 1e-9)
        XCTAssertEqual(state.reference.yMeters, 0, accuracy: 1e-12)
        XCTAssertEqual(state.reference.yawDegrees, 45, accuracy: 1e-6)
        XCTAssertEqual(state.estimated.xMeters, 2.3930511908, accuracy: 1e-9)
        XCTAssertEqual(state.estimated.yMeters, -0.2475951008, accuracy: 1e-9)
        XCTAssertEqual(state.estimated.yawDegrees, 33.438440, accuracy: 1e-6)
        XCTAssertEqual(error.positionMeters, 0.247693, accuracy: 1e-6)
        XCTAssertEqual(error.headingDegrees, -11.561560, accuracy: 1e-6)
        XCTAssertEqual(error.headingRadians, -0.201787, accuracy: 1e-6)
    }
}
