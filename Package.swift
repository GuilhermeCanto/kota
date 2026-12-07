// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Kota",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "Kota", targets: ["KotaApp"]),
        .executable(name: "kota-cli", targets: ["KotaCLI"])
    ],
    dependencies: [
        // The de-facto standard recorder + global hotkey for Mac apps (System Settings-style field).
        .package(path: "Vendor/KeyboardShortcuts"),
        // In-app auto-updates (appcast + EdDSA-signed downloads). 2.9.4 fixes the update window opening
        // behind other apps for menu-bar (dockless) apps (sparkle-project/Sparkle#2889).
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.9.4"),
    ],
    targets: [
        .target(
            name: "Kota",
            dependencies: [
                .product(name: "KeyboardShortcuts", package: "KeyboardShortcuts"),
                .product(name: "Sparkle", package: "Sparkle")
            ],
            path: "Sources/Kota",
            resources: [
                .copy("Resources/ProviderIcons")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .executableTarget(
            name: "KotaApp",
            dependencies: ["Kota"],
            path: "Sources/KotaApp",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .executableTarget(
            name: "KotaCLI",
            dependencies: ["Kota"],
            path: "Sources/KotaCLI",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "KotaTests",
            dependencies: ["Kota"],
            path: "Tests/KotaTests",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "KotaCLITests",
            dependencies: ["KotaCLI"],
            path: "Tests/KotaCLITests",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
