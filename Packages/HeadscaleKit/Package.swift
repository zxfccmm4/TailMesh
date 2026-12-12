// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "HeadscaleKit",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v26),
        .macOS(.v26)
    ],
    products: [
        .library(
            name: "HeadscaleKit",
            targets: ["HeadscaleKit"]
        )
    ],
    targets: [
        .target(
            name: "HeadscaleKit",
            resources: [
                .process("Resources")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "HeadscaleKitTests",
            dependencies: ["HeadscaleKit"],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
