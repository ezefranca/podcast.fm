import Foundation

struct OvercastProvider: PlayerProvider {
    static let playerDescriptor = PlayerDescriptor(
        id: "overcast",
        displayName: "Overcast",
        defaultAppPath: "/Applications/Overcast.app"
    )

    var descriptor: PlayerDescriptor { Self.playerDescriptor }

    private let fileManager: FileManager
    private let episodeURLResolver: any OvercastEpisodeURLResolving

    init(
        fileManager: FileManager = .default,
        episodeURLResolver: any OvercastEpisodeURLResolving = OvercastEpisodeURLResolver()
    ) {
        self.fileManager = fileManager
        self.episodeURLResolver = episodeURLResolver
    }

    func loadSnapshot(configuration: SourceConfiguration) throws -> PlayerSnapshot {
        let paths = try OvercastLocator(fileManager: fileManager).resolve(configuration: configuration)
        let data = try Data(contentsOf: paths.widgetURL)
        return try OvercastSnapshotParser(
            fileManager: fileManager,
            episodeURLResolver: episodeURLResolver
        ).parse(data: data, resolvedPaths: paths)
    }
}
