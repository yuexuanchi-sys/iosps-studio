import AppKit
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
        let usedFallbackIndex: Bool
        var persistedTabIDs: Set<UUID> = []
    }

    private let directory: URL
    private let legacy: PhotoDraftRecoveryStore
    private var slots: [UUID: PhotoDraftRecoveryStore] = [:]
    private var indexURL: URL { directory.appendingPathComponent("workspace.json") }
    private var backupIndexURL: URL { directory.appendingPathComponent("workspace-backup.json") }

    init(directory: URL, legacyDirectory: URL) {
        self.directory = directory
        legacy = PhotoDraftRecoveryStore(directory: legacyDirectory)
    }

    func load() async throws -> Recovery {
        let primary = try readIndex(at: indexURL)
        if let index = try primary ?? readIndex(at: backupIndexURL) {
            let entries = await loadSlots(index.tabs)
            return Recovery(entries: entries, selected: index.selected, unavailableTabs: index.tabs.count - entries.count,
                            usedFallbackIndex: primary == nil, persistedTabIDs: Set(entries.map(\.tabID)))
        }

        let fm = FileManager.default
        guard !fm.fileExists(atPath: indexURL.path), !fm.fileExists(atPath: backupIndexURL.path) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        // The first transaction can publish one or more slots before it publishes an index.
        if fm.fileExists(atPath: directory.path) {
            let ids = try fm.contentsOfDirectory(atPath: directory.path).compactMap { UUID(uuidString: $0) }
            let entries = await loadSlots(ids).sorted {
                ($0.draft.metadata.updatedAt, $0.tabID.uuidString) < ($1.draft.metadata.updatedAt, $1.tabID.uuidString)
            }
            if !entries.isEmpty {
                return Recovery(entries: entries, selected: entries.last?.tabID, unavailableTabs: ids.count - entries.count,
                                usedFallbackIndex: true, persistedTabIDs: Set(entries.map(\.tabID)))
            }
        }
        let old = await legacy.loadLatestValid()
        let entries = old.map { [Entry(tabID: UUID(), draft: $0)] } ?? []
        return Recovery(entries: entries, selected: entries.first?.tabID, unavailableTabs: 0, usedFallbackIndex: false)
    }

    func save(_ entries: [Entry], index: Index) async throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for entry in entries {
            try await slot(for: entry.tabID).save(snapshot: entry.draft.snapshot, metadata: entry.draft.metadata)
        }
        // Both records describe the committed tab layout. Prepare the fallback before publishing the primary.
        let indexBytes = try JSONEncoder().encode(index)
        try indexBytes.write(to: backupIndexURL, options: .atomic)
        try indexBytes.write(to: indexURL, options: .atomic)
    }

    private func readIndex(at url: URL) throws -> Index? {
        do {
            let bytes = try Data(contentsOf: url)
            guard let index = try? JSONDecoder().decode(Index.self, from: bytes),
                  Set(index.tabs).count == index.tabs.count else { return nil }
            return index
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return nil
        }
    }

    private func loadSlots(_ ids: [UUID]) async -> [Entry] {
        var entries: [Entry] = []
        for id in ids {
            if let draft = await slot(for: id).loadLatestValid() {
                entries.append(Entry(tabID: id, draft: draft))
            }
        }
        return entries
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
    private var restoreFailed = false
    private var committed: [UUID: WorkspaceDraftRevision] = [:]
    private var persistedTabs: Set<UUID> = []
    private var pending: Task<Void, Never>?
    private var writing: Task<Void, Error>?
    private(set) var errorMessage: String?
    private(set) var recoveryMessage: String?

    init(directory: URL, legacyDirectory: URL) {
        store = CompositorWorkspaceDraftStore(directory: directory, legacyDirectory: legacyDirectory)
    }

    func register(_ workspace: ProjectWorkspace) {
        workspace.draftRecovery = self
        workspaces.add(workspace)
    }

    func commitRecoveryCopy(_ tab: ProjectTab) async -> Bool {
        _ = await flush()
        return persistedTabs.contains(tab.id) && committed[tab.id] == tab.draftRevision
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
            await workspace.installRecoveredTabs(recovered)
            persistedTabs = recovered.persistedTabIDs
            active = workspace
            if recovered.unavailableTabs > 0 {
                recoveryMessage = String(localized: "有草稿无法恢复。已恢复可读取的工程，可手动打开其他已保存的工程。")
            } else if recovered.usedFallbackIndex {
                recoveryMessage = String(localized: "已从备用记录找回工作区，请核对标签顺序。")
            }
        } catch {
            restoreFailed = true
            recoveryMessage = String(localized: "无法读取上次工作区，已保留原草稿记录。工程文件仍可手动打开和保存。")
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
        guard !restoreFailed else {
            return projectWorkspaces.allSatisfy { $0.tabs.allSatisfy { !$0.session.isModified } }
        }
        let allTabs = projectWorkspaces.flatMap(\.tabs).filter { $0.session.document != nil }
        let readyWorkspaces = projectWorkspaces.filter(\.canCaptureDrafts)
        let allReady = readyWorkspaces.count == projectWorkspaces.count
        let readyTabs = readyWorkspaces.flatMap(\.tabs).filter { $0.session.document != nil }
        let readyIDs = Set(readyTabs.map(\.id))
        let allIDs = Set(allTabs.map(\.id))
        var revisions = committed.filter { allIDs.contains($0.key) }
        for tab in readyTabs { revisions[tab.id] = tab.draftRevision }
        let date = Date()
        let entries = allTabs.compactMap { tab -> CompositorWorkspaceDraftStore.Entry? in
            guard readyIDs.contains(tab.id), committed[tab.id] != revisions[tab.id],
                  let snapshot = tab.session.projectSnapshot() else { return nil }
            let metadata = tab.controller.persistence.metadata(
                for: tab.session, title: tab.title, documentID: snapshot.manifest.documentID, at: date,
                savedProjectDigest: tab.controller.draftSourceDigest
            )
            return .init(tabID: tab.id, draft: RestoredPhotoDraft(snapshot: snapshot, metadata: metadata))
        }
        guard allReady || !entries.isEmpty else { return false }
        let available = persistedTabs.union(entries.map(\.tabID))
        let focused = projectWorkspaces.first { $0.window?.isKeyWindow == true } ?? active
        let index = CompositorWorkspaceDraftStore.Index(
            tabs: allTabs.map(\.id).filter { available.contains($0) },
            selected: focused?.current.id ?? projectWorkspaces.first?.current.id
        )
        let savedRevisions = revisions
        let store = self.store
        let task = Task { @MainActor in
            try await store.save(entries, index: index)
            committed = savedRevisions
            persistedTabs = Set(index.tabs)
        }
        writing = task
        defer { if writing == task { writing = nil } }
        do {
            try await task.value
            errorMessage = nil
            return allReady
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
