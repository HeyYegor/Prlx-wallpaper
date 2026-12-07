// swift-tools-version:5.9
import PackageDescription
import Foundation

// Absolute path so the linker finds Info.plist no matter where Xcode builds from.
let packageDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().path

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
                    "-Xlinker", "\(packageDir)/Sources/ParallaxWallpaper/Info.plist"
                ])
            ]
        ),
        .testTarget(name: "WallpaperCoreTests", dependencies: ["WallpaperCore"])
    ]
)
