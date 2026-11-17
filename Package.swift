// swift-tools-version: 6.0
import PackageDescription

// Keep source indexing testable on Mac without the iOS-only Readium navigator.
let package = Package(
    name: "BookSyncCore",
    platforms: [.iOS("26.0"), .macOS(.v15)],
    products: [
        .executable(name: "BookSyncAlignmentLab", targets: ["BookSyncAlignmentLab"]),
        .executable(name: "BookSyncTranscriptSequenceLab", targets: ["BookSyncTranscriptSequenceLab"]),
        .executable(name: "BookSyncSourceIndexLab", targets: ["BookSyncSourceIndexLab"]),
        .library(name: "BookSyncStorage", targets: ["BookSyncStorage"]),
        .library(name: "BookSyncPreparation", targets: ["BookSyncPreparation"]),
        .library(name: "BookSyncAlignment", targets: ["BookSyncAlignment"]),
        .library(name: "BookSyncCore", targets: ["BookSyncCore"]),
        .library(name: "BookSyncPublication", targets: ["BookSyncPublication"]),
        .library(name: "BookSyncAudio", targets: ["BookSyncAudio"]),
    ],
    dependencies: [
        .package(url: "https://github.com/scinfu/SwiftSoup.git", exact: "2.14.4"),
    ],
    targets: [
        .executableTarget(name: "BookSyncAlignmentLab", dependencies: ["BookSyncAlignment", "BookSyncCore"], path: "Tools/AlignmentLab"),
        .executableTarget(name: "BookSyncTranscriptSequenceLab", dependencies: ["BookSyncAlignment", "BookSyncCore"], path: "Tools/TranscriptSequenceLab"),
        .testTarget(name: "BookSyncTranscriptSequenceLabTests", dependencies: ["BookSyncTranscriptSequenceLab", "BookSyncAlignment", "BookSyncCore"], path: "Tools/TranscriptSequenceLabTests"),
        .executableTarget(name: "BookSyncSourceIndexLab", dependencies: ["BookSyncPublication", "BookSyncCore"], path: "Tools/SourceIndexLab"),
        .testTarget(name: "BookSyncSourceIndexLabTests", dependencies: ["BookSyncSourceIndexLab", "BookSyncPublication", "BookSyncCore"], path: "Tools/SourceIndexLabTests"),
        .testTarget(name: "BookSyncAlignmentLabTests", dependencies: ["BookSyncAlignmentLab", "BookSyncAlignment", "BookSyncCore"], path: "Tools/AlignmentLabTests"),
        .target(name: "BookSyncPreparation", dependencies: ["BookSyncStorage", "BookSyncAlignment", "BookSyncCore", "BookSyncPublication"], path: "BookSync/Preparation/Core"),
        .testTarget(name: "BookSyncPreparationTests", dependencies: ["BookSyncPreparation", "BookSyncStorage", "BookSyncAlignment", "BookSyncCore", "BookSyncPublication"], path: "BookSyncTests/Preparation"),
        .target(name: "BookSyncStorage", dependencies: ["BookSyncCore", "BookSyncAlignment"], path: "BookSync/Storage"),
        .testTarget(name: "BookSyncStorageTests", dependencies: ["BookSyncStorage", "BookSyncAlignment", "BookSyncCore"], path: "BookSyncTests/Storage"),
        .target(name: "BookSyncAlignment", dependencies: ["BookSyncCore", "BookSyncPublication"], path: "BookSync/Alignment"),
        .testTarget(name: "BookSyncAlignmentTests", dependencies: ["BookSyncAlignment", "BookSyncCore", "BookSyncPublication"], path: "BookSyncTests/Alignment", resources: [.copy("Fixtures")]),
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
