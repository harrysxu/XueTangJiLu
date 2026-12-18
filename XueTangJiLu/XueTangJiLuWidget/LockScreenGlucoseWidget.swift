//
//  LockScreenGlucoseWidget.swift
//  XueTangJiLuWidget
//
//  Created by XueTangJiLu on 2026/2/14.
//

import WidgetKit
import SwiftUI

/// 锁屏 Widget 显示近 7 天的记录达标率
struct LockScreenGlucoseWidget: Widget {
    let kind: String = "LockScreenGlucoseWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: GlucoseTimelineProvider()) { entry in
            LockScreenGlucoseWidgetView(entry: entry)
        }
        .configurationDisplayName(String(localized: "widget.lockscreen.name"))
        .description(String(localized: "widget.lockscreen.description"))
        .supportedFamilies([.accessoryCircular])
    }
}

struct LockScreenGlucoseWidgetView: View {
    let entry: GlucoseWidgetEntry

    var body: some View {
        Gauge(value: entry.tirValue, in: 0...100) {
            Text("widget.in_range.short")
                .font(.system(.caption2, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        } currentValueLabel: {
            Text("\(Int(entry.tirValue))%")
                .font(.system(.body, design: .rounded, weight: .bold))
        }
        .gaugeStyle(.accessoryCircular)
        .accessibilityLabel(Text("widget.lockscreen.name"))
    }
}

#Preview(as: .accessoryCircular) {
    LockScreenGlucoseWidget()
} timeline: {
    GlucoseWidgetEntry.placeholder
    GlucoseWidgetEntry.empty
}
