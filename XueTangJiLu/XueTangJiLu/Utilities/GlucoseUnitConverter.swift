//
//  GlucoseUnitConverter.swift
//  XueTangJiLu
//
//  Created by 徐晓龙 on 2026/2/12.
//

import Foundation

/// 血糖单位转换工具
struct GlucoseUnitConverter: Sendable {

    /// mmol/L 转 mg/dL
    nonisolated static func toMgDL(_ mmolL: Double) -> Double {
        mmolL * AppConstants.glucoseConversionFactor
    }

    /// mg/dL 转 mmol/L
    nonisolated static func toMmolL(_ mgdL: Double) -> Double {
        mgdL / AppConstants.glucoseConversionFactor
    }

    /// 智能识别输入值的单位
    /// 规则：mmol/L 通常范围 1.0 - 33.3，mg/dL 通常范围 18 - 600
    /// 如果值 > 35，大概率是 mg/dL
    nonisolated static func detectUnit(for value: Double) -> GlucoseUnit {
        if value > 35.0 {
            return .mgdL
        } else {
            return .mmolL
        }
    }

    /// 将任意输入标准化为 mmol/L（内部统一存储单位）
    nonisolated static func normalize(value: Double, preferredUnit: GlucoseUnit) -> Double {
        switch preferredUnit {
        case .mmolL: return value
        case .mgdL:  return toMmolL(value)
        }
    }

    nonisolated static func displayValue(mmolLValue: Double, in unit: GlucoseUnit) -> Double {
        unit == .mgdL ? toMgDL(mmolLValue) : mmolLValue
    }

    /// Only the presentation uses local decimal separators. Storage stays in mmol/L.
    nonisolated static func displayString(mmolLValue: Double, in unit: GlucoseUnit, locale: Locale = .current) -> String {
        String(format: unit == .mmolL ? "%.1f" : "%.0f", locale: locale, displayValue(mmolLValue: mmolLValue, in: unit))
    }
}
