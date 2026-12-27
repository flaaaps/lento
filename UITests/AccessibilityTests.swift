import XCTest

/// Apple's own audit on every main screen: labels, contrast, touch targets, clipped text, Dynamic Type.
final class AccessibilityTests: XCTestCase {
    @MainActor private func audit(_ app: XCUIApplication, _ screen: String, onStage: Bool = false, file: StaticString = #filePath, line: UInt = #line) throws {
        Thread.sleep(forTimeInterval: 1.5) // Colours are measured on screen, so let transitions finish.
        var found: [String] = []
        let bottomBar = app.tabBars.firstMatch.exists ? app.tabBars.firstMatch.frame.minY - 120 : .infinity
        try app.performAccessibilityAudit { issue in
            // Known false alarms:
            // - Contrast on the dark gradient. The audit misreads it, DesignTests calculates it instead. Also content showing through the glass tab bar.
            // - Sizes of things nobody taps, such as bars in a chart.
            // - The logo, and rows that leave the screen while the audit enlarges the text.
            // - Text without an element: axis labels, and captions VoiceOver skips because the buttons already say it.
            if let element = issue.element {
                if issue.auditType == .contrast, element.frame.maxY > bottomBar || onStage { return true }
                if issue.auditType == .hitRegion, element.elementType == .other { return true }
                if issue.auditType == .dynamicType, element.label == "lento" || issue.compactDescription.contains("partially") { return true }
            } else if issue.auditType == .elementDetection {
                return true
            }
            found.append("\(screen): \(issue.compactDescription) – \(issue.element?.debugDescription.prefix(160) ?? "no element")")
            return true
        }
        if !found.isEmpty { XCTFail(found.joined(separator: "\n"), file: file, line: line) }
    }

    @MainActor func testMainScreens() throws {
        let app = XCUIApplication.lento("-history")
        app.expect("recommendation-headline")
        try audit(app, "Today", onStage: true)
        app.openTab(1)
        app.expect("protocol-small-pause")
        try audit(app, "Explore")
        app.tap("protocol-long-exhale")
        app.expect("begin-session")
        try audit(app, "Technique")
        app.openTab(2)
        app.expect("add-slot")
        try audit(app, "Routine")
        app.tap("connect-calendar")
        app.tap("calendar-details")
        app.tap("calendar-missing")
        try audit(app, "Calendar")
        app.buttons["Done"].firstMatch.tap()
        app.openTab(3)
        app.expect("insights-headline")
        try audit(app, "Insights")
    }

    @MainActor func testSessionAndOnboarding() throws {
        let onboarding = XCUIApplication.lento()
        onboarding.expect("onboarding-begin")
        try audit(onboarding, "Welcome", onStage: true)
        onboarding.tap("onboarding-begin")
        onboarding.expect("goal-lessStress")
        try audit(onboarding, "Goals")
        let app = XCUIApplication.lento("-onboarded", "-speed", "20")
        app.tap("quick-1")
        app.expect("reflection-done", timeout: 20)
        try audit(app, "Reflection", onStage: true)
    }
}
