import Foundation

enum SnapshotMetadataFactory {
    static func appMetadata(from inspection: AppBundleInspection, fileManager: FileManager = .default) -> AppMetadata {
        AppMetadata(
            requestedPath: PathRedactor.redact(url: inspection.requestedAppURL, fileManager: fileManager),
            resolvedBundlePath: PathRedactor.redact(url: inspection.resolvedBundleURL, fileManager: fileManager),
            bundleIdentifier: inspection.bundleIdentifier,
            shortVersion: inspection.shortVersion,
            buildVersion: inspection.buildVersion
        )
    }

    static func dataSourceInfo(
        rootURL: URL,
        rootKind: String,
        snapshotURL: URL,
        snapshotKind: String,
        fileManager: FileManager = .default
    ) -> DataSourceInfo {
        DataSourceInfo(
            rootPath: PathRedactor.redact(url: rootURL, fileManager: fileManager),
            rootKind: rootKind,
            snapshotPath: PathRedactor.redact(url: snapshotURL, fileManager: fileManager),
            snapshotKind: snapshotKind
        )
    }
}
