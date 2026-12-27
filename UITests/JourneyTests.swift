import XCTest

/// The nine journeys the app must always support.
final class JourneyTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    // 1 and the short way through 2
    @MainActor func testFirstLaunchAndSkipping() {
        let app = XCUIApplication.lento()
        app.expect("onboarding-begin")
        app.tap("onboarding-skip-all")
        app.expect("recommendation-headline")
        // Without the introduction, the safety note still comes before the first session.
        app.tap("quick-1")
        app.tap("safety-accept")
        app.expect("session-pause")
    }

    // 2
    @MainActor func testCompletingOnboarding() {
        let app = XCUIApplication.lento("-speed", "20")
        app.tap("onboarding-begin")
        app.tap("goal-lessStress")
        app.tap("goal-switchOff")
        for _ in 0..<5 { app.tap("onboarding-next") }
        // The plan made from the answers, before any permission was asked for.
        app.expect("connect-calendar")
        app.tap("onboarding-next")
        app.tap("onboarding-next")
        app.expect("reflection-done", timeout: 20)
        app.tap("reflection-done")
        app.expect("recommendation-headline")
        app.openTab(2)
        XCTAssertGreaterThan(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'edit-slot-'")).count, 0)
    }

    // 3
    @MainActor func testRecommendationExplainsItselfAndCanBeReplaced() {
        let app = XCUIApplication.lento("-onboarded")
        app.expect("recommendation-session")
        app.tap("level-5")
        XCTAssertTrue(app.staticTexts["That sounds like a lot. Let's keep this simple."].waitForExistence(timeout: 5))
        app.swipeDown()
        app.tap("why-this")
        XCTAssertTrue(app.staticTexts["What we looked at"].waitForExistence(timeout: 5))
        app.buttons["Done"].firstMatch.tap()
        let before = app.element("recommendation-session").label
        app.tap("something-else")
        let changed = NSPredicate { element, _ in (element as? XCUIElement)?.label != before }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: changed, object: app.element("recommendation-session"))], timeout: 5), .completed)
    }

    // 4 and 5
    @MainActor func testSessionWithPauseAndFeedback() {
        let app = XCUIApplication.lento("-onboarded", "-speed", "5")
        app.tap("quick-1")
        app.expect("session-phase")
        let phase = app.element("session-phase")
        XCTAssertTrue(phase.wait(for: \.label, toEqual: "Breathe in", timeout: 6))
        app.tap("session-pause")
        XCTAssertTrue(phase.wait(for: \.label, toEqual: "Paused", timeout: 4))
        sleep(2)
        XCTAssertEqual(phase.label, "Paused")
        app.tap("session-pause")
        app.expect("feeling-calmer", timeout: 25)
        app.tap("feeling-calmer")
        app.tap("pace-tooFast")
        app.expect("pace-note")
        app.tap("reflection-done")
        app.expect("recommendation-headline")
        app.openTab(3)
        app.tap("all-sessions")
        XCTAssertTrue(app.staticTexts["Calmer"].waitForExistence(timeout: 5))
    }

    // 4, leaving at any time
    @MainActor func testSessionCanAlwaysBeLeft() {
        let app = XCUIApplication.lento("-onboarded")
        app.tap("begin-recommendation")
        app.expect("session-phase")
        sleep(12) // Long enough for the controls to fade.
        XCTAssertTrue(app.element("end-session").isHittable)
        app.tap("end-session")
        XCTAssertTrue(app.element("recommendation-headline").waitForExistence(timeout: 5) || app.element("reflection-done").exists)
    }

    // 6
    @MainActor func testChangingTheRoutine() {
        let app = XCUIApplication.lento("-onboarded")
        app.openTab(2)
        let slots = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'edit-slot-'"))
        XCTAssertTrue(slots.firstMatch.waitForExistence(timeout: 5))
        let count = slots.count
        app.tap("add-slot")
        app.tap("save-slot")
        XCTAssertTrue(slots.element(boundBy: count).waitForExistence(timeout: 5))
        app.tap("edit-slot-evening")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Length'")).firstMatch.tap()
        app.buttons["10 min"].firstMatch.tap()
        app.tap("save-slot")
        let updated = NSPredicate(format: "identifier == 'edit-slot-evening' AND label CONTAINS '10 min'")
        XCTAssertTrue(app.buttons.matching(updated).firstMatch.waitForExistence(timeout: 5))
        app.tap("edit-slot-evening")
        app.buttons["Delete session"].tap()
        XCTAssertTrue(app.element("edit-slot-evening").waitForNonExistence(timeout: 5))
    }

    // 7
    @MainActor func testRefusingTheCalendar() {
        let app = XCUIApplication.lento("-onboarded", "-denyCalendar")
        app.openTab(2)
        app.tap("connect-calendar")
        app.expect("calendar-denied")
        XCTAssertGreaterThan(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'edit-slot-'")).count, 0)
        app.openTab(0)
        app.expect("recommendation-headline")
    }

    @MainActor func testSeeingWhatTheCalendarShows() {
        let app = XCUIApplication.lento("-onboarded")
        app.openTab(2)
        app.tap("connect-calendar")
        app.tap("calendar-details")
        let entry = { (text: String) in app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch }
        XCTAssertTrue(entry("Design Review").waitForExistence(timeout: 5))
        XCTAssertTrue(entry("Ignored, because you declined").exists)
        app.flip("calendar-toggle-Team")
        XCTAssertTrue(entry("Design Review").waitForNonExistence(timeout: 5))
        XCTAssertTrue(entry("Zahnärztin").exists)
        app.flip("calendar-toggle-Team")
        XCTAssertTrue(entry("Design Review").waitForExistence(timeout: 5))
        app.tap("calendar-missing")
        app.expect("calendar-missing-steps")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(entry("Design Review").waitForNonExistence(timeout: 5))
    }

    // 8
    @MainActor func testInsights() {
        let empty = XCUIApplication.lento("-onboarded")
        empty.openTab(3)
        empty.expect("insights-empty")
        let app = XCUIApplication.lento("-history")
        app.openTab(3)
        app.expect("insights-headline")
        app.buttons["Week"].tap()
        app.expect("insights-headline")
        app.tap("all-sessions")
        XCTAssertGreaterThan(app.cells.count, 3)
    }

    // 9, taking the data along first
    @MainActor func testExportingData() {
        let app = XCUIApplication.lento("-history")
        app.tap("open-settings")
        app.tap("open-data")
        app.tap("export-data")
        XCTAssertTrue(app.navigationBars.buttons.matching(NSPredicate(format: "label IN {'Move', 'Save', 'Export', 'Cancel'}")).firstMatch.waitForExistence(timeout: 12))
        XCTAssertEqual(app.state, .runningForeground)
    }

    // 9
    @MainActor func testDeletingEverything() {
        let app = XCUIApplication.lento("-history")
        app.tap("open-settings")
        app.tap("open-data")
        app.tap("delete-data")
        app.buttons["Delete everything"].firstMatch.tap()
        app.expect("onboarding-begin")
        app.tap("onboarding-skip-all")
        app.openTab(3)
        app.expect("insights-empty")
    }
}
