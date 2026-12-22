import XCTest

@MainActor
final class CourseDemoTests: XCTestCase {
    func testRecordCourseDemo() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["ENDGAME_UI_RUN"] = UUID().uuidString
        app.launchArguments += ["-training.theme", "淺色"]
        app.launch()

        let start = app.buttons["home.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 6))
        pause(0.35)
        mark("start")
        shot("Home")
        pause(1.6)
        start.tap()

        let rook = app.buttons["square-b1"]
        XCTAssertTrue(rook.waitForExistence(timeout: 5))
        rook.tap()
        let target = app.buttons["square-a1"]
        XCTAssertTrue((target.value as? String)?.contains("合法") == true)
        app.buttons["training.hint"].tap()
        let hint = app.staticTexts["training.hintText"]
        XCTAssertTrue(hint.waitForExistence(timeout: 5))
        shot("Hint")
        pause(2.1)
        target.tap()
        XCTAssertTrue(app.staticTexts["training.result"].waitForExistence(timeout: 5))
        shot("Result")
        pause(2.0)

        app.buttons["下一題"].tap()
        let source = app.buttons["square-d4"]
        XCTAssertTrue(source.waitForExistence(timeout: 5))
        source.tap()
        app.buttons["square-d3"].tap()
        let status = app.staticTexts["training.status"]
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "輪到白方"), object: status)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 5), .completed)
        XCTAssertEqual(app.staticTexts["training.playerMoves"].label, "1 步")
        pause(2.0)
        app.buttons["training.undo"].tap()
        XCTAssertEqual(app.staticTexts["training.playerMoves"].label, "0 步")
        pause(1.0)
        app.buttons["training.leave"].tap()
        app.buttons["儲存並離開"].tap()
        app.tabBars.buttons["統計"].tap()
        XCTAssertTrue(app.staticTexts["100%"].waitForExistence(timeout: 5))
        shot("Statistics")
        pause(2.8)
        mark("end")
    }

    func testFirstMoveTip() throws {
        let app = XCUIApplication()
        app.launchEnvironment["ENDGAME_UI_RUN"] = UUID().uuidString
        app.launch()
        app.buttons["home.start"].tap()
        let tip = app.staticTexts["先選棋子，再選落點"]
        XCTAssertTrue(tip.waitForExistence(timeout: 6))
        app.buttons["square-b1"].tap()
        app.buttons["square-a1"].tap()
        XCTAssertTrue(app.staticTexts["training.result"].waitForExistence(timeout: 5))
        XCTAssertFalse(tip.exists)
    }

    private func shot(_ title: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = title
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func pause(_ seconds: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    private func mark(_ label: String) {
        print("COURSE_DEMO_\(label):\(Date().timeIntervalSince1970)")
        fflush(stdout)
    }
}
