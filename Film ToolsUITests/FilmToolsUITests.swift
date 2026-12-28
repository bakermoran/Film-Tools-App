import XCTest

/// Skips the Meter tab, which needs a camera.
@MainActor
final class FilmToolsUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        app.launch()
    }

    func testPresetShowsCorrectionAndOpensTimer() throws {
        app.tabBars.buttons["Reciprocity"].tap()
        app.buttons["30s"].tap()

        let startTimer = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Start '")).firstMatch
        XCTAssertTrue(startTimer.waitForExistence(timeout: 5), "a 30 s exposure should offer a timer")
        startTimer.tap()

        XCTAssertTrue(app.buttons["Start"].waitForExistence(timeout: 5))
        app.buttons["Close"].tap()
        XCTAssertTrue(startTimer.waitForExistence(timeout: 5))
    }

    func testFilmPickerSearches() throws {
        app.tabBars.buttons["Reciprocity"].tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'ISO'")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Films"].waitForExistence(timeout: 5))

        // The search bar sits hidden under the large title until the list is pulled down.
        let search = app.searchFields.firstMatch
        if !search.exists { app.collectionViews.firstMatch.swipeDown() }
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("HP5")

        let match = app.buttons.matching(NSPredicate(format: "label CONTAINS 'HP5'")).firstMatch
        XCTAssertTrue(match.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Portra'")).firstMatch.exists)
    }

    func testAboutLinksToSupportAndPrivacy() throws {
        app.tabBars.buttons["Reciprocity"].tap()
        app.navigationBars.buttons["About"].tap()
        XCTAssertTrue(app.buttons["Privacy policy"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Support"].exists)
    }

    func testFlashTabAsksForGuideNumber() throws {
        app.tabBars.buttons["Flash"].tap()
        XCTAssertTrue(app.navigationBars["Flash"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Guide number"].exists)
    }

    // MARK: Closing the keyboard

    func testDoneClosesKeyboardOnReciprocityAndFlash() throws {
        app.tabBars.buttons["Reciprocity"].tap()
        assertDoneClosesKeyboard(for: app.textFields.firstMatch)
        app.tabBars.buttons["Flash"].tap()
        assertDoneClosesKeyboard(for: app.textFields.firstMatch)
    }

    func testDoneClosesKeyboardInAddFilm() throws {
        app.tabBars.buttons["Reciprocity"].tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'ISO'")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Films"].waitForExistence(timeout: 5))
        app.buttons["Add film"].tap()
        XCTAssertTrue(app.navigationBars["Add Film"].waitForExistence(timeout: 5))
        for field in ["Brand", "ISO (optional)", "1.31"] {
            assertDoneClosesKeyboard(for: app.textFields[field])
        }
    }

    /// Search fields get their close button from iOS.
    func testFilmSearchHasCloseButton() throws {
        app.tabBars.buttons["Reciprocity"].tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'ISO'")).firstMatch.tap()
        assertSearchCloses()
    }

    func testDevelopFilmSearchHasCloseButton() throws {
        app.tabBars.buttons["Develop"].tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Film,'")).firstMatch.tap()
        assertSearchCloses()
    }

    func testDoneClosesKeyboardInAddRecipeAndDeveloper() throws {
        app.tabBars.buttons["Develop"].tap()
        assertDoneClosesKeyboard(for: app.textFields.firstMatch)
        scrollTo(app.buttons.matching(identifier: "Add your own recipe").firstMatch).tap()
        XCTAssertTrue(app.navigationBars["Add Recipe"].waitForExistence(timeout: 5))
        assertDoneClosesKeyboard(for: app.textFields["Brand"])
        scrollTo(app.buttons["Add a developer"]).tap()
        XCTAssertTrue(app.navigationBars["Add Developer"].waitForExistence(timeout: 5))
        assertDoneClosesKeyboard(for: app.textFields["Name"])
    }

    func testDoneClosesKeyboardInStepEditor() throws {
        app.tabBars.buttons["Develop"].tap()
        scrollTo(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'After the developer'")).firstMatch).tap()
        XCTAssertTrue(app.navigationBars["After the developer"].waitForExistence(timeout: 5))
        assertDoneClosesKeyboard(for: app.textFields.firstMatch)
    }

    private func assertSearchCloses(line: UInt = #line) {
        XCTAssertTrue(app.navigationBars["Films"].waitForExistence(timeout: 5), line: line)
        let search = app.searchFields.firstMatch
        if !search.waitForExistence(timeout: 2) { app.collectionViews.firstMatch.swipeDown() }
        search.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "no keyboard", line: line)
        // "Close" on iOS 26, "Cancel" before. The sheet's own Cancel is hidden while searching.
        let close = app.buttons.matching(NSPredicate(format: "label IN {'Close', 'close', 'Cancel'}")).firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 5), "no close button", line: line)
        close.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "keyboard stayed open", line: line)
        XCTAssertTrue(app.navigationBars["Films"].waitForExistence(timeout: 5), "the film list closed too", line: line)
    }

    private func scrollTo(_ element: XCUIElement) -> XCUIElement {
        for _ in 0..<6 where !(element.exists && element.isHittable) { app.swipeUp() }
        return element
    }

    private func assertDoneClosesKeyboard(for field: XCUIElement, line: UInt = #line) {
        XCTAssertTrue(field.waitForExistence(timeout: 5), "no field", line: line)
        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "no keyboard", line: line)
        let done = app.toolbars.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "no Done button above the keyboard", line: line)
        XCTAssertEqual(app.toolbars.buttons.matching(identifier: "Done").count, 1, "more than one Done button", line: line)
        done.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "keyboard stayed open", line: line)
    }
}
