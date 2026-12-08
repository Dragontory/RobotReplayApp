import Foundation

public enum SampleRunError: Error, Equatable, CustomStringConvertible, LocalizedError {
    case missingResource
    case unreadable

    public var description: String {
        switch self {
        case .missingResource:
            return "The bundled sample_run.csv resource is missing from the OdometryCore package."
        case .unreadable:
            return "The bundled sample_run.csv resource could not be read as UTF-8."
        }
    }

    public var errorDescription: String? {
        description
    }
}

public enum SampleRun {
    /// Track width used to generate `sample_run.csv`.
    public static let trackWidthMeters = 0.35
    /// Left wheel travel recorded by the estimate is the true travel multiplied by this scale.
    public static let leftWheelMeasurementScale = 1.02
    /// Right wheel travel recorded by the estimate is the true travel multiplied by this scale.
    public static let rightWheelMeasurementScale = 0.99

    public static func text() throws -> String {
        guard let url = Bundle.module.url(forResource: "sample_run", withExtension: "csv") else {
            throw SampleRunError.missingResource
        }
        do {
            return try String(contentsOf: url, encoding: .utf8)
        } catch {
            throw SampleRunError.unreadable
        }
    }

    public static func load() throws -> [TrajectorySample] {
        try TrajectoryCSV.parse(text())
    }
}
