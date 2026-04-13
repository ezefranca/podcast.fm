import Foundation

public enum OutputDestination: Sendable {
    case standardOutput
    case file(path: String)
}

public struct OutputWriter {
    private let fileManager: FileManager

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    public func write(_ content: String, to destination: OutputDestination) throws {
        switch destination {
        case .standardOutput:
            print(content)
        case let .file(path):
            let fileURL = PathUtilities.fileURL(from: path)
            let directoryURL = fileURL.deletingLastPathComponent()

            try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true, attributes: nil)
            do {
                try Data(content.utf8).write(to: fileURL, options: .atomic)
            } catch {
                throw LastPodcastError.outputWriteFailed(fileURL.path)
            }
        }
    }
}
