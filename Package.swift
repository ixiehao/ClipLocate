// swift-tools-version: 5.9
import PackageDescription
import Foundation

// The preview player uses the released Native ClipGlanceKit 1.0.0 baseline.
// Use VIDEOLOCATOR_CLIPGLANCE_PATH for local development.
let kitRevision = "92baea2e2f44f698a836cbd85bd1483eeab93bb3"
let clipGlancePath = ProcessInfo.processInfo.environment["VIDEOLOCATOR_CLIPGLANCE_PATH"].flatMap { $0.isEmpty ? nil : $0 }
let legacyPlayerPath = ProcessInfo.processInfo.environment["VIDEOLOCATOR_NEXTFRAMEPLAYER_PATH"].flatMap { $0.isEmpty ? nil : $0 }
let playerPath = clipGlancePath ?? legacyPlayerPath
let playerProduct = clipGlancePath == nil && legacyPlayerPath != nil ? "NextFramePlayerKit" : "ClipGlanceKit"
let playerDependency: Package.Dependency = playerPath.map { .package(path: $0) }
    ?? .package(url: "https://github.com/ixiehao/ClipGlance.git", revision: kitRevision)
let playerPackage = playerPath.map { URL(fileURLWithPath: $0).standardizedFileURL.lastPathComponent } ?? "ClipGlance"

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
