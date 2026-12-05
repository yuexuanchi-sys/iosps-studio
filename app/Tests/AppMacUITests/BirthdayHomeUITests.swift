import XCTest

final class BirthdayHomeUITests: XCTestCase {
    @MainActor
    func testAppStartsOnBirthdayHomeAndKeyboardOpensEasterEggEntry() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["birthday-title"].waitForExistence(timeout: 10))
        let wishes = app.staticTexts["birthday-wishes"]
        XCTAssertTrue(wishes.exists, "The birthday card must show a wish even when personal content is missing.")
        XCTAssertTrue(wishes.isHittable)
        let home = XCTAttachment(screenshot: app.windows["拾光簿"].screenshot())
        home.name = "birthday-home"
        home.lifetime = .keepAlways
        add(home)
        let egg = app.buttons["birthday-easter-egg"]
        XCTAssertTrue(egg.exists && egg.isEnabled && egg.isHittable)
        let control = XCTAttachment(screenshot: egg.screenshot())
        control.name = "birthday-egg-control"
        control.lifetime = .keepAlways
        add(control)

        app.typeKey("e", modifierFlags: [.command, .shift])
        XCTAssertTrue(app.staticTexts["birthday-easter-egg-notice"].waitForExistence(timeout: 5))
        app.buttons["birthday-easter-egg-dismiss"].click()
        let window = app.windows["拾光簿"]
        XCTAssertFalse(window.toolbars.buttons.matching(identifier: "shared-media-entry").firstMatch.exists)
        let memoriesEntry = window.toolbars.buttons.matching(identifier: "memories-entry").firstMatch
        XCTAssertTrue(memoriesEntry.isHittable)
        memoriesEntry.click()
        XCTAssertTrue(app.staticTexts["memories-title"].waitForExistence(timeout: 5))
    }
}
