import XCTest

/// Clean screens for the App Store listing, taken on the 6.9" iPhone in CI. Each screenshot is named
/// `store-<n>-<screen>`; tools/appstore/compose.mjs then puts a headline above each one.
/// Like the other UI tests, the app runs with `-uiTesting`, so nothing touches a real diary.
final class AppStoreScreenshotTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-uiSeed", "-uiSeedToday"]
        app.launch()
        XCTAssertTrue(app.buttons["Today"].waitForExistence(timeout: 20), "App didn't reach the tab bar")
        sleep(2)
    }

    func testStoreScreens() throws {
        snap("1-today")

        // Find a food in a few letters.
        let add = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Add '")).firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10), "No Add button on Today")
        add.tap()
        let search = app.textFields["foodSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10), "Search field missing")
        search.tap()
        search.typeText("berr")
        let result = app.buttons.matching(identifier: "foodResult").firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 10), "No results")
        if app.keyboards.count > 0 {
            let key = app.keyboards.buttons["search"]
            if key.exists { key.tap() } else { app.swipeDown(velocity: .slow) }
        }
        sleep(1)
        snap("2-search")

        result.tap()
        XCTAssertTrue(app.buttons["portionConfirm"].waitForExistence(timeout: 10), "Portion screen missing")
        sleep(1)
        snap("3-portion")

        // Back out without saving.
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["Today"].waitForExistence(timeout: 20))
        sleep(1)

        let ask = app.buttons["Ask Pip about today"]
        XCTAssertTrue(ask.waitForExistence(timeout: 10), "Ask Pip button not found")
        ask.tap()
        let question = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'round out'")).firstMatch
        XCTAssertTrue(question.waitForExistence(timeout: 5), "Ask Pip question missing")
        question.tap()
        sleep(2)
        snap("4-ask-pip")
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["Today"].waitForExistence(timeout: 20))

        for (n, tab) in [(5, "Insights"), (6, "Diary"), (7, "Me")] {
            let button = app.buttons[tab]
            XCTAssertTrue(button.waitForExistence(timeout: 5), "\(tab) tab missing")
            button.tap()
            sleep(2)
            snap("\(n)-\(tab.lowercased())")
        }
    }

    private func snap(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "store-" + name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
