import AppKit
import Foundation
import XCTest

enum UITestFastIO {
    /// Creates a short `/private/tmp/u-...` directory (~21 chars vs 105-char `/var/folders/...`) without symlinks.
    static func makeShortDirectory() throws -> URL {
        let shortID = String(UUID().uuidString.prefix(6)).lowercased()
        let base = URL(fileURLWithPath: "/private/tmp", isDirectory: true)
        let root = FileManager.default.fileExists(atPath: base.path) ? base : FileManager.default.temporaryDirectory
        let directory = root.appendingPathComponent("u-\(shortID)", isDirectory: true)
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
