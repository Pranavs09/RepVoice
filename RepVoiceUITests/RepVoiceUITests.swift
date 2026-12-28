import XCTest

/// Simulator-first smoke tests. They discard unsaved sessions and do not erase
/// history, change signing, request real microphone access, or write Health data.
final class RepVoiceUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }
    @MainActor private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-repvoice.onboarded", "YES", "-repvoice.goal", "Get stronger", "-repvoice.coach.equipment", "No equipment", "-repvoice.coach.experience", "Beginner"]
        app.launch()
        XCTAssertTrue(app.buttons["homeCallCoach"].waitForExistence(timeout: 12))
        return app
    }
    @MainActor func testFiveRootTabsAndBack() throws {
        let app = launch()
        for name in ["Workouts", "Form", "Progress", "Exam Prep", "Home"] {
            let button = app.tabBars.buttons[name]
            XCTAssertTrue(button.waitForExistence(timeout: 5), "Missing \(name) tab")
            button.tap()
            XCTAssertTrue(button.isSelected)
        }
        app.buttons["homeSettings"].tap()
        let back = app.buttons["repVoiceBack"]
        XCTAssertTrue(back.waitForExistence(timeout: 5)); back.tap()
        XCTAssertTrue(app.buttons["homeCallCoach"].waitForExistence(timeout: 5))
    }
    @MainActor func testManualWorkoutDoesNotOfferResumeCall() throws {
        let app = launch()
        app.buttons["startManualWorkout"].tap()
        XCTAssertTrue(app.staticTexts["Workout in progress"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["voiceCallControl"].exists)
        let log = app.buttons["logWorkoutSet"]
        if !log.isHittable { app.swipeUp() }
        XCTAssertTrue(log.waitForExistence(timeout: 5))
        if !log.isHittable { app.swipeUp() }
        log.tap()
        XCTAssertFalse(app.buttons["voiceCallControl"].exists)
        app.terminate() // deliberately do not save a test workout
    }
}
