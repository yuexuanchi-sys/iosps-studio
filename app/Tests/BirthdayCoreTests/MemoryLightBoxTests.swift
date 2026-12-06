import BirthdayCore
import Foundation
import XCTest

final class MemoryLightBoxTests: XCTestCase {
    func testNormalizationDefaultsUpsertDeduplicationAndSearch() throws {
        let memA = ProjectID()
        let memB = ProjectID()
        let t1 = Date(timeIntervalSince1970: 1_700_000_100)
        let t2 = Date(timeIntervalSince1970: 1_700_000_200)
        let t3 = Date(timeIntervalSince1970: 1_700_000_300)

        let blank = MemoryLightBox(memoryID: memA, title: "   ", category: "  ", story: "  海边日落  ", createdAt: t1, updatedAt: t1)
        XCTAssertEqual(blank.title, "未命名拾光盒")
        XCTAssertEqual(blank.category, "记忆拾光盒")
        XCTAssertEqual(blank.story, "海边日落")

        var collection = MemoryLightBoxCollection()
        let first = collection.upsert(MemoryLightBox(
            memoryID: memA,
            title: "初秋银杏大道",
            subtitle: "1920 × 1080",
            category: "旅途拾光",
            story: "在金黄色的落叶下拍下的第一张胶片感照片",
            createdAt: t1,
            updatedAt: t1
        ))
        let second = collection.upsert(MemoryLightBox(
            memoryID: memB,
            title: "生日蛋糕烛光",
            subtitle: "2400 × 1800",
            category: "生日瞬间",
            story: "吹灭三支蜡烛前定格的温柔暖光",
            createdAt: t2,
            updatedAt: t2
        ))

        XCTAssertEqual(collection.items.count, 2)
        XCTAssertEqual(collection.items.first?.id, second.id)

        // Upserting same memoryID updates in place without duplicating.
        let updatedFirst = collection.upsert(MemoryLightBox(
            id: UUID(),
            memoryID: memA,
            title: "初秋银杏 · 典藏版",
            subtitle: "1920 × 1080",
            category: "旅途拾光",
            story: "更新后的故事说明：金秋午后阳光",
            createdAt: t1,
            updatedAt: t3
        ))
        XCTAssertEqual(collection.items.count, 2)
        XCTAssertEqual(updatedFirst.id, first.id)
        XCTAssertEqual(collection.items.first?.id, first.id)
        XCTAssertEqual(collection.item(forMemoryID: memA)?.title, "初秋银杏 · 典藏版")

        // Search across title, category, and story text (multi-token).
        XCTAssertEqual(collection.search(query: "").count, 2)
        XCTAssertEqual(collection.search(query: "金秋 午后").map(\.id), [first.id])
        XCTAssertEqual(collection.search(query: "生日瞬间 蜡烛").map(\.id), [second.id])
        XCTAssertTrue(collection.search(query: "完全不匹配的关键词").isEmpty)

        // Toggle favorite & JSON round-trip.
        XCTAssertTrue(collection.toggleFavorite(id: second.id))
        XCTAssertEqual(collection.item(forMemoryID: memB)?.isFavorite, true)

        let data = try JSONEncoder().encode(collection)
        let decoded = try JSONDecoder().decode(MemoryLightBoxCollection.self, from: data)
        XCTAssertEqual(decoded, collection)

        // Remove cleanly.
        collection.remove(id: first.id)
        XCTAssertEqual(collection.items.map(\.id), [second.id])
        XCTAssertNil(collection.item(forMemoryID: memA))
    }
}
