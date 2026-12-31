#if NFP_LIBMPV_COMPATIBILITY
import AppKit
import Foundation
import NextFramePlayerKit
import XCTest
@testable import VideoLibrary

@MainActor
final class G1CompatibilityHandoffTests: XCTestCase {
    private func environment(_ key: String) throws -> URL {
        guard let value = ProcessInfo.processInfo.environment[key] else { throw XCTSkip("G1 trial runtime/fixture not configured") }
        return URL(fileURLWithPath: value)
    }

    private func runtime() throws -> CompatibilityRuntime {
        let root = try environment("NFP_G1_RUNTIME")
        let runtime = CompatibilityRuntime(configuration: BackendConfiguration(library: root.appendingPathComponent("runtime/lib/libmpv.2.dylib")), trustedRoot: root)
        XCTAssertTrue(runtime.trustedAvailable, runtime.trustedError ?? "")
        return runtime
    }

    private func waitFor(_ label: String, _ predicate: @MainActor () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(12))
        while ContinuousClock.now < deadline {
            if predicate() { return }
            try await Task.sleep(for: .milliseconds(30))
        }
        XCTFail("G1 timeout: \(label)")
        throw BackendError.timedOut
    }

    private func seek(_ window: CompatibilityWindow, seconds: Double, expected: Int, apply: Bool = true) async throws {
        let panel = window.panel
        if let native = window.window {
            native.level = .floating
            native.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
            native.orderFrontRegardless()
            native.makeKey()
            if #available(macOS 14.0, *) { NSApp.activate() } else { NSApp.activate(ignoringOtherApps: true) }
            native.displayIfNeeded()
        }
        try await waitFor("compatibility ready") { panel.ready && !panel.isBusy && panel.surface.observed > 0 }
        panel.seekSlider.doubleValue = seconds
        _ = panel.seekSlider.sendAction(panel.seekSlider.action, to: panel.seekSlider.target)
        try await waitFor("confirmed frame \(expected)") { !panel.isBusy && panel.lastCommit?.frameIndex == expected && panel.surface.confirmedDisplayedGeneration == panel.lastCommit?.generation }
        if apply {
            XCTAssertTrue(panel.applyButton.isEnabled)
            panel.applyButton.performClick(nil)
        }
        print("G1_FRAME_CONFIRMED frame=\(expected) time=\(panel.lastCommit?.confirmedSourceTime ?? -1) decoder=\(panel.statusLabel.stringValue)")
    }
    func testVideoLocatorMarkHandoff() async throws {
        _ = NSApplication.shared
        let root = try environment("NFP_G1_TEST_ROOT").appendingPathComponent("vl-" + UUID().uuidString)
        let media = root.appendingPathComponent("media")
        try FileManager.default.createDirectory(at: media, withIntermediateDirectories: true)
        let source = media.appendingPathComponent("compat.mkv")
        try FileManager.default.copyItem(at: try environment("NFP_G1_FIXTURE"), to: source)
        let bytes = try Data(contentsOf: source)
        let catalog = Catalog(arguments: ["--test-control", root.appendingPathComponent("control").path])
        _ = try catalog.native.execute(["scan", media.path], input: nil, progress: nil, cancelled: { false })
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "nfp-g1-" + UUID().uuidString))
        let store = LibraryStore(catalog: catalog, fileSortDefaults: defaults)
        defer { store.previewVisible = false }
        store.start()
        try await waitFor("isolated library scan") { store.isReady && !store.busy && store.results.videos.count == 1 }
        store.selectVideo(try XCTUnwrap(store.results.videos.first))
        try await waitFor("preview") { !store.loadingPreview && store.video != nil }
        let window = try XCTUnwrap(store.openG0Compatibility(runtime: try runtime(), showError: false))
        defer { window.close() }
        try await seek(window, seconds: 2.101, expected: 63)
        try await waitFor("confirmed library frame") { store.canSetCover && abs((store.previewTime ?? -1) - 2.1) < 0.001 }
        store.addMark("G1 trial frame") {}
        store.submitCurrentMarks()
        try await waitFor("persisted mark") { store.ordinaryMarks.contains { $0.label == "G1 trial frame" } }
        XCTAssertEqual(try Data(contentsOf: source), bytes)
        print("G1_VIDEOLOCATOR_HANDOFF_OK")
    }
}
#endif
