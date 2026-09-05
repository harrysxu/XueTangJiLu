//
//  SettingsUITests.swift
//  XueTangJiLuUITests
//

import XCTest

final class SettingsUITests: XCTestCase {

    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments += [
            "--uitesting",
            "-AppleLanguages", "(zh-Hans)",
            "-AppleLocale", "zh_CN"
        ]
        app.launch()
        switchToTab("我的", in: app)
    }

    @MainActor
    func testSettingsViewLoads() {
        XCTAssertTrue(app.staticTexts["偏好设置"].waitForExistence(timeout: 5))
        XCTAssertTrue(scrollToElement(identifier: "displayModePicker"))
        XCTAssertTrue(app.descendants(matching: .any)["displayModePicker"].exists)
        XCTAssertTrue(scrollToElement(identifier: "unitSettingsRow"))
        XCTAssertTrue(app.descendants(matching: .any)["unitSettingsRow"].exists)
    }

    @MainActor
    func testUnitSelection() {
        openProfileRow(identifier: "unitSettingsRow", label: "血糖单位", title: "血糖单位")

        let mgdL = app.staticTexts["mg/dL"]
        XCTAssertTrue(mgdL.waitForExistence(timeout: 3))
        mgdL.tap()
        navigateBack()

        let unitRow = app.descendants(matching: .any)["unitSettingsRow"]
        app.swipeDown()
        app.swipeDown()
        XCTAssertTrue(unitRow.waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["mg/dL"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testTagManagement() {
        openProfileRow(identifier: "tagManagementRow", label: "标签管理", title: "标签管理")
        XCTAssertTrue(app.staticTexts["场景标签"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["备注标签"].exists)
    }

    @MainActor
    func testThresholdConfiguration() {
        openProfileRow(identifier: "tagManagementRow", label: "标签管理", title: "标签管理")

        let fastingTag = app.staticTexts["空腹"]
        XCTAssertTrue(fastingTag.waitForExistence(timeout: 3))
        fastingTag.tap()

        XCTAssertTrue(app.navigationBars["编辑场景标签"].waitForExistence(timeout: 3))
        let targetRange = app.staticTexts["达标范围"]
        for _ in 0..<6 where !targetRange.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(targetRange.isHittable)
        app.buttons["取消"].tap()
    }

    @MainActor
    func testHealthKitStateIsVisible() {
        XCTAssertTrue(scrollToElement(label: "Apple Health"))
        XCTAssertTrue(app.staticTexts["Apple Health"].exists)

        let connect = app.buttons["连接"]
        let connected = app.staticTexts["已连接"]
        XCTAssertTrue(connect.exists || connected.exists, "应展示 HealthKit 当前状态")
    }

    @MainActor
    func testSyncSettings() {
        openProfileRow(identifier: "iCloudSyncRow", label: "iCloud 同步", title: "iCloud 同步")
        XCTAssertTrue(app.staticTexts["iCloud 账户"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.switches["启用 iCloud 同步"].exists)
    }

    @MainActor
    func testReminderSettings() {
        openProfileRow(identifier: "reminderSettingsRow", label: "提醒设置", title: "提醒设置")
        XCTAssertTrue(app.staticTexts["通知权限"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["测量提醒"].exists)
    }

    @MainActor
    func testAboutPages() {
        openProfileRow(identifier: "privacyRow", label: "隐私政策", title: "隐私政策")
        XCTAssertTrue(app.navigationBars["隐私政策"].exists)
        navigateBack()

        openProfileRow(identifier: "disclaimerRow", label: "免责声明", title: "免责声明")
        XCTAssertTrue(app.navigationBars["免责声明"].exists)
        navigateBack()

        openProfileRow(identifier: "referencesRow", label: "医学参考来源", title: "参考来源")
        XCTAssertTrue(app.navigationBars["参考来源"].exists)
    }

    @MainActor
    func testDisplayModeToggle() {
        XCTAssertTrue(scrollToElement(identifier: "displayModePicker"))

        let professional = app.buttons["专业模式"]
        XCTAssertTrue(professional.waitForExistence(timeout: 3))
        professional.tap()

        XCTAssertTrue(app.staticTexts["显示完整统计分析"].waitForExistence(timeout: 3))
    }

    private func openProfileRow(identifier: String, label: String, title: String) {
        XCTAssertTrue(scrollToElement(identifier: identifier), "找不到入口: \(identifier)")
        let row = app.descendants(matching: .any)[identifier]
        let visibleLabel = app.staticTexts[label]
        if visibleLabel.isHittable {
            visibleLabel.tap()
        } else {
            XCTAssertTrue(row.isHittable, "入口不可点击: \(label)")
            row.tap()
        }
        XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), "未进入页面: \(title)")
    }

    private func scrollToElement(identifier: String) -> Bool {
        let element = app.descendants(matching: .any)[identifier]
        for _ in 0..<10 {
            if element.isHittable { return true }
            app.swipeUp()
        }
        return element.isHittable
    }

    private func scrollToElement(label: String) -> Bool {
        let element = app.staticTexts[label]
        for _ in 0..<10 {
            if element.isHittable { return true }
            app.swipeUp()
        }
        return element.isHittable
    }

    private func navigateBack() {
        let backButton = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(backButton.waitForExistence(timeout: 3))
        backButton.tap()
    }
}
