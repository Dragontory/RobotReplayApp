import XCTest
@testable import OdometryCore

final class TrajectoryCSVTests: XCTestCase {
    private let header = "time_s,estimated_x_m,estimated_y_m,estimated_yaw_rad,reference_x_m,reference_y_m,reference_yaw_rad"

    func testParsesCRLFAndTrailingBlankLine() throws {
        let text = header + "\r\n0, 0, 0, 0, 1, 0, 0\r\n0.5, 1, 0, 0, 1, 0, 0\r\n\r\n"
        let samples = try TrajectoryCSV.parse(text)
        XCTAssertEqual(samples.count, 2)
        XCTAssertEqual(samples[0].timeSeconds, 0)
        XCTAssertEqual(samples[0].reference.xMeters, 1)
        XCTAssertEqual(samples[1].timeSeconds, 0.5)
        XCTAssertEqual(samples[1].estimated.xMeters, 1)
        XCTAssertEqual(samples[1].error.positionMeters, 0, accuracy: 1e-12)
    }

    func testParsesByColumnNameAndIgnoresAnExtraColumn() throws {
        let text = """
        reference_yaw_rad,reference_y_m,reference_x_m,note,estimated_yaw_rad,estimated_y_m,estimated_x_m,time_s
        0.5,4,3,marker,0.25,2,1,1.5
        """
        let samples = try TrajectoryCSV.parse(text)
        XCTAssertEqual(samples.count, 1)
        XCTAssertEqual(samples[0].timeSeconds, 1.5)
        XCTAssertEqual(samples[0].estimated, Pose(xMeters: 1, yMeters: 2, yawRadians: 0.25))
        XCTAssertEqual(samples[0].reference, Pose(xMeters: 3, yMeters: 4, yawRadians: 0.5))
    }

    func testStripsByteOrderMark() throws {
        let text = "\u{feff}" + header + "\n0,0,0,0,0,0,0\n"
        let samples = try TrajectoryCSV.parse(text)
        XCTAssertEqual(samples.count, 1)
        XCTAssertEqual(samples[0].timeSeconds, 0)
    }

    func testMissingColumnNamesTheColumn() {
        let text = "time_s,estimated_x_m,estimated_y_m,estimated_yaw_rad,reference_x_m,reference_y_m\n0,0,0,0,0,0\n"
        XCTAssertThrowsError(try TrajectoryCSV.parse(text)) { error in
            guard let csvError = error as? TrajectoryCSVError else {
                return XCTFail("Expected TrajectoryCSVError, got \(error)")
            }
            XCTAssertEqual(csvError, .missingColumns(["reference_yaw_rad"]))
            XCTAssertTrue(csvError.description.contains("Row 1"))
            XCTAssertTrue(csvError.description.contains("reference_yaw_rad"))
        }
    }

    func testNonFiniteValueIncludesRowNumber() {
        let text = header + "\n0,0,0,0,0,0,0\n\n0.2,nan,0,0,0,0,0\n"
        XCTAssertThrowsError(try TrajectoryCSV.parse(text)) { error in
            guard let csvError = error as? TrajectoryCSVError else {
                return XCTFail("Expected TrajectoryCSVError, got \(error)")
            }
            XCTAssertEqual(csvError, .nonFiniteValue(row: 4, column: "estimated_x_m", value: "nan"))
            XCTAssertTrue(csvError.description.contains("Row 4"))
            XCTAssertTrue(csvError.description.contains("not finite"))
        }
    }

    func testInvalidNumberIncludesRowNumber() {
        let text = header + "\n0,0,0,0,0,0,0\n0.1,abc,0,0,0,0,0\n"
        XCTAssertThrowsError(try TrajectoryCSV.parse(text)) { error in
            XCTAssertEqual(
                error as? TrajectoryCSVError,
                .invalidNumber(row: 3, column: "estimated_x_m", value: "abc")
            )
        }
    }

    func testTimestampMustStrictlyIncrease() {
        let equal = header + "\r\n0,0,0,0,0,0,0\r\n1,0,0,0,0,0,0\r\n1,1,0,0,0,0,0\r\n"
        XCTAssertThrowsError(try TrajectoryCSV.parse(equal)) { error in
            guard let csvError = error as? TrajectoryCSVError else {
                return XCTFail("Expected TrajectoryCSVError, got \(error)")
            }
            XCTAssertEqual(csvError, .timestampNotStrictlyIncreasing(row: 4, time: 1, previous: 1))
            XCTAssertTrue(csvError.description.contains("Row 4"))
            XCTAssertTrue(csvError.description.contains("strictly greater"))
        }

        let decreasing = header + "\n0,0,0,0,0,0,0\n2,0,0,0,0,0,0\n1,0,0,0,0,0,0\n"
        XCTAssertThrowsError(try TrajectoryCSV.parse(decreasing)) { error in
            XCTAssertEqual(
                error as? TrajectoryCSVError,
                .timestampNotStrictlyIncreasing(row: 4, time: 1, previous: 2)
            )
        }
    }

    func testEmptyFileAndHeaderOnly() {
        XCTAssertThrowsError(try TrajectoryCSV.parse("\n\n")) { error in
            XCTAssertEqual(error as? TrajectoryCSVError, .emptyFile)
        }
        XCTAssertThrowsError(try TrajectoryCSV.parse(header + "\n\n")) { error in
            XCTAssertEqual(error as? TrajectoryCSVError, .noSamples)
        }
    }

    func testFieldCountIncludesRowNumber() {
        let text = header + "\n0,0,0,0,0,0\n"
        XCTAssertThrowsError(try TrajectoryCSV.parse(text)) { error in
            XCTAssertEqual(
                error as? TrajectoryCSVError,
                .fieldCount(row: 2, expected: 7, actual: 6)
            )
        }
    }
}
