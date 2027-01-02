// swift-tools-version: 5.9
import PackageDescription
import Foundation

// The preview player is pinned to the last native-only Kit revision with the
// improved filmstrip. Use VIDEOLOCATOR_CLIPGLANCE_PATH for the renamed local development Kit.
let kitRevision = "7c4e52a5ce680edf7212adeb319c461e124d9bcc"
let clipGlancePath = ProcessInfo.processInfo.environment["VIDEOLOCATOR_CLIPGLANCE_PATH"].flatMap { $0.isEmpty ? nil : $0 }
let legacyPlayerPath = ProcessInfo.processInfo.environment["VIDEOLOCATOR_NEXTFRAMEPLAYER_PATH"].flatMap { $0.isEmpty ? nil : $0 }
let playerPath = clipGlancePath ?? legacyPlayerPath
let playerProduct = clipGlancePath == nil ? "NextFramePlayerKit" : "ClipGlanceKit"
let playerDependency: Package.Dependency = playerPath.map { .package(path: $0) }
    ?? .package(url: "https://github.com/ixiehao/NextFramePlayer.git", revision: kitRevision)
let playerPackage = playerPath.map { URL(fileURLWithPath: $0).standardizedFileURL.lastPathComponent } ?? "NextFramePlayer"

let package = Package(
    name: "VideoLocator",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    dependencies: [playerDependency],
    targets: [
        .target(name: "MediaPlayback", path: "Vendor/MediaPlayback/Sources"),
        .executableTarget(name: "VideoLibrary",
                          dependencies: ["MediaPlayback", .product(name: playerProduct, package: playerPackage)],
                          resources: [.copy("Localization")]),
        .executableTarget(name: "VisualWorker"),
        .testTarget(name: "VideoLibraryTests", dependencies: ["VideoLibrary"])
    ]
)
