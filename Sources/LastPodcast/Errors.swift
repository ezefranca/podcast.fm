import Foundation

public enum LastPodcastError: LocalizedError {
    case unsupportedPlayer(String, expected: [String])
    case unknownCommand(String)
    case missingValue(option: String)
    case invalidValue(option: String, value: String, expected: [String])
    case invalidLimit(String)
    case appNotFound(String)
    case invalidAppBundle(String)
    case missingDataRoot(String)
    case missingSnapshotData(String)
    case malformedSnapshotData(String)
    case sqliteOpenFailed(String)
    case sqlitePrepareFailed(String)
    case sqliteReadFailed(String)
    case outputWriteFailed(String)

    public var errorDescription: String? {
        switch self {
        case let .unsupportedPlayer(player, expected):
            let choices = expected.joined(separator: ", ")
            return "Unsupported player '\(player)'. Implemented players: \(choices)."
        case let .unknownCommand(command):
            return "Unknown command '\(command)'. Run with --help to see the available commands."
        case let .missingValue(option):
            return "Missing value for \(option)."
        case let .invalidValue(option, value, expected):
            let choices = expected.joined(separator: ", ")
            return "Invalid value '\(value)' for \(option). Expected one of: \(choices)."
        case let .invalidLimit(value):
            return "Invalid value '\(value)' for --limit. Use a positive integer."
        case let .appNotFound(path):
            return "App not found at \(PathRedactor.redact(path)). Pass a different path with --app."
        case let .invalidAppBundle(path):
            return "Could not resolve a valid app bundle from \(PathRedactor.redact(path))."
        case let .missingDataRoot(path):
            return "Player data root not found at \(PathRedactor.redact(path)). Use --data-root to point at a different location."
        case let .missingSnapshotData(path):
            return "Expected player snapshot data was not found at \(PathRedactor.redact(path)). Open the player once so it can refresh local data, or point the tool at a different root with --data-root."
        case let .malformedSnapshotData(details):
            return "Player snapshot data is malformed: \(details)"
        case let .sqliteOpenFailed(details):
            return "Could not open the Apple Podcasts database: \(details)"
        case let .sqlitePrepareFailed(details):
            return "Could not prepare a database query: \(details)"
        case let .sqliteReadFailed(details):
            return "Could not read from the database: \(details)"
        case let .outputWriteFailed(path):
            return "Could not write output to \(PathRedactor.redact(path))."
        }
    }
}
