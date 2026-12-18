//
//  PDFExportService.swift
//  XueTangJiLu
//
//  Created by 徐晓龙 on 2026/2/12.
//

import UIKit
import PDFKit

/// 导出记录类型
enum ExportRecordType: String, CaseIterable, Identifiable {
    case all = "all"
    case glucoseOnly = "glucose"
    case medicationOnly = "medication"
    case mealOnly = "meal"
    
    var id: String { rawValue }
    
    var localizedName: String {
        switch self {
        case .all: return String(localized: "pdf.all_records")
        case .glucoseOnly: return String(localized: "pdf.glucose_only")
        case .medicationOnly: return String(localized: "pdf.medication_only")
        case .mealOnly: return String(localized: "pdf.meal_only")
        }
    }
}

/// PDF 报告生成服务
struct PDFExportService {
    private static func formattedRange(_ range: (low: Double, high: Double), unit: GlucoseUnit, locale: Locale = .current) -> String {
        let low = GlucoseUnitConverter.displayString(mmolLValue: range.low, in: unit, locale: locale)
        let high = GlucoseUnitConverter.displayString(mmolLValue: range.high, in: unit, locale: locale)
        return "\(low)-\(high)"
    }

    nonisolated private static func csvField(_ value: String) -> String {
        guard value.rangeOfCharacter(from: CharacterSet(charactersIn: ",\"\r\n")) != nil else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }


    /// 生成血糖报告 PDF（包含血糖、用药、饮食记录）
    /// - Parameters:
    ///   - records: 血糖记录列表
    ///   - dateRange: 日期范围描述
    ///   - unit: 显示单位
    ///   - settings: 用户设置(用于判断显示模式)
    ///   - medications: 用药记录列表
    ///   - meals: 饮食记录列表
    ///   - recordType: 导出记录类型
    /// - Returns: PDF 文件的 Data
    static func generateReport(
        records allRecords: [GlucoseRecord],
        dateRange: String,
        unit: GlucoseUnit,
        settings: UserSettings? = nil,
        medications allMedications: [MedicationRecord] = [],
        meals allMeals: [MealRecord] = [],
        recordType: ExportRecordType = .all
    ) -> Data {
        // Apply the user's filter to the summary and charts as well as the rows.
        let records = recordType == .all || recordType == .glucoseOnly ? allRecords : []
        let medications = recordType == .all || recordType == .medicationOnly ? allMedications : []
        let meals = recordType == .all || recordType == .mealOnly ? allMeals : []
        let pageWidth: CGFloat = 595.2   // A4 宽度 (pt)
        let pageHeight: CGFloat = 841.8  // A4 高度 (pt)
        let margin: CGFloat = 40.0
        let contentWidth = pageWidth - margin * 2

        let pdfRenderer = UIGraphicsPDFRenderer(
            bounds: CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        )

        return pdfRenderer.pdfData { context in
            context.beginPage()
            var yOffset: CGFloat = margin
            
            // === 免责声明 ===
            let disclaimerText = String(localized: "pdf.disclaimer")
            let disclaimerAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 10),
                .foregroundColor: UIColor.systemRed
            ]
            disclaimerText.draw(at: CGPoint(x: margin, y: yOffset), withAttributes: disclaimerAttributes)
            yOffset += 25

            // 1. 标题
            let title = String(localized: "pdf.report_title")
            let titleAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 24, weight: .bold),
                .foregroundColor: UIColor.label
            ]
            title.draw(at: CGPoint(x: margin, y: yOffset), withAttributes: titleAttributes)
            yOffset += 40

            // 2. 日期范围
            let subtitle = String(localized: "pdf.report_period", defaultValue: "报告周期：\(dateRange)")
            let subtitleAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 14),
                .foregroundColor: UIColor.secondaryLabel
            ]
            subtitle.draw(at: CGPoint(x: margin, y: yOffset), withAttributes: subtitleAttributes)
            yOffset += 30

            // 3. 核心指标概览（扩展版，整合月度统计内容）
            if let avg = GlucoseCalculator.estimatedAverageGlucose(records: records) {
                let tir: Double
                let tar: Double
                let tbr: Double
                if let settings {
                    tir = GlucoseCalculator.contextualTimeInRange(records: records, settings: settings)
                    tar = GlucoseCalculator.contextualTimeAboveRange(records: records, settings: settings)
                    tbr = GlucoseCalculator.contextualTimeBelowRange(records: records, settings: settings)
                } else {
                    tir = GlucoseCalculator.timeInRange(records: records)
                    tar = GlucoseCalculator.timeAboveRange(records: records)
                    tbr = GlucoseCalculator.timeBelowRange(records: records)
                }
                
                let a1c = GlucoseCalculator.estimatedA1C(averageGlucoseMmolL: avg)
                let cv = GlucoseCalculator.coefficientOfVariation(records: records)
                
                let calendar = Calendar.current
                let daysWithRecords = Set(records.map { calendar.startOfDay(for: $0.timestamp) }).count
                let avgPerDay = daysWithRecords > 0 ? Double(records.count) / Double(daysWithRecords) : 0
                let medicationDays = Set(medications.map { calendar.startOfDay(for: $0.timestamp) }).count
                
                // 扩展指标显示
                let displayValue = GlucoseUnitConverter.displayString(mmolLValue: avg, in: unit)
                var summaryLines = [
                    String(format: String(localized: "pdf.record_count"), locale: .current, records.count, daysWithRecords, avgPerDay),
                    String(format: String(localized: "pdf.average_glucose"), displayValue, unit.rawValue),
                    String(format: String(localized: "pdf.estimated_a1c"), locale: .current, a1c),
                    String(format: String(localized: "pdf.tir"), locale: .current, tir),
                    String(format: String(localized: "pdf.tar"), locale: .current, tar),
                    String(format: String(localized: "pdf.tbr"), locale: .current, tbr),
                    cv.map { String(format: String(localized: "pdf.cv"), locale: .current, $0) } ?? String(localized: "pdf.cv_insufficient"),
                ]
                if recordType == .all {
                    summaryLines.append(String(format: String(localized: "pdf.medication_days"), medicationDays))
                }

                let summaryAttributes: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 11),
                    .foregroundColor: UIColor.label
                ]

                for line in summaryLines {
                    line.draw(at: CGPoint(x: margin, y: yOffset), withAttributes: summaryAttributes)
                    yOffset += 18
                }
                yOffset += 12
            }

            // 4. 分隔线
            let lineRect = CGRect(x: margin, y: yOffset, width: contentWidth, height: 0.5)
            UIColor.separator.setFill()
            context.fill(lineRect)
            yOffset += 15
            
            // 5. 图表部分（如果数据足够）
            if let settings, records.count >= 10 {
                let chartHeight: CGFloat = records.count >= 20 ? 670 : 430
                if yOffset + chartHeight > pageHeight - 70 {
                    drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
                    context.beginPage()
                    yOffset = margin
                }
                
                let sectionAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 14, weight: .semibold),
                    .foregroundColor: UIColor.label
                ]
                String(localized: "pdf.trend_chart").draw(at: CGPoint(x: margin, y: yOffset), withAttributes: sectionAttrs)
                yOffset += 20
                
                // 渲染 TAR/TIR/TBR 分布图
                if let rangeImage = ChartSnapshotService.renderRangeDistributionBar(
                    records: records,
                    settings: settings
                ) {
                    rangeImage.draw(in: CGRect(x: margin, y: yOffset, width: 250, height: 100))
                    yOffset += 120  // 增加间距，避免重叠
                }
                
                // 渲染各场景 TIR 条形图
                if records.count >= 10, let tirChartImage = ChartSnapshotService.renderPerTagTIRChart(
                    records: records,
                    settings: settings
                ) {
                    tirChartImage.draw(in: CGRect(x: margin, y: yOffset, width: contentWidth, height: 260))
                    yOffset += 280  // 增加间距，避免重叠
                }
                
                // 渲染箱线图
                if records.count >= 20, let boxPlotImage = ChartSnapshotService.renderBoxPlotChart(
                    records: records,
                    settings: settings,
                    unit: unit
                ) {
                    boxPlotImage.draw(in: CGRect(x: margin, y: yOffset, width: contentWidth, height: 220))
                    yOffset += 240  // 增加间距，避免重叠
                }
                
                yOffset += 12
                let lineRect2 = CGRect(x: margin, y: yOffset, width: contentWidth, height: 0.5)
                UIColor.separator.setFill()
                context.fill(lineRect2)
                yOffset += 15
            }

            // 6. 表头
            if yOffset + 62 > pageHeight - 70 {
                drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
                context.beginPage()
                yOffset = margin
            }
            let headerAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 11, weight: .semibold),
                .foregroundColor: UIColor.label
            ]

            let headers = [
                String(localized: "pdf.table_header_date"),
                String(localized: "pdf.table_header_time"),
                String(localized: "pdf.table_header_type"),
                String(localized: "pdf.table_header_value"),
                String(localized: "pdf.table_header_scene"),
                String(localized: "pdf.table_header_note")
            ]
            let colWidths: [CGFloat] = [68, 59, 59, 99, 130, contentWidth - 415]
            var xOffset = margin

            for (i, header) in headers.enumerated() {
                header.draw(in: CGRect(x: xOffset, y: yOffset, width: colWidths[i] - 3, height: 30), withAttributes: headerAttributes)
                xOffset += colWidths[i]
            }
            yOffset += 32

            // 7. 数据行 - 合并时间线（根据记录类型筛选）
            let rowAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 10),
                .foregroundColor: UIColor.label
            ]

            let dateFormatter = DateFormatter()
            dateFormatter.dateStyle = .short

            let timeFormatter = DateFormatter()
            timeFormatter.timeStyle = .short
            
            // 合并所有记录（根据 recordType 筛选）
            struct TimelineEntry: Comparable {
                let timestamp: Date
                let type: String
                let data: Any
                
                static func < (lhs: TimelineEntry, rhs: TimelineEntry) -> Bool {
                    lhs.timestamp > rhs.timestamp
                }
                
                static func == (lhs: TimelineEntry, rhs: TimelineEntry) -> Bool {
                    lhs.timestamp == rhs.timestamp && lhs.type == rhs.type
                }
            }
            
            var entries: [TimelineEntry] = []
            
            // 本地化的记录类型
            let typeGlucose = String(localized: "pdf.type_glucose")
            let typeMedication = String(localized: "pdf.type_medication")
            let typeMeal = String(localized: "pdf.type_meal")
            
            entries += records.map { TimelineEntry(timestamp: $0.timestamp, type: typeGlucose, data: $0) }
            entries += medications.map { TimelineEntry(timestamp: $0.timestamp, type: typeMedication, data: $0) }
            entries += meals.map { TimelineEntry(timestamp: $0.timestamp, type: typeMeal, data: $0) }
            entries.sort()

            for entry in entries {
                xOffset = margin
                let date = dateFormatter.string(from: entry.timestamp)
                let time = timeFormatter.string(from: entry.timestamp)
                
                var rowData: [String] = [date, time]
                
                if entry.type == typeGlucose {
                    if let record = entry.data as? GlucoseRecord {
                        // 计算阈值状态
                        let thresholdStatus: String
                        let thresholdRangeStr: String
                        if let settings {
                            let range = settings.thresholdRange(for: record.sceneTagId)
                            if record.value > range.high {
                                thresholdStatus = " ↑"
                            } else if record.value < range.low {
                                thresholdStatus = " ↓"
                            } else {
                                thresholdStatus = ""
                            }
                            thresholdRangeStr = " (\(formattedRange(range, unit: unit)))"
                        } else {
                            thresholdStatus = ""
                            thresholdRangeStr = ""
                        }
                        
                        let value = "\(record.displayValue(in: unit))\(thresholdStatus) \(unit.rawValue)"
                        let context = settings?.displayName(for: record.sceneTagId)
                            ?? MealContext(rawValue: record.sceneTagId)?.localizedDisplayName
                            ?? String(localized: "pdf.other")
                        let contextWithRange = context + thresholdRangeStr
                        rowData += [typeGlucose, value, contextWithRange, record.note ?? ""]
                    }
                } else if entry.type == typeMedication {
                    if let medication = entry.data as? MedicationRecord {
                        let medType = medication.medicationType.localizedDisplayName
                        let name = medication.name.isEmpty ? medType : medication.name
                        let dosage = medication.displayDosage
                        rowData += [typeMedication, name, dosage, medication.note ?? ""]
                    }
                } else if entry.type == typeMeal {
                    if let meal = entry.data as? MealRecord {
                        let description = meal.mealDescription.isEmpty ? String(localized: "pdf.meal_record") : meal.mealDescription
                        let carbLevel = meal.carbLevel.localizedDisplayName
                        let photoMark = meal.hasPhoto ? " 📷" : ""
                        rowData += [typeMeal, description, carbLevel + photoMark, meal.note ?? ""]
                    }
                }

                let height = rowData.enumerated().map { column, value in
                    value.boundingRect(with: CGSize(width: colWidths[column] - 5, height: .greatestFiniteMagnitude),
                                       options: .usesLineFragmentOrigin, attributes: rowAttributes, context: nil).height
                }.max() ?? 16
                let rowHeight = min(max(18, ceil(height) + 5), pageHeight - margin - 72)
                if yOffset + rowHeight > pageHeight - 70 {
                    drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
                    context.beginPage()
                    yOffset = margin
                }
                for (i, text) in rowData.enumerated() {
                    let rect = CGRect(x: xOffset, y: yOffset, width: colWidths[i] - 5, height: rowHeight - 2)
                    text.draw(in: rect, withAttributes: rowAttributes)
                    xOffset += colWidths[i]
                }
                yOffset += rowHeight
            }

            // 8. 参考文献
            drawReferences(context: context, yOffset: &yOffset, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)

            // 9. 页脚免责声明
            drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
        }
    }

    /// 绘制页脚免责声明
    private static func drawDisclaimer(
        context: UIGraphicsPDFRendererContext,
        pageWidth: CGFloat,
        pageHeight: CGFloat,
        margin: CGFloat
    ) {
        let disclaimer = String(localized: "pdf.footer_disclaimer")
        let disclaimerAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 9),
            .foregroundColor: UIColor.tertiaryLabel
        ]
        disclaimer.draw(
            in: CGRect(x: margin, y: pageHeight - 50, width: pageWidth - margin * 2, height: 30),
            withAttributes: disclaimerAttributes
        )
    }

    /// 绘制参考文献列表（在报告最后一页的记录之后）
    private static func drawReferences(
        context: UIGraphicsPDFRendererContext,
        yOffset: inout CGFloat,
        pageWidth: CGFloat,
        pageHeight: CGFloat,
        margin: CGFloat
    ) {
        let contentWidth = pageWidth - margin * 2
        let neededHeight: CGFloat = CGFloat(MedicalReferenceLibrary.references.count) * 28 + 40

        if yOffset + neededHeight > pageHeight - 60 {
            drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
            context.beginPage()
            yOffset = margin
        }

        let titleAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: UIColor.secondaryLabel
        ]
        let refAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 8),
            .foregroundColor: UIColor.tertiaryLabel
        ]

        yOffset += 12
        let sectionTitle = String(localized: "pdf.references_title")
        sectionTitle.draw(at: CGPoint(x: margin, y: yOffset), withAttributes: titleAttributes)
        yOffset += 20

        for (index, ref) in MedicalReferenceLibrary.references.enumerated() {
            let text = "[\(index + 1)] \(ref.detail)"
            let rect = CGRect(x: margin, y: yOffset, width: contentWidth, height: 24)
            text.draw(in: rect, withAttributes: refAttributes)
            yOffset += 14
        }
    }

    // MARK: - 月度总结报告

    /// 生成月度总结 PDF 报告
    static func generateMonthlyReport(
        records: [GlucoseRecord],
        medications: [MedicationRecord],
        settings: UserSettings,
        month: Date,
        unit: GlucoseUnit
    ) -> Data {
        let pageWidth: CGFloat = 595.2
        let pageHeight: CGFloat = 841.8
        let margin: CGFloat = 40.0
        let contentWidth = pageWidth - margin * 2

        let calendar = Calendar.current
        let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: month))!
        let monthEnd = calendar.date(byAdding: .month, value: 1, to: monthStart)!
        let monthRecords = records.filter { $0.timestamp >= monthStart && $0.timestamp < monthEnd }
        let monthMedications = medications.filter { $0.timestamp >= monthStart && $0.timestamp < monthEnd }

        let dateFormatter = DateFormatter()
        dateFormatter.setLocalizedDateFormatFromTemplate("yMMMM")
        let monthString = dateFormatter.string(from: month)

        let pdfRenderer = UIGraphicsPDFRenderer(
            bounds: CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        )

        return pdfRenderer.pdfData { context in
            context.beginPage()
            var yOffset: CGFloat = margin

            // -- 标题 --
            let title = String(localized: "pdf.monthly_title", defaultValue: "\(monthString) 血糖月度总结")
            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 22, weight: .bold),
                .foregroundColor: UIColor.label
            ]
            title.draw(at: CGPoint(x: margin, y: yOffset), withAttributes: titleAttrs)
            yOffset += 36

            let subtitleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 11),
                .foregroundColor: UIColor.secondaryLabel
            ]
            let generatedDate = String(localized: "pdf.generated_date", defaultValue: "生成日期：\(Date.now.fullDateTimeString)")
            generatedDate.draw(at: CGPoint(x: margin, y: yOffset), withAttributes: subtitleAttrs)
            yOffset += 24

            // -- 分隔线 --
            drawLine(context: context, y: yOffset, x: margin, width: contentWidth)
            yOffset += 16

            // -- 核心指标概览 --
            let sectionAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 15, weight: .semibold),
                .foregroundColor: UIColor.label
            ]
            String(localized: "pdf.core_metrics").draw(at: CGPoint(x: margin, y: yOffset), withAttributes: sectionAttrs)
            yOffset += 24

            let metricAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 11),
                .foregroundColor: UIColor.label
            ]
            let metricValueAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium),
                .foregroundColor: UIColor.label
            ]

            if let avg = GlucoseCalculator.estimatedAverageGlucose(records: monthRecords) {
                let tir = GlucoseCalculator.contextualTimeInRange(records: monthRecords, settings: settings)
                let tar = GlucoseCalculator.contextualTimeAboveRange(records: monthRecords, settings: settings)
                let tbr = GlucoseCalculator.contextualTimeBelowRange(records: monthRecords, settings: settings)
                let a1c = GlucoseCalculator.estimatedA1C(averageGlucoseMmolL: avg)
                let cv = GlucoseCalculator.coefficientOfVariation(records: monthRecords)

                let daysWithRecords = Set(monthRecords.map { calendar.startOfDay(for: $0.timestamp) }).count
                let avgPerDay = daysWithRecords > 0 ? Double(monthRecords.count) / Double(daysWithRecords) : 0

                let metrics: [(String, String)] = [
                    (String(localized: "pdf.total_records"), String(format: String(localized: "pdf.record_count"), locale: .current, monthRecords.count, daysWithRecords, avgPerDay)),
                    (String(localized: "statistics.average"), "\(GlucoseUnitConverter.displayString(mmolLValue: avg, in: unit)) \(unit.rawValue)"),
                    (String(localized: "statistics.eA1C"), String(format: "%.1f%%", locale: .current, a1c)),
                    (String(localized: "statistics.tir"), String(format: "%.1f%%", locale: .current, tir)),
                    (String(localized: "statistics.above_range"), String(format: "%.1f%%", locale: .current, tar)),
                    (String(localized: "statistics.below_range"), String(format: "%.1f%%", locale: .current, tbr)),
                    (String(localized: "statistics.cv"), cv != nil ? String(format: "%.1f%%", locale: .current, cv!) : String(localized: "common.insufficient_data")),
                    (String(localized: "weekly.medication_days"), "\(Set(monthMedications.map { calendar.startOfDay(for: $0.timestamp) }).count)")
                ]

                for (label, value) in metrics {
                    label.draw(at: CGPoint(x: margin, y: yOffset), withAttributes: metricAttrs)
                    value.draw(at: CGPoint(x: margin + 180, y: yOffset), withAttributes: metricValueAttrs)
                    yOffset += 18
                }
            } else {
                String(localized: "pdf.no_records").draw(at: CGPoint(x: margin, y: yOffset), withAttributes: metricAttrs)
                yOffset += 18
            }

            yOffset += 12
            drawLine(context: context, y: yOffset, x: margin, width: contentWidth)
            yOffset += 16
            
            // -- 图表部分 --
            // 检查空间，确保至少有700pt的空间来绘制图表，避免被免责声明遮挡
            if yOffset > pageHeight - 700 {
                drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
                context.beginPage()
                yOffset = margin
            }
            
            String(localized: "pdf.trend_chart").draw(at: CGPoint(x: margin, y: yOffset), withAttributes: sectionAttrs)
            yOffset += 24
            
            // 渲染 TAR/TIR/TBR 分布图
            if let rangeImage = ChartSnapshotService.renderRangeDistributionBar(
                records: monthRecords,
                settings: settings
            ) {
                rangeImage.draw(in: CGRect(x: margin, y: yOffset, width: 250, height: 100))
                yOffset += 120  // 增加间距，避免重叠
            }
            
            // 渲染各场景 TIR 条形图
            if monthRecords.count >= 10, let tirChartImage = ChartSnapshotService.renderPerTagTIRChart(
                records: monthRecords,
                settings: settings
            ) {
                tirChartImage.draw(in: CGRect(x: margin, y: yOffset, width: contentWidth, height: 260))
                yOffset += 280  // 增加间距，避免重叠
            }
            
            // 渲染箱线图
            if monthRecords.count >= 20, let boxPlotImage = ChartSnapshotService.renderBoxPlotChart(
                records: monthRecords,
                settings: settings,
                unit: unit
            ) {
                boxPlotImage.draw(in: CGRect(x: margin, y: yOffset, width: contentWidth, height: 220))
                yOffset += 240  // 增加间距，避免重叠
            }
            
            yOffset += 12
            drawLine(context: context, y: yOffset, x: margin, width: contentWidth)
            yOffset += 16

            // -- 各场景达标率 --
            // 检查空间，确保至少有300pt的空间
            if yOffset > pageHeight - 300 {
                drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
                context.beginPage()
                yOffset = margin
            }
            
            String(localized: "pdf.scene_compliance").draw(at: CGPoint(x: margin, y: yOffset), withAttributes: sectionAttrs)
            yOffset += 24

            let headerAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 10, weight: .semibold),
                .foregroundColor: UIColor.label
            ]
            let rowAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
                .foregroundColor: UIColor.label
            ]

            let tagHeaders = [
                String(localized: "pdf.scene_header"),
                String(localized: "pdf.record_count_header"),
                String(localized: "pdf.average_header"),
                String(localized: "pdf.compliance_rate_header"),
                String(localized: "pdf.threshold_range_header")
            ]
            let tagColWidths: [CGFloat] = [134, 68, 95, 72, contentWidth - 369]
            var xOff = margin
            for (i, h) in tagHeaders.enumerated() {
                h.draw(at: CGPoint(x: xOff, y: yOffset), withAttributes: headerAttrs)
                xOff += tagColWidths[i]
            }
            yOffset += 18

            let byTag = Dictionary(grouping: monthRecords) { $0.sceneTagId }
            let sortedTags = byTag.sorted { $0.value.count > $1.value.count }

            for (tagId, tagRecords) in sortedTags {
                if yOffset > pageHeight - 80 {
                    drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
                    context.beginPage()
                    yOffset = margin
                }

                let tagName = settings.displayName(for: tagId)
                let range = settings.thresholdRange(for: tagId)
                let avg = tagRecords.reduce(0.0) { $0 + $1.value } / Double(tagRecords.count)
                let inRange = tagRecords.filter { $0.value >= range.low && $0.value <= range.high }
                let tir = Double(inRange.count) / Double(tagRecords.count) * 100.0

                let rowData = [
                    tagName,
                    "\(tagRecords.count)",
                    "\(GlucoseUnitConverter.displayString(mmolLValue: avg, in: unit)) \(unit.rawValue)",
                    String(format: "%.0f%%", tir),
                    "\(formattedRange(range, unit: unit)) \(unit.rawValue)"
                ]

                xOff = margin
                for (i, text) in rowData.enumerated() {
                    text.draw(
                        in: CGRect(x: xOff, y: yOffset, width: tagColWidths[i] - 5, height: 16),
                        withAttributes: rowAttrs
                    )
                    xOff += tagColWidths[i]
                }
                yOffset += 16
            }

            yOffset += 12
            drawLine(context: context, y: yOffset, x: margin, width: contentWidth)
            yOffset += 16

            // -- 各场景血糖分布 --
            // 检查空间，确保至少有250pt的空间
            if yOffset > pageHeight - 250 {
                drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
                context.beginPage()
                yOffset = margin
            }

            "\(String(localized: "pdf.scene_distribution")) (\(unit.rawValue))".draw(at: CGPoint(x: margin, y: yOffset), withAttributes: sectionAttrs)
            yOffset += 24

            let sceneHeaders = [
                String(localized: "pdf.scene_header"),
                String(localized: "pdf.record_count_header"),
                String(localized: "pdf.median_header"),
                String(localized: "pdf.q1q3_range_header"),
                String(localized: "pdf.min_header"),
                String(localized: "pdf.max_header")
            ]
            let sceneColWidths: [CGFloat] = [134, 66, 66, 102, 62, contentWidth - 430]
            xOff = margin
            for (i, h) in sceneHeaders.enumerated() {
                h.draw(at: CGPoint(x: xOff, y: yOffset), withAttributes: headerAttrs)
                xOff += sceneColWidths[i]
            }
            yOffset += 18

            let sceneByTag = Dictionary(grouping: monthRecords) { $0.sceneTagId }
            for (tagId, tagRecords) in sceneByTag {
                guard !tagRecords.isEmpty else { continue }

                let tagName = settings.displayName(for: tagId)
                let sorted = tagRecords.map(\.value).sorted()
                let count = sorted.count
                
                let median: Double
                let q1: Double
                let q3: Double
                
                if count == 1 {
                    // 只有 1 条记录，所有统计值相同
                    median = sorted[0]
                    q1 = sorted[0]
                    q3 = sorted[0]
                } else if count == 2 {
                    // 2 条记录，中位数为均值
                    median = (sorted[0] + sorted[1]) / 2.0
                    q1 = sorted[0]
                    q3 = sorted[1]
                } else if count == 3 {
                    // 3 条记录
                    median = sorted[1]
                    q1 = sorted[0]
                    q3 = sorted[2]
                } else {
                    // 4 条及以上，使用标准四分位数计算
                    median = count % 2 == 0
                        ? (sorted[count / 2 - 1] + sorted[count / 2]) / 2.0
                        : sorted[count / 2]
                    q1 = sorted[count / 4]
                    q3 = sorted[count * 3 / 4]
                }

                let rowData = [
                    tagName,
                    "\(count)",
                    GlucoseUnitConverter.displayString(mmolLValue: median, in: unit),
                    "\(GlucoseUnitConverter.displayString(mmolLValue: q1, in: unit))–\(GlucoseUnitConverter.displayString(mmolLValue: q3, in: unit))",
                    GlucoseUnitConverter.displayString(mmolLValue: sorted.first ?? 0, in: unit),
                    GlucoseUnitConverter.displayString(mmolLValue: sorted.last ?? 0, in: unit)
                ]

                xOff = margin
                for (i, text) in rowData.enumerated() {
                    text.draw(
                        in: CGRect(x: xOff, y: yOffset, width: sceneColWidths[i] - 5, height: 16),
                        withAttributes: rowAttrs
                    )
                    xOff += sceneColWidths[i]
                }
                yOffset += 16
            }

            yOffset += 12
            drawLine(context: context, y: yOffset, x: margin, width: contentWidth)
            yOffset += 16

            // -- 餐前餐后配对分析 --
            // 检查空间，确保至少有250pt的空间
            if yOffset > pageHeight - 250 {
                drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
                context.beginPage()
                yOffset = margin
            }

            "\(String(localized: "pdf.meal_pairing")) (\(unit.rawValue))".draw(at: CGPoint(x: margin, y: yOffset), withAttributes: sectionAttrs)
            yOffset += 24

            let fastingRecords = monthRecords.filter { $0.thresholdGroup(from: settings) == .fasting }
            let postprandialRecords = monthRecords.filter { $0.thresholdGroup(from: settings) == .postprandial }

            var pairSpikes: [String: [Double]] = [:]
            for postRec in postprandialRecords {
                let sameDayFasting = fastingRecords.filter {
                    calendar.isDate($0.timestamp, inSameDayAs: postRec.timestamp)
                    && $0.timestamp < postRec.timestamp
                    && postRec.timestamp.timeIntervalSince($0.timestamp) <= 4 * 3600
                }
                if let closest = sameDayFasting.max(by: { $0.timestamp < $1.timestamp }) {
                    let spike = postRec.value - closest.value
                    let tagName = settings.displayName(for: postRec.sceneTagId)
                    pairSpikes[tagName, default: []].append(spike)
                }
            }

            if pairSpikes.isEmpty {
                String(localized: "pdf.no_pairing_data").draw(at: CGPoint(x: margin, y: yOffset), withAttributes: metricAttrs)
                yOffset += 18
            } else {
                let pairHeaders = [
                    String(localized: "pdf.meal_time"),
                    String(localized: "pdf.pair_count"),
                    String(localized: "pdf.avg_rise"),
                    String(localized: "pdf.max_rise"),
                    String(format: String(localized: "pdf.over_3_count"), GlucoseUnitConverter.displayString(mmolLValue: 3.0, in: unit) + " " + unit.rawValue)
                ]
                let pairColWidths: [CGFloat] = [137, 50, 88, 95, contentWidth - 370]
                xOff = margin
                for (i, h) in pairHeaders.enumerated() {
                    h.draw(at: CGPoint(x: xOff, y: yOffset), withAttributes: headerAttrs)
                    xOff += pairColWidths[i]
                }
                yOffset += 18

                for (tagName, spikes) in pairSpikes.sorted(by: { $0.key < $1.key }) {
                    let avgSpike = spikes.reduce(0, +) / Double(spikes.count)
                    let maxSpike = spikes.max() ?? 0
                    let overCount = spikes.filter { GlucoseCalculator.exceedsMealRiseThreshold($0) }.count

                    let rowData = [
                        tagName,
                        "\(spikes.count)",
                        WeeklyReportSummary.displayChange(avgSpike, unit: unit),
                        WeeklyReportSummary.displayChange(maxSpike, unit: unit),
                        "\(overCount) (\((Double(overCount) / Double(spikes.count)).formatted(.percent.precision(.fractionLength(0)))))"
                    ]

                    xOff = margin
                    for (i, text) in rowData.enumerated() {
                        text.draw(
                            in: CGRect(x: xOff, y: yOffset, width: pairColWidths[i] - 5, height: 16),
                            withAttributes: rowAttrs
                        )
                        xOff += pairColWidths[i]
                    }
                    yOffset += 16
                }
            }

            // 参考文献
            drawReferences(context: context, yOffset: &yOffset, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)

            // 页脚
            drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
        }
    }

    /// 绘制水平分隔线
    private static func drawLine(context: UIGraphicsPDFRendererContext, y: CGFloat, x: CGFloat, width: CGFloat) {
        let lineRect = CGRect(x: x, y: y, width: width, height: 0.5)
        UIColor.separator.setFill()
        context.fill(lineRect)
    }

    /// 生成 CSV 格式数据（包含血糖、用药、饮食记录）
    static func generateCSV(
        records: [GlucoseRecord],
        unit: GlucoseUnit,
        settings: UserSettings? = nil,
        medications: [MedicationRecord] = [],
        meals: [MealRecord] = [],
        recordType: ExportRecordType = .all
    ) -> String {
        var csv = String(localized: "pdf.csv_header") + "\n"

        // CSV uses stable machine-readable dates and decimal points in all regions.
        let csvLocale = Locale(identifier: "en_US_POSIX")
        let dateFormatter = DateFormatter()
        dateFormatter.locale = csvLocale
        dateFormatter.dateFormat = "yyyy-MM-dd"

        let timeFormatter = DateFormatter()
        timeFormatter.locale = csvLocale
        timeFormatter.dateFormat = "HH:mm"

        // 使用内部常量作为类型标识，与本地化显示文字解耦
        let typeGlucose = "glucose"
        let typeMedication = "medication"
        let typeMeal = "meal"

        // 合并所有记录并按时间排序（根据 recordType 筛选）
        struct TimelineEntry: Comparable {
            let timestamp: Date
            let type: String
            let data: Any
            
            static func < (lhs: TimelineEntry, rhs: TimelineEntry) -> Bool {
                lhs.timestamp > rhs.timestamp // 倒序
            }
            
            static func == (lhs: TimelineEntry, rhs: TimelineEntry) -> Bool {
                lhs.timestamp == rhs.timestamp && lhs.type == rhs.type
            }
        }
        
        var entries: [TimelineEntry] = []
        
        // 根据记录类型筛选
        switch recordType {
        case .all:
            entries += records.map { TimelineEntry(timestamp: $0.timestamp, type: typeGlucose, data: $0) }
            entries += medications.map { TimelineEntry(timestamp: $0.timestamp, type: typeMedication, data: $0) }
            entries += meals.map { TimelineEntry(timestamp: $0.timestamp, type: typeMeal, data: $0) }
        case .glucoseOnly:
            entries = records.map { TimelineEntry(timestamp: $0.timestamp, type: typeGlucose, data: $0) }
        case .medicationOnly:
            entries = medications.map { TimelineEntry(timestamp: $0.timestamp, type: typeMedication, data: $0) }
        case .mealOnly:
            entries = meals.map { TimelineEntry(timestamp: $0.timestamp, type: typeMeal, data: $0) }
        }
        
        // 排序
        entries.sort()
        
        for entry in entries {
            let date = dateFormatter.string(from: entry.timestamp)
            let time = timeFormatter.string(from: entry.timestamp)

            let localizedType: String
            switch entry.type {
            case typeGlucose:      localizedType = String(localized: "pdf.type_glucose")
            case typeMedication:   localizedType = String(localized: "pdf.type_medication")
            case typeMeal:         localizedType = String(localized: "pdf.type_meal")
            default:               localizedType = String(localized: "pdf.other")
            }

            var fields = [localizedType, date, time] + Array(repeating: "", count: 11)
            switch entry.data {
            case let record as GlucoseRecord:
                fields[3] = GlucoseUnitConverter.displayString(mmolLValue: record.value, in: unit, locale: csvLocale)
                fields[4] = unit.rawValue
                if let settings {
                    let range = settings.thresholdRange(for: record.sceneTagId)
                    if record.value > range.high {
                        fields[5] = String(localized: "pdf.threshold_high")
                    } else if record.value < range.low {
                        fields[5] = String(localized: "pdf.threshold_low")
                    } else {
                        fields[5] = String(localized: "pdf.threshold_normal")
                    }
                    fields[6] = formattedRange(range, unit: unit, locale: csvLocale)
                }
                fields[7] = settings?.displayName(for: record.sceneTagId)
                    ?? MealContext(rawValue: record.sceneTagId)?.localizedDisplayName
                    ?? String(localized: "pdf.other")
                fields[13] = record.note ?? ""
            case let medication as MedicationRecord:
                fields[8] = medication.medicationType.localizedDisplayName
                fields[9] = medication.name.isEmpty ? "-" : medication.name
                fields[10] = medication.dosage.formatted(.number.locale(csvLocale).grouping(.never))
                    + " " + medication.medicationType.unitLabel(for: medication.dosage)
                fields[13] = medication.note ?? ""
            case let meal as MealRecord:
                fields[11] = meal.mealDescription.isEmpty ? "-" : meal.mealDescription
                fields[12] = meal.carbLevel.localizedDisplayName + (meal.hasPhoto ? " \(String(localized: "pdf.has_photo"))" : "")
                fields[13] = meal.note ?? ""
            default:
                continue
            }
            csv += fields.map(csvField).joined(separator: ",") + "\n"
        }

        return csv
    }
    
    // MARK: - 周报告
    
    /// 生成周报告 PDF
    static func generateWeeklyReport(
        records allRecords: [GlucoseRecord],
        medications allMedications: [MedicationRecord],
        meals allMeals: [MealRecord],
        settings: UserSettings,
        week: ReportWeek,
        unit: GlucoseUnit
    ) -> Data {
        let pageWidth: CGFloat = 595.2
        let pageHeight: CGFloat = 841.8
        let margin: CGFloat = 40.0
        let contentWidth = pageWidth - margin * 2
        
        let calendar = week.calendar
        let records = allRecords.filter { week.contains($0.timestamp) }
        let medications = allMedications.filter { week.contains($0.timestamp) }
        let meals = allMeals.filter { week.contains($0.timestamp) }
        let summary = WeeklyReportSummary(week: week, readings: records.map {
            WeeklyReportReading(date: $0.timestamp, mmolL: $0.value, sceneID: $0.sceneTagId)
        }, range: settings.thresholdRange(for:))
        let weekString = week.dateLabel()
        
        let pdfRenderer = UIGraphicsPDFRenderer(
            bounds: CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        )
        
        return pdfRenderer.pdfData { context in
            context.beginPage()
            var yOffset: CGFloat = margin
            
            // 标题
            let title = String(localized: "pdf.weekly_title", defaultValue: "周报告 - \(weekString)")
            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 20, weight: .bold),
                .foregroundColor: UIColor.label
            ]
            title.draw(at: CGPoint(x: margin, y: yOffset), withAttributes: titleAttrs)
            yOffset += 36
            
            let subtitleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 11),
                .foregroundColor: UIColor.secondaryLabel
            ]
            let generatedDate = String(localized: "pdf.generated_date", defaultValue: "生成日期：\(Date.now.fullDateTimeString)")
            generatedDate.draw(at: CGPoint(x: margin, y: yOffset), withAttributes: subtitleAttrs)
            yOffset += 24
            
            drawLine(context: context, y: yOffset, x: margin, width: contentWidth)
            yOffset += 16
            
            // 本周概况
            let sectionAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 15, weight: .semibold),
                .foregroundColor: UIColor.label
            ]
            String(localized: "pdf.weekly_overview").draw(at: CGPoint(x: margin, y: yOffset), withAttributes: sectionAttrs)
            yOffset += 24
            
            let metricAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 11),
                .foregroundColor: UIColor.label
            ]
            
            if let avg = summary.average, let fraction = summary.inRangeFraction {
                let cv = GlucoseCalculator.coefficientOfVariation(records: records)
                let medicationDays = Set(medications.map { calendar.startOfDay(for: $0.timestamp) }).count
                let mealDays = Set(meals.map { calendar.startOfDay(for: $0.timestamp) }).count

                String(format: String(localized: "weekly.coverage"), summary.recordCount, summary.recordedDays)
                    .draw(at: CGPoint(x: margin, y: yOffset), withAttributes: metricAttrs)
                yOffset += 18
                let metrics: [(String, String)] = [
                    (String(localized: "statistics.average"), "\(GlucoseUnitConverter.displayString(mmolLValue: avg, in: unit)) \(unit.rawValue)"),
                    (String(localized: "statistics.tir"), fraction.formatted(.percent.precision(.fractionLength(1)))),
                    (String(localized: "statistics.cv"), cv.map { String(format: "%.1f%%", locale: .current, $0) } ?? String(localized: "common.insufficient_data")),
                    (String(localized: "weekly.medication_days"), "\(medicationDays)"),
                    (String(localized: "weekly.meal_days"), "\(mealDays)")
                ]
                
                for (label, value) in metrics {
                    label.draw(at: CGPoint(x: margin, y: yOffset), withAttributes: metricAttrs)
                    value.draw(at: CGPoint(x: margin + 180, y: yOffset), withAttributes: metricAttrs)
                    yOffset += 18
                }
            } else {
                String(localized: "weekly.empty").draw(at: CGPoint(x: margin, y: yOffset), withAttributes: metricAttrs)
                yOffset += 18
            }
            let detailAttrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 10), .foregroundColor: UIColor.darkGray]
            String(localized: "weekly.personal.method")
                .draw(in: CGRect(x: margin, y: yOffset + 2, width: contentWidth, height: 32), withAttributes: detailAttrs)
            yOffset += 34
            drawLine(context: context, y: yOffset, x: margin, width: contentWidth)
            yOffset += 16

            guard !records.isEmpty else {
                drawReferences(context: context, yOffset: &yOffset, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
                drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
                return
            }

            String(localized: "pdf.meal_pairing").draw(at: CGPoint(x: margin, y: yOffset), withAttributes: sectionAttrs)
            yOffset += 23
            if summary.pairs.isEmpty {
                String(localized: "weekly.pairing.empty")
                    .draw(at: CGPoint(x: margin, y: yOffset), withAttributes: metricAttrs)
                yOffset += 18
            } else {
                String(localized: "weekly.pairing.method")
                    .draw(in: CGRect(x: margin, y: yOffset, width: contentWidth, height: 30), withAttributes: detailAttrs)
                yOffset += 32
                let pairDate = DateFormatter()
                pairDate.calendar = calendar
                pairDate.timeZone = calendar.timeZone
                pairDate.setLocalizedDateFormatFromTemplate("MMMd")
                for pair in summary.pairs {
                    if yOffset + 20 > pageHeight - 70 {
                        drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
                        context.beginPage()
                        yOffset = margin
                        String(localized: "pdf.meal_pairing")
                            .draw(at: CGPoint(x: margin, y: yOffset), withAttributes: sectionAttrs)
                        yOffset += 23
                    }
                    let scene = MealContext(rawValue: pair.after.sceneID)?.localizedDisplayName ?? ""
                    let values = String(format: String(localized: "weekly.pairing.values"),
                                        GlucoseUnitConverter.displayString(mmolLValue: pair.before.mmolL, in: unit),
                                        GlucoseUnitConverter.displayString(mmolLValue: pair.after.mmolL, in: unit),
                                        unit.rawValue, WeeklyReportSummary.displayChange(pair.change, unit: unit))
                    "\(pairDate.string(from: pair.after.date)) · \(scene) · \(values)"
                        .draw(in: CGRect(x: margin, y: yOffset, width: contentWidth, height: 20), withAttributes: metricAttrs)
                    yOffset += 18
                }
            }
            yOffset += 12
            
            // -- 图表部分 --
            let chartHeight: CGFloat = records.count >= 20 ? 660 : (records.count >= 10 ? 420 : 150)
            if yOffset + chartHeight > pageHeight - 70 {
                drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
                context.beginPage()
                yOffset = margin
            }
            
            String(localized: "pdf.trend_chart").draw(at: CGPoint(x: margin, y: yOffset), withAttributes: sectionAttrs)
            yOffset += 24
            
            // 渲染 TAR/TIR/TBR 分布图
            if let rangeImage = ChartSnapshotService.renderRangeDistributionBar(
                records: records,
                settings: settings
            ) {
                rangeImage.draw(in: CGRect(x: margin, y: yOffset, width: 250, height: 100))
                yOffset += 120  // 增加间距，避免重叠
            }
            
            // 渲染各场景 TIR 条形图
            if records.count >= 10, let tirChartImage = ChartSnapshotService.renderPerTagTIRChart(
                records: records,
                settings: settings
            ) {
                tirChartImage.draw(in: CGRect(x: margin, y: yOffset, width: contentWidth, height: 260))
                yOffset += 280  // 增加间距，避免重叠
            }
            
            // 渲染箱线图
            if records.count >= 20, let boxPlotImage = ChartSnapshotService.renderBoxPlotChart(
                records: records,
                settings: settings,
                unit: unit
            ) {
                boxPlotImage.draw(in: CGRect(x: margin, y: yOffset, width: contentWidth, height: 220))
                yOffset += 240  // 增加间距，避免重叠
            }
            
            yOffset += 12
            drawLine(context: context, y: yOffset, x: margin, width: contentWidth)
            yOffset += 16
            
            // 各场景达标率
            // 检查空间，确保至少有300pt的空间
            if yOffset > pageHeight - 300 {
                drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
                context.beginPage()
                yOffset = margin
            }
            
            String(localized: "pdf.scene_compliance_short").draw(at: CGPoint(x: margin, y: yOffset), withAttributes: sectionAttrs)
            yOffset += 24
            
            let headerAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 10, weight: .semibold),
                .foregroundColor: UIColor.label
            ]
            let rowAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
                .foregroundColor: UIColor.label
            ]
            
            let tagHeaders = [
                String(localized: "pdf.scene_header"),
                String(localized: "pdf.record_count_header"),
                String(localized: "pdf.average_header"),
                String(localized: "pdf.compliance_rate_header")
            ]
            let tagColWidths: [CGFloat] = [137, 75, 104, contentWidth - 316]
            var xOff = margin
            for (i, h) in tagHeaders.enumerated() {
                h.draw(at: CGPoint(x: xOff, y: yOffset), withAttributes: headerAttrs)
                xOff += tagColWidths[i]
            }
            yOffset += 18
            
            let byTag = Dictionary(grouping: records) { $0.sceneTagId }
            for (tagId, tagRecords) in byTag.sorted(by: { $0.value.count > $1.value.count }) {
                if yOffset + 18 > pageHeight - 70 {
                    drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
                    context.beginPage()
                    yOffset = margin
                }
                let tagName = settings.displayName(for: tagId)
                let range = settings.thresholdRange(for: tagId)
                let avg = tagRecords.reduce(0.0) { $0 + $1.value } / Double(tagRecords.count)
                let inRange = tagRecords.filter { $0.value >= range.low && $0.value <= range.high }
                let tir = Double(inRange.count) / Double(tagRecords.count) * 100.0
                
                let rowData = [
                    tagName,
                    "\(tagRecords.count)",
                    "\(GlucoseUnitConverter.displayString(mmolLValue: avg, in: unit)) \(unit.rawValue)",
                    String(format: "%.0f%%", tir)
                ]
                
                xOff = margin
                for (i, text) in rowData.enumerated() {
                    text.draw(
                        in: CGRect(x: xOff, y: yOffset, width: tagColWidths[i] - 5, height: 16),
                        withAttributes: rowAttrs
                    )
                    xOff += tagColWidths[i]
                }
                yOffset += 16
            }
            
            // 参考文献
            drawReferences(context: context, yOffset: &yOffset, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)

            // 页脚
            drawDisclaimer(context: context, pageWidth: pageWidth, pageHeight: pageHeight, margin: margin)
        }
    }
}
