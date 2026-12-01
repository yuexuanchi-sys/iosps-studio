import AppKit

/// Restores the editor window after the upstream canvas-only presentation.
@MainActor
final class CanvasOnlyPresentation {
    private weak var window: NSWindow?
    private weak var session: EditorSession?
    private let frame: NSRect
    private let transparentTitlebar: Bool
    private let titleVisibility: NSWindow.TitleVisibility
    private let fullSizeContent: Bool
    private let toolbarVisible: Bool
    private let presentationOptions: NSApplication.PresentationOptions
    private let hiddenButtons: [NSWindow.ButtonType: Bool]
    private let changesScreenFrame: Bool

    init(window: NSWindow, session: EditorSession) {
        let buttons: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
        self.window = window
        self.session = session
        frame = window.frame
        transparentTitlebar = window.titlebarAppearsTransparent
        titleVisibility = window.titleVisibility
        fullSizeContent = window.styleMask.contains(.fullSizeContentView)
        toolbarVisible = window.toolbar?.isVisible ?? false
        presentationOptions = NSApp.presentationOptions
        hiddenButtons = Dictionary(uniqueKeysWithValues: buttons.compactMap { kind in
            window.standardWindowButton(kind).map { (kind, $0.isHidden) }
        })
        let screen = window.styleMask.contains(.fullScreen) ? nil : (window.screen ?? NSScreen.main)
        changesScreenFrame = screen != nil

        window.toolbar?.isVisible = false
        if let screen {
            NSApp.presentationOptions = [.hideDock, .hideMenuBar]
            window.styleMask.insert(.fullSizeContentView)
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            buttons.forEach { window.standardWindowButton($0)?.isHidden = true }
            window.setFrame(screen.frame, display: true, animate: false)
        }
    }

    func restore() {
        session?.canvasOnly = false
        defer { session?.canvasFocusRequest += 1 }
        if changesScreenFrame { NSApp.presentationOptions = presentationOptions }
        guard let window else { return }
        if changesScreenFrame {
            if !fullSizeContent { window.styleMask.remove(.fullSizeContentView) }
            window.titlebarAppearsTransparent = transparentTitlebar
            window.titleVisibility = titleVisibility
            for (kind, hidden) in hiddenButtons { window.standardWindowButton(kind)?.isHidden = hidden }
        }
        window.toolbar?.isVisible = toolbarVisible
        if changesScreenFrame { window.setFrame(frame, display: true, animate: false) }
    }
}
