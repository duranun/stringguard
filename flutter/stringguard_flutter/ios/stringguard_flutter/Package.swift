// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "stringguard_flutter",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "stringguard-flutter", targets: ["stringguard_flutter"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .binaryTarget(
            name: "StringGuard",
            path: "StringGuard.xcframework"
        ),
        .target(
            name: "stringguard_flutter",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .target(name: "StringGuard")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy"),

            ]
        )
    ]
)
