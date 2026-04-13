# last-podcast [![CI](https://github.com/ezefranca/podcast.fm/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ezefranca/podcast.fm/actions/workflows/ci.yml)

`last-podcast` is a Swift command line tool for reading local podcast-player data and emitting a normalized snapshot as text or JSON.

The project is structured around isolated providers, shared support utilities, a renderer layer, and a thin CLI entrypoint. The current built-in providers are:

- `overcast`
- `apple-podcasts`

Each snapshot is privacy-safe by default:

- paths under your home directory are redacted to `~`
- JSON output is safe to share without leaking your username
- you can write the snapshot directly into an iCloud Drive or Dropbox-synced folder with `--output`

The normalized episode model currently includes:

- subscribed podcasts
- new, recent, and in-progress episode sets
- provider/app metadata
- redacted data-source paths
- episode page URLs
- audio/enclosure URLs when the player exposes them locally

Provider notes:

- `overcast` reads the shared `widget.json` cache from `group.fm.overcast.overcast`
- `overcast` resolves canonical public episode URLs by using the local episode id and fetching the public `episode_card` page
- `apple-podcasts` reads `MTLibrary.sqlite` from the Podcasts shared group container
- `apple-podcasts` exposes canonical Apple Podcasts episode URLs plus `audioURL` from the local SQLite store

## Build

```bash
xcrun swift build
```

## Usage

```bash
xcrun swift run last-podcast players
xcrun swift run last-podcast --player overcast --format json
xcrun swift run last-podcast --player apple-podcasts --format json
xcrun swift run last-podcast podcasts --player overcast --format text
xcrun swift run last-podcast episodes --player apple-podcasts --list recent --limit 10 --format text
xcrun swift run last-podcast locate --player overcast --app /Applications/Overcast.app
xcrun swift run last-podcast raw --player overcast --format json --output ~/Library/Mobile\ Documents/com~apple~CloudDocs/last-podcast.json
```

## Commands

- `players`: lists implemented player providers
- `summary`: default command, prints a normalized summary
- `podcasts`: lists subscribed podcasts
- `episodes`: lists episodes from one selection set
- `locate`: prints the resolved bundle and data paths
- `raw`: prints the full normalized snapshot as JSON

## Options

- `--player ID`: player provider, defaults to `overcast`
- `--app PATH`: player install path, defaults to the provider’s standard macOS location
- `--data-root PATH`: override the inferred player data root
- `--group-container PATH`: alias for `--data-root`, kept for Overcast compatibility
- `--format text|json`: output format, defaults to `text`
- `--list all|new|recent|new-and-recent|in-progress`: episode selection for `episodes`
- `--limit N`: truncate `episodes` output
- `--output, -o PATH`: write the result to a file instead of stdout

## Running

List players:

```bash
xcrun swift run last-podcast players
```

Get a redacted JSON snapshot from Overcast:

```bash
xcrun swift run last-podcast summary --player overcast --format json
```

Get recent Apple Podcasts episodes with URLs:

```bash
xcrun swift run last-podcast episodes --player apple-podcasts --list recent --format json
```

Write a shareable JSON file into iCloud Drive:

```bash
xcrun swift run last-podcast raw \
  --player apple-podcasts \
  --format json \
  --output ~/Library/Mobile\ Documents/com~apple~CloudDocs/last-podcast.json
```

Write a shareable JSON file into a Dropbox-synced folder:

```bash
xcrun swift run last-podcast raw \
  --player overcast \
  --format json \
  --output ~/Dropbox/Apps/last-podcast/overcast.json
```

## Sharing

Right now the built-in share path is file-based output:

- save to stdout for piping
- save to iCloud Drive by pointing `--output` at an iCloud folder
- save to Dropbox or another sync client by pointing `--output` at that folder

The code is intentionally separated so future destinations can be added cleanly:

- `OutputDestination` currently supports `stdout` and `file`
- future destinations can add `gist`, `dropbox`, or dedicated iCloud upload flows without changing provider logic
- provider code only produces normalized snapshots; it does not know anything about sharing

## Notes

`overcast` currently reads the local widget cache because that is the readable local store available in this environment. The Overcast app binary suggests additional local storage exists, but the readable cache on this machine does not expose canonical web episode URLs or full listening-history totals.

To produce canonical Overcast public share URLs, the tool resolves each local episode id against the public Overcast `episode_card` page. If that fetch fails, it falls back to the public `episode_card` URL.

If `swift build` fails with an SDK mismatch, use `xcrun swift ...` so the compiler matches the installed Xcode SDK.
