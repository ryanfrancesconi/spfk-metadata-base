// swift-tools-version: 6.2
// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi

import PackageDescription

let package = Package(
    name: "spfk-metadata-base",
    defaultLocalization: "en",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(
            name: "SPFKMetadataBase",
            targets: ["SPFKMetadataBase"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/ryanfrancesconi/spfk-audio-base", from: "1.6.1"),
        .package(url: "https://github.com/ryanfrancesconi/spfk-image", from: "2.0.0"),
        .package(url: "https://github.com/ryanfrancesconi/spfk-utils", from: "1.6.1"),
        .package(url: "https://github.com/ryanfrancesconi/spfk-video", from: "2.0.0"),
        .package(url: "https://github.com/ryanfrancesconi/spfk-base", from: "1.2.2"),
        .package(url: "https://github.com/ryanfrancesconi/spfk-testing", from: "1.1.0"),
        .package(url: "https://github.com/ryanfrancesconi/spfk-xml", from: "1.0.0"),
        .package(url: "https://github.com/orchetect/swift-timecode", from: "3.0.0"),
        .package(url: "https://github.com/tadija/AEXML", from: "4.6.0"),
        .package(url: "https://github.com/apple/swift-collections", from: "1.3.0"),
    ],
    targets: [
        .target(
            name: "SPFKMetadataBase",
            dependencies: [
                .product(name: "SPFKAudioBase", package: "spfk-audio-base"),
                .product(name: "SPFKImage", package: "spfk-image"),
                .product(name: "SPFKUtils", package: "spfk-utils"),
                .product(name: "SPFKVideo", package: "spfk-video"),
                .product(name: "SPFKXML", package: "spfk-xml"),
                .product(name: "SwiftTimecode", package: "swift-timecode"),
                .product(name: "AEXML", package: "AEXML"),
                .product(name: "OrderedCollections", package: "swift-collections"),
            ]
        ),
        .testTarget(
            name: "SPFKMetadataBaseTests",
            dependencies: [
                "SPFKMetadataBase",
                .product(name: "SPFKImage", package: "spfk-image"),
                .product(name: "SPFKBase", package: "spfk-base"),
                .product(name: "SPFKTesting", package: "spfk-testing"),
                .product(name: "SPFKBaseTesting", package: "spfk-base"),
                .product(name: "SPFKVideo", package: "spfk-video"),
            ]
        ),
    ]
)
