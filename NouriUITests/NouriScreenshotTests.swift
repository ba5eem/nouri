import XCTest

/// Walks through the main journeys in the simulator and keeps a screenshot of every step, so layout problems
/// (clipped text, crowded rows, dark-mode contrast, very large text) can be looked at after a CI run.
/// The app is started with `-uiTesting`: meals live in memory and settings in a throwaway suite, so nothing here
/// touches a real diary. See Nouri/App/UITestMode.swift.
final class NouriScreenshotTests: XCTestCase {
    private var app: XCUIApplication!
    private var prefix = ""
    private var step = 0

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: Journeys

    /// Add the first meal of the day: search "rice", pick an amount, save, see the banner, then Undo.
    func testAddMealJourney() throws {
        launch("add", seed: false)
        snap("today-empty")

        let names = ["Breakfast", "Morning snack", "Lunch", "Afternoon snack", "Dinner", "Evening snack"]
        let add = app.buttons.matching(NSPredicate(format: "label IN %@", names.map { "Add \($0)" })).firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10), "No Add button on Today")
        add.tap()

        let search = app.textFields["foodSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10), "Search field missing")
        snap("log-sheet")

        search.tap()
        search.typeText("rice")
        let result = app.buttons.matching(identifier: "foodResult").firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 10), "No results for rice")
        snap("search-rice")
        dismissKeyboard()
        snap("search-rice-no-keyboard")

        result.tap()
        let confirm = app.buttons["portionConfirm"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 10), "Portion screen missing")
        snap("portion")
        confirm.tap()

        let save = app.buttons["logSave"]
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        snap("basket")
        save.tap()

        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "Celebration banner missing")
        snap("banner")
        undo.tap()
        sleep(1)
        snap("after-undo")
    }

    /// Today's ⋯ menu on the Add button, and the name a glyph shows when it's picked (#133, #135).
    func testTodayMenuAndMealName() throws {
        launch("todaymenu", seed: true)
        let more = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'More for'")).firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 10), "No ⋯ menu on the Add button")
        // The button sits in the fixed bar, outside any scroll view, so XCUITest can't "scroll it to visible":
        // tap its centre instead.
        more.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        sleep(1)
        snap("more-menu")
        let didntEat = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Didn’t eat' OR label BEGINSWITH 'Undo “didn’t eat”'")).firstMatch
        XCTAssertTrue(didntEat.waitForExistence(timeout: 5), "Didn't eat isn't in the ⋯ menu")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap()
        sleep(1)
        // Pick a meal other than the current one, so the tap selects it instead of opening it.
        let addLabel = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Add '")).firstMatch.label
        let target = addLabel == "Add Lunch" ? "Dinner" : "Lunch"
        let glyph = app.buttons.matching(NSPredicate(format: "label == %@", target)).firstMatch
        XCTAssertTrue(glyph.waitForExistence(timeout: 5), "\(target) glyph missing")
        glyph.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        snap("meal-named")
    }

    /// Ask Pip about a day that has a meal in it.
    func testAskPip() throws {
        launch("askpip", seed: true)
        let ask = app.buttons["Ask Pip about today"]
        XCTAssertTrue(scrollTo(ask), "Ask Pip button not found")
        ask.tap()
        sleep(1)
        snap("ask-pip-sheet")
        let first = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'veggies'")).firstMatch
        if first.waitForExistence(timeout: 3) {
            first.tap()
            sleep(1)
            snap("ask-pip-answer")
        }
    }

    /// Me → About Nouri and Privacy (#116), and the disclaimer at the bottom of Me (#115).
    func testAboutAndPrivacy() throws {
        launch("about", seed: false)
        app.buttons["Me"].tap()
        let about = app.buttons["About Nouri"]
        XCTAssertTrue(scrollTo(about, tries: 12), "About Nouri not found")
        app.swipeUp(velocity: .slow)
        sleep(1)
        snap("me-bottom-disclaimer")
        // The swipe can scroll About Nouri off screen, and the list then drops the row: come back to it.
        XCTAssertTrue(scrollUpTo(about), "About Nouri not found after the disclaimer")
        about.tap()
        sleep(1)
        snap("about")
        scrollDown()
        snap("about-scrolled")
        scrollDown()
        snap("about-scrolled-2")
        let privacy = app.buttons["Privacy"]
        if scrollTo(privacy) {
            privacy.tap()
            sleep(1)
            snap("privacy")
            scrollDown()
            snap("privacy-scrolled")
        }
    }

    /// Me → Usage log (#129–#132), in normal and very large text.
    func testUsageLog() throws { usageLog("usage") }
    func testUsageLogLargeText() throws { usageLog("usage-largetext", largeText: true) }

    private func usageLog(_ name: String, largeText: Bool = false) {
        launch(name, seed: true, largeText: largeText)
        app.buttons["Me"].tap()
        let link = app.buttons["Usage log"]
        XCTAssertTrue(scrollTo(link, tries: 12), "Usage log not found")
        link.tap()
        sleep(1)
        snap("usage-log")
        for i in 1...(largeText ? 5 : 3) {
            scrollDown()
            snap("usage-log-scrolled-\(i)")
        }
    }

    // MARK: Every tab, in three looks

    func testTabsLight() throws { tour("light") }
    func testTabsDark() throws { tour("dark", dark: true) }
    func testTabsLargeText() throws { tour("largetext", largeText: true) }

    private func tour(_ name: String, dark: Bool = false, largeText: Bool = false) {
        launch(name, seed: true, dark: dark, largeText: largeText)
        sleep(1)
        snap("today")
        scrollDown()
        snap("today-scrolled")
        for tab in ["Diary", "Insights", "Me"] {
            let button = app.buttons[tab]
            XCTAssertTrue(button.waitForExistence(timeout: 5), "\(tab) tab missing")
            button.tap()
            sleep(1)
            snap(tab.lowercased())
            scrollDown()
            snap("\(tab.lowercased())-scrolled")
            if tab != "Me" {
                scrollDown()
                snap("\(tab.lowercased())-scrolled-2")
            }
        }
    }

    // MARK: Helpers

    private func launch(_ name: String, seed: Bool, dark: Bool = false, largeText: Bool = false) {
        prefix = name
        step = 0
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        if seed { app.launchArguments.append("-uiSeed") }
        if dark { app.launchArguments.append("-uiDark") }
        if largeText {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        }
        app.launch()
        XCTAssertTrue(app.buttons["Today"].waitForExistence(timeout: 20), "App didn't reach the tab bar")
    }

    private func snap(_ name: String) {
        step += 1
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = String(format: "%@-%02d-%@", prefix, step, name)
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func scrollDown() {
        app.swipeUp(velocity: .slow)
        sleep(1)
    }

    private func scrollTo(_ element: XCUIElement, tries: Int = 6) -> Bool {
        for _ in 0..<tries {
            if element.exists && element.isHittable { return true }
            app.swipeUp(velocity: .slow)
        }
        return element.exists && element.isHittable
    }

    private func scrollUpTo(_ element: XCUIElement, tries: Int = 6) -> Bool {
        for _ in 0..<tries {
            if element.exists && element.isHittable { return true }
            app.swipeDown(velocity: .slow)
        }
        return element.exists && element.isHittable
    }

    private func dismissKeyboard() {
        guard app.keyboards.count > 0 else { return }
        let search = app.keyboards.buttons["search"]
        if search.exists { search.tap() } else { app.swipeDown(velocity: .slow) }
        sleep(1)
    }
}
