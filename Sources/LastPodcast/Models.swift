import Foundation

public enum OutputFormat: String, CaseIterable, Sendable {
    case text
    case json
}

public enum CommandKind: String, CaseIterable, Sendable {
    case summary
    case podcasts
    case episodes
    case locate
    case players
    case raw
}

public enum EpisodeSelection: String, CaseIterable, Sendable {
    case all
    case new
    case recent
    case newAndRecent = "new-and-recent"
    case inProgress = "in-progress"
}

public struct PlayerDescriptor: Encodable, Hashable, Sendable {
    public let id: String
    public let displayName: String
    public let defaultAppPath: String
}

public struct AppMetadata: Encodable, Sendable {
    public let requestedPath: String
    public let resolvedBundlePath: String
    public let bundleIdentifier: String
    public let shortVersion: String?
    public let buildVersion: String?
}

public struct DataSourceInfo: Encodable, Sendable {
    public let rootPath: String
    public let rootKind: String
    public let snapshotPath: String
    public let snapshotKind: String
}

public struct Podcast: Encodable, Hashable, Sendable {
    public let id: Int64
    public let providerIdentifier: String?
    public let title: String
    public let isUploads: Bool
    public let episodeCount: Int
}

public struct Episode: Encodable, Hashable, Sendable {
    public let id: Int64
    public let podcastId: Int64
    public let podcastTitle: String?
    public let providerIdentifier: String?
    public let title: String
    public let playbackProgressPercent: Double?
    public let playbackPositionSeconds: Double?
    public let durationSeconds: Double?
    public let publishedAt: Date?
    public let lastPlayedAt: Date?
    public let episodeURL: String?
    public let audioURL: String?

    public var isInProgress: Bool {
        if let playbackPositionSeconds, playbackPositionSeconds > 0 {
            if let durationSeconds, durationSeconds > 0 {
                return playbackPositionSeconds < durationSeconds
            }
            return true
        }

        if let playbackProgressPercent {
            return playbackProgressPercent > 0 && playbackProgressPercent < 100
        }

        return false
    }
}

public struct EpisodeCollections: Encodable, Sendable {
    public let newEpisodeIds: [Int64]
    public let recentEpisodeIds: [Int64]
    public let newAndRecentEpisodeIds: [Int64]
    public let inProgressEpisodeIds: [Int64]
}

public struct SnapshotSummary: Encodable, Sendable {
    public let podcastCount: Int
    public let episodeCount: Int
    public let newEpisodeCount: Int
    public let recentEpisodeCount: Int
    public let newAndRecentEpisodeCount: Int
    public let inProgressEpisodeCount: Int
    public let latestPublishedAt: Date?
}

public struct PlayerSnapshot: Encodable, Sendable {
    public let player: PlayerDescriptor
    public let app: AppMetadata
    public let dataSource: DataSourceInfo
    public let isPlaying: Bool
    public let podcasts: [Podcast]
    public let episodes: [Episode]
    public let collections: EpisodeCollections
    public let summary: SnapshotSummary
}

public struct RenderOptions: Sendable {
    public let command: CommandKind
    public let format: OutputFormat
    public let episodeSelection: EpisodeSelection
    public let limit: Int?

    public init(
        command: CommandKind,
        format: OutputFormat,
        episodeSelection: EpisodeSelection = .all,
        limit: Int? = nil
    ) {
        self.command = command
        self.format = format
        self.episodeSelection = episodeSelection
        self.limit = limit
    }
}

public struct SourceConfiguration: Sendable {
    public let appPath: String?
    public let dataRootPath: String?

    public init(appPath: String? = nil, dataRootPath: String? = nil) {
        self.appPath = appPath
        self.dataRootPath = dataRootPath
    }
}
