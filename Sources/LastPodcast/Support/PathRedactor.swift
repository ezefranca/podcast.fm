import Foundation

public enum PathRedactor {
    public static func redact(_ path: String, fileManager: FileManager = .default) -> String {
        let standardizedPath = PathUtilities.fileURL(from: path).path
        let homePath = fileManager.homeDirectoryForCurrentUser.standardizedFileURL.path

        if standardizedPath == homePath {
            return "~"
        }

        if standardizedPath.hasPrefix(homePath + "/") {
            return "~" + standardizedPath.dropFirst(homePath.count)
        }

        let username = fileManager.homeDirectoryForCurrentUser.lastPathComponent
        let userPrefix = "/Users/\(username)/"
        if standardizedPath.contains(userPrefix) {
            return standardizedPath.replacingOccurrences(of: userPrefix, with: "/Users/<redacted>/")
        }

        return standardizedPath
    }

    public static func redact(url: URL, fileManager: FileManager = .default) -> String {
        redact(url.path, fileManager: fileManager)
    }
}
