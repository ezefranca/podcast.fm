import Foundation

public struct PlayerRegistry {
    private let providers: [String: any PlayerProvider]

    public init(fileManager: FileManager = .default) {
        let providerList: [any PlayerProvider] = [
            OvercastProvider(fileManager: fileManager),
            ApplePodcastsProvider(fileManager: fileManager),
        ]

        self.providers = Dictionary(uniqueKeysWithValues: providerList.map { ($0.descriptor.id, $0) })
    }

    public func availablePlayers() -> [PlayerDescriptor] {
        providers.values.map(\.descriptor).sorted { $0.id < $1.id }
    }

    public func loadSnapshot(playerID: String, configuration: SourceConfiguration = .init()) throws -> PlayerSnapshot {
        guard let provider = providers[playerID] else {
            throw LastPodcastError.unsupportedPlayer(playerID, expected: availablePlayers().map(\.id))
        }

        return try provider.loadSnapshot(configuration: configuration)
    }
}
