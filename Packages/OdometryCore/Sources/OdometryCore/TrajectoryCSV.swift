import Foundation

public enum TrajectoryCSVError: Error, Equatable, CustomStringConvertible, LocalizedError {
    case emptyFile
    case noSamples
    case missingColumns([String])
    case duplicateColumn(String)
    case fieldCount(row: Int, expected: Int, actual: Int)
    case invalidNumber(row: Int, column: String, value: String)
    case nonFiniteValue(row: Int, column: String, value: String)
    case timestampNotStrictlyIncreasing(row: Int, time: Double, previous: Double)

    public var description: String {
        switch self {
        case .emptyFile:
            return "The CSV file is empty. Add a header row and at least one sample."
        case .noSamples:
            return "The CSV has a header but no samples. Add at least one data row."
        case .missingColumns(let missing):
            let list = missing.joined(separator: ", ")
            return "Row 1 is missing required columns: \(list). The header must include time_s, estimated_x_m, estimated_y_m, estimated_yaw_rad, reference_x_m, reference_y_m, and reference_yaw_rad."
        case .duplicateColumn(let name):
            return "Row 1 lists the column \(name) more than once. Keep a single column with that name."
        case .fieldCount(let row, let expected, let actual):
            return "Row \(row) has \(actual) values, but the header has \(expected) columns. Check for a missing or extra comma."
        case .invalidNumber(let row, let column, let value):
            return "Row \(row): \(column) value \"\(value)\" is not a number. Use a finite decimal."
        case .nonFiniteValue(let row, let column, let value):
            return "Row \(row): \(column) value \"\(value)\" is not finite. Replace nan or infinity with a finite number."
        case .timestampNotStrictlyIncreasing(let row, let time, let previous):
            return "Row \(row): timestamp \(Self.format(time)) s is not strictly greater than the previous timestamp \(Self.format(previous)) s. Timestamps must increase on every row."
        }
    }

    public var errorDescription: String? {
        description
    }

    private static func format(_ time: Double) -> String {
        String(format: "%.6f", time)
    }
}

public enum TrajectoryCSV {
    public static let requiredColumns = [
        "time_s",
        "estimated_x_m",
        "estimated_y_m",
        "estimated_yaw_rad",
        "reference_x_m",
        "reference_y_m",
        "reference_yaw_rad",
    ]

    /// Parses a trajectory CSV.
    ///
    /// Accepts LF, CR, and CRLF line endings, a leading UTF-8 BOM, whitespace
    /// around fields, and blank lines. Column order does not matter. Row
    /// numbers in errors count physical lines, starting at 1 for the header.
    public static func parse(_ text: String) throws -> [TrajectorySample] {
        let rows = physicalRows(in: text)
        guard let header = rows.first else {
            throw TrajectoryCSVError.emptyFile
        }

        var columnIndex: [String: Int] = [:]
        for (index, name) in header.fields.enumerated() {
            if columnIndex[name] != nil {
                throw TrajectoryCSVError.duplicateColumn(name)
            }
            columnIndex[name] = index
        }

        let missing = requiredColumns.filter { columnIndex[$0] == nil }
        if !missing.isEmpty {
            throw TrajectoryCSVError.missingColumns(missing)
        }

        let dataRows = rows.dropFirst()
        guard !dataRows.isEmpty else {
            throw TrajectoryCSVError.noSamples
        }

        var samples: [TrajectorySample] = []
        samples.reserveCapacity(dataRows.count)
        var previousTime: Double?

        for row in dataRows {
            if row.fields.count != header.fields.count {
                throw TrajectoryCSVError.fieldCount(
                    row: row.number,
                    expected: header.fields.count,
                    actual: row.fields.count
                )
            }

            let time = try finiteValue("time_s", in: row, columns: columnIndex)
            if let previous = previousTime, time <= previous {
                throw TrajectoryCSVError.timestampNotStrictlyIncreasing(
                    row: row.number,
                    time: time,
                    previous: previous
                )
            }
            previousTime = time

            let estimated = Pose(
                xMeters: try finiteValue("estimated_x_m", in: row, columns: columnIndex),
                yMeters: try finiteValue("estimated_y_m", in: row, columns: columnIndex),
                yawRadians: try finiteValue("estimated_yaw_rad", in: row, columns: columnIndex)
            )
            let reference = Pose(
                xMeters: try finiteValue("reference_x_m", in: row, columns: columnIndex),
                yMeters: try finiteValue("reference_y_m", in: row, columns: columnIndex),
                yawRadians: try finiteValue("reference_yaw_rad", in: row, columns: columnIndex)
            )
            samples.append(TrajectorySample(timeSeconds: time, estimated: estimated, reference: reference))
        }

        return samples
    }

    private struct PhysicalRow {
        var number: Int
        var fields: [String]
    }

    private static func physicalRows(in text: String) -> [PhysicalRow] {
        var source = text
        if source.hasPrefix("\u{feff}") {
            source.removeFirst()
        }
        source = source
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        var rows: [PhysicalRow] = []
        for (offset, line) in source.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                continue
            }
            rows.append(PhysicalRow(number: offset + 1, fields: fields(in: trimmed)))
        }
        return rows
    }

    private static func fields(in line: String) -> [String] {
        line.split(separator: ",", omittingEmptySubsequences: false).map { raw in
            var field = raw.trimmingCharacters(in: .whitespaces)
            if field.count >= 2, field.first == "\"", field.last == "\"" {
                field = field.dropFirst().dropLast().trimmingCharacters(in: .whitespaces)
            }
            return String(field)
        }
    }

    private static func finiteValue(
        _ column: String,
        in row: PhysicalRow,
        columns: [String: Int]
    ) throws -> Double {
        let raw = row.fields[columns[column]!]
        guard let number = Double(raw) else {
            throw TrajectoryCSVError.invalidNumber(row: row.number, column: column, value: raw)
        }
        guard number.isFinite else {
            throw TrajectoryCSVError.nonFiniteValue(row: row.number, column: column, value: raw)
        }
        return number
    }
}
