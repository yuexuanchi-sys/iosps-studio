import BirthdayCore
import DesignSystem
import Foundation
import MediaIO
import Observation

/// Manages user-created Memory LightBoxes ("作品回忆制成拾光盒") offline persistence and builds
/// the unified archive catalog (5 core module LightBoxes + N custom Memory LightBoxes) for the
/// Homepage 3D Optical Archive Hall, Archive Intro sheet, Archive Search, and 360° Inspector.
@MainActor
@Observable
final class MemoryLightBoxSession {
    private let store: MemoryLightBoxStore
    private(set) var collection = MemoryLightBoxCollection()
    private(set) var lastNotice: String?
    private(set) var revision: Int = 0

    var items: [MemoryLightBox] { collection.items }
    var count: Int { collection.items.count }

    init(store: MemoryLightBoxStore) {
        self.store = store
    }

    func reload() async {
        do {
            collection = try await store.load()
            revision += 1
        } catch {
            lastNotice = String(localized: "无法读取本机拾光盒索引，已保留当前典藏列表。")
        }
    }

    func lightBox(for memoryID: ProjectID) -> MemoryLightBox? {
        collection.item(forMemoryID: memoryID)
    }

    func contains(memoryID: ProjectID) -> Bool {
        collection.item(forMemoryID: memoryID) != nil
    }

    @discardableResult
    func saveLightBox(
        for memory: ResolvedPhotoMemory,
        title: String,
        subtitle: String,
        category: String,
        story: String,
        isFavorite: Bool? = nil,
        at date: Date = .now
    ) async -> MemoryLightBox? {
        let existing = collection.item(forMemoryID: memory.id)
        let box = MemoryLightBox(
            id: existing?.id ?? UUID(),
            memoryID: memory.id,
            title: title,
            subtitle: subtitle,
            category: category,
            story: story,
            isFavorite: isFavorite ?? existing?.isFavorite ?? false,
            createdAt: existing?.createdAt ?? date,
            updatedAt: date
        )
        let saved = collection.upsert(box)
        do {
            try await store.save(collection)
            lastNotice = String(localized: "已将「\(saved.title)」制成拾光盒并收进主页典藏。")
            revision += 1
            return saved
        } catch {
            lastNotice = String(localized: "无法保存拾光盒，请检查本机存储权限。")
            return nil
        }
    }

    @discardableResult
    func updateStory(
        lightBoxID: UUID,
        title: String,
        category: String,
        story: String,
        at date: Date = .now
    ) async -> MemoryLightBox? {
        guard let existing = collection.items.first(where: { $0.id == lightBoxID }) else { return nil }
        let updated = MemoryLightBox(
            id: existing.id,
            memoryID: existing.memoryID,
            title: title,
            subtitle: existing.subtitle,
            category: category,
            story: story,
            isFavorite: existing.isFavorite,
            createdAt: existing.createdAt,
            updatedAt: date
        )
        let saved = collection.upsert(updated)
        do {
            try await store.save(collection)
            lastNotice = String(localized: "已更新拾光盒「\(saved.title)」的说明。")
            revision += 1
            return saved
        } catch {
            lastNotice = String(localized: "无法更新拾光盒，请重试。")
            return nil
        }
    }

    func remove(lightBoxID: UUID) async {
        collection.remove(id: lightBoxID)
        do {
            try await store.save(collection)
            lastNotice = String(localized: "已从主页典藏移出该拾光盒（原作品回忆完整保留）。")
            revision += 1
        } catch {
            lastNotice = String(localized: "移出拾光盒失败，请重试。")
        }
    }

    func toggleFavorite(lightBoxID: UUID) async {
        _ = collection.toggleFavorite(id: lightBoxID)
        do {
            try await store.save(collection)
            revision += 1
        } catch {
            lastNotice = String(localized: "保存收藏状态失败。")
        }
    }

    func search(query: String) -> [MemoryLightBox] {
        collection.search(query: query)
    }

    /// Builds the full unified catalog combining the 5 core module LightBoxes (`NO.001`–`NO.005`)
    /// with all user-created Memory LightBoxes (`NO.006`+), pairing each with its verified local photo cover.
    func buildArchiveCatalog(
        wishes: String?,
        memories: [ResolvedPhotoMemory]
    ) -> [ArchiveLightBoxItem] {
        var result = ArchiveLightBoxItem.defaultCoreModules(wishes: wishes)
        let memoriesByID = Dictionary(uniqueKeysWithValues: memories.map { ($0.id, $0) })
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy·MM·dd"

        for (offset, box) in collection.items.enumerated() {
            let number = result.count + 1
            let code = String(format: "NO.%03d", number)
            let resolved = memoriesByID[box.memoryID]
            let photoURL = resolved?.previewImageURL ?? resolved?.previewThumbnailURL
            let memoryKey = box.memoryID.rawValue.uuidString
            let stagePhotoURL = photoURL != nil ? "shiguangbu-stage://memory-photo/\(memoryKey).png?v=\(revision)_\(offset)" : nil
            let resolution = resolved.map { "\($0.entry.pixelWidth) × \($0.entry.pixelHeight) px" }
            let dateStr = formatter.string(from: resolved?.entry.savedAt ?? box.createdAt)

            result.append(ArchiveLightBoxItem(
                id: Self.stageItemID(for: box.id),
                code: code,
                kind: .memory,
                title: box.title,
                subtitle: box.subtitle,
                category: box.category,
                collectionName: "作品回忆 · 定制拾光盒",
                story: box.story.isEmpty ? "珍藏于拾光簿的一帧专属回忆，可随时抽出端详或回到修图工坊继续打磨。" : box.story,
                dateLabel: dateStr,
                resolutionLabel: resolution,
                photoURL: photoURL,
                stagePhotoURLString: stagePhotoURL,
                memoryIDString: memoryKey,
                isFavorite: box.isFavorite,
                destination: .memories,
                accentHex: "#B57E48"
            ))
        }
        return result
    }

    static func stageItemID(for lightBoxID: UUID) -> String {
        "memory-box-\(lightBoxID.uuidString)"
    }

    static func lightBoxUUID(fromStageItemID id: String) -> UUID? {
        guard id.hasPrefix("memory-box-") else { return nil }
        return UUID(uuidString: String(id.dropFirst("memory-box-".count)))
    }
}
