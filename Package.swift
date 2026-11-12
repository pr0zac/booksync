// swift-tools-version: 6.0
import PackageDescription

// Keep source indexing testable on Mac without the iOS-only Readium navigator.
let package = Package(
    name: "BookSyncCore",
    platforms: [.iOS("26.0"), .macOS(.v15)],
    products: [
        .library(name: "BookSyncCore", targets: ["BookSyncCore"]),
        .library(name: "BookSyncPublication", targets: ["BookSyncPublication"]),
        .library(name: "BookSyncAudio", targets: ["BookSyncAudio"]),
    ],
    dependencies: [
        .package(url: "https://github.com/scinfu/SwiftSoup.git", exact: "2.14.4"),
    ],
    targets: [
        .target(name: "BookSyncAudio", dependencies: ["BookSyncCore"], path: "BookSync/Audio"),
        .testTarget(name: "BookSyncAudioTests", dependencies: ["BookSyncAudio", "BookSyncCore"],
                    path: "BookSyncTests/Audio", resources: [.copy("Fixtures")]),
        .target(name: "BookSyncCore", path: "BookSync/Core"),
        .testTarget(
            name: "BookSyncCoreTests",
            dependencies: ["BookSyncCore"],
            path: "BookSyncTests/Core"
        ),
        .target(
            name: "BookSyncPublication",
            dependencies: [.product(name: "SwiftSoup", package: "SwiftSoup")],
            path: "BookSync/Publication/Index"
        ),
        .testTarget(
            name: "BookSyncPublicationTests",
            dependencies: ["BookSyncPublication", .product(name: "SwiftSoup", package: "SwiftSoup")],
            path: "BookSyncTests/PublicationIndex"
        ),
    ]
)
