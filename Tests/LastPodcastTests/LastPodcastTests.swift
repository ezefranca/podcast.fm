import Foundation
import SQLite3
import Testing
@testable import LastPodcast

@Test
func parsesWidgetSnapshotIntoNormalizedModels() throws {
    let json = """
    {
      "episodes": [
        1576222523352956,
        {
          "duration": 0,
          "id": 1576222523352956,
          "lastPlayedFromProvider": "F1467971",
          "podcastID": 1467971,
          "progress": 15,
          "publishedTime": 1775145600,
          "title": "Finding the Top Topic with Topaasia®"
        },
        625666951970287,
        {
          "duration": 0,
          "id": 625666951970287,
          "lastPlayedFromProvider": "F582697",
          "podcastID": 582697,
          "progress": 0,
          "publishedTime": 1776075972,
          "title": "OpenAI’s Everything App Trap"
        }
      ],
      "isPlaying": false,
      "newAndRecentEpisodeIDs": [625666951970287],
      "newEpisodeIDs": [625666951970287],
      "podcasts": [
        582697,
        {
          "id": 582697,
          "isUploads": false,
          "providerIdentifier": "F582697",
          "title": "AppStories"
        },
        1467971,
        {
          "id": 1467971,
          "isUploads": false,
          "providerIdentifier": "F1467971",
          "title": "The Serious Games Podcast"
        }
      ],
      "recentEpisodeIDs": []
    }
    """

    let fixtureDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: fixtureDirectory, withIntermediateDirectories: true)

    defer {
        try? FileManager.default.removeItem(at: fixtureDirectory)
    }

    let paths = OvercastResolvedPaths(
        inspection: AppBundleInspection(
            requestedAppURL: URL(fileURLWithPath: "/Applications/Overcast.app"),
            resolvedBundleURL: URL(fileURLWithPath: "/Applications/Overcast.app/Wrapper/Overcast.app"),
            bundleIdentifier: "fm.overcast.overcast",
            shortVersion: "2026.4",
            buildVersion: "1153"
        ),
        dataRootURL: fixtureDirectory,
        widgetURL: fixtureDirectory.appendingPathComponent("widget.json")
    )

    let snapshot = try OvercastSnapshotParser(
        episodeURLResolver: StubOvercastEpisodeURLResolver(urlsByID: [
            1576222523352956: "https://overcast.fm/+example-two",
            625666951970287: "https://overcast.fm/+example-one",
        ])
    ).parse(data: Data(json.utf8), resolvedPaths: paths)

    #expect(snapshot.summary.podcastCount == 2)
    #expect(snapshot.summary.episodeCount == 2)
    #expect(snapshot.summary.inProgressEpisodeCount == 1)
    #expect(snapshot.collections.newEpisodeIds == [625666951970287])
    #expect(snapshot.episodes.first?.podcastTitle == "AppStories")
    #expect(snapshot.episodes.first?.episodeURL == "https://overcast.fm/+example-one")
    #expect(snapshot.dataSource.rootPath == PathRedactor.redact(url: fixtureDirectory))
}

@Test
func resolvesWrappedOvercastBundle() throws {
    let tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    let outerBundle = tempDirectory.appendingPathComponent("Overcast.app", isDirectory: true)
    let wrappedBundle = outerBundle
        .appendingPathComponent("Wrapper", isDirectory: true)
        .appendingPathComponent("Overcast.app", isDirectory: true)

    try FileManager.default.createDirectory(at: wrappedBundle, withIntermediateDirectories: true)

    defer {
        try? FileManager.default.removeItem(at: tempDirectory)
    }

    let plist: [String: Any] = [
        "CFBundleIdentifier": "fm.overcast.overcast",
        "CFBundleShortVersionString": "2026.4",
        "CFBundleVersion": "1153",
    ]
    let plistData = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
    let infoPlistURL = wrappedBundle.appendingPathComponent("Info.plist", isDirectory: false)
    try plistData.write(to: infoPlistURL)
    let widgetURL = tempDirectory.appendingPathComponent("widget.json")
    try Data("{}".utf8).write(to: widgetURL)

    let locator = OvercastLocator(fileManager: .default)
    let paths = try locator.resolve(configuration: SourceConfiguration(appPath: outerBundle.path, dataRootPath: tempDirectory.path))

    #expect(paths.inspection.resolvedBundleURL.path == wrappedBundle.path)
    #expect(paths.inspection.bundleIdentifier == "fm.overcast.overcast")
    #expect(paths.widgetURL.path == widgetURL.path)
}

@Test
func redactsHomePathsInMetadata() {
    let home = FileManager.default.homeDirectoryForCurrentUser
    let path = home.appendingPathComponent("Library/Group Containers/example").path
    #expect(PathRedactor.redact(path) == "~/Library/Group Containers/example")
}

@Test
func buildsApplePodcastsSnapshotFromSQLiteStore() throws {
    let tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    let groupContainer = tempDirectory.appendingPathComponent("243LU875E5.groups.com.apple.podcasts", isDirectory: true)
    let documentsDirectory = groupContainer.appendingPathComponent("Documents", isDirectory: true)
    let preferencesDirectory = groupContainer.appendingPathComponent("Library/Preferences", isDirectory: true)
    let databaseURL = documentsDirectory.appendingPathComponent("MTLibrary.sqlite")
    let preferencesURL = preferencesDirectory.appendingPathComponent("243LU875E5.groups.com.apple.podcasts.plist")

    let appBundle = tempDirectory.appendingPathComponent("Podcasts.app", isDirectory: true)
    let contentsDirectory = appBundle.appendingPathComponent("Contents", isDirectory: true)
    let infoPlistURL = contentsDirectory.appendingPathComponent("Info.plist")

    try FileManager.default.createDirectory(at: documentsDirectory, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: preferencesDirectory, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: contentsDirectory, withIntermediateDirectories: true)

    defer {
        try? FileManager.default.removeItem(at: tempDirectory)
    }

    let plist: [String: Any] = [
        "CFBundleIdentifier": "com.apple.podcasts",
        "CFBundleShortVersionString": "1.1.0",
        "CFBundleVersion": "4025.340.2",
    ]
    try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0).write(to: infoPlistURL)

    var database: OpaquePointer?
    sqlite3_open(databaseURL.path, &database)
    defer { sqlite3_close(database) }

    try execSQL(database, """
    CREATE TABLE ZMTPODCAST (
      Z_PK INTEGER PRIMARY KEY,
      ZSTORECOLLECTIONID INTEGER,
      ZUUID TEXT,
      ZTITLE TEXT,
      ZSUBSCRIBED INTEGER
    );
    """)
    try execSQL(database, """
    CREATE TABLE ZMTEPISODE (
      Z_PK INTEGER PRIMARY KEY,
      ZSTORETRACKID INTEGER,
      ZPERSISTENTID INTEGER,
      ZPODCAST INTEGER,
      ZTITLE TEXT,
      ZPLAYHEAD REAL,
      ZDURATION REAL,
      ZPUBDATE REAL,
      ZLASTDATEPLAYED REAL,
      ZISNEW INTEGER,
      ZWEBPAGEURL TEXT,
      ZENCLOSUREURL TEXT,
      ZASSETURL TEXT
    );
    """)
    try execSQL(database, """
    INSERT INTO ZMTPODCAST (Z_PK, ZSTORECOLLECTIONID, ZUUID, ZTITLE, ZSUBSCRIBED)
    VALUES (1, 1001, 'podcast-uuid', 'Apple Podcast Show', 1);
    """)
    try execSQL(database, """
    INSERT INTO ZMTEPISODE (Z_PK, ZSTORETRACKID, ZPERSISTENTID, ZPODCAST, ZTITLE, ZPLAYHEAD, ZDURATION, ZPUBDATE, ZLASTDATEPLAYED, ZISNEW, ZWEBPAGEURL, ZENCLOSUREURL, ZASSETURL)
    VALUES (10, 2002, 0, 1, 'Episode Title', 30.0, 120.0, 797774880.0, 797775000.0, 1, 'https://example.com/episode', 'https://example.com/audio.mp3', NULL);
    """)

    let nowPlayingJSON = #"{"isPlaying":true}"#.data(using: .utf8)!
    let preferences: [String: Any] = ["widgetNowPlayingInfo": nowPlayingJSON]
    try PropertyListSerialization.data(fromPropertyList: preferences, format: .binary, options: 0).write(to: preferencesURL)

    let paths = ApplePodcastsResolvedPaths(
        inspection: AppBundleInspection(
            requestedAppURL: appBundle,
            resolvedBundleURL: appBundle,
            bundleIdentifier: "com.apple.podcasts",
            shortVersion: "1.1.0",
            buildVersion: "4025.340.2"
        ),
        dataRootURL: groupContainer,
        libraryURL: databaseURL,
        preferencesURL: preferencesURL
    )

    let snapshot = try ApplePodcastsSnapshotBuilder().build(resolvedPaths: paths)

    #expect(snapshot.player.id == "apple-podcasts")
    #expect(snapshot.isPlaying)
    #expect(snapshot.podcasts.count == 1)
    #expect(snapshot.episodes.count == 1)
    #expect(snapshot.episodes[0].episodeURL == "https://podcasts.apple.com/podcast/id1001?i=2002")
    #expect(snapshot.episodes[0].audioURL == "https://example.com/audio.mp3")
    #expect(snapshot.episodes[0].playbackProgressPercent == 25.0)
}

@Test
func extractsOvercastShareURLFromEpisodeCardHTML() {
    let html = #"<div data-share-url="https://overcast.fm/+IL69Un3lI"></div>"#
    #expect(OvercastEpisodeURLResolver.extractShareURL(from: html) == "https://overcast.fm/+IL69Un3lI")
}

private func execSQL(_ database: OpaquePointer?, _ sql: String) throws {
    var errorMessage: UnsafeMutablePointer<Int8>?
    let result = sqlite3_exec(database, sql, nil, nil, &errorMessage)
    guard result == SQLITE_OK else {
        let message = errorMessage.map { String(cString: $0) } ?? "unknown error"
        sqlite3_free(errorMessage)
        throw LastPodcastError.sqliteReadFailed(message)
    }
}

private struct StubOvercastEpisodeURLResolver: OvercastEpisodeURLResolving {
    let urlsByID: [Int64: String]

    func publicEpisodeURL(for episodeID: Int64) -> String {
        urlsByID[episodeID] ?? "https://overcast.fm/podcasts/episode_card/\(episodeID)?t=0"
    }
}
