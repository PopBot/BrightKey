// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BrightKey",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "BrightKey", targets: ["BrightKey"])
    ],
    targets: [
        .target(
            name: "CIOAVService",
            path: "Sources/CIOAVService",
            publicHeadersPath: "include",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("CoreFoundation")
            ]
        ),
        .target(
            name: "BrightKeyCore",
            dependencies: ["CIOAVService"],
            path: "Sources/BrightKeyCore",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .executableTarget(
            name: "BrightKey",
            dependencies: ["BrightKeyCore"],
            path: "Sources/BrightKey",
            linkerSettings: [
                .linkedFramework("AppKit")
            ]
        ),
        .testTarget(
            name: "BrightKeyTests",
            dependencies: ["BrightKeyCore"],
            path: "Tests/BrightKeyTests"
        )
    ]
)
