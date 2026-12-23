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
}
