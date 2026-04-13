// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "last-podcast",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .executable(name: "last-podcast", targets: ["LastPodcastCLI"]),
    ],
    targets: [
        .target(name: "LastPodcast"),
        .executableTarget(
            name: "LastPodcastCLI",
            dependencies: ["LastPodcast"]
        ),
        .testTarget(
            name: "LastPodcastTests",
            dependencies: ["LastPodcast"]
        ),
    ]
)
