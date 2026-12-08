import XCTest
@testable import OdometryCore

final class PoseErrorTests: XCTestCase {
    func testEuclideanPositionError() {
        let error = PoseError.between(
            estimated: Pose(xMeters: 3, yMeters: 4, yawRadians: 0),
            reference: Pose(xMeters: 0, yMeters: 0, yawRadians: 0)
        )
        XCTAssertEqual(error.positionMeters, 5, accuracy: 1e-12)
        XCTAssertEqual(error.headingRadians, 0, accuracy: 1e-12)
    }

    func testPositionErrorIgnoresHeading() {
        let error = PoseError.between(
            estimated: Pose(xMeters: 1, yMeters: 1, yawRadians: 3),
            reference: Pose(xMeters: 1, yMeters: 1, yawRadians: -2)
        )
        XCTAssertEqual(error.positionMeters, 0, accuracy: 1e-12)
        XCTAssertNotEqual(error.headingRadians, 0)
    }

    func testHeadingErrorFromPlus179ToMinus179IsNegativeTwoDegrees() {
        let error = PoseError.between(
            estimated: Pose(xMeters: 0, yMeters: 0, yawRadians: degrees(179)),
            reference: Pose(xMeters: 0, yMeters: 0, yawRadians: degrees(-179))
        )
        XCTAssertEqual(error.headingDegrees, -2, accuracy: 1e-6)
        XCTAssertEqual(abs(error.headingDegrees), 2, accuracy: 1e-6)
    }

    func testHeadingErrorFromMinus179ToPlus179IsPositiveTwoDegrees() {
        let error = PoseError.between(
            estimated: Pose(xMeters: 0, yMeters: 0, yawRadians: degrees(-179)),
            reference: Pose(xMeters: 0, yMeters: 0, yawRadians: degrees(179))
        )
        XCTAssertEqual(error.headingDegrees, 2, accuracy: 1e-6)
    }

    func testHeadingErrorRemovesWholeTurns() {
        let error = PoseError.between(
            estimated: Pose(xMeters: 0, yMeters: 0, yawRadians: 1 + 2 * .pi + 0.1),
            reference: Pose(xMeters: 0, yMeters: 0, yawRadians: 1)
        )
        XCTAssertEqual(error.headingRadians, 0.1, accuracy: 1e-12)
    }

    private func degrees(_ value: Double) -> Double {
        value * .pi / 180
    }
}
