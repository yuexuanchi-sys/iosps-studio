import Foundation
import XCTest
@testable import GiftKit

final class GiftPersonalizationTests: XCTestCase {
    func testEasterEggSlipParsingSupportsDefaultsSingleAndMultiSlips() {
        let defaults = GiftEasterEggSlip.parseSlips(from: nil)
        XCTAssertEqual(defaults.count, 4)
        XCTAssertTrue(defaults.allSatisfy { !$0.isCustom && !$0.body.isEmpty })

        let blankDefaults = GiftEasterEggSlip.parseSlips(from: "   \n  ")
        XCTAssertEqual(blankDefaults, defaults)

        let single = GiftEasterEggSlip.parseSlips(from: "这是一条专属悄悄话。")
        XCTAssertEqual(single.count, 1)
        XCTAssertTrue(single[0].isCustom)
        XCTAssertEqual(single[0].body, "这是一条专属悄悄话。")

        let multi = GiftEasterEggSlip.parseSlips(from: "第一段秘密\n---\n第二段秘密\n---\n\n第三段秘密")
        XCTAssertEqual(multi.count, 3)
        XCTAssertEqual(multi.map(\.body), ["第一段秘密", "第二段秘密", "第三段秘密"])
        XCTAssertEqual(multi[1].title, "悄悄话 · 第 2 签")
        XCTAssertTrue(multi.allSatisfy(\.isCustom))
    }

    func testMilestonesHandlePublicDefaultAndPersonalDates() throws {
        let defaults = GiftMilestone.milestones(birthday: nil, metrics: nil)
        XCTAssertEqual(defaults.count, 2)
        XCTAssertEqual(defaults[0].id, "default-keepsake")

        let birthday = try LocalDay(isoDate: "2000-06-15")
        let metOn = try LocalDay(isoDate: "2023-01-01")
        let today = try LocalDay(isoDate: "2025-06-10")
        let metrics = GiftCalendar.metrics(on: today, birthday: birthday, metOn: metOn)
        let personal = GiftMilestone.milestones(birthday: birthday, metrics: metrics)
        XCTAssertEqual(personal.map(\.id), ["birthday-countdown", "meeting-days"])
        XCTAssertTrue(personal[0].value.contains("5 天"))
        XCTAssertTrue(personal[1].value.contains("已相识"))
        XCTAssertTrue(personal[1].detail.contains("第 900 天"))

        let onBirthday = GiftCalendar.metrics(on: try LocalDay(isoDate: "2025-06-15"), birthday: birthday, metOn: metOn)
        let birthdayCards = GiftMilestone.milestones(birthday: birthday, metrics: onBirthday)
        XCTAssertEqual(birthdayCards.first?.id, "birthday-today")
        XCTAssertTrue(birthdayCards.first?.detail.contains("25 岁") == true)
    }

    func testCandleBlessingWrapsSafely() {
        XCTAssertFalse(GiftCandleBlessing.message(forWishIndex: 0).isEmpty)
        XCTAssertEqual(
            GiftCandleBlessing.message(forWishIndex: GiftCandleBlessing.messages.count),
            GiftCandleBlessing.message(forWishIndex: 0)
        )
        XCTAssertFalse(GiftCandleBlessing.message(forWishIndex: -1).isEmpty)
    }

    func testWishNoteArchivePersistsAndDeletesAtomically() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("WishNotes/wish-notes.json")
        let archive = WishNoteArchive(fileURL: file)

        XCTAssertEqual(try archive.load(), [])
        XCTAssertNil(try archive.append(text: "   \n  "))

        let t1 = Date(timeIntervalSince1970: 1_765_000_000)
        let t2 = Date(timeIntervalSince1970: 1_765_000_600)
        let first = try XCTUnwrap(try archive.append(text: "今年一起去看海", at: t1))
        let second = try XCTUnwrap(try archive.append(text: "拍一本胶片感相册", at: t2))

        let reloaded = try WishNoteArchive(fileURL: file).load()
        XCTAssertEqual(reloaded, [second, first])

        let remaining = try archive.delete(id: second.id)
        XCTAssertEqual(remaining, [first])
        XCTAssertEqual(try WishNoteArchive(fileURL: file).load(), [first])
    }
}
