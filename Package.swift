// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Moth",
    defaultLocalization: "en",
    platforms: [.iOS(.v15), .macOS(.v12)],
    products: [
        .library(name: "MothCore", targets: ["MothCore"]),
        .library(name: "MothUI", targets: ["MothUI"]),
    ],
    targets: [
        .target(
            name: "MothCore",
            resources: [.process("Resources")],
            linkerSettings: [.linkedLibrary("sqlite3")]
        ),
        .target(
            name: "MothUI",
            dependencies: ["MothCore"],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "MothCoreTests",
            dependencies: ["MothCore"],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(
            name: "MothUITests",
            dependencies: ["MothUI"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
