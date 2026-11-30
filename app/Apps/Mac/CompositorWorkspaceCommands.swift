import AppKit
import SwiftUI

struct CompositorWorkspaceCommands: Commands {
    @FocusedValue(\.compositorWorkspace) private var workspace
    private var session: EditorSession? { workspace?.current.session }

    private var canSave: Bool {
        workspace?.canSwitch == true && session?.document != nil && session?.cropRect == nil
    }

    var body: some Commands {
        CommandGroup(replacing: .saveItem) {
            Button("保存工程") { Task { await workspace?.current.controller.save() } }
                .keyboardShortcut("s")
                .disabled(!canSave)
            Button("另存工程…") { Task { await workspace?.current.controller.save(asNew: true) } }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(!canSave)
        }
        CommandGroup(replacing: .undoRedo) {
            Button("撤销") {
                if let manager = responderUndoManager { manager.undo() }
                else { session?.undo() }
            }
            .keyboardShortcut("z")
            .disabled(!(responderUndoManager?.canUndo ?? session?.canUndo ?? false))
            Button("重做") {
                if let manager = responderUndoManager { manager.redo() }
                else { session?.redo() }
            }
            .keyboardShortcut("z", modifiers: [.command, .shift])
            .disabled(!(responderUndoManager?.canRedo ?? session?.canRedo ?? false))
        }
        CommandMenu("图像") {
            Button("顺时针旋转 90°") { session?.rotateCanvas(clockwise: true) }
                .disabled(session?.canEditLayers != true)
            Button("逆时针旋转 90°") { session?.rotateCanvas(clockwise: false) }
                .disabled(session?.canEditLayers != true)
        }
    }

    private var responderUndoManager: UndoManager? {
        let window = NSApp.keyWindow
        if let textView = window?.firstResponder as? NSTextView { return textView.undoManager }
        return workspace == nil ? window?.undoManager : nil
    }
}

private struct CompositorWorkspaceKey: FocusedValueKey {
    typealias Value = ProjectWorkspace
}

extension FocusedValues {
    var compositorWorkspace: ProjectWorkspace? {
        get { self[CompositorWorkspaceKey.self] }
        set { self[CompositorWorkspaceKey.self] = newValue }
    }
}
