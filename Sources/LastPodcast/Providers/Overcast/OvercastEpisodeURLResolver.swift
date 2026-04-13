import Foundation

protocol OvercastEpisodeURLResolving {
    func publicEpisodeURL(for episodeID: Int64) -> String
}

struct OvercastEpisodeURLResolver: OvercastEpisodeURLResolving {
    private let fetcher: HTTPTextFetcher

    init(fetcher: HTTPTextFetcher = HTTPTextFetcher()) {
        self.fetcher = fetcher
    }

    func publicEpisodeURL(for episodeID: Int64) -> String {
        let fallbackURL = Self.episodeCardURL(for: episodeID).absoluteString

        do {
            let html = try fetcher.fetchString(from: Self.episodeCardURL(for: episodeID))
            return Self.extractShareURL(from: html) ?? fallbackURL
        } catch {
            return fallbackURL
        }
    }

    static func episodeCardURL(for episodeID: Int64) -> URL {
        URL(string: "https://overcast.fm/podcasts/episode_card/\(episodeID)?t=0")!
    }

    static func extractShareURL(from html: String) -> String? {
        let pattern = #"data-share-url=\"(https://overcast\.fm/\+[A-Za-z0-9_-]+(?:/[0-9:]+)?)\""#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return nil
        }

        let range = NSRange(html.startIndex..<html.endIndex, in: html)
        guard let match = regex.firstMatch(in: html, range: range),
              let urlRange = Range(match.range(at: 1), in: html) else {
            return nil
        }

        return String(html[urlRange])
    }
}
