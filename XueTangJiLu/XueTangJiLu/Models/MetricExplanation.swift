//
//  MetricExplanation.swift
//  XueTangJiLu
//
//  Created by AI Assistant on 2026/2/19.
//

import Foundation

/// 指标类型枚举
enum MetricType: String, CaseIterable {
    case averageGlucose = "average_glucose"
    case estimatedA1C = "estimated_a1c"
    case timeInRange = "time_in_range"
    case coefficientOfVariation = "coefficient_of_variation"
    case timeAboveRange = "time_above_range"
    case timeBelowRange = "time_below_range"
    case glucoseDistribution = "glucose_distribution"
    case perTagTIR = "per_tag_tir"
    case mealPair = "meal_pair"
    case tagDistribution = "tag_distribution"
    case weeklyComparison = "weekly_comparison"
    case hourlyDistribution = "hourly_distribution"
    case dailyTrend = "daily_trend"
}

/// 指标解释内容结构
struct MetricExplanation {
    let type: MetricType
    let title: String
    let briefDescription: String
    let formula: String?
    let clinicalSignificance: String
    let practicalUse: String
    
    init(
        type: MetricType,
        title: String,
        briefDescription: String,
        formula: String? = nil,
        clinicalSignificance: String,
        practicalUse: String
    ) {
        self.type = type
        self.title = title
        self.briefDescription = briefDescription
        self.formula = formula
        self.clinicalSignificance = clinicalSignificance
        self.practicalUse = practicalUse
    }
}

/// 指标解释内容库
struct MetricExplanationLibrary {
    
    static let explanations: [MetricType: MetricExplanation] = Dictionary(
        uniqueKeysWithValues: MetricType.allCases.map { type in
            func text(_ field: String) -> String {
                NSLocalizedString("metric.\(type.rawValue).\(field)", comment: "")
            }
            return (type, MetricExplanation(
                type: type,
                title: text("title"),
                briefDescription: text("brief"),
                formula: type == .glucoseDistribution ? nil : text("formula"),
                clinicalSignificance: text("meaning"),
                practicalUse: text("use")
            ))
        }
    )

    /// 获取指定指标的解释
    static func explanation(for type: MetricType) -> MetricExplanation? {
        return explanations[type]
    }
    
    /// 获取指定指标的简短说明
    static func briefDescription(for type: MetricType) -> String {
        return explanations[type]?.briefDescription ?? ""
    }
    
}

/// 集中管理的医学参考来源
struct MedicalReferenceLibrary {
    
    struct Reference: Identifiable {
        let id = UUID()
        let title: String
        let detail: String
        let url: String?
    }
    
    static let references: [Reference] = [
        Reference(
            title: String(localized: "reference.title.ada"),
            detail: "American Diabetes Association. Standards of Care in Diabetes—2026. Diabetes Care, 2026;49(Suppl 1).",
            url: "https://professional.diabetes.org/standards-of-care/practice-guidelines-resources"
        ),
        Reference(
            title: String(localized: "reference.title.hypoglycemia"),
            detail: "International Hypoglycaemia Study Group. Joint Position Statement on reporting low glucose concentrations in clinical trials. Diabetes Care, 2017;40(1):155-157.",
            url: "https://doi.org/10.2337/dc16-2215"
        ),
        Reference(
            title: String(localized: "reference.title.tir"),
            detail: "Battelino T, et al. Clinical Targets for Continuous Glucose Monitoring Data Interpretation: Recommendations From the International Consensus on Time in Range. Diabetes Care, 2019;42(8):1593-1603.",
            url: "https://doi.org/10.2337/dci19-0028"
        ),
        Reference(
            title: String(localized: "reference.title.ea1c"),
            detail: "Nathan DM, et al. Translating the A1C assay into estimated average glucose values. Diabetes Care, 2008;31(8):1473-1478.",
            url: "https://doi.org/10.2337/dc08-0545"
        ),
        Reference(
            title: String(localized: "reference.title.cv"),
            detail: "Monnier L, et al. Toward Defining the Threshold Between Low and High Glucose Variability in Diabetes. Diabetes Care, 2017;40(7):832-838.",
            url: "https://doi.org/10.2337/dc16-1769"
        ),
        Reference(
            title: String(localized: "reference.title.cds"),
            detail: "中华医学会糖尿病学分会. 中国糖尿病防治指南(2024版). 中华糖尿病杂志, 2025.",
            url: "https://diab.cma.org.cn/cn/ncontent.aspx?oid=3042"
        ),
        Reference(
            title: String(localized: "reference.title.idf"),
            detail: "International Diabetes Federation. IDF Global Clinical Practice Recommendations for Managing Type 2 Diabetes, 2025. ISBN: 978-2-930229-97-3.",
            url: "https://idf.org/t2d-cpr-2025"
        ),
    ]
}
