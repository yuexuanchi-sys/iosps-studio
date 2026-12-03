import XCTest
@testable import TemplateKit

final class PhotoCollageLayoutTests: XCTestCase {
    func testGridFitsNineAndCentersIncompleteRows() throws {
        let source = PhotoCollageInput(width: 480, height: 320)
        let nine = try PhotoCollageLayout.make(mode: .grid, photos: Array(repeating: source, count: 9), gap: 12)
        XCTAssertEqual([nine.width, nine.height, nine.frames.count], [1200, 1200, 9])
        XCTAssertEqual(nine.frames[0].x, 12, accuracy: 1e-6)
        XCTAssertEqual(nine.frames[8].x + nine.frames[8].width, 1188, accuracy: 1e-6)
        let five = try PhotoCollageLayout.make(mode: .grid, photos: Array(repeating: source, count: 5), gap: 12)
        XCTAssertGreaterThan(five.frames[3].x, five.frames[0].x)
    }

    func testFreeOffsetsClampAndLongStripKeepsOrderAndRatios() throws {
        let wide = PhotoCollageInput(width: 800, height: 200, horizontal: -5, vertical: 5)
        let tall = PhotoCollageInput(width: 200, height: 800)
        let free = try PhotoCollageLayout.make(mode: .free, photos: [wide, tall], gap: 24)
        XCTAssertEqual(free.frames[0].x, 0)
        XCTAssertEqual(free.frames[0].y + free.frames[0].height, Double(free.height))
        let strip = try PhotoCollageLayout.make(mode: .long, photos: [wide, tall], gap: 12)
        XCTAssertLessThan(strip.frames[0].height, strip.frames[1].height)
        XCTAssertEqual(strip.frames[1].y, strip.frames[0].y + strip.frames[0].height + 12, accuracy: 1e-6)
        XCTAssertEqual(strip.frames[1].height / strip.frames[1].width, 4, accuracy: 1e-6)
        let extreme = PhotoCollageInput(width: 1, height: 20_000)
        let capped = try PhotoCollageLayout.make(mode: .long, photos: [wide, extreme], gap: 48)
        XCTAssertLessThanOrEqual(capped.height, PhotoCollageLayout.maximumLongHeight)
        XCTAssertTrue(capped.frames.allSatisfy { $0.width >= 1 && $0.height >= 1 })
    }

    func testHorizontalLongStripKeepsOrderRatiosAndWidthCap() throws {
        let wide = PhotoCollageInput(width: 800, height: 200)
        let tall = PhotoCollageInput(width: 200, height: 800)
        let strip = try PhotoCollageLayout.make(mode: .horizontalLong, photos: [wide, tall], gap: 12)
        XCTAssertGreaterThan(strip.frames[0].width, strip.frames[1].width)
        XCTAssertEqual(strip.frames[1].x, strip.frames[0].x + strip.frames[0].width + 12, accuracy: 1e-6)
        XCTAssertEqual(strip.frames[0].width / strip.frames[0].height, 4, accuracy: 1e-6)
        XCTAssertEqual(strip.frames[1].height / strip.frames[1].width, 4, accuracy: 1e-6)
        let extreme = PhotoCollageInput(width: 20_000, height: 1)
        let capped = try PhotoCollageLayout.make(mode: .horizontalLong, photos: [tall, extreme], gap: 48)
        XCTAssertLessThanOrEqual(capped.width, PhotoCollageLayout.maximumLongWidth)
        XCTAssertTrue(capped.frames.allSatisfy { $0.width >= 1 && $0.height >= 1 })
    }

    func testRejectsInvalidPhotoCountsAndGeometry() {
        XCTAssertThrowsError(try PhotoCollageLayout.make(mode: .grid, photos: [], gap: 12))
        XCTAssertThrowsError(try PhotoCollageLayout.make(mode: .horizontalLong, photos: [PhotoCollageInput(width: 200, height: 100)], gap: 12))
        let valid = PhotoCollageInput(width: 200, height: 100)
        let invalid = PhotoCollageInput(width: 0, height: 120)
        XCTAssertThrowsError(try PhotoCollageLayout.make(mode: .long, photos: [valid, invalid], gap: 12))
        XCTAssertThrowsError(try PhotoCollageLayout.make(mode: .free, photos: Array(repeating: valid, count: 10), gap: 12))
    }
}
