import AppKit
import Foundation
import XCTest

enum UITestFastIO {
    /// Creates a short subdirectory inside the UI test runner's writable temporary container (saves ~30 chars over UUID paths).
    static func makeShortDirectory() throws -> URL {
        let shortID = String(UUID().uuidString.prefix(6)).lowercased()
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("u-\(shortID)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// Navigates macOS Open/Save Go-To-Folder (`⌘⇧G`) using ultra-short `/private/tmp/u-...` ASCII paths (~0.35s, immune to XPC pasteboard races).
    @MainActor
    static func goTo(_ url: URL, in app: XCUIApplication) {
        app.typeKey("g", modifierFlags: [.command, .shift])
        app.typeText(url.path)
        app.typeKey(.return, modifierFlags: [])
    }

    /// Replaces text in a focused text field quickly while keeping XPC panel ASCII filenames immune to pasteboard races.
    @MainActor
    static func replaceText(in element: XCUIElement, with text: String, app: XCUIApplication) {
        _ = element.fastExists(timeout: 10)
        element.click()
        app.typeKey("a", modifierFlags: .command)
        if text.utf8.count <= 28 && text.utf8.allSatisfy({ $0 >= 32 && $0 < 127 }) {
            app.typeText(text)
        } else {
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setString(text, forType: .string)
            app.typeKey("v", modifierFlags: .command)
        }
    }

    /// Confirms an NSOpenPanel/NSSavePanel via Return once OKButton is enabled, avoiding multi-second XPC hit-testing.
    @MainActor
    static func confirmPanel(_ panel: XCUIElement, in app: XCUIApplication) {
        let ok = panel.buttons["OKButton"]
        if !(ok.exists && ok.isEnabled) {
            let ready = NSPredicate(format: "exists == true AND enabled == true")
            let exp = XCTNSPredicateExpectation(predicate: ready, object: ok)
            XCTAssertEqual(XCTWaiter.wait(for: [exp], timeout: 20), .completed, panel.debugDescription)
        }
        app.typeKey(.return, modifierFlags: [])
        if panel.exists && !panel.waitForNonExistence(timeout: 3) && ok.exists && ok.isEnabled {
            ok.click()
        }
    }
}

extension XCUIElement {
    /// Fast-paths `exists` before starting XCTest's 1.02s polling timer.
    @MainActor
    func fastExists(timeout: TimeInterval) -> Bool {
        exists || waitForExistence(timeout: timeout)
    }

    /// Fast-paths `!exists` before starting XCTest's 1.02s polling timer.
    @MainActor
    func fastGone(timeout: TimeInterval) -> Bool {
        !exists || waitForNonExistence(timeout: timeout)
    }
}
