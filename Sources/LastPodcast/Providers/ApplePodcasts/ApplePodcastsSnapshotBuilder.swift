import Foundation

struct ApplePodcastsSnapshotBuilder {
    private let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    func build(resolvedPaths: ApplePodcastsResolvedPaths) throws -> PlayerSnapshot {
        let database = try SQLiteReadOnlyDatabase(path: resolvedPaths.libraryURL.path)
        let podcasts = try loadPodcasts(database: database)
        let episodeRecords = try loadEpisodes(database: database).sorted { compareEpisodes(lhs: $0.episode, rhs: $1.episode) }
        let episodes = episodeRecords.map(\.episode)
        let podcastCounts = Dictionary(episodes.map { ($0.podcastId, 1) }, uniquingKeysWith: +)
        let normalizedPodcasts = podcasts.map { podcast in
            Podcast(
                id: podcast.id,
                providerIdentifier: podcast.providerIdentifier,
                title: podcast.title,
                isUploads: podcast.isUploads,
                episodeCount: podcastCounts[podcast.id, default: 0]
            )
        }

        let newEpisodeIds = episodeRecords.filter(\.isNew).map(\.episode.id)
        let recentEpisodeIds = episodes
            .filter { $0.lastPlayedAt != nil }
            .sorted { ($0.lastPlayedAt ?? .distantPast) > ($1.lastPlayedAt ?? .distantPast) }
            .map(\.id)
            .prefix(20)
        let newAndRecentEpisodeIds = Array((newEpisodeIds + recentEpisodeIds).uniquePreservingOrder())
        let inProgressEpisodeIds = episodes.filter(\.isInProgress).map(\.id)

        let collections = EpisodeCollections(
            newEpisodeIds: newEpisodeIds,
            recentEpisodeIds: Array(recentEpisodeIds),
            newAndRecentEpisodeIds: newAndRecentEpisodeIds,
            inProgressEpisodeIds: inProgressEpisodeIds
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
            player: ApplePodcastsProvider.playerDescriptor,
            app: SnapshotMetadataFactory.appMetadata(from: resolvedPaths.inspection, fileManager: fileManager),
            dataSource: SnapshotMetadataFactory.dataSourceInfo(
                rootURL: resolvedPaths.dataRootURL,
                rootKind: "group-container",
                snapshotURL: resolvedPaths.libraryURL,
                snapshotKind: "sqlite",
                fileManager: fileManager
            ),
            isPlaying: readNowPlayingState(from: resolvedPaths.preferencesURL),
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

    private func loadPodcasts(database: SQLiteReadOnlyDatabase) throws -> [Podcast] {
        let sql = """
        SELECT
          COALESCE(NULLIF(ZSTORECOLLECTIONID, 0), Z_PK),
          ZUUID,
          ZTITLE
        FROM ZMTPODCAST
        WHERE ZSUBSCRIBED = 1
        ORDER BY ZTITLE COLLATE NOCASE
        """

        let statement = try database.prepare(sql)
        var podcasts = [Podcast]()
        try statement.forEachRow { row in
            guard let id = row.int64(at: PodcastColumn.stableID.rawValue),
                  let title = row.string(at: PodcastColumn.title.rawValue).nilIfEmpty else {
                return
            }

            podcasts.append(
                Podcast(
                    id: id,
                    providerIdentifier: row.string(at: PodcastColumn.uuid.rawValue).nilIfEmpty,
                    title: title,
                    isUploads: false,
                    episodeCount: 0
                )
            )
        }
        return podcasts
    }

    private func loadEpisodes(database: SQLiteReadOnlyDatabase) throws -> [AppleEpisodeRecord] {
        let podcastColumns = try database.columnNames(in: "ZMTPODCAST")
        let podcastStoreCleanURLSelect = podcastColumns.contains("ZSTORECLEANURL") ? "p.ZSTORECLEANURL" : "NULL"
        let podcastStoreShortURLSelect = podcastColumns.contains("ZSTORESHORTURL") ? "p.ZSTORESHORTURL" : "NULL"

        let sql = """
        SELECT
          COALESCE(NULLIF(e.ZSTORETRACKID, 0), NULLIF(e.ZPERSISTENTID, 0), e.Z_PK),
          NULLIF(e.ZSTORETRACKID, 0),
          COALESCE(NULLIF(p.ZSTORECOLLECTIONID, 0), p.Z_PK),
          p.ZTITLE,
          p.ZUUID,
          \(podcastStoreCleanURLSelect),
          \(podcastStoreShortURLSelect),
          e.ZTITLE,
          e.ZPLAYHEAD,
          e.ZDURATION,
          e.ZPUBDATE,
          e.ZLASTDATEPLAYED,
          e.ZISNEW,
          e.ZWEBPAGEURL,
          e.ZENCLOSUREURL,
          e.ZASSETURL
        FROM ZMTEPISODE e
        INNER JOIN ZMTPODCAST p ON e.ZPODCAST = p.Z_PK
        WHERE p.ZSUBSCRIBED = 1
        ORDER BY COALESCE(e.ZPUBDATE, 0) DESC, e.Z_PK DESC
        """

        let statement = try database.prepare(sql)
        var episodes = [AppleEpisodeRecord]()

        try statement.forEachRow { row in
            guard let id = row.int64(at: EpisodeColumn.id.rawValue),
                  let podcastId = row.int64(at: EpisodeColumn.podcastId.rawValue),
                  let title = row.string(at: EpisodeColumn.title.rawValue).nilIfEmpty else {
                return
            }

            let storeTrackID = row.int64(at: EpisodeColumn.storeTrackID.rawValue)
            let playbackPositionSeconds = row.double(at: EpisodeColumn.playbackPositionSeconds.rawValue).flatMap { $0 > 0 ? $0 : nil }
            let durationSeconds = row.double(at: EpisodeColumn.durationSeconds.rawValue).flatMap { $0 > 0 ? $0 : nil }
            let playbackProgressPercent: Double?
            if let playbackPositionSeconds, let durationSeconds, durationSeconds > 0 {
                playbackProgressPercent = (playbackPositionSeconds / durationSeconds) * 100
            } else {
                playbackProgressPercent = nil
            }

            let podcastStoreURL =
                row.string(at: EpisodeColumn.podcastStoreCleanURL.rawValue).nilIfEmpty ??
                row.string(at: EpisodeColumn.podcastStoreShortURL.rawValue).nilIfEmpty
            let episodeWebpageURL = row.string(at: EpisodeColumn.webpageURL.rawValue).nilIfEmpty
            let episode = Episode(
                id: id,
                podcastId: podcastId,
                podcastTitle: row.string(at: EpisodeColumn.podcastTitle.rawValue).nilIfEmpty,
                providerIdentifier: row.string(at: EpisodeColumn.podcastUUID.rawValue).nilIfEmpty,
                title: title,
                playbackProgressPercent: playbackProgressPercent,
                playbackPositionSeconds: playbackPositionSeconds,
                durationSeconds: durationSeconds,
                publishedAt: row.double(at: EpisodeColumn.publishedAt.rawValue).map(Date.init(timeIntervalSinceReferenceDate:)),
                lastPlayedAt: row.double(at: EpisodeColumn.lastPlayedAt.rawValue).map(Date.init(timeIntervalSinceReferenceDate:)),
                episodeURL:
                    ApplePodcastsURLBuilder.canonicalEpisodeURL(
                        podcastURL: podcastStoreURL,
                        fallbackPodcastID: podcastId,
                        storeTrackID: storeTrackID
                    ) ?? episodeWebpageURL,
                audioURL: row.string(at: EpisodeColumn.enclosureURL.rawValue).nilIfEmpty ?? row.string(at: EpisodeColumn.assetURL.rawValue).nilIfEmpty
            )

            episodes.append(
                AppleEpisodeRecord(
                    episode: episode,
                    isNew: row.int(at: EpisodeColumn.isNew.rawValue) == 1
                )
            )
        }

        return episodes
    }

    private func readNowPlayingState(from preferencesURL: URL) -> Bool {
        guard fileManager.fileExists(atPath: preferencesURL.path),
              let data = try? Data(contentsOf: preferencesURL),
              let propertyList = try? PropertyListSerialization.propertyList(from: data, format: nil),
              let preferences = propertyList as? [String: Any],
              let nowPlayingData = preferences["widgetNowPlayingInfo"] as? Data,
              let jsonObject = try? JSONSerialization.jsonObject(with: nowPlayingData),
              let nowPlaying = jsonObject as? [String: Any] else {
            return false
        }

        return nowPlaying["isPlaying"] as? Bool ?? false
    }
}

private struct AppleEpisodeRecord {
    let episode: Episode
    let isNew: Bool
}

private enum PodcastColumn: Int32 {
    case stableID = 0
    case uuid = 1
    case title = 2
}

private enum EpisodeColumn: Int32 {
    case id = 0
    case storeTrackID = 1
    case podcastId = 2
    case podcastTitle = 3
    case podcastUUID = 4
    case podcastStoreCleanURL = 5
    case podcastStoreShortURL = 6
    case title = 7
    case playbackPositionSeconds = 8
    case durationSeconds = 9
    case publishedAt = 10
    case lastPlayedAt = 11
    case isNew = 12
    case webpageURL = 13
    case enclosureURL = 14
    case assetURL = 15
}
