import AppKit
import SwiftUI

/// Keeps the product window and the active upstream project controller connected.
struct ProjectWindowBridge: NSViewRepresentable {
    let workspace: ProjectWorkspace
    let showsEditor: Bool

    func makeNSView(context: Context) -> ProjectWindowView {
        ProjectWindowView(workspace: workspace)
    }

    func updateNSView(_ view: ProjectWindowView, context: Context) {
        view.showsEditor = showsEditor
        view.updateWindow()
    }

    static func dismantleNSView(_ view: ProjectWindowView, coordinator: ()) {
        view.restoreDelegate()
    }
}

final class ProjectWindowView: NSView {
    let workspace: ProjectWorkspace
    var showsEditor = false
    private let proxy = ProjectWindowDelegate()

    init(workspace: ProjectWorkspace) {
        self.workspace = workspace
        super.init(frame: .zero)
        proxy.workspace = workspace
    }

    required init?(coder: NSCoder) { nil }

    func updateWindow() {
        guard let window else { return }
        if !showsEditor { workspace.leaveCanvasOnly() }
        let tab = workspace.current
        workspace.window = window
        workspace.isEditorVisible = showsEditor
        tab.controller.window = window
        if showsEditor, window.isKeyWindow { tab.controller.resumeExternalChangeCheck() }
        window.representedURL = showsEditor ? tab.session.projectURL : nil
        window.isDocumentEdited = showsEditor && tab.session.isModified
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        DispatchQueue.main.async { [weak self] in
            guard let self, let window = self.window else { return }
            self.updateWindow()
            if window.delegate !== self.proxy {
                self.proxy.previous = window.delegate
                window.delegate = self.proxy
            }
        }
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if window !== newWindow { restoreDelegate() }
        super.viewWillMove(toWindow: newWindow)
    }

    func restoreDelegate() {
        workspace.leaveCanvasOnly()
        guard let window, window.delegate === proxy else { return }
        window.delegate = proxy.previous
    }
}

private final class ProjectWindowDelegate: NSObject, NSWindowDelegate {
    weak var previous: NSWindowDelegate?
    weak var workspace: ProjectWorkspace?

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard let workspace else { return previous?.windowShouldClose?(sender) ?? true }
        Task { await workspace.closeWindow(sender) }
        return false
    }

    func windowDidBecomeKey(_ notification: Notification) {
        previous?.windowDidBecomeKey?(notification)
        if let workspace, workspace.isEditorVisible { workspace.current.controller.resumeExternalChangeCheck() }
    }

    nonisolated override func responds(to selector: Selector!) -> Bool {
        if super.responds(to: selector) { return true }
        guard Thread.isMainThread else { return false }
        return MainActor.assumeIsolated { previous?.responds(to: selector) == true }
    }

    nonisolated override func forwardingTarget(for selector: Selector!) -> Any? {
        if Thread.isMainThread {
            let forwarded = MainActor.assumeIsolated {
                ForwardedTarget(delegate: previous?.responds(to: selector) == true ? previous : nil)
            }
            if let delegate = forwarded.delegate { return delegate }
        }
        return super.forwardingTarget(for: selector)
    }

    /// The Objective-C forwarding call stays on the window thread.
    private nonisolated struct ForwardedTarget: @unchecked Sendable {
        let delegate: (any NSWindowDelegate)?
    }
}
