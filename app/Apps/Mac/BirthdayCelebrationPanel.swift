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
        eyeCareTone: EyeCareResolvedTone = .standard,
        preferredColorScheme: ColorScheme? = nil,
        birthdaySession: BirthdayHomeSession? = nil,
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
            CelebrationPanelHostView(
                wishes: wishes,
                birthday: birthday,
                metrics: metrics,
                reduceMotion: reduceMotion,
                birthdaySession: birthdaySession
            ) { [weak self, weak previous] in
                self?.window?.orderOut(nil)
                self?.window = nil
                previous?.makeKeyAndOrderFront(nil)
                onDismiss()
            }
            .environment(\.eyeCareTone, eyeCareTone)
            .preferredColorScheme(preferredColorScheme)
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

private struct CelebrationPanelHostView: View {
    let wishes: String?
    let birthday: LocalDay?
    let metrics: GiftMetrics?
    let reduceMotion: Bool
    let birthdaySession: BirthdayHomeSession?
    let onDismiss: () -> Void

    var body: some View {
        BirthdayCelebrationView(
            wishes: wishes,
            birthday: birthday,
            metrics: metrics,
            reduceMotion: reduceMotion,
            audio: birthdaySession?.audioStatus,
            onToggleAudio: birthdaySession.map { session in { session.toggleAudio() } },
            onReplayAudio: birthdaySession.map { session in { session.replayAudio() } },
            onSaveWish: birthdaySession.map { session in { text in _ = session.addWishNote(text) } },
            onDismiss: onDismiss
        )
    }
}

private final class CelebrationScreen: NSPanel {
    override var canBecomeKey: Bool { true }
}
