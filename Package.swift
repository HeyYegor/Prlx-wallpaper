// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ParallaxWallpaper",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "ParallaxWallpaper", targets: ["ParallaxWallpaper"])
    ],
    targets: [
        .target(name: "WallpaperCore"),
        .executableTarget(
            name: "ParallaxWallpaper",
            dependencies: ["WallpaperCore"],
            linkerSettings: [
                // Embeds Info.plist (camera usage description) into the unbundled executable.
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Sources/ParallaxWallpaper/Info.plist"
                ])
            ]
        ),
        .testTarget(name: "WallpaperCoreTests", dependencies: ["WallpaperCore"])
    ]
)
