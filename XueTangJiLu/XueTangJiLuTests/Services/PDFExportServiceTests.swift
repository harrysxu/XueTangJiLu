//
//  PDFExportServiceTests.swift
//  XueTangJiLuTests
//
//  Created by AI Assistant on 2026/2/23.
//

import Testing
import Foundation
import PDFKit
@testable import XueTangJiLu

@MainActor
struct PDFExportServiceTests {
    
    // MARK: - PDF生成基本测试

    @Test("短个人报告首页同时保留概况和统计图")
    func shortReportKeepsSummaryAndChartsOnFirstPage() throws {
        let records = TestDataFactory.createGlucoseRecords(count: 11)
        let data = PDFExportService.generateReport(records: records, dateRange: "2026-01-01 to 2026-01-04",
                                                   unit: .mmolL, settings: TestDataFactory.createUserSettings())
        let firstPage = try #require(PDFDocument(data: data)?.page(at: 0)?.string)
        #expect(firstPage.contains(String(localized: "pdf.trend_chart")))
        #expect(firstPage.contains("mmol/L"))
    }
    
    @Test("导出类型同时限制个人 PDF 的摘要、图表与明细")
    func recordFilterCoversPersonalSummaryAndCharts() throws {
        let records = TestDataFactory.createGlucoseRecords(count: 11)
        records[0].note = "DemoGlucose"
        let medicine = MedicationRecord(name: "DemoTablet", dosage: 1.5)
        let meal = MealRecord(mealDescription: "DemoMeal")
        for filter in ExportRecordType.allCases {
            let data = PDFExportService.generateReport(records: records, dateRange: "2026-01", unit: .mgdL,
                                                       settings: UserSettings(), medications: [medicine], meals: [meal],
                                                       recordType: filter)
            let text = try #require(PDFDocument(data: data)?.string)
            let showGlucose = filter == .all || filter == .glucoseOnly
            #expect(text.contains("DemoGlucose") == showGlucose)
            #expect(text.contains(String(localized: "pdf.trend_chart")) == showGlucose)
            #expect(text.contains("mg/dL") == showGlucose)
            // PDFKit may insert or omit spaces between Chinese glyphs and digits.
            let summary = String(format: String(localized: "pdf.medication_days"), 1)
            let compactText = text.filter { !$0.isWhitespace }
            #expect(compactText.contains(summary.filter { !$0.isWhitespace }) == (filter == .all),
                    "Filter \(filter.rawValue), PDF start \(text.prefix(230))")
            #expect(text.contains("DemoTablet") == (filter == .all || filter == .medicationOnly))
            #expect(text.contains("DemoMeal") == (filter == .all || filter == .mealOnly))
        }
    }

    @Test("生成PDF - 基本功能")
    func testGenerateReportBasic() {
        let records = TestDataFactory.createGlucoseRecords(count: 5)
        let settings = TestDataFactory.createUserSettings()
        
        let pdfData = PDFExportService.generateReport(
            records: records,
            dateRange: "2026-02-16 至 2026-02-23",
            unit: .mmolL,
            settings: settings
        )
        
        #expect(!pdfData.isEmpty)
        #expect(pdfData.count > 1000) // PDF文件应该有一定大小
    }
    
    @Test("生成PDF - 空记录")
    func testGenerateReportEmpty() {
        let settings = TestDataFactory.createUserSettings()
        
        let pdfData = PDFExportService.generateReport(
            records: [],
            dateRange: "2026-02-16 至 2026-02-23",
            unit: .mmolL,
            settings: settings
        )
        
        #expect(!pdfData.isEmpty) // 即使没有记录，也应该生成PDF（包含标题等）
    }
    
    @Test("生成PDF - 不同单位")
    func testGenerateReportDifferentUnits() {
        let records = TestDataFactory.createGlucoseRecords(count: 3)
        let settings = TestDataFactory.createUserSettings()
        
        // mmol/L
        let pdfMmol = PDFExportService.generateReport(
            records: records,
            dateRange: "测试范围",
            unit: .mmolL,
            settings: settings
        )
        #expect(!pdfMmol.isEmpty)
        
        // mg/dL
        let pdfMgdl = PDFExportService.generateReport(
            records: records,
            dateRange: "测试范围",
            unit: .mgdL,
            settings: settings
        )
        #expect(!pdfMgdl.isEmpty)
    }
    
    @Test("生成PDF - 包含用药记录")
    func testGenerateReportWithMedications() {
        let records = TestDataFactory.createGlucoseRecords(count: 5)
        let medications = [
            TestDataFactory.createMedicationRecord(medicationType: MedicationType.rapidInsulin, name: "诺和锐", dosage: 4.0),
            TestDataFactory.createMedicationRecord(medicationType: MedicationType.longInsulin, name: "来得时", dosage: 8.0)
        ]
        let settings = TestDataFactory.createUserSettings()
        
        let pdfData = PDFExportService.generateReport(
            records: records,
            dateRange: "测试范围",
            unit: .mmolL,
            settings: settings,
            medications: medications
        )
        
        #expect(!pdfData.isEmpty)
    }
    
    @Test("生成PDF - 包含饮食记录")
    func testGenerateReportWithMeals() {
        let records = TestDataFactory.createGlucoseRecords(count: 5)
        let meals = [
            TestDataFactory.createMealRecord(carbLevel: CarbLevel.medium, mealDescription: "早餐"),
            TestDataFactory.createMealRecord(carbLevel: CarbLevel.high, mealDescription: "午餐")
        ]
        let settings = TestDataFactory.createUserSettings()
        
        let pdfData = PDFExportService.generateReport(
            records: records,
            dateRange: "测试范围",
            unit: .mmolL,
            settings: settings,
            meals: meals
        )
        
        #expect(!pdfData.isEmpty)
    }
    
    // MARK: - CSV导出测试
    
    @Test("生成CSV - 基本功能")
    func testGenerateCSVBasic() {
        let records = TestDataFactory.createGlucoseRecords(count: 3)
        let settings = TestDataFactory.createUserSettings()
        
        let csvString = PDFExportService.generateCSV(
            records: records,
            unit: .mmolL,
            settings: settings
        )
        
        #expect(!csvString.isEmpty)
        #expect(csvString.hasPrefix(String(localized: "pdf.csv_header")))
        #expect(csvString.split(separator: "\n").first?.split(separator: ",").count == 14)
    }
    
    @Test("生成CSV - 空记录")
    func testGenerateCSVEmpty() {
        let settings = TestDataFactory.createUserSettings()
        
        let csvString = PDFExportService.generateCSV(
            records: [],
            unit: .mmolL,
            settings: settings
        )
        
        #expect(!csvString.isEmpty) // 应该至少包含表头
        #expect(csvString.hasPrefix(String(localized: "pdf.csv_header")))
    }
    
    @Test("生成CSV - 验证格式")
    func testGenerateCSVFormat() {
        let record = TestDataFactory.createGlucoseRecord(value: 5.6, sceneTagId: "beforeBreakfast")
        let settings = TestDataFactory.createUserSettings()
        
        let csvString = PDFExportService.generateCSV(
            records: [record],
            unit: .mmolL,
            settings: settings
        )
        
        // 验证CSV包含逗号分隔符
        #expect(csvString.contains(","))
        
        // 验证包含换行符
        #expect(csvString.contains("\n"))
    }
}
