// swift-tools-version: 5.9
import PackageDescription

// The plugin with the Offerzy iOS SDK compiled in (Sources/offerzy/OfferzySDK).
let package = Package(
    name: "offerzy",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "offerzy", targets: ["offerzy"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "offerzy",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            exclude: ["OfferzySDK/LICENSE", "OfferzySDK/VERSION"],
            resources: [
                // The SDK's privacy manifest, for the app's privacy report.
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
