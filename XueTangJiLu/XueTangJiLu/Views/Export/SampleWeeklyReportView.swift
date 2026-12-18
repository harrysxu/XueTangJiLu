import Charts
import SwiftUI

struct SampleWeeklyReportView: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var unit = GlucoseUnit.systemDefault
    private let report = SampleWeeklyReport()

    var body: some View {
        ScrollView {
            VStack(spacing: AppConstants.Spacing.md) {
                overview
                dailyRecords
                mealPairs
                Text("weekly.sample.disclaimer")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, AppConstants.Spacing.sm)
            }
            .padding(AppConstants.Spacing.lg)
        }
        .background(Color.pageBackground)
        .safeAreaInset(edge: .top, spacing: 0) {
            Label("weekly.sample.notice", systemImage: "doc.text.magnifyingglass")
                .font(.footnote.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, AppConstants.Spacing.lg)
                .padding(.vertical, AppConstants.Spacing.sm)
                .background(.regularMaterial)
                .overlay(alignment: .bottom) { Divider() }
                .accessibilityIdentifier("weekly.sample.notice")
        }
        .navigationTitle("weekly.sample.title")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var overview: some View {
        section("pdf.weekly_overview") {
            Text(verbatim: report.week.dateLabel(locale: locale))
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("weekly.sample.dates")

            Picker("weekly.sample.unit", selection: $unit) {
                ForEach(GlucoseUnit.allCases, id: \.self) { unit in
                    Text(verbatim: unit.rawValue).tag(unit)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("weekly.sample.unit")

            Divider()
            if let average = report.summary.average, let fraction = report.summary.inRangeFraction {
                if textSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: AppConstants.Spacing.md) {
                        averageMetric(average)
                        inRangeMetric(fraction)
                    }
                } else {
                    HStack(alignment: .top, spacing: AppConstants.Spacing.lg) {
                        averageMetric(average)
                        inRangeMetric(fraction)
                    }
                }
            }
            Text(String(format: String(localized: "weekly.sample.method"), report.summary.inRangeCount, report.summary.recordCount))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("weekly.sample.method")
            Text(rangeNote)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var dailyRecords: some View {
        section("weekly.sample.daily") {
            Text(String(format: String(localized: "weekly.coverage"), report.summary.recordCount, report.summary.recordedDays))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Chart(report.summary.days) { day in
                BarMark(
                    x: .value(Text("weekly.sample.day"), day.date, unit: .day),
                    y: .value(Text("weekly.sample.readings"), day.count)
                )
                .foregroundStyle(Color.brandPrimary)
            }
            .chartXAxis {
                AxisMarks(values: report.summary.days.map(\.date)) { _ in
                    AxisValueLabel(format: .dateTime.day())
                }
            }
            .chartYAxis {
                AxisMarks(values: .stride(by: 1))
            }
            .frame(height: 120)
        }
    }

    private var mealPairs: some View {
        section("pdf.meal_pairing") {
            Text("weekly.pairing.method")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(Array(report.summary.pairs.enumerated()), id: \.offset) { _, pair in
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    let scene = MealContext(rawValue: pair.after.sceneID)?.localizedDisplayName ?? ""
                    Text(verbatim: "\(pair.after.date.formatted(.dateTime.month(.abbreviated).day().locale(locale))) · \(scene)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Text(String(format: String(localized: "weekly.pairing.values"),
                                number(pair.before.mmolL), number(pair.after.mmolL), unit.rawValue,
                                WeeklyReportSummary.displayChange(pair.change, unit: unit)))
                        .font(.subheadline.monospacedDigit())
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
            Text(String(format: String(localized: "weekly.sample.unpaired"),
                        report.summary.recordCount - 2 * report.summary.pairs.count))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var rangeNote: String {
        let before = SampleWeeklyReport.beforeRange
        let after = SampleWeeklyReport.afterRange
        return String(format: String(localized: "weekly.sample.ranges"),
                      number(before.low), number(before.high), number(after.low), number(after.high), unit.rawValue)
    }

    private func averageMetric(_ value: Double) -> some View {
        metric("statistics.average", value: "\(number(value)) \(unit.rawValue)", id: "weekly.sample.average")
    }

    private func inRangeMetric(_ fraction: Double) -> some View {
        metric("statistics.tir", value: fraction.formatted(.percent.precision(.fractionLength(0)).locale(locale)),
               id: "weekly.sample.in_range")
    }

    private func metric(_ label: LocalizedStringKey, value: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text(verbatim: value)
                .font(.title3.weight(.semibold).monospacedDigit())
                .accessibilityIdentifier(id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func section<Content: View>(_ heading: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: AppConstants.Spacing.sm) {
            Text(heading)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppConstants.Spacing.lg)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: AppConstants.CornerRadius.card))
    }

    private func number(_ value: Double) -> String {
        GlucoseUnitConverter.displayString(mmolLValue: value, in: unit)
    }
}

#Preview("Sample weekly report") {
    NavigationStack { SampleWeeklyReportView() }
}
