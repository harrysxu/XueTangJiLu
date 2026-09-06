//
//  TrendLineChart.swift
//  XueTangJiLu
//
//  Created by 徐晓龙 on 2026/2/12.
//

import SwiftUI
import Charts

/// 血糖趋势折线图
struct TrendLineChart: View {
    let dataPoints: [ChartDataPoint]
    let targetLow: Double
    let targetHigh: Double
    let unit: GlucoseUnit
    @Binding var selectedPoint: ChartDataPoint?

    /// Y 轴范围
    private var yDomain: ClosedRange<Double> {
        let values = dataPoints.map { displayValue($0.value) }
        let low = displayValue(targetLow)
        let high = displayValue(targetHigh)
        let padding = unit == .mgdL ? 18.0 : 1.0
        let minVal = min(values.min() ?? (unit == .mgdL ? 36.0 : 2.0), low) - padding
        let maxVal = max(values.max() ?? (unit == .mgdL ? 216.0 : 12.0), high) + padding
        return max(minVal, 0)...maxVal
    }

    private var displayedTargetLow: Double { displayValue(targetLow) }
    private var displayedTargetHigh: Double { displayValue(targetHigh) }

    var body: some View {
        Group {
            if dataPoints.isEmpty {
                // 空状态提示
                VStack(spacing: AppConstants.Spacing.md) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.largeTitle)
                        .foregroundStyle(.tertiary)
                    Text(String(localized: "empty.no_data_in_range"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(height: 200)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: AppConstants.CornerRadius.card)
                        .fill(Color.cardBackground)
                )
            } else if dataPoints.count == 1 {
                // 单个数据点提示
                VStack(spacing: AppConstants.Spacing.md) {
                    Image(systemName: "chart.line.flattrend.xyaxis")
                        .font(.largeTitle)
                        .foregroundStyle(.tertiary)
                    Text(String(localized: "chart.single_data_point"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(String(localized: "chart.single_data_point_hint"))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                }
                .frame(height: 200)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, AppConstants.Spacing.xl)
                .background(
                    RoundedRectangle(cornerRadius: AppConstants.CornerRadius.card)
                        .fill(Color.cardBackground)
                )
            } else {
                Chart {
                    // 目标范围背景带
                    RectangleMark(
                        yStart: .value("Low", displayedTargetLow),
                        yEnd: .value("High", displayedTargetHigh)
                    )
                    .foregroundStyle(Color.glucoseNormal.opacity(0.1))

                    // 数据折线
                    ForEach(dataPoints) { point in
                        LineMark(
                            x: .value(String(localized: "common.time"), point.date),
                            y: .value(String(localized: "common.glucose"), displayValue(point.value))
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(Color.brandPrimary)
                        .lineStyle(StrokeStyle(lineWidth: 2))

                        PointMark(
                            x: .value(String(localized: "common.time"), point.date),
                            y: .value(String(localized: "common.glucose"), displayValue(point.value))
                        )
                        .foregroundStyle(Color.forGlucoseLevel(point.level))
                        .symbolSize(30)
                    }

                    // 选中指示线
                    if let selected = selectedPoint {
                        RuleMark(x: .value(String(localized: "common.selected"), selected.date))
                            .foregroundStyle(.secondary.opacity(0.3))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))

                        PointMark(
                            x: .value(String(localized: "common.selected"), selected.date),
                            y: .value(String(localized: "common.glucose"), displayValue(selected.value))
                        )
                        .foregroundStyle(Color.forGlucoseLevel(selected.level))
                        .symbolSize(80)
                        .annotation(position: .top, spacing: 8) {
                            selectedAnnotation(for: selected)
                        }
                    }
                }
                .chartYScale(domain: yDomain)
                .chartXAxis {
                    AxisMarks(values: .automatic) { value in
                        AxisGridLine()
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine()
                        AxisValueLabel()
                    }
                }
                .chartOverlay { proxy in
                    GeometryReader { geometry in
                        Rectangle()
                            .fill(.clear)
                            .contentShape(Rectangle())
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        let xPosition = value.location.x
                                        guard let date: Date = proxy.value(atX: xPosition) else { return }
                                        if let closest = findClosestPoint(to: date) {
                                            if selectedPoint?.id != closest.id {
                                                HapticManager.medium()
                                            }
                                            selectedPoint = closest
                                        }
                                    }
                                    .onEnded { _ in
                                        selectedPoint = nil
                                    }
                            )
                    }
                }
                .frame(height: 200)
                .accessibilityLabel(chartAccessibilityLabel)
            }
        }
    }

    // MARK: - 辅助方法

    private func displayValue(_ mmolL: Double) -> Double {
        switch unit {
        case .mmolL: return mmolL
        case .mgdL:  return GlucoseUnitConverter.toMgDL(mmolL)
        }
    }

    private func findClosestPoint(to date: Date) -> ChartDataPoint? {
        dataPoints.min(by: {
            abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
        })
    }

    private func selectedAnnotation(for point: ChartDataPoint) -> some View {
        VStack(spacing: 2) {
            Text(GlucoseUnitConverter.displayString(mmolLValue: point.value, in: unit))
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.forGlucoseLevel(point.level))
            Text(point.date.timeString)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var chartAccessibilityLabel: String {
        guard !dataPoints.isEmpty else { return String(localized: "chart.no_trend_data") }
        let values = dataPoints.map(\.value)
        let maxVal = GlucoseUnitConverter.displayString(mmolLValue: values.max() ?? 0, in: unit)
        let minVal = GlucoseUnitConverter.displayString(mmolLValue: values.min() ?? 0, in: unit)
        let avgVal = GlucoseUnitConverter.displayString(mmolLValue: values.reduce(0, +) / Double(values.count), in: unit)
        return String(localized: "chart.trend_summary", defaultValue: "血糖趋势图，共\(dataPoints.count)个数据点，最高\(maxVal)，最低\(minVal)，平均\(avgVal)（\(unit.rawValue)）")
    }
}

#Preview {
    TrendLineChart(
        dataPoints: [
            ChartDataPoint(date: Date.daysAgo(6), value: 5.5, level: .normal),
            ChartDataPoint(date: Date.daysAgo(5), value: 6.8, level: .normal),
            ChartDataPoint(date: Date.daysAgo(4), value: 7.5, level: .high),
            ChartDataPoint(date: Date.daysAgo(3), value: 5.2, level: .normal),
            ChartDataPoint(date: Date.daysAgo(2), value: 8.1, level: .high),
            ChartDataPoint(date: Date.daysAgo(1), value: 6.0, level: .normal),
            ChartDataPoint(date: .now, value: 5.8, level: .normal),
        ],
        targetLow: 3.9,
        targetHigh: 10.0,
        unit: .mmolL,
        selectedPoint: .constant(nil)
    )
    .padding()
}
