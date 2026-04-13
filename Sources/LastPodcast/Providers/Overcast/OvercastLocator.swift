import Foundation

struct OvercastResolvedPaths: Sendable {
    let inspection: AppBundleInspection
    let dataRootURL: URL
    let widgetURL: URL
}

struct OvercastLocator {
    private let fileManager: FileManager
    private let bundleInspector: AppBundleInspector

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
        self.bundleInspector = AppBundleInspector(fileManager: fileManager)
    }

    func resolve(configuration: SourceConfiguration) throws -> OvercastResolvedPaths {
        let inspection = try bundleInspector.inspect(
            requestedAppPath: configuration.appPath,
            defaultAppPath: OvercastProvider.playerDescriptor.defaultAppPath,
            candidateBundleURLs: Self.candidateBundleURLs(for:)
        )
        let dataRootURL = try resolveDataRoot(bundleIdentifier: inspection.bundleIdentifier, overridePath: configuration.dataRootPath)
        let widgetURL = dataRootURL.appendingPathComponent("widget.json", isDirectory: false)

        guard fileManager.fileExists(atPath: widgetURL.path) else {
            throw LastPodcastError.missingSnapshotData(widgetURL.path)
        }

        return OvercastResolvedPaths(
            inspection: inspection,
            dataRootURL: dataRootURL,
            widgetURL: widgetURL
        )
    }

    private func resolveDataRoot(bundleIdentifier: String, overridePath: String?) throws -> URL {
        let dataRootURL: URL
        if let overridePath {
            dataRootURL = PathUtilities.fileURL(from: overridePath)
        } else {
            dataRootURL = fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent("Library", isDirectory: true)
                .appendingPathComponent("Group Containers", isDirectory: true)
                .appendingPathComponent("group.\(bundleIdentifier)", isDirectory: true)
        }

        guard fileManager.fileExists(atPath: dataRootURL.path) else {
            throw LastPodcastError.missingDataRoot(dataRootURL.path)
        }

        return dataRootURL
    }

    private static func candidateBundleURLs(for requestedAppURL: URL) -> [URL] {
        [
            requestedAppURL,
            requestedAppURL.appendingPathComponent("WrappedBundle", isDirectory: true),
            requestedAppURL
                .appendingPathComponent("Wrapper", isDirectory: true)
                .appendingPathComponent("Overcast.app", isDirectory: true),
        ]
    }
}
