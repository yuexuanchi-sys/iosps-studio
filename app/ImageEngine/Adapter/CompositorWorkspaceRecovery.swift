import Foundation
import Observation

/// Stores an ordered set of independently recoverable photo drafts.
actor CompositorWorkspaceDraftStore {
    nonisolated struct Index: Codable, Equatable, Sendable {
        let tabs: [UUID]
        let selected: UUID?
    }

    nonisolated struct Entry: Sendable {
        let tabID: UUID
        let draft: RestoredPhotoDraft
    }

    nonisolated struct Recovery: Sendable {
        let entries: [Entry]
        let selected: UUID?
        let unavailableTabs: Int
    }

    private let directory: URL
    private let legacy: PhotoDraftRecoveryStore
    private var slots: [UUID: PhotoDraftRecoveryStore] = [:]
    private var indexURL: URL { directory.appendingPathComponent("workspace.json") }

    init(directory: URL, legacyDirectory: URL) {
        self.directory = directory
        legacy = PhotoDraftRecoveryStore(directory: legacyDirectory)
    }

    func load() async throws -> Recovery {
        guard FileManager.default.fileExists(atPath: indexURL.path) else {
            let old = await legacy.loadLatestValid()
            let entries = old.map { [Entry(tabID: UUID(), draft: $0)] } ?? []
            return Recovery(entries: entries, selected: entries.first?.tabID, unavailableTabs: 0)
        }
        let index = try JSONDecoder().decode(Index.self, from: Data(contentsOf: indexURL))
        guard Set(index.tabs).count == index.tabs.count else { throw CocoaError(.fileReadCorruptFile) }
        var entries: [Entry] = []
        for id in index.tabs {
            if let draft = await slot(for: id).loadLatestValid() {
                entries.append(Entry(tabID: id, draft: draft))
            }
        }
        return Recovery(entries: entries, selected: index.selected, unavailableTabs: index.tabs.count - entries.count)
    }

    func save(_ entries: [Entry], index: Index) async throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for entry in entries {
            try await slot(for: entry.tabID).save(snapshot: entry.draft.snapshot, metadata: entry.draft.metadata)
        }
        try JSONEncoder().encode(index).write(to: indexURL, options: .atomic)
    }

    private func slot(for id: UUID) -> PhotoDraftRecoveryStore {
        if let slot = slots[id] { return slot }
        let created = PhotoDraftRecoveryStore(directory: directory.appendingPathComponent(id.uuidString, isDirectory: true))
        slots[id] = created
        return created
    }
}

/// Coalesces committed revisions from the product windows into a single restart layout.
@MainActor
@Observable
final class CompositorWorkspaceRecovery {
    private let store: CompositorWorkspaceDraftStore
    private let workspaces = NSHashTable<ProjectWorkspace>.weakObjects()
    @ObservationIgnored private weak var active: ProjectWorkspace?
    private var started = false
    private var restoring = false
    private var committed: [UUID: WorkspaceDraftRevision] = [:]
    private var pending: Task<Void, Never>?
    private var writing: Task<Void, Error>?
    private(set) var errorMessage: String?

    init(directory: URL, legacyDirectory: URL) {
        store = CompositorWorkspaceDraftStore(directory: directory, legacyDirectory: legacyDirectory)
    }

    func register(_ workspace: ProjectWorkspace) {
        workspaces.add(workspace)
    }

    func restoreOnce(in workspace: ProjectWorkspace) async {
        guard !started else { return }
        started = true
        restoring = true
        workspace.isManaging = true
        defer {
            workspace.isManaging = false
            restoring = false
        }
        do {
            let recovered = try await store.load()
            workspace.installRecoveredTabs(recovered)
            active = workspace
            if recovered.unavailableTabs > 0 {
                errorMessage = String(localized: "有草稿无法恢复。已恢复可读取的工程，可手动打开其他已保存的工程。")
            }
        } catch {
            errorMessage = String(localized: "无法读取上次工作区。工程文件仍可手动打开。")
        }
    }

    func noteBusyWorkspace() {
        errorMessage = String(localized: "修图仍在处理。请等待或关闭当前面板后重试退出。")
    }

    func schedule(from workspace: ProjectWorkspace) {
        guard started, !restoring else { return }
        active = workspace
        pending?.cancel()
        pending = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .milliseconds(250)) }
            catch { return }
            guard let self else { return }
            self.pending = nil
            _ = await self.flush()
        }
    }

    @discardableResult
    func flush() async -> Bool {
        pending?.cancel()
        pending = nil
        // A second caller captures its versions after the preceding disk transaction finishes.
        while let previous = writing {
            _ = await previous.result
            if writing == previous { writing = nil }
        }
        let projectWorkspaces = workspaces.allObjects
        let tabs = projectWorkspaces.flatMap(\.tabs).filter { $0.session.document != nil }
        let revisions = Dictionary(uniqueKeysWithValues: tabs.map { ($0.id, $0.draftRevision) })
        let index = CompositorWorkspaceDraftStore.Index(
            tabs: tabs.map(\.id),
            selected: active?.current.id ?? projectWorkspaces.first?.current.id
        )
        let date = Date()
        let entries = tabs.compactMap { tab -> CompositorWorkspaceDraftStore.Entry? in
            guard committed[tab.id] != revisions[tab.id], let snapshot = tab.session.projectSnapshot() else { return nil }
            let metadata = tab.controller.persistence.metadata(
                for: tab.session, title: tab.title, documentID: snapshot.manifest.documentID, at: date
            )
            return .init(tabID: tab.id, draft: RestoredPhotoDraft(snapshot: snapshot, metadata: metadata))
        }
        let store = self.store
        let task = Task { try await store.save(entries, index: index) }
        writing = task
        defer { if writing == task { writing = nil } }
        do {
            try await task.value
            committed = revisions
            errorMessage = nil
            return true
        } catch {
            errorMessage = String(localized: "无法自动保存草稿。请检查本机存储后重试，或先手动保存工程。")
            return false
        }
    }
}

nonisolated struct WorkspaceDraftRevision: Equatable, Sendable {
    let tabID: UUID
    let documentID: UUID?
    let revision: UUID
    let savedRevision: UUID?
    let projectURL: URL?
    let title: String
}
