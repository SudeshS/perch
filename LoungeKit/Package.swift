// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "LoungeKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "LoungeKit", targets: ["LoungeKit"])
    ],
    targets: [
        .target(
            name: "LoungeKit",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "LoungeKitTests",
            dependencies: ["LoungeKit"]
        )
    ]
)
