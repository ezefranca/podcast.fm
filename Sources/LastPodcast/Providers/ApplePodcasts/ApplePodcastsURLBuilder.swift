import Foundation

enum ApplePodcastsURLBuilder {
    static func canonicalEpisodeURL(
        podcastURL: String?,
        fallbackPodcastID: Int64,
        storeTrackID: Int64?
    ) -> String? {
        guard let storeTrackID else {
            return nil
        }

        let baseURL = podcastURL ?? "https://podcasts.apple.com/podcast/id\(fallbackPodcastID)"
        guard var components = URLComponents(string: baseURL) else {
            return nil
        }

        var queryItems = components.queryItems ?? []
        queryItems.removeAll { $0.name == "i" }
        queryItems.append(URLQueryItem(name: "i", value: String(storeTrackID)))
        components.queryItems = queryItems
        return components.url?.absoluteString
    }
}
