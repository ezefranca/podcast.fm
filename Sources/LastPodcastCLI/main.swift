import Foundation
import LastPodcast

do {
    let configuration = try CLIParser.parse(arguments: Array(CommandLine.arguments.dropFirst()))

    if configuration.showHelp {
        try OutputWriter().write(CLIParser.helpText, to: configuration.outputDestination)
        exit(EXIT_SUCCESS)
    }

    let registry = PlayerRegistry()
    let rendered: String

    if configuration.command == .players {
        rendered = try LastPodcastRenderer.renderPlayers(
            registry.availablePlayers(),
            format: configuration.outputFormat
        )
    } else {
        let snapshot = try registry.loadSnapshot(
            playerID: configuration.playerID,
            configuration: SourceConfiguration(
                appPath: configuration.appPath,
                dataRootPath: configuration.dataRootPath
            )
        )
        rendered = try LastPodcastRenderer.render(
            snapshot: snapshot,
            options: RenderOptions(
                command: configuration.command,
                format: configuration.outputFormat,
                episodeSelection: configuration.episodeSelection,
                limit: configuration.limit
            )
        )
    }

    try OutputWriter().write(rendered, to: configuration.outputDestination)
    exit(EXIT_SUCCESS)
} catch {
    fputs("error: \(error.localizedDescription)\n", stderr)
    exit(EXIT_FAILURE)
}
