//
//  XueTangJiLuUITests.swift
//  XueTangJiLuUITests
//

import XCTest

final class XueTangJiLuUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            let app = XCUIApplication()
            app.launchArguments.append("--uitesting")
            app.launch()
        }
    }
}

final class RecordFlowUITests: XCTestCase {

    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments += [
            "--uitesting",
            "--uitesting-premium",
            "-AppleLanguages", "(zh-Hans)",
            "-AppleLocale", "zh_CN"
        ]
        app.launch()
    }

    @MainActor
    func testQuickRecordFlow() {
        let field = openGlucoseInput()
        field.tap()
        field.typeText("5.6")
        XCTAssertEqual(field.value as? String, "5.6")

        let save = app.buttons["saveGlucoseRecord"]
        XCTAssertTrue(save.isEnabled)
        save.tap()

        XCTAssertTrue(app.staticTexts["5.6"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testInputAndDelete() {
        let field = openGlucoseInput()
        field.tap()
        field.typeText("12")
        field.typeText(XCUIKeyboardKey.delete.rawValue)
        field.typeText(".5")
        XCTAssertEqual(field.value as? String, "1.5")
        app.buttons["取消"].tap()
    }

    @MainActor
    func testSaveButtonDisabledWithoutInput() {
        _ = openGlucoseInput()
        let save = app.buttons["saveGlucoseRecord"]
        XCTAssertTrue(save.waitForExistence(timeout: 3))
        XCTAssertFalse(save.isEnabled)
        app.buttons["取消"].tap()
    }

    @MainActor
    func testSceneAndQuickNoteSelection() {
        _ = openGlucoseInput()

        let fasting = app.buttons.matching(NSPredicate(format: "label CONTAINS '空腹'")).firstMatch
        XCTAssertTrue(fasting.waitForExistence(timeout: 3))
        fasting.tap()
        XCTAssertTrue(fasting.label.contains("选中"))

        let exercise = app.buttons.matching(NSPredicate(format: "label CONTAINS '运动后'")).firstMatch
        XCTAssertTrue(exercise.waitForExistence(timeout: 3))
        exercise.tap()
        XCTAssertEqual(app.textFields["glucoseNoteField"].value as? String, "运动后")
        app.buttons["取消"].tap()
    }

    @MainActor
    func testHistoricalTimeSelection() {
        _ = openGlucoseInput()
        app.buttons["glucoseDateButton"].tap()

        XCTAssertTrue(app.navigationBars["选择时间"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["1小时前"].waitForExistence(timeout: 3))
        app.buttons["1小时前"].tap()
        app.buttons["完成"].tap()
        XCTAssertTrue(app.buttons["glucoseDateButton"].waitForExistence(timeout: 3))
        app.buttons["取消"].tap()
    }

    @MainActor
    func testTabNavigation() {
        for tab in ["记录", "统计", "我的", "首页"] {
            switchToTab(tab, in: app)
            XCTAssertTrue(app.tabBars.buttons[tab].isSelected)
        }
    }

    @MainActor
    func testMedicationInputFlow() {
        XCTAssertTrue(app.buttons["addMedication"].waitForExistence(timeout: 5))
        app.buttons["addMedication"].tap()

        let dosage = app.textFields["medicationDosageField"]
        XCTAssertTrue(dosage.waitForExistence(timeout: 3))
        dosage.tap()
        dosage.typeText("4.5")
        app.buttons["口服药物"].tap()

        let name = app.textFields["medicationNameField"]
        name.tap()
        name.typeText("UI测试药物")
        app.buttons["saveMedicationRecord"].tap()

        let medication = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS '口服药物' AND label CONTAINS '4.5'"))
            .firstMatch
        XCTAssertTrue(medication.waitForExistence(timeout: 5))
    }

    @MainActor
    func testMealRecordFlow() {
        XCTAssertTrue(app.buttons["addMeal"].waitForExistence(timeout: 5))
        app.buttons["addMeal"].tap()

        let save = app.buttons["saveMealRecord"]
        XCTAssertTrue(save.waitForExistence(timeout: 3))
        XCTAssertFalse(save.isEnabled, "饮食描述为空时保存应禁用")

        app.buttons["低碳水"].tap()
        let description = app.textFields["mealDescriptionField"]
        description.tap()
        description.typeText("UI测试餐")
        XCTAssertTrue(save.isEnabled)
        save.tap()

        let meal = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS '低碳水' AND label CONTAINS 'UI测试餐'"))
            .firstMatch
        XCTAssertTrue(meal.waitForExistence(timeout: 5))
    }

    @MainActor
    func testMealPhotoControls() {
        app.buttons["addMeal"].tap()
        XCTAssertTrue(app.staticTexts["添加照片"].waitForExistence(timeout: 3))
        app.staticTexts["添加照片"].tap()
        XCTAssertTrue(app.buttons["mealCameraButton"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["mealPhotoLibraryButton"].exists)
        app.buttons["取消"].tap()
    }

    @MainActor
    func testNoteInput() {
        let glucose = openGlucoseInput()
        glucose.tap()
        glucose.typeText("6.3")

        let note = app.textFields["glucoseNoteField"]
        XCTAssertTrue(scrollToElement(note))
        note.tap()
        note.typeText("UI测试备注")
        XCTAssertEqual(note.value as? String, "UI测试备注")
        app.buttons["取消"].tap()
    }

    private func openGlucoseInput() -> XCUIElement {
        let add = app.buttons["addRecord"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        let field = app.textFields["glucosePreview"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        return field
    }

    private func scrollToElement(_ element: XCUIElement) -> Bool {
        for _ in 0..<6 {
            if element.isHittable { return true }
            app.swipeUp()
        }
        return element.isHittable
    }
}

final class IntegrationTests: XCTestCase {

    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments += [
            "--uitesting",
            "--uitesting-premium",
            "--uitesting-seeded-data",
            "-AppleLanguages", "(zh-Hans)",
            "-AppleLocale", "zh_CN"
        ]
        app.launch()
    }

    @MainActor
    func testCompleteUserJourney() {
        addGlucose("5.6")
        switchToTab("记录", in: app)
        XCTAssertTrue(glucoseRow(containing: "5.6").waitForExistence(timeout: 5))
        switchToTab("统计", in: app)
        XCTAssertTrue(app.buttons["30天"].waitForExistence(timeout: 5))
        switchToTab("我的", in: app)
        let dataManagement = app.staticTexts["数据管理"]
        XCTAssertTrue(dataManagement.waitForExistence(timeout: 5))
        scrollToElement(dataManagement)
        XCTAssertTrue(dataManagement.isHittable)
    }

    @MainActor
    func testMultiDayRecordAnalysis() {
        switchToTab("统计", in: app)
        let month = app.buttons.matching(NSPredicate(format: "label CONTAINS '30天'")).firstMatch
        XCTAssertTrue(month.waitForExistence(timeout: 5))
        month.tap()
        XCTAssertTrue(month.isSelected)
    }

    @MainActor
    func testDataConsistency() {
        addGlucose("7.2")
        XCTAssertTrue(app.staticTexts["7.2"].waitForExistence(timeout: 3))

        switchToTab("记录", in: app)
        XCTAssertTrue(glucoseRow(containing: "7.2").waitForExistence(timeout: 5))

        switchToTab("统计", in: app)
        let countCard = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS '记录次数' AND label CONTAINS '2'"))
            .firstMatch
        XCTAssertTrue(countCard.waitForExistence(timeout: 5))
    }

    @MainActor
    func testPerformanceWithSeededDataset() {
        switchToTab("记录", in: app)
        let recordList = app.collectionViews.firstMatch
        XCTAssertTrue(recordList.waitForExistence(timeout: 5))
        measure {
            for _ in 0..<5 {
                recordList.swipeUp()
                recordList.swipeDown()
            }
        }
    }

    private func addGlucose(_ value: String) {
        app.buttons["addRecord"].tap()
        let field = app.textFields["glucosePreview"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.tap()
        field.typeText(value)
        app.buttons["saveGlucoseRecord"].tap()
        XCTAssertTrue(app.buttons["addRecord"].waitForExistence(timeout: 5))
    }

    private func glucoseRow(containing value: String) -> XCUIElement {
        app.buttons.matching(
            NSPredicate(format: "label CONTAINS '血糖' AND label CONTAINS %@", value)
        ).firstMatch
    }
}
