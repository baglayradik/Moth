// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MothCore",
    defaultLocalization: "en",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "MothCore", targets: ["MothCore"]),
    ],
    targets: [
        .target(
            name: "MothCore",
            resources: [.process("Resources")],
            linkerSettings: [.linkedLibrary("sqlite3")]
        ),
        .testTarget(
            name: "MothCoreTests",
            dependencies: ["MothCore"],
            resources: [.copy("Fixtures")]
        ),
    ],
    swiftLanguageModes: [.v6]
)
