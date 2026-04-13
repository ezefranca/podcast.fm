import Foundation

public enum LastPodcastRenderer {
    public static func render(snapshot: PlayerSnapshot, options: RenderOptions) throws -> String {
        switch options.format {
        case .json:
            return try renderJSON(snapshot: snapshot, options: options)
        case .text:
            return renderText(snapshot: snapshot, options: options)
        }
    }

    public static func renderPlayers(_ players: [PlayerDescriptor], format: OutputFormat) throws -> String {
        let sortedPlayers = players.sorted { $0.id < $1.id }
        switch format {
        case .json:
            return try encode(sortedPlayers)
        case .text:
            var lines = ["Players (\(sortedPlayers.count))"]
            lines.append(contentsOf: sortedPlayers.map {
                "- \($0.id) | \($0.displayName) | default app: \($0.defaultAppPath)"
            })
            return lines.joined(separator: "\n")
        }
    }

    private static func renderJSON(snapshot: PlayerSnapshot, options: RenderOptions) throws -> String {
        switch options.command {
        case .summary:
            return try encode(
                SummaryView(
                    player: snapshot.player,
                    app: snapshot.app,
                    dataSource: snapshot.dataSource,
                    isPlaying: snapshot.isPlaying,
                    summary: snapshot.summary,
                    inProgressEpisodes: filteredEpisodes(snapshot: snapshot, selection: .inProgress, limit: nil)
                )
            )
        case .podcasts:
            return try encode(PodcastsView(count: snapshot.podcasts.count, podcasts: snapshot.podcasts))
        case .episodes:
            let episodes = filteredEpisodes(snapshot: snapshot, selection: options.episodeSelection, limit: options.limit)
            return try encode(EpisodesView(selection: options.episodeSelection.rawValue, count: episodes.count, episodes: episodes))
        case .locate:
            return try encode(LocateView(player: snapshot.player, app: snapshot.app, dataSource: snapshot.dataSource))
        case .players:
            return try renderPlayers([snapshot.player], format: .json)
        case .raw:
            return try encode(snapshot)
        }
    }

    private static func renderText(snapshot: PlayerSnapshot, options: RenderOptions) -> String {
        switch options.command {
        case .summary:
            return renderSummaryText(snapshot: snapshot)
        case .podcasts:
            return renderPodcastsText(snapshot: snapshot)
        case .episodes:
            return renderEpisodesText(
                episodes: filteredEpisodes(snapshot: snapshot, selection: options.episodeSelection, limit: options.limit),
                selection: options.episodeSelection
            )
        case .locate:
            return renderLocateText(snapshot: snapshot)
        case .players:
            return "Players (1)\n- \(snapshot.player.id) | \(snapshot.player.displayName)"
        case .raw:
            return (try? renderJSON(snapshot: snapshot, options: RenderOptions(command: .raw, format: .json))) ?? "Unable to render raw JSON."
        }
    }

    private static func filteredEpisodes(
        snapshot: PlayerSnapshot,
        selection: EpisodeSelection,
        limit: Int?
    ) -> [Episode] {
        let selectedIds: Set<Int64>?
        switch selection {
        case .all:
            selectedIds = nil
        case .new:
            selectedIds = Set(snapshot.collections.newEpisodeIds)
        case .recent:
            selectedIds = Set(snapshot.collections.recentEpisodeIds)
        case .newAndRecent:
            selectedIds = Set(snapshot.collections.newAndRecentEpisodeIds)
        case .inProgress:
            selectedIds = Set(snapshot.collections.inProgressEpisodeIds)
        }

        let filtered = snapshot.episodes.filter { episode in
            guard let selectedIds else {
                return true
            }
            return selectedIds.contains(episode.id)
        }

        guard let limit else {
            return filtered
        }

        return Array(filtered.prefix(limit))
    }

    private static func renderSummaryText(snapshot: PlayerSnapshot) -> String {
        var lines = [String]()
        lines.append(snapshot.player.displayName)
        lines.append("app: \(snapshot.app.requestedPath)")
        lines.append("bundle: \(snapshot.app.bundleIdentifier) \(versionString(from: snapshot.app))")
        lines.append("data root: \(snapshot.dataSource.rootPath)")
        lines.append("snapshot: \(snapshot.dataSource.snapshotPath)")
        lines.append("")
        lines.append("Snapshot")
        lines.append("is playing: \(snapshot.isPlaying ? "yes" : "no")")
        lines.append("podcasts: \(snapshot.summary.podcastCount)")
        lines.append("episodes: \(snapshot.summary.episodeCount)")
        lines.append("new: \(snapshot.summary.newEpisodeCount)")
        lines.append("recent: \(snapshot.summary.recentEpisodeCount)")
        lines.append("new and recent: \(snapshot.summary.newAndRecentEpisodeCount)")
        lines.append("in progress: \(snapshot.summary.inProgressEpisodeCount)")
        lines.append("latest published: \(formatted(date: snapshot.summary.latestPublishedAt))")

        let inProgress = filteredEpisodes(snapshot: snapshot, selection: .inProgress, limit: nil)
        if !inProgress.isEmpty {
            lines.append("")
            lines.append("In Progress")
            for episode in inProgress {
                lines.append("- \(episodeLabel(for: episode))")
            }
        }

        return lines.joined(separator: "\n")
    }

    private static func renderPodcastsText(snapshot: PlayerSnapshot) -> String {
        var lines = [String]()
        lines.append("Podcasts (\(snapshot.podcasts.count))")
        for podcast in snapshot.podcasts {
            lines.append("- \(podcast.title) [id: \(podcast.id), episodes: \(podcast.episodeCount)]")
        }
        return lines.joined(separator: "\n")
    }

    private static func renderEpisodesText(episodes: [Episode], selection: EpisodeSelection) -> String {
        var lines = [String]()
        lines.append("Episodes (\(selection.rawValue), \(episodes.count))")
        for episode in episodes {
            lines.append("- \(episodeLabel(for: episode))")
        }
        return lines.joined(separator: "\n")
    }

    private static func renderLocateText(snapshot: PlayerSnapshot) -> String {
        [
            "Player: \(snapshot.player.id) (\(snapshot.player.displayName))",
            "App path: \(snapshot.app.requestedPath)",
            "Resolved bundle: \(snapshot.app.resolvedBundlePath)",
            "Bundle identifier: \(snapshot.app.bundleIdentifier)",
            "Data root: \(snapshot.dataSource.rootPath) [\(snapshot.dataSource.rootKind)]",
            "Snapshot file: \(snapshot.dataSource.snapshotPath) [\(snapshot.dataSource.snapshotKind)]",
        ].joined(separator: "\n")
    }

    private static func episodeLabel(for episode: Episode) -> String {
        let podcastTitle = episode.podcastTitle ?? "Unknown podcast"
        var parts = [
            podcastTitle,
            episode.title,
            "published: \(formatted(date: episode.publishedAt))",
            "last played: \(formatted(date: episode.lastPlayedAt))",
            "progress: \(progressDescription(for: episode))",
            "duration: \(durationDescription(for: episode))",
        ]

        if let episodeURL = episode.episodeURL {
            parts.append("url: \(episodeURL)")
        }
        if let audioURL = episode.audioURL {
            parts.append("audio: \(audioURL)")
        }

        return parts.joined(separator: " | ")
    }

    private static func progressDescription(for episode: Episode) -> String {
        if let percent = episode.playbackProgressPercent {
            return String(format: "%.1f%%", percent)
        }
        if let seconds = episode.playbackPositionSeconds {
            return String(format: "%.1fs", seconds)
        }
        return "unknown"
    }

    private static func durationDescription(for episode: Episode) -> String {
        guard let durationSeconds = episode.durationSeconds else {
            return "unknown"
        }
        return String(format: "%.1fs", durationSeconds)
    }

    private static func versionString(from app: AppMetadata) -> String {
        let version = app.shortVersion ?? "unknown"
        if let buildVersion = app.buildVersion {
            return "(version \(version), build \(buildVersion))"
        }
        return "(version \(version))"
    }

    private static func formatted(date: Date?) -> String {
        guard let date else {
            return "unknown"
        }
        return date.ISO8601Format()
    }

    private static func encode<T: Encodable>(_ value: T) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        let data = try encoder.encode(value)
        guard let string = String(data: data, encoding: .utf8) else {
            throw LastPodcastError.malformedSnapshotData("Failed to encode JSON output.")
        }
        return string
    }
}

private struct SummaryView: Encodable {
    let player: PlayerDescriptor
    let app: AppMetadata
    let dataSource: DataSourceInfo
    let isPlaying: Bool
    let summary: SnapshotSummary
    let inProgressEpisodes: [Episode]
}

private struct PodcastsView: Encodable {
    let count: Int
    let podcasts: [Podcast]
}

private struct EpisodesView: Encodable {
    let selection: String
    let count: Int
    let episodes: [Episode]
}

private struct LocateView: Encodable {
    let player: PlayerDescriptor
    let app: AppMetadata
    let dataSource: DataSourceInfo
}
