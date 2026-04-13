import Foundation

struct ApplePodcastsProvider: PlayerProvider {
    static let playerDescriptor = PlayerDescriptor(
        id: "apple-podcasts",
        displayName: "Apple Podcasts",
        defaultAppPath: "/System/Applications/Podcasts.app"
    )

    var descriptor: PlayerDescriptor { Self.playerDescriptor }

    private let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    func loadSnapshot(configuration: SourceConfiguration) throws -> PlayerSnapshot {
        let paths = try ApplePodcastsLocator(fileManager: fileManager).resolve(configuration: configuration)
        return try ApplePodcastsSnapshotBuilder(fileManager: fileManager).build(resolvedPaths: paths)
    }
}
