import Foundation

struct OvercastSnapshotParser {
    private let fileManager: FileManager
    private let episodeURLResolver: any OvercastEpisodeURLResolving

    init(
        fileManager: FileManager = .default,
        episodeURLResolver: any OvercastEpisodeURLResolving = OvercastEpisodeURLResolver()
    ) {
        self.fileManager = fileManager
        self.episodeURLResolver = episodeURLResolver
    }

    func parse(data: Data, resolvedPaths: OvercastResolvedPaths) throws -> PlayerSnapshot {
        let jsonObject = try JSONSerialization.jsonObject(with: data)
        guard let root = jsonObject as? [String: Any] else {
            throw LastPodcastError.malformedSnapshotData("Expected widget.json to contain a JSON object.")
        }

        let rawPodcasts = try objectArray(from: root["podcasts"], fieldName: "podcasts")
        let podcasts = try rawPodcasts.map(makePodcast).sorted {
            $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
        }
        let podcastTitles = Dictionary(uniqueKeysWithValues: podcasts.map { ($0.id, $0.title) })

        let rawEpisodes = try objectArray(from: root["episodes"], fieldName: "episodes")
        let episodes = try rawEpisodes
            .map { try makeEpisode(from: $0, podcastTitles: podcastTitles) }
            .sorted(by: compareEpisodes)

        let episodeCounts = Dictionary(episodes.map { ($0.podcastId, 1) }, uniquingKeysWith: +)
        let normalizedPodcasts = podcasts.map { podcast in
            Podcast(
                id: podcast.id,
                providerIdentifier: podcast.providerIdentifier,
                title: podcast.title,
                isUploads: podcast.isUploads,
                episodeCount: episodeCounts[podcast.id, default: 0]
            )
        }

        let collections = EpisodeCollections(
            newEpisodeIds: try idArray(from: root["newEpisodeIDs"], fieldName: "newEpisodeIDs"),
            recentEpisodeIds: try idArray(from: root["recentEpisodeIDs"], fieldName: "recentEpisodeIDs"),
            newAndRecentEpisodeIds: try idArray(from: root["newAndRecentEpisodeIDs"], fieldName: "newAndRecentEpisodeIDs"),
            inProgressEpisodeIds: episodes.filter(\.isInProgress).map(\.id)
        )

        let summary = SnapshotSummary(
            podcastCount: normalizedPodcasts.count,
            episodeCount: episodes.count,
            newEpisodeCount: collections.newEpisodeIds.count,
            recentEpisodeCount: collections.recentEpisodeIds.count,
            newAndRecentEpisodeCount: collections.newAndRecentEpisodeIds.count,
            inProgressEpisodeCount: collections.inProgressEpisodeIds.count,
            latestPublishedAt: episodes.compactMap(\.publishedAt).max()
        )

        return PlayerSnapshot(
            player: OvercastProvider.playerDescriptor,
            app: SnapshotMetadataFactory.appMetadata(from: resolvedPaths.inspection, fileManager: fileManager),
            dataSource: SnapshotMetadataFactory.dataSourceInfo(
                rootURL: resolvedPaths.dataRootURL,
                rootKind: "group-container",
                snapshotURL: resolvedPaths.widgetURL,
                snapshotKind: "widget-json",
                fileManager: fileManager
            ),
            isPlaying: root["isPlaying"] as? Bool ?? false,
            podcasts: normalizedPodcasts,
            episodes: episodes,
            collections: collections,
            summary: summary
        )
    }

    private func compareEpisodes(lhs: Episode, rhs: Episode) -> Bool {
        switch (lhs.publishedAt, rhs.publishedAt) {
        case let (leftDate?, rightDate?) where leftDate != rightDate:
            return leftDate > rightDate
        case (.some, .none):
            return true
        case (.none, .some):
            return false
        default:
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }
    }

    private func makePodcast(from dictionary: [String: Any]) throws -> Podcast {
        Podcast(
            id: try int64Value(for: "id", in: dictionary),
            providerIdentifier: (dictionary["providerIdentifier"] as? String).nilIfEmpty,
            title: try stringValue(for: "title", in: dictionary),
            isUploads: dictionary["isUploads"] as? Bool ?? false,
            episodeCount: 0
        )
    }

    private func makeEpisode(from dictionary: [String: Any], podcastTitles: [Int64: String]) throws -> Episode {
        let podcastId = try int64Value(for: "podcastID", in: dictionary)
        let episodeId = try int64Value(for: "id", in: dictionary)
        let rawProgress = try? doubleValue(for: "progress", in: dictionary)
        let rawDuration = try? doubleValue(for: "duration", in: dictionary)
        let publishedAt = (try? int64Value(for: "publishedTime", in: dictionary)).map {
            Date(timeIntervalSince1970: TimeInterval($0))
        }

        return Episode(
            id: episodeId,
            podcastId: podcastId,
            podcastTitle: podcastTitles[podcastId],
            providerIdentifier: (dictionary["lastPlayedFromProvider"] as? String).nilIfEmpty,
            title: try stringValue(for: "title", in: dictionary),
            playbackProgressPercent: rawProgress.flatMap { $0 > 0 ? $0 : nil },
            playbackPositionSeconds: nil,
            durationSeconds: rawDuration.flatMap { $0 > 0 ? $0 : nil },
            publishedAt: publishedAt,
            lastPlayedAt: nil,
            episodeURL: episodeURLResolver.publicEpisodeURL(for: episodeId),
            audioURL: nil
        )
    }

    private func objectArray(from rawValue: Any?, fieldName: String) throws -> [[String: Any]] {
        guard let rawValue else {
            return []
        }

        guard let array = rawValue as? [Any] else {
            throw LastPodcastError.malformedSnapshotData("Field '\(fieldName)' should be an array.")
        }

        return array.compactMap { $0 as? [String: Any] }
    }

    private func idArray(from rawValue: Any?, fieldName: String) throws -> [Int64] {
        guard let rawValue else {
            return []
        }

        guard let array = rawValue as? [Any] else {
            throw LastPodcastError.malformedSnapshotData("Field '\(fieldName)' should be an array.")
        }

        return try array.map { value in
            if let int64 = value as? Int64 {
                return int64
            }
            if let int = value as? Int {
                return Int64(int)
            }
            if let number = value as? NSNumber {
                return number.int64Value
            }
            throw LastPodcastError.malformedSnapshotData("Field '\(fieldName)' contains a non-numeric identifier.")
        }
    }

    private func stringValue(for key: String, in dictionary: [String: Any]) throws -> String {
        guard let value = dictionary[key] as? String else {
            throw LastPodcastError.malformedSnapshotData("Missing string field '\(key)'.")
        }
        return value
    }

    private func int64Value(for key: String, in dictionary: [String: Any]) throws -> Int64 {
        guard let value = dictionary[key] else {
            throw LastPodcastError.malformedSnapshotData("Missing numeric field '\(key)'.")
        }

        if let int64 = value as? Int64 {
            return int64
        }
        if let int = value as? Int {
            return Int64(int)
        }
        if let number = value as? NSNumber {
            return number.int64Value
        }

        throw LastPodcastError.malformedSnapshotData("Field '\(key)' is not numeric.")
    }

    private func doubleValue(for key: String, in dictionary: [String: Any]) throws -> Double {
        guard let value = dictionary[key] else {
            throw LastPodcastError.malformedSnapshotData("Missing numeric field '\(key)'.")
        }

        if let double = value as? Double {
            return double
        }
        if let int = value as? Int {
            return Double(int)
        }
        if let number = value as? NSNumber {
            return number.doubleValue
        }

        throw LastPodcastError.malformedSnapshotData("Field '\(key)' is not numeric.")
    }
}
