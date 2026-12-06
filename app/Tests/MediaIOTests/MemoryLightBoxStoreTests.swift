import BirthdayCore
import Foundation
import MediaIO
import XCTest

final class MemoryLightBoxStoreTests: XCTestCase {
    func testEmptyLoadAtomicSaveReloadAndCorruptFailure() async throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("iosps-lightbox-store-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = MemoryLightBoxStore(directory: dir)
        let initial = try await store.load()
        XCTAssertTrue(initial.items.isEmpty)

        var collection = MemoryLightBoxCollection()
        let memID = ProjectID()
        let savedItem = collection.upsert(MemoryLightBox(
            memoryID: memID,
            title: "仲夏海风",
            subtitle: "1600 × 1200",
            category: "旅途拾光",
            story: "落日余晖洒在防波堤上，把那一刻封存进拾光盒。",
            isFavorite: true,
            createdAt: Date(timeIntervalSince1970: 1_760_000_000),
            updatedAt: Date(timeIntervalSince1970: 1_760_000_100)
        ))
        try await store.save(collection)

        let reloaded = try await MemoryLightBoxStore(directory: dir).load()
        XCTAssertEqual(reloaded.items.count, 1)
        XCTAssertEqual(reloaded.items.first, savedItem)
        XCTAssertEqual(reloaded.items.first?.isFavorite, true)

        // Corrupt JSON surfaces a real decoding error rather than silently wiping.
        try Data("{corrupt-json".utf8).write(to: store.indexURL)
        do {
            _ = try await store.load()
            XCTFail("Expected corrupt index to throw")
        } catch {
            // Expected error path
        }
    }
}
