import Foundation

/// A user-curated "拾光盒 (LightBox)" created from a saved photo memory,
/// carrying a custom title, category, and story text displayed in the homepage 3D archive.
public struct MemoryLightBox: Equatable, Hashable, Codable, Sendable, Identifiable {
    public let id: UUID
    public let memoryID: ProjectID
    public var title: String
    public var subtitle: String
    public var category: String
    public var story: String
    public var isFavorite: Bool
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        memoryID: ProjectID,
        title: String,
        subtitle: String = "光影记忆 · 定制拾光盒",
        category: String = "记忆拾光盒",
        story: String,
        isFavorite: Bool = false,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.memoryID = memoryID
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.title = cleanTitle.isEmpty ? "未命名拾光盒" : cleanTitle
        let cleanSub = subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        self.subtitle = cleanSub.isEmpty ? "光影记忆 · 定制拾光盒" : cleanSub
        let cleanCat = category.trimmingCharacters(in: .whitespacesAndNewlines)
        self.category = cleanCat.isEmpty ? "记忆拾光盒" : cleanCat
        self.story = story.trimmingCharacters(in: .whitespacesAndNewlines)
        self.isFavorite = isFavorite
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public func matches(query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        let tokens = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
        let haystack = "\(title) \(subtitle) \(category) \(story)"
        return tokens.allSatisfy { haystack.localizedStandardContains($0) }
    }
}

/// Pure-Foundation persisted collection of user-created Memory LightBoxes ordered by update time descending.
public struct MemoryLightBoxCollection: Equatable, Codable, Sendable {
    public static let schemaVersion = 1

    public private(set) var items: [MemoryLightBox]

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case items
    }

    public init(items: [MemoryLightBox] = []) {
        self.items = Self.normalize(items)
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let version = try container.decode(Int.self, forKey: .schemaVersion)
        guard version == Self.schemaVersion else {
            throw DecodingError.dataCorruptedError(
                forKey: .schemaVersion,
                in: container,
                debugDescription: "Unsupported MemoryLightBoxCollection schema version"
            )
        }
        let decoded = try container.decode([MemoryLightBox].self, forKey: .items)
        self.items = Self.normalize(decoded)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(Self.schemaVersion, forKey: .schemaVersion)
        try container.encode(items, forKey: .items)
    }

    /// Inserts or updates a LightBox uniquely keyed by its linked `memoryID`.
    @discardableResult
    public mutating func upsert(_ box: MemoryLightBox) -> MemoryLightBox {
        let existing = items.first { $0.memoryID == box.memoryID || $0.id == box.id }
        let merged = MemoryLightBox(
            id: existing?.id ?? box.id,
            memoryID: box.memoryID,
            title: box.title,
            subtitle: box.subtitle,
            category: box.category,
            story: box.story,
            isFavorite: box.isFavorite,
            createdAt: existing?.createdAt ?? box.createdAt,
            updatedAt: box.updatedAt
        )
        items.removeAll { $0.id == merged.id || $0.memoryID == merged.memoryID }
        items.append(merged)
        items.sort(by: Self.isOrderedBefore)
        return merged
    }

    public mutating func remove(id: UUID) {
        items.removeAll { $0.id == id }
    }

    public mutating func remove(memoryID: ProjectID) {
        items.removeAll { $0.memoryID == memoryID }
    }

    @discardableResult
    public mutating func toggleFavorite(id: UUID, at date: Date = .now) -> Bool {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return false }
        items[idx].isFavorite.toggle()
        items[idx].updatedAt = date
        return items[idx].isFavorite
    }

    public func item(forMemoryID memoryID: ProjectID) -> MemoryLightBox? {
        items.first { $0.memoryID == memoryID }
    }

    public func search(query: String) -> [MemoryLightBox] {
        items.filter { $0.matches(query: query) }
    }

    private static func normalize(_ raw: [MemoryLightBox]) -> [MemoryLightBox] {
        var byMemory: [ProjectID: MemoryLightBox] = [:]
        for item in raw {
            if let existing = byMemory[item.memoryID] {
                if item.updatedAt >= existing.updatedAt {
                    byMemory[item.memoryID] = item
                }
            } else {
                byMemory[item.memoryID] = item
            }
        }
        return byMemory.values.sorted(by: isOrderedBefore)
    }

    private static func isOrderedBefore(_ lhs: MemoryLightBox, _ rhs: MemoryLightBox) -> Bool {
        if lhs.updatedAt != rhs.updatedAt {
            return lhs.updatedAt > rhs.updatedAt
        }
        return lhs.id.uuidString < rhs.id.uuidString
    }
}
