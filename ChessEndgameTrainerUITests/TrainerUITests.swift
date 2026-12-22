import XCTest

@MainActor
final class TrainerUITests: XCTestCase {
    func testLessonFinishStatsAndSettings() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["ENDGAME_UI_RUN"] = UUID().uuidString
        app.launchArguments += ["-training.language", "zh-Hant"]
        app.launch()
        app.tabBars.buttons["訓練"].tap()
        shot("01-Home")
        let start = app.buttons["home.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        let rook = app.buttons["square-b1"]
        XCTAssertTrue(rook.waitForExistence(timeout: 5))
        XCTAssertTrue(rook.label.contains("白方車"))
        app.buttons["square-a1"].tap()
        XCTAssertTrue(rook.label.contains("白方車"))
        rook.tap()
        XCTAssertTrue((app.buttons["square-a1"].value as? String)?.contains("合法") == true)
        app.buttons["training.hint"].tap()
        let hint = app.staticTexts["training.hintText"]
        reveal(hint, app: app)
        XCTAssertTrue(hint.waitForExistence(timeout: 4))
        XCTAssertTrue(hint.label.contains("最短將死"))
        app.swipeDown(velocity: .fast)
        shot("02-Practice")
        app.buttons["square-a1"].tap()
        let result = app.staticTexts["training.result"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        XCTAssertEqual(result.label, "將死成功")
        XCTAssertTrue(app.descendants(matching: .any)["training.saved"].firstMatch.exists)
        shot("03-Result")
        app.buttons["training.leave"].tap()
        app.tabBars.buttons["統計"].tap()
        XCTAssertTrue(app.staticTexts["練習統計"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["100%"].exists)
        shot("04-Statistics")
        app.terminate()
        app.launch()
        app.tabBars.buttons["統計"].tap()
        XCTAssertTrue(app.staticTexts["100%"].waitForExistence(timeout: 5))
        app.tabBars.buttons["設定"].tap()
        app.swipeUp()
        let clear = app.buttons["settings.clear"]
        reveal(clear, app: app)
        clear.tap()
        let dialog = app.alerts.firstMatch
        XCTAssertTrue(dialog.waitForExistence(timeout: 5))
        dialog.buttons["取消"].firstMatch.tap()
        app.tabBars.buttons["統計"].tap()
        XCTAssertTrue(app.staticTexts["100%"].exists)
        app.tabBars.buttons["設定"].tap()
        reveal(clear, app: app)
        clear.tap()
        XCTAssertTrue(dialog.waitForExistence(timeout: 5))
        dialog.buttons["清除紀錄"].firstMatch.tap()
        app.tabBars.buttons["統計"].tap()
        XCTAssertTrue(app.staticTexts["目前沒有符合的練習紀錄。"].waitForExistence(timeout: 5))
    }

    func testAIUndoResumeFlipAndReview() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["ENDGAME_UI_RUN"] = UUID().uuidString
        app.launchArguments += ["-training.language", "zh-Hant"]
        app.launch()
        openLesson("rook", id: "rook-2", app: app)
        let status = app.staticTexts["training.status"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        let original = app.buttons["square-d4"].label
        let originalX = app.buttons["square-d4"].frame.midX
        app.buttons["training.flip"].tap()
        XCTAssertEqual(app.buttons["square-d4"].label, original)
        XCTAssertNotEqual(app.buttons["square-d4"].frame.midX, originalX)
        app.buttons["training.flip"].tap()
        app.buttons["square-d4"].tap()
        app.buttons["square-d3"].tap()
        let playerStep = app.staticTexts["training.playerMoves"]
        let turn = NSPredicate(format: "label == %@", "輪到白方")
        expectation(for: turn, evaluatedWith: status)
        waitForExpectations(timeout: 5)
        XCTAssertEqual(playerStep.label, "1 步")
        let aiStep = app.buttons["history.ply.2"]
        reveal(aiStep, app: app)
        XCTAssertTrue(aiStep.exists)
        let begin = app.buttons["history.ply.0"]
        reveal(begin, app: app)
        begin.tap()
        XCTAssertTrue(app.buttons["回到最新棋步"].exists)
        app.buttons["回到最新棋步"].tap()
        app.swipeDown(velocity: .fast)
        let undo = app.buttons["training.undo"]
        reveal(undo, app: app)
        undo.tap()
        XCTAssertEqual(playerStep.label, "0 步")
        app.buttons["square-d4"].tap()
        app.buttons["square-d3"].tap()
        app.buttons["training.leave"].tap()
        app.buttons["儲存並離開"].tap()
        app.tabBars.buttons["訓練"].tap()
        let resume = app.buttons["home.start"]
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        XCTAssertTrue(resume.label.contains("繼續"))
        resume.tap()
        XCTAssertTrue(playerStep.waitForExistence(timeout: 5))
        XCTAssertEqual(playerStep.label, "1 步")
        app.buttons["training.restart"].tap()
        app.buttons["重新開始"].tap()
        XCTAssertEqual(playerStep.label, "0 步")
        app.buttons["training.leave"].tap()
        app.buttons["儲存並離開"].tap()
    }

    func testPromotionAndCustomValidation() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["ENDGAME_UI_RUN"] = UUID().uuidString
        app.launchArguments += ["-training.language", "zh-Hant"]
        app.launch()
        openLesson("pawn", id: "pawn-1", app: app)
        let pawn = app.buttons["square-g7"]
        XCTAssertTrue(pawn.waitForExistence(timeout: 4))
        pawn.tap()
        app.buttons["square-g8"].tap()
        for piece in ["后","車","象","馬"] { XCTAssertTrue(app.buttons["升變為\(piece)"].exists) }
        app.buttons["升變為后"].tap()
        let promoted = NSPredicate(format: "label CONTAINS %@", "白方后")
        expectation(for: promoted, evaluatedWith: app.buttons["square-g8"])
        waitForExpectations(timeout: 5)
        app.buttons["training.leave"].tap()
        app.buttons["儲存並離開"].tap()
        app.tabBars.buttons["訓練"].tap()
        app.tabBars.buttons["題庫"].tap()
        for _ in 0..<4 where !app.staticTexts["訓練題庫"].exists {
            let back = app.navigationBars.buttons.element(boundBy: 0)
            if back.exists { back.tap() }
        }
        let custom = app.buttons["library.custom"]
        reveal(custom, app: app)
        custom.tap()
        let fen = app.descendants(matching: .any)["custom.fen"].firstMatch
        XCTAssertTrue(fen.waitForExistence(timeout: 4))
        fen.tap()
        fen.tap(withNumberOfTaps: 2, numberOfTouches: 1)
        let selectAll = app.menuItems["Select All"]
        if selectAll.waitForExistence(timeout: 2) { selectAll.tap() }
        else {
            let end = fen.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.85))
            end.tap()
        }
        fen.typeText("invalid")
        app.buttons["custom.import"].tap()
        XCTAssertTrue(app.staticTexts["custom.error"].waitForExistence(timeout: 4))
        let template = app.buttons["套用王車範例"]
        reveal(template, app: app)
        template.tap()
        let load = app.buttons["custom.import"]
        reveal(load, app: app)
        load.tap()
        XCTAssertFalse(app.staticTexts["custom.error"].exists)
        let start = app.buttons["custom.start"]
        reveal(start, app: app)
        start.tap()
        let replace = app.buttons["training.replace"]
        if replace.waitForExistence(timeout: 3) { replace.tap() }
        XCTAssertTrue(app.buttons["square-b1"].waitForExistence(timeout: 5))
        app.buttons["square-b1"].press(forDuration: 0.06, thenDragTo: app.buttons["square-a1"])
        XCTAssertTrue(app.staticTexts["training.result"].waitForExistence(timeout: 5))
    }

    func testDarkLargeTextLayout() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["ENDGAME_UI_RUN"] = UUID().uuidString
        app.launchArguments += ["-training.language", "zh-Hant"]
        app.launchArguments += ["-training.theme", "深色"]
        app.launch()
        XCTAssertTrue(app.staticTexts["開始練習"].waitForExistence(timeout: 5))
        shot("05-Dark-Large-Home")
        let start = app.buttons["home.start"]
        reveal(start, app: app)
        XCTAssertTrue(start.isHittable)
        start.tap()
        XCTAssertTrue(app.buttons["square-b1"].waitForExistence(timeout: 5))
        shot("06-Dark-Large-Practice")
        let help = app.buttons["training.hint"]
        reveal(help, app: app)
        XCTAssertTrue(help.isHittable)
        help.tap()
        let text = app.staticTexts["training.hintText"]
        reveal(text, app: app)
        XCTAssertTrue(text.exists)
        shot("07-Dark-Large-Hint")
    }

    private func openLesson(_ course: String, id: String, app: XCUIApplication) {
        app.tabBars.buttons["題庫"].tap()
        let card = app.buttons["course.\(course)"]
        reveal(card, app: app)
        XCTAssertTrue(card.waitForExistence(timeout: 4))
        card.tap()
        let lesson = app.buttons["lesson.\(id)"]
        reveal(lesson, app: app)
        XCTAssertTrue(lesson.waitForExistence(timeout: 4))
        lesson.tap()
        let start = app.buttons["lesson.start"]
        reveal(start, app: app)
        XCTAssertTrue(start.waitForExistence(timeout: 4))
        start.tap()
    }

    private func reveal(_ element: XCUIElement, app: XCUIApplication) {
        for _ in 0..<6 where !element.isHittable {
            let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: 0.78))
            let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: 0.39))
            bottom.press(forDuration: 0.01, thenDragTo: top, withVelocity: .fast, thenHoldForDuration: 0)
        }
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
