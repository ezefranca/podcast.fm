import Foundation

struct ApplePodcastsResolvedPaths: Sendable {
    let inspection: AppBundleInspection
    let dataRootURL: URL
    let libraryURL: URL
    let preferencesURL: URL
}

struct ApplePodcastsLocator {
    private let fileManager: FileManager
    private let bundleInspector: AppBundleInspector

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
        self.bundleInspector = AppBundleInspector(fileManager: fileManager)
    }

    func resolve(configuration: SourceConfiguration) throws -> ApplePodcastsResolvedPaths {
        let inspection = try bundleInspector.inspect(
            requestedAppPath: configuration.appPath,
            defaultAppPath: ApplePodcastsProvider.playerDescriptor.defaultAppPath,
            candidateBundleURLs: { [$0] }
        )
        let dataRootURL = try resolveDataRoot(overridePath: configuration.dataRootPath)
        let libraryURL = dataRootURL
            .appendingPathComponent("Documents", isDirectory: true)
            .appendingPathComponent("MTLibrary.sqlite", isDirectory: false)
        let preferencesURL = dataRootURL
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Preferences", isDirectory: true)
            .appendingPathComponent("\(dataRootURL.lastPathComponent).plist", isDirectory: false)

        guard fileManager.fileExists(atPath: libraryURL.path) else {
            throw LastPodcastError.missingSnapshotData(libraryURL.path)
        }

        return ApplePodcastsResolvedPaths(
            inspection: inspection,
            dataRootURL: dataRootURL,
            libraryURL: libraryURL,
            preferencesURL: preferencesURL
        )
    }

    private func resolveDataRoot(overridePath: String?) throws -> URL {
        if let overridePath {
            let dataRootURL = PathUtilities.fileURL(from: overridePath)
            guard fileManager.fileExists(atPath: dataRootURL.path) else {
                throw LastPodcastError.missingDataRoot(dataRootURL.path)
            }
            return dataRootURL
        }

        let groupContainersURL = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Group Containers", isDirectory: true)

        let candidates = try fileManager.contentsOfDirectory(
            at: groupContainersURL,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )
        .filter { url in
            let name = url.lastPathComponent
            return name.hasSuffix(".groups.com.apple.podcasts") || name == "group.com.apple.podcasts"
        }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }

        guard let dataRootURL = candidates.first else {
            throw LastPodcastError.missingDataRoot(groupContainersURL.appendingPathComponent("*groups.com.apple.podcasts").path)
        }

        return dataRootURL
    }
}
