import Foundation

/// Represents a single readable keepsake slip in the Easter Egg sheet.
public struct GiftEasterEggSlip: Identifiable, Equatable, Sendable {
    public let id: Int
    public let title: String
    public let body: String
    public let isCustom: Bool

    public init(id: Int, title: String, body: String, isCustom: Bool) {
        self.id = id
        self.title = title
        self.body = body
        self.isCustom = isCustom
    }

    public static let defaultSlips: [GiftEasterEggSlip] = [
        GiftEasterEggSlip(
            id: 0,
            title: "第一签 · 给新的一岁",
            body: "愿这一年的每一天，都像刚翻开的纸页一样轻松自在，有好天气，也有值得慢慢回味的小确幸。",
            isCustom: false
        ),
        GiftEasterEggSlip(
            id: 1,
            title: "第二签 · 关于光影",
            body: "修过的照片、拼好的短片和剪下的片段，都会安静地留在这台 Mac 里，不上传云端，只为你保存。",
            isCustom: false
        ),
        GiftEasterEggSlip(
            id: 2,
            title: "第三签 · 关于日常",
            body: "忙的时候记得给自己留十分钟喝杯热饮，拍下窗外的晚霞，回头看时都是发亮的记忆。",
            isCustom: false
        ),
        GiftEasterEggSlip(
            id: 3,
            title: "第四签 · 随时回来",
            body: "无论今天是不是生日，都可以随时打开全屏生日模式点亮蜡烛，把这一刻的心愿收进拾光簿。",
            isCustom: false
        ),
    ]

    /// Parses optional multi-slip custom Easter Egg content separated by `---` lines.
    public static func parseSlips(from rawText: String?) -> [GiftEasterEggSlip] {
        guard let rawText else { return defaultSlips }
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return defaultSlips }

        let lines = trimmed.components(separatedBy: .newlines)
        var blocks: [String] = []
        var current: [String] = []
        for line in lines {
            if line.trimmingCharacters(in: .whitespaces) == "---" {
                let block = current.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                if !block.isEmpty {
                    blocks.append(block)
                }
                current = []
            } else {
                current.append(line)
            }
        }
        let trailing = current.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        if !trailing.isEmpty {
            blocks.append(trailing)
        }
        guard !blocks.isEmpty else { return defaultSlips }

        if blocks.count == 1 {
            return [GiftEasterEggSlip(id: 0, title: "给你的悄悄话", body: blocks[0], isCustom: true)]
        }
        return blocks.enumerated().map { index, body in
            GiftEasterEggSlip(id: index, title: "悄悄话 · 第 \(index + 1) 签", body: body, isCustom: true)
        }
    }
}

/// Summarizes a warm commemorative milestone card derived from calendar metrics.
public struct GiftMilestone: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let value: String
    public let detail: String

    public init(id: String, label: String, value: String, detail: String) {
        self.id = id
        self.label = label
        self.value = value
        self.detail = detail
    }

    public static func milestones(birthday: LocalDay?, metrics: GiftMetrics?) -> [GiftMilestone] {
        var result: [GiftMilestone] = []
        if let metrics {
            if metrics.isBirthday {
                let ageText = metrics.age.map { "第 \($0) 岁" } ?? "生日快乐"
                result.append(GiftMilestone(
                    id: "birthday-today",
                    label: "特别的日子",
                    value: "今天是生日",
                    detail: "祝你\(ageText)，常有好光景"
                ))
            } else if let days = metrics.daysUntilBirthday {
                let dateText = birthday.map { "\($0.month) 月 \($0.day) 日" } ?? "下一次生日"
                result.append(GiftMilestone(
                    id: "birthday-countdown",
                    label: "生日倒计时",
                    value: "还有 \(days) 天",
                    detail: "\(dateText) 一起庆祝"
                ))
            }

            if let metDays = metrics.daysSinceMeeting {
                let step = metDays < 100 ? 100 : (metDays < 1000 ? 100 : 500)
                let nextMark = ((metDays / step) + 1) * step
                let remaining = max(1, nextMark - metDays)
                result.append(GiftMilestone(
                    id: "meeting-days",
                    label: "相识纪念",
                    value: "已相识 \(metDays) 天",
                    detail: "距第 \(nextMark) 天还有 \(remaining) 天"
                ))
            }
        }

        if result.isEmpty {
            result.append(GiftMilestone(
                id: "default-keepsake",
                label: "专属拾光簿",
                value: "离线私密珍藏",
                detail: "所有照片、短片与心愿仅存本机"
            ))
            result.append(GiftMilestone(
                id: "default-wish",
                label: "随时许个愿",
                value: "吹灭蜡烛 · 写便签",
                detail: "把今天的心情与想法悄悄留下来"
            ))
        }
        return result
    }
}

/// Curated warm blessings displayed after blowing out the birthday candles.
public enum GiftCandleBlessing {
    public static let messages: [String] = [
        "愿望已悄悄收进拾光簿，愿这一岁所念皆如愿。",
        "烛光熄灭的那一刻，好运和好天气正在路上。",
        "愿你常有自在的心情、闪闪发亮的照片与温柔日常。",
        "新的一岁不必急着赶路，把喜欢的瞬间都慢慢收藏。",
    ]

    public static func message(forWishIndex index: Int) -> String {
        guard !messages.isEmpty else { return "" }
        let normalized = ((index % messages.count) + messages.count) % messages.count
        return messages[normalized]
    }
}

/// A personal offline wish note written by the recipient on this Mac.
public struct WishNote: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let text: String
    public let createdAt: Date

    public init?(text: String, id: UUID = UUID(), createdAt: Date = Date()) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        self.id = id
        self.text = cleaned
        self.createdAt = createdAt
    }
}

/// Persists wish notes offline as atomic JSON inside the local application directory.
public struct WishNoteArchive: Sendable {
    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public func load() throws -> [WishNote] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return []
        }
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([WishNote].self, from: data)
    }

    public func save(_ notes: [WishNote]) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(notes)
        try data.write(to: fileURL, options: .atomic)
    }

    @discardableResult
    public func append(text: String, at date: Date = Date()) throws -> WishNote? {
        guard let note = WishNote(text: text, createdAt: date) else { return nil }
        var notes = (try? load()) ?? []
        notes.insert(note, at: 0)
        try save(notes)
        return note
    }

    @discardableResult
    public func delete(id: UUID) throws -> [WishNote] {
        var notes = (try? load()) ?? []
        notes.removeAll { $0.id == id }
        try save(notes)
        return notes
    }
}
