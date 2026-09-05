//
//  UnitPickerView.swift
//  XueTangJiLu
//
//  Created by 徐晓龙 on 2026/2/12.
//

import SwiftUI
import SwiftData

/// 单位选择页面
struct UnitPickerView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var settings: UserSettings

    var body: some View {
        List {
            ForEach(GlucoseUnit.allCases, id: \.self) { unit in
                Button(action: {
                    HapticManager.selection()
                    settings.preferredUnitRawValue = unit.rawValue
                    settings.lastModified = .now
                    try? modelContext.save()
                }) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(unit.rawValue)
                                .font(.body)
                                .foregroundStyle(.primary)

                            Text(unitDescription(unit))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        if settings.preferredUnitRawValue == unit.rawValue {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Color.brandPrimary)
                                .fontWeight(.semibold)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .navigationTitle(String(localized: "unit.title"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func unitDescription(_ unit: GlucoseUnit) -> String {
        switch unit {
        case .mmolL: return String(localized: "unit.mmol_region")
        case .mgdL:  return String(localized: "unit.mgdl_region")
        }
    }
}

#Preview {
    NavigationStack {
        UnitPickerView(settings: UserSettings())
    }
    .modelContainer(for: [UserSettings.self], inMemory: true)
}
