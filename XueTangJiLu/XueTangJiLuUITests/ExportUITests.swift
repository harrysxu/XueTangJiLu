//
//  ExportUITests.swift
//  XueTangJiLuUITests
//

import XCTest

final class ExportUITests: XCTestCase {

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
        switchToTab("我的", in: app)
    }

    @MainActor
    func testPDFExportFlow() {
        openProfileRow(identifier: "exportPDFRow", label: "导出 PDF 报告", title: "PDF 报告")
        XCTAssertTrue(app.staticTexts["开始日期"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.datePickers.count, 2)
        XCTAssertTrue(app.descendants(matching: .any)["pdfRecordTypePicker"].exists)
        XCTAssertTrue(app.buttons["pdfShareButton"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["pdfShareButton"].isEnabled)
    }

    @MainActor
    func testCSVExportFlow() {
        openProfileRow(identifier: "exportCSVRow", label: "导出 CSV 数据", title: "导出 CSV 数据")
        XCTAssertTrue(app.descendants(matching: .any)["csvRecordTypePicker"].waitForExistence(timeout: 3))

        let export = app.buttons["csvExportButton"]
        XCTAssertTrue(export.waitForExistence(timeout: 3))
        XCTAssertTrue(export.isEnabled, "存在样本数据时 CSV 导出按钮应可用")
    }

    @MainActor
    func testDateRangeSelection() {
        openProfileRow(identifier: "exportPDFRow", label: "导出 PDF 报告", title: "PDF 报告")
        XCTAssertTrue(app.staticTexts["开始日期"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["结束日期"].exists)
        XCTAssertEqual(app.datePickers.count, 2)
        XCTAssertTrue(app.datePickers.element(boundBy: 0).isEnabled)
        XCTAssertTrue(app.datePickers.element(boundBy: 1).isEnabled)
    }

    @MainActor
    func testShareCard() {
        openProfileRow(identifier: "shareSummaryRow", label: "分享血糖摘要", title: "分享摘要")
        XCTAssertTrue(app.descendants(matching: .any)["sharePeriodPicker"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.descendants(matching: .any)["shareCardPreview"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["shareCardButton"].isEnabled)
    }

    @MainActor
    func testWeeklyReportExport() {
        openProfileRow(identifier: "weeklyReportRow", label: "周报告", title: "周报告")
        XCTAssertTrue(app.buttons["weeklyPeriodPicker"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.descendants(matching: .any)["weeklyReportPreview"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["weeklyShareButton"].isEnabled)
    }

    @MainActor
    func testMonthlyReportExport() {
        openProfileRow(identifier: "monthlyReportRow", label: "月度总结报告", title: "月度总结")
        XCTAssertTrue(app.descendants(matching: .any)["monthlyReportPreview"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["monthlyShareButton"].isEnabled)
    }

    @MainActor
    func testExportRecordTypeFilter() {
        openProfileRow(identifier: "exportPDFRow", label: "导出 PDF 报告", title: "PDF 报告")

        let glucoseOnly = app.buttons["仅血糖"]
        XCTAssertTrue(glucoseOnly.waitForExistence(timeout: 3))
        glucoseOnly.tap()
        XCTAssertTrue(glucoseOnly.isSelected, "记录类型应切换到仅血糖")
    }

    @MainActor
    func testExportPreview() {
        openProfileRow(identifier: "exportPDFRow", label: "导出 PDF 报告", title: "PDF 报告")
        XCTAssertTrue(app.descendants(matching: .any)["pdfPreview"].waitForExistence(timeout: 5))
    }

    private func openProfileRow(identifier: String, label: String, title: String) {
        XCTAssertTrue(scrollToElement(identifier: identifier), "找不到入口: \(identifier)")
        let visibleLabel = app.staticTexts[label]
        XCTAssertTrue(visibleLabel.isHittable, "入口不可点击: \(label)")
        visibleLabel.tap()
        XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5), "未进入页面: \(title)")
    }

    private func scrollToElement(identifier: String) -> Bool {
        let element = app.descendants(matching: .any)[identifier]
        for _ in 0..<12 {
            if element.isHittable { return true }
            app.swipeUp()
        }
        return element.isHittable
    }
}
