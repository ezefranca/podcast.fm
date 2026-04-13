import Foundation

struct HTTPTextFetcher {
    func fetchString(from url: URL) throws -> String {
        let data = try Data(contentsOf: url, options: .uncached)
        guard let string = String(data: data, encoding: .utf8) else {
            throw LastPodcastError.malformedSnapshotData("Expected UTF-8 text response from \(url.absoluteString).")
        }
        return string
    }
}
