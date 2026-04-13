import Foundation
import LastPodcast

enum CLIParser {
    static func parse(arguments: [String]) throws -> CLIConfiguration {
        var command: CommandKind = .summary
        var playerID = "overcast"
        var outputFormat: OutputFormat = .text
        var appPath: String?
        var dataRootPath: String?
        var outputDestination: OutputDestination = .standardOutput
        var episodeSelection: EpisodeSelection = .all
        var limit: Int?
        var showHelp = false
        var commandWasExplicit = false

        var index = 0
        while index < arguments.count {
            let argument = arguments[index]

            switch argument {
            case "--help", "-h":
                showHelp = true
                index += 1
            case "--app":
                index += 1
                guard index < arguments.count else { throw LastPodcastError.missingValue(option: "--app") }
                appPath = arguments[index]
                index += 1
            case "--player":
                index += 1
                guard index < arguments.count else { throw LastPodcastError.missingValue(option: "--player") }
                playerID = arguments[index]
                index += 1
            case "--data-root", "--group-container":
                index += 1
                guard index < arguments.count else { throw LastPodcastError.missingValue(option: argument) }
                dataRootPath = arguments[index]
                index += 1
            case "--format":
                index += 1
                guard index < arguments.count else { throw LastPodcastError.missingValue(option: "--format") }
                guard let parsedFormat = OutputFormat(rawValue: arguments[index]) else {
                    throw LastPodcastError.invalidValue(
                        option: "--format",
                        value: arguments[index],
                        expected: OutputFormat.allCases.map(\.rawValue)
                    )
                }
                outputFormat = parsedFormat
                index += 1
            case "--list":
                index += 1
                guard index < arguments.count else { throw LastPodcastError.missingValue(option: "--list") }
                guard let parsedSelection = EpisodeSelection(rawValue: arguments[index]) else {
                    throw LastPodcastError.invalidValue(
                        option: "--list",
                        value: arguments[index],
                        expected: EpisodeSelection.allCases.map(\.rawValue)
                    )
                }
                episodeSelection = parsedSelection
                index += 1
            case "--limit":
                index += 1
                guard index < arguments.count else { throw LastPodcastError.missingValue(option: "--limit") }
                guard let parsedLimit = Int(arguments[index]), parsedLimit > 0 else {
                    throw LastPodcastError.invalidLimit(arguments[index])
                }
                limit = parsedLimit
                index += 1
            case "--output", "-o":
                index += 1
                guard index < arguments.count else { throw LastPodcastError.missingValue(option: "--output") }
                outputDestination = .file(path: arguments[index])
                index += 1
            default:
                if !commandWasExplicit, let parsedCommand = CommandKind(rawValue: argument) {
                    command = parsedCommand
                    commandWasExplicit = true
                    index += 1
                    if command != .episodes {
                        episodeSelection = .all
                        limit = nil
                    }
                } else {
                    throw LastPodcastError.unknownCommand(argument)
                }
            }
        }

        return CLIConfiguration(
            command: command,
            playerID: playerID,
            outputFormat: outputFormat,
            appPath: appPath,
            dataRootPath: dataRootPath,
            outputDestination: outputDestination,
            episodeSelection: episodeSelection,
            limit: limit,
            showHelp: showHelp
        )
    }

    static var helpText: String {
        """
        last-podcast

        Read local podcast-player data and emit a privacy-safe snapshot as text or JSON.

        Usage:
          last-podcast [summary] [--player ID] [--app PATH] [--data-root PATH] [--format text|json] [--output PATH]
          last-podcast podcasts [--player ID] [--app PATH] [--data-root PATH] [--format text|json] [--output PATH]
          last-podcast episodes [--player ID] [--app PATH] [--data-root PATH] [--list all|new|recent|new-and-recent|in-progress] [--limit N] [--format text|json] [--output PATH]
          last-podcast locate [--player ID] [--app PATH] [--data-root PATH] [--format text|json] [--output PATH]
          last-podcast players [--format text|json] [--output PATH]
          last-podcast raw [--player ID] [--app PATH] [--data-root PATH] [--format json] [--output PATH]

        Options:
          --player ID             Podcast player provider. Default: overcast
          --app PATH              Override the player install path.
          --data-root PATH        Override the inferred player data root.
          --group-container PATH  Alias for --data-root, kept for Overcast compatibility.
          --format FORMAT         Output format: text or json. Default: text
          --list SELECTION        Episode selection for the episodes command. Default: all
          --limit N               Maximum number of episodes to print for the episodes command.
          --output, -o PATH       Write output to a file instead of stdout.
          --help, -h              Show this help.

        Examples:
          last-podcast players
          last-podcast --player overcast --format json
          last-podcast --player apple-podcasts --format json
          last-podcast episodes --player apple-podcasts --list recent --limit 10 --format text
          last-podcast raw --player overcast --format json --output ~/Library/Mobile\\ Documents/com~apple~CloudDocs/last-podcast.json
        """
    }
}
