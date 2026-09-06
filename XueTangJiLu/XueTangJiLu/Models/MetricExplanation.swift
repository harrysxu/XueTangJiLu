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
    
    static let explanations: [MetricType: MetricExplanation] = [
        .averageGlucose: MetricExplanation(
            type: .averageGlucose,
            title: "平均血糖",
            briefDescription: "所有记录的算术平均值",
            formula: "平均血糖 = 所有血糖记录之和 ÷ 记录总数",
            clinicalSignificance: "描述选定时间段内已记录数值的平均水平。记录时间和次数会影响结果，不能代表未测量时段的血糖。",
            practicalUse: "帮助回顾记录趋势，可结合测量场景与医生沟通，不能单独用于判断治疗效果。"
        ),
        
        .estimatedA1C: MetricExplanation(
            type: .estimatedA1C,
            title: "估算糖化 (eA1C)",
            briefDescription: "根据平均血糖估算的糖化血红蛋白值，仅供参考",
            formula: "eA1C (%) = (平均血糖 × 18.0182 + 46.7) ÷ 28.7",
            clinicalSignificance: "此数值由已记录血糖的平均值按公式换算，并非实验室检测结果。手动测量的次数、时段和覆盖范围可能造成明显偏差，不能替代糖化血红蛋白检测，也不等同于基于连续血糖监测的 GMI。",
            practicalUse: "仅用于了解公式换算结果。就医时应提供原始记录，由医生结合实验室检查评估；不要据此自行调整药物或治疗方案。"
        ),
        
        .timeInRange: MetricExplanation(
            type: .timeInRange,
            title: "记录达标率",
            briefDescription: "血糖值落在目标范围内的记录占比",
            formula: "达标率 (%) = (达标记录数 ÷ 总记录数) × 100%",
            clinicalSignificance: "本应用统计已记录数值中落在目标范围内的比例，未按时间加权，因此不等同于连续血糖监测的 Time in Range（TIR）。",
            practicalUse: "帮助回顾已记录数值的分布。目标范围应与医生确认，不应据此自行调整治疗方案。"
        ),
        
        .coefficientOfVariation: MetricExplanation(
            type: .coefficientOfVariation,
            title: "波动系数 (CV%)",
            briefDescription: "数值越小，血糖越稳定",
            formula: "CV% = (标准差 ÷ 平均值) × 100%",
            clinicalSignificance: "描述已记录数值的相对离散程度。手动采样不连续，结果会受测量时段和次数影响，不能单独用于评估疾病或并发症风险。",
            practicalUse: "帮助整理波动较明显的记录和相关场景，供与医生沟通时参考。"
        ),
        
        .timeAboveRange: MetricExplanation(
            type: .timeAboveRange,
            title: "高于范围的记录比例",
            briefDescription: "血糖值高于目标范围的记录占比",
            formula: "高于范围比例 (%) = (高于目标范围的记录数 ÷ 总记录数) × 100%",
            clinicalSignificance: "表示已有记录中高于目标范围的占比，不能反映未测量时段或连续血糖监测的高于范围时间（TAR）。",
            practicalUse: "帮助回顾高于范围的记录及测量场景，向医生提供更完整的记录信息。"
        ),
        
        .timeBelowRange: MetricExplanation(
            type: .timeBelowRange,
            title: "低于范围的记录比例",
            briefDescription: "血糖值低于目标范围的记录占比",
            formula: "低于范围比例 (%) = (低于目标范围的记录数 ÷ 总记录数) × 100%",
            clinicalSignificance: "表示已有记录中低于目标范围的占比，不能反映未测量时段或连续血糖监测的低于范围时间（TBR）。",
            practicalUse: "帮助整理低于范围的记录，供医生评估。不要据此自行调整用药；如有严重不适，应及时寻求医疗帮助。"
        ),
        
        .glucoseDistribution: MetricExplanation(
            type: .glucoseDistribution,
            title: "血糖分布",
            briefDescription: "直观展示血糖在不同范围的分布情况",
            formula: nil,
            clinicalSignificance: "展示已记录数值低于、处于或高于目标范围的分布，不能代替连续监测或医疗评估。",
            practicalUse: "帮助回顾记录构成，并与医生讨论需要关注的时段。请勿根据图表自行增减药物。"
        ),
        
        .perTagTIR: MetricExplanation(
            type: .perTagTIR,
            title: "各场景达标率",
            briefDescription: "每个场景按其独立阈值计算达标率",
            formula: "各场景独立计算：(该场景达标记录数 ÷ 该场景总记录数) × 100%",
            clinicalSignificance: "不同场景（餐前、餐后等）有不同的血糖目标范围。分场景评估可以发现特定时段的管理问题。",
            practicalUse: "帮助比较不同场景的已有记录，结合饮食、活动和测量时间整理就医沟通材料。目标范围应与医生确认。"
        ),
        
        .mealPair: MetricExplanation(
            type: .mealPair,
            title: "餐前餐后配对",
            briefDescription: "基于时间自动配对的血糖升幅分析",
            formula: "升幅 = 餐后血糖 - 餐前血糖\n\n配对规则（完全基于时间）：\n• 同一天内\n• 餐后时间晚于餐前\n• 时间间隔 ≤ 4小时\n• 选择时间最接近的餐前记录\n\n注意：配对不考虑标签名称语义，仅依据阈值分组（餐前/餐后）和时间关系。例如「下午吃饭前」和「下午喝茶后」若符合上述规则也会配对。",
            clinicalSignificance: "展示按时间规则配对的两次记录之间的差值。差值可能受到测量间隔、饮食、活动和用药等多种因素影响，不能确定因果关系。",
            practicalUse: "帮助整理餐前餐后记录。请核对自动配对是否对应同一餐，并由医生结合实际情况解读；不要据此自行调整用药。"
        ),
        
        .tagDistribution: MetricExplanation(
            type: .tagDistribution,
            title: "各场景血糖分布",
            briefDescription: "箱线图直观展示各场景的血糖分布特征",
            formula: "• 粗线：典型值（中位数，50%分位）\n• 盒子：日常范围（四分位距，包含中间50%的数据）\n• 细线：极值（最高和最低记录）\n• 浅绿区域：该场景的目标范围",
            clinicalSignificance: "箱线图可同时展示血糖的集中趋势、离散程度和极值。粗线位置反映典型水平，盒子宽度反映稳定性，细线显示波动幅度。",
            practicalUse: "快速识别需要重点关注的场景：典型值偏离目标说明该场景控制不佳；盒子较宽说明血糖不稳定；极值偏离严重提示有异常波动。"
        ),
        
        .weeklyComparison: MetricExplanation(
            type: .weeklyComparison,
            title: "周对比",
            briefDescription: "对比本周与上周的血糖变化趋势",
            formula: "分别计算本周和上周的平均血糖、达标率",
            clinicalSignificance: "比较两周已有记录的统计差异。两周测量次数或时段不同可能影响可比性，差异不直接代表治疗效果。",
            practicalUse: "帮助回顾每周记录趋势和测量场景，为与医生沟通提供参考。"
        ),
        
        .hourlyDistribution: MetricExplanation(
            type: .hourlyDistribution,
            title: "时段分布",
            briefDescription: "24小时热力图展示该场景在不同时段的血糖表现",
            formula: "按小时统计：每小时的平均血糖和记录次数",
            clinicalSignificance: "展示各小时已有记录的统计特征。没有记录的时段无法评估，也不能由此预测风险。",
            practicalUse: "帮助整理不同时段的测量记录，结合实际情况与医生讨论。"
        ),
        
        .dailyTrend: MetricExplanation(
            type: .dailyTrend,
            title: "日期趋势",
            briefDescription: "逐日统计该场景的血糖变化",
            formula: "每日统计：平均值、最高最低值、记录次数、达标率",
            clinicalSignificance: "描述该场景已有记录随日期的变化。测量次数和时间不同会影响每日统计的可比性。",
            practicalUse: "帮助回顾每日记录，结合饮食和活动备注整理信息，供个人回顾和就医沟通使用。"
        )
    ]
    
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
