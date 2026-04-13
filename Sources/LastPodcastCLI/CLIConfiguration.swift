import Foundation
import LastPodcast

struct CLIConfiguration {
    let command: CommandKind
    let playerID: String
    let outputFormat: OutputFormat
    let appPath: String?
    let dataRootPath: String?
    let outputDestination: OutputDestination
    let episodeSelection: EpisodeSelection
    let limit: Int?
    let showHelp: Bool
}
