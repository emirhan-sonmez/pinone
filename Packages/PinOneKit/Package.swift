// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "PinOneKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "PinOneKit", targets: ["PinOneKit"])
    ],
    targets: [
        .target(
            name: "PinOneKit"
        ),
        .testTarget(
            name: "PinOneKitTests",
            dependencies: ["PinOneKit"]
        )
    ]
)
