// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "CoolinarDomain",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "CoolinarDomain",
            targets: ["CoolinarDomain"]
        )
    ],
    targets: [
        .target(
            name: "CoolinarDomain"
        ),
        .testTarget(
            name: "CoolinarDomainTests",
            dependencies: ["CoolinarDomain"]
        )
    ]
)
