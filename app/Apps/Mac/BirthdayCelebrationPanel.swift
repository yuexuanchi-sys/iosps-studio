import AppKit
import DesignSystem
import Foundation
import GiftKit
import SwiftUI

@MainActor
final class BirthdayCelebrationPanel {
    private var window: NSPanel?

    var isPresented: Bool { window != nil }

    func present(
        wishes: String?,
        birthday: LocalDay? = nil,
        metrics: GiftMetrics? = nil,
        reduceMotion: Bool,
        onDismiss: @escaping () -> Void
    ) -> Bool {
        guard window == nil else { return false }
        let previous = NSApp.keyWindow ?? NSApp.mainWindow
        guard let screen = previous?.screen ?? NSScreen.main else { return false }
        let panel = CelebrationScreen(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        panel.title = String(localized: "生日祝福")
        panel.level = .statusBar
        panel.collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]
        panel.hidesOnDeactivate = true
        panel.isReleasedWhenClosed = false
        var rootView: AnyView = AnyView(
            BirthdayCelebrationView(
                wishes: wishes,
                birthday: birthday,
                metrics: metrics,
                reduceMotion: reduceMotion
            ) { [weak self, weak previous] in
                self?.window?.orderOut(nil)
                self?.window = nil
                previous?.makeKeyAndOrderFront(nil)
                onDismiss()
            }
        )
        #if DEBUG
        if let appearance = ProcessInfo.processInfo.environment["IOSPS_TEST_APPEARANCE"] {
            let isDark = appearance == "dark"
            panel.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
            rootView = AnyView(rootView.preferredColorScheme(isDark ? .dark : .light))
        }
        #endif
        panel.contentViewController = NSHostingController(rootView: rootView)
        panel.setFrame(screen.frame, display: true)
        window = panel
        panel.makeKeyAndOrderFront(nil)
        return true
    }

    func dismiss() {
        window?.orderOut(nil)
        window = nil
    }
}

private final class CelebrationScreen: NSPanel {
    override var canBecomeKey: Bool { true }
}
