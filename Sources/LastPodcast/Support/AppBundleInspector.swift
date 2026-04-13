import Foundation

struct AppBundleInspection: Sendable {
    let requestedAppURL: URL
    let resolvedBundleURL: URL
    let bundleIdentifier: String
    let shortVersion: String?
    let buildVersion: String?
}

struct AppBundleInspector {
    private let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    func inspect(
        requestedAppPath: String?,
        defaultAppPath: String,
        candidateBundleURLs: (URL) -> [URL]
    ) throws -> AppBundleInspection {
        let requestedAppURL = PathUtilities.fileURL(from: requestedAppPath ?? defaultAppPath)

        guard fileManager.fileExists(atPath: requestedAppURL.path) else {
            throw LastPodcastError.appNotFound(requestedAppURL.path)
        }

        let bundleInfo = try bundleInfo(
            requestedAppURL: requestedAppURL,
            candidateBundleURLs: candidateBundleURLs(requestedAppURL)
        )

        return AppBundleInspection(
            requestedAppURL: requestedAppURL,
            resolvedBundleURL: bundleInfo.bundleURL,
            bundleIdentifier: bundleInfo.bundleIdentifier,
            shortVersion: bundleInfo.shortVersion,
            buildVersion: bundleInfo.buildVersion
        )
    }

    private func bundleInfo(requestedAppURL: URL, candidateBundleURLs: [URL]) throws -> BundleInfo {
        for candidateURL in candidateBundleURLs.uniquePreservingOrder() {
            guard let infoPlistURL = infoPlistURL(for: candidateURL) else {
                continue
            }

            let data = try Data(contentsOf: infoPlistURL)
            let propertyList = try PropertyListSerialization.propertyList(from: data, format: nil)
            guard let info = propertyList as? [String: Any],
                  let bundleIdentifier = info["CFBundleIdentifier"] as? String else {
                continue
            }

            return BundleInfo(
                bundleURL: candidateURL.standardizedFileURL,
                bundleIdentifier: bundleIdentifier,
                shortVersion: info["CFBundleShortVersionString"] as? String,
                buildVersion: info["CFBundleVersion"] as? String
            )
        }

        throw LastPodcastError.invalidAppBundle(requestedAppURL.path)
    }

    private func infoPlistURL(for bundleURL: URL) -> URL? {
        let direct = bundleURL.appendingPathComponent("Info.plist", isDirectory: false)
        if fileManager.fileExists(atPath: direct.path) {
            return direct
        }

        let contents = bundleURL
            .appendingPathComponent("Contents", isDirectory: true)
            .appendingPathComponent("Info.plist", isDirectory: false)
        if fileManager.fileExists(atPath: contents.path) {
            return contents
        }

        return nil
    }
}

private struct BundleInfo {
    let bundleURL: URL
    let bundleIdentifier: String
    let shortVersion: String?
    let buildVersion: String?
}
