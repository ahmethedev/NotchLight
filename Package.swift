// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "NotchLight",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "NotchLight",
            path: "Sources/NotchLight",
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("CoreMediaIO"),
                .linkedFramework("Metal"),
                .linkedFramework("MetalKit"),
                .linkedFramework("ServiceManagement"),
            ]
        )
    ]
)
