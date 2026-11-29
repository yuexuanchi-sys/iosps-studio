import Foundation
import XCTest
@testable import TemplateKit

final class BirthdayPrintTemplateTests: XCTestCase {
    private let entry = """
        {"id":"test-card","title":"贺卡","kind":"card","paperRGB":16777215,"inkRGB":0,"accentRGB":590000,
         "photo":{"x":0.05,"y":0.1,"width":0.4,"height":0.8},
         "heading":{"x":0.5,"y":0.1,"width":0.4,"height":0.2},
         "message":{"x":0.5,"y":0.4,"width":0.4,"height":0.2},
         "sticker":{"x":0.5,"y":0.72,"width":0.2,"height":0.2},"stickerID":"warm-heart"}
        """

    func testCatalogPreservesOrderGeometryAndCanvasSizes() throws {
        let poster = entry.replacingOccurrences(of: "test-card", with: "test-poster")
            .replacingOccurrences(of: "\"kind\":\"card\"", with: "\"kind\":\"poster\"")
        let templates = try BirthdayPrintTemplateCatalog.decode(Data("[\(entry),\(poster)]".utf8))
        XCTAssertEqual(templates.map(\.id), ["test-card", "test-poster"])
        XCTAssertEqual(templates.map { $0.kind.pixelWidth }, [1500, 1200])
        XCTAssertEqual(templates.map { $0.kind.pixelHeight }, [1000, 1500])
        XCTAssertEqual(templates.first?.photo.width, 0.4)
    }

    func testRejectsDuplicatesAndFramesOutsideCanvas() {
        XCTAssertThrowsError(try BirthdayPrintTemplateCatalog.decode(Data("[\(entry),\(entry)]".utf8)))
        let overflow = entry.replacingOccurrences(of: "\"height\":0.8", with: "\"height\":0.99")
        XCTAssertThrowsError(try BirthdayPrintTemplateCatalog.decode(Data("[\(overflow)]".utf8)))
        XCTAssertThrowsError(try BirthdayPrintTemplateCatalog.decode(Data("[]".utf8)))
    }
}
