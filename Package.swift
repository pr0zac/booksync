// swift-tools-version: 6.0
import PackageDescription

// Keep platform-independent invariants testable without resolving iOS-only
// Readium dependencies. The Xcode app links both this local product and Readium.
let package = Package(
    name: "BookSyncCore",
    platforms: [.iOS("26.0"), .macOS(.v15)],
    products: [.library(name: "BookSyncCore", targets: ["BookSyncCore"])],
    targets: [
        .target(name: "BookSyncCore", path: "BookSync/Core"),
        .testTarget(
            name: "BookSyncCoreTests",
            dependencies: ["BookSyncCore"],
            path: "BookSyncTests/Core"
        ),
    ]
)
