//
//  GlucoseUnit.swift
//  XueTangJiLu
//
//  Created by 徐晓龙 on 2026/2/12.
//

import Foundation

/// 血糖单位
enum GlucoseUnit: String, Codable, CaseIterable {
    case mmolL = "mmol/L"
    case mgdL  = "mg/dL"

    /// Used only for a fresh choice. A saved unit always takes priority.
    static var systemDefault: GlucoseUnit { suggested(for: .current) }

    static func suggested(for locale: Locale) -> GlucoseUnit {
        switch locale.region?.identifier {
        case "US", "JP", "IN", "CO", "IL", "TW", "DE", "AT", "ES", "MX": .mgdL
        default: .mmolL
        }
    }

    /// 显示名称
    var displayName: String {
        rawValue
    }

    /// 输入小数位数限制
    var maxDecimalPlaces: Int {
        switch self {
        case .mmolL: return 1
        case .mgdL:  return 0
        }
    }

    /// 有效输入范围最小值
    var minValue: Double {
        switch self {
        case .mmolL: return 1.0
        case .mgdL:  return 18.0
        }
    }

    /// 有效输入范围最大值
    var maxValue: Double {
        switch self {
        case .mmolL: return 33.3
        case .mgdL:  return 600.0
        }
    }
}
