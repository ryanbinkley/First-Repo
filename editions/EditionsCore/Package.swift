// swift-tools-version:5.9
import PackageDescription

// EditionsCore holds everything that isn't UI: the story format, photo framing, the edition rules
// (saved, clipped, read, what leads the next edition) and story-mode geometry. It builds and tests
// on Linux and macOS, so CI checks it cheaply on every push.
let package = Package(
    name: "EditionsCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "EditionsCore", targets: ["EditionsCore"])
    ],
    targets: [
        .target(name: "EditionsCore"),
        .testTarget(name: "EditionsCoreTests", dependencies: ["EditionsCore"])
    ]
)
