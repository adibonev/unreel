import SwiftUI
import UIKit
import XCTest
@testable import Unreel

// D0 of the design plan: pictures of every screen so Claude can see the UI without a Mac.
// Runs only from .github/workflows/screenshots.yml, which sets TEST_RUNNER_SNAPSHOT_DIR (xcodebuild
// passes it to the test as SNAPSHOT_DIR); everywhere else (filter-tests.yml) every test is skipped.
// Each screen is drawn full screen in its own window on the simulator the workflow picked, so the safe
// areas and the size are that phone's. Light and dark, default and a large text size; the language is
// the run's (`xcodebuild -testLanguage`, also in SNAPSHOT_LANG for the file names). Nothing is compared:
// the PNGs are the output.
@MainActor
final class ScreenSnapshotTests: XCTestCase {
    private struct Variant {
        let name: String
        let style: UIUserInterfaceStyle
        let typeSize: DynamicTypeSize
    }

    private static let variants: [Variant] = [
        Variant(name: "light", style: .light, typeSize: .large),
        Variant(name: "dark", style: .dark, typeSize: .large),
        Variant(name: "light-xxxl", style: .light, typeSize: .accessibility2),
    ]

    private var outputDirectory: URL!
    private var language = "en"

    override func setUpWithError() throws {
        guard let path = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"], !path.isEmpty else {
            throw XCTSkip("Screenshots run only from the screenshots workflow (SNAPSHOT_DIR not set).")
        }
        outputDirectory = URL(fileURLWithPath: path)
        language = ProcessInfo.processInfo.environment["SNAPSHOT_LANG"] ?? "en"
        try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
    }

    // The app's own store (the test runs inside the app), so no second BrowserStore with its side effects.
    private var appStore: BrowserStore {
        get throws {
            let delegate = UIApplication.shared.connectedScenes.compactMap { $0.delegate as? SceneDelegate }.first
            return try XCTUnwrap(delegate?.store, "The app's scene isn't connected")
        }
    }

    func testIntroScreens() throws {
        for screen in IntroScreen.allCases {
            try snapshot("intro-\(screen)") { IntroPage(screen: screen) }
        }
    }

    func testPaywall() throws {
        try snapshot("paywall") { PaywallView() }
    }

    func testPINChoose() throws {
        try snapshot("pin-choose") { PINEntryView(purpose: .choose) }
    }

    func testUnreelTab() throws {
        let store = try appStore
        try snapshot("unreel-tab") { UnreelView(store: store) }
    }

    func testHowUnreelWorks() throws {
        try snapshot("how-unreel-works") { HowUnreelWorksView() }
    }

    // MARK: - Drawing

    private func snapshot<Content: View>(_ name: String, @ViewBuilder _ content: () -> Content) throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        for variant in Self.variants {
            let host = UIHostingController(rootView: content().environment(\.dynamicTypeSize, variant.typeSize))
            let window = UIWindow(windowScene: scene)
            window.windowLevel = .alert + 1
            window.overrideUserInterfaceStyle = variant.style
            window.rootViewController = host
            window.makeKeyAndVisible()

            // Lets SwiftUI lay out, load images and finish entrance animations.
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 1.5))

            let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
            let image = renderer.image { _ in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
            }
            window.isHidden = true

            let data = try XCTUnwrap(image.pngData())
            let file = outputDirectory.appendingPathComponent("\(name)__\(language)-\(variant.name).png")
            try data.write(to: file)

            let attachment = XCTAttachment(image: image)
            attachment.name = "\(name)__\(language)-\(variant.name)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}
