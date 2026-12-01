import AppKit

/// Keeps an open project in step with its package on disk. When something else writes the package, the document
/// is reloaded in place: same tab, same viewport, same selection where the layers still exist. Only a real change
/// in content counts; a package that was merely touched, or one caught half written, is left alone with no message.
/// Unsaved work is never replaced without asking.
extension ProjectController {
    /// Starts (or restarts) watching the project the session has open. Called after a successful open and after
    /// every save, so the digest of the package on disk is always the one we last read or wrote.
    func watchProject(at url: URL) {
        guard url != externalChanges.watcher?.url else { return }
        externalChanges.watcher = ProjectWatcher(url: url) { [weak self] in self?.noteExternalChange() }
    }

    func stopWatchingProject() {
        externalChanges.watcher?.stop()
        externalChanges.watcher = nil
        externalChanges.knownDigest = nil
        externalChanges.recheck?.cancel()
        externalChanges.recheck = nil
        externalChanges.pending = false
    }

    /// The tab came to the front: a change that arrived while it had unsaved work and was hidden can be asked about now.
    func resumeExternalChangeCheck() {
        if externalChanges.pending { noteExternalChange() }
    }

    private func noteExternalChange() {
        externalChanges.pending = true
        guard !externalChanges.checking else { return }
        Task { await checkExternalChange() }
    }

    private func checkExternalChange() async {
        guard !externalChanges.checking else { return }
        externalChanges.checking = true
        defer { externalChanges.checking = false }
        while externalChanges.pending {
            externalChanges.pending = false
            guard let url = session.projectURL, session.document != nil, conflictingDraftSource == nil else { return }
            guard !externalChanges.saving else { scheduleRecheck(); return }
            let observed = await Task.detached(priority: .utility) {
                try? ProjectDigest.compute(for: url, includingAssetContents: true)
            }.value
            guard let observed, observed != externalChanges.knownDigest, session.projectURL == url else { continue }
            guard canReloadExternalChange else { scheduleRecheck(); return }

            // Decode the replacement before prompting. Files that are mid-write or invalid leave the tab usable.
            guard let stored = try? await ProjectStore.shared.loadWithDigest(from: url),
                  session.projectURL == url, stored.digest != externalChanges.knownDigest else { continue }
            guard canReloadExternalChange else { scheduleRecheck(); return }
            if session.isModified {
                guard let window, isFrontmost else { externalChanges.pending = true; return }
                let reload = await askToReload(in: window)
                guard session.projectURL == url else { continue }
                let preserved = reload ? await workspace?.preserveUnsavedCopy(from: self) : nil
                guard session.projectURL == url else { continue }
                guard preserved == true, canReloadExternalChange else {
                    protectConflictingProject(at: url)
                    return
                }
            }
            session.reloadProject(stored.snapshot)
            recordOpenedBaseline()
            recordDraftSourceBaseline(stored.digest)
            externalChanges.recheckAttempt = 0
            externalChanges.reloadCount += 1
        }
    }

    private var canReloadExternalChange: Bool {
        !session.history.isEditing && session.canStartProjectOperation && session.transformEdit == nil
            && session.guideDrag == nil && workspace?.isManaging != true
            && !externalChanges.saving && session.hueSaturation == nil && session.filterEdit == nil
            && session.gradientEdit == nil && session.pixelMove == nil && session.colorPicker == nil
    }

    private var isFrontmost: Bool {
        window?.isKeyWindow == true && (workspace.map { $0.isEditorVisible && $0.current.controller === self } ?? true)
    }

    /// Retries while the session is busy, backing off so a long operation is not polled.
    private func scheduleRecheck() {
        externalChanges.pending = true
        externalChanges.recheck?.cancel()
        let attempt = externalChanges.recheckAttempt
        externalChanges.recheckAttempt = min(attempt + 1, 7)
        externalChanges.recheck = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(250 * (1 << attempt)))
            guard let self, !Task.isCancelled else { return }
            self.noteExternalChange()
        }
    }

    private func askToReload(in window: NSWindow) async -> Bool {
        let alert = NSAlert()
        let name = session.projectURL?.lastPathComponent ?? String(localized: "未命名工程")
        alert.messageText = String(localized: "磁盘上的工程已修改")
        alert.informativeText = String(localized: "「\(name)」有新的磁盘版本。你可以保留当前编辑并另存，或重载磁盘版本并把当前编辑保留在恢复副本。")
        alert.addButton(withTitle: String(localized: "保留当前编辑"))
        alert.addButton(withTitle: String(localized: "重载并保留副本"))
        return await alert.beginSheetModal(for: window) == .alertSecondButtonReturn
    }
}

/// The controller's bookkeeping for the watch: what the package looked like when last read or written, and
/// whether a check is running, waiting, or deferred because a save of our own is in flight.
@MainActor
final class ExternalChangeState {
    var watcher: ProjectWatcher?
    var knownDigest: ProjectDigest?
    var checking = false
    var pending = false
    var saving = false
    var recheck: Task<Void, Never>?
    var recheckAttempt = 0
    /// Reloads performed because the package changed on disk. Read by tests.
    var reloadCount = 0
}
