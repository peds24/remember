// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RememberKit",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "RememberKit", targets: ["RememberKit"]),
    ],
    targets: [
        .target(name: "RememberKit"),
        .testTarget(
            name: "RememberKitTests",
            dependencies: ["RememberKit"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
