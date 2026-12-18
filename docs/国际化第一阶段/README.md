# 国际化与地区适配

[文档索引](../README.md) · [医学术语与价格核验](三语校对与价格核验.md) · [购买界面](价格预览.html) · [验收证据](../2.0-提审准备/本地验收.md)

## 六种语言

2.0（6）的应用、Widget 和商店资料覆盖以下语言。iOS 依据系统语言偏好或单独指定的 App 语言选择资源，开发语言为英语。2026-12-18 后台显示可供应 175 个国家或地区。供应范围、界面语言与血糖单位分别判断。

| 语言 | iOS 资源 | 桌面短名 | 测试地区 | 建议初值 |
| --- | --- | --- | --- | --- |
| 简体中文 | zh-Hans | 控糖助手 | 中国大陆 CN | mmol/L |
| 繁體中文 | zh-Hant | 控糖幫手 | 台湾 TW | mg/dL |
| English | en | Glucose Log | 美国 US | mg/dL |
| 日本語 | ja | 血糖記録 | 日本 JP | mg/dL |
| Deutsch | de | Blutzucker | 德国 DE | mg/dL |
| Español | es | Glucosa | 西班牙 ES | mg/dL |

### 地区与单位

- 首次引导按[设备地区](../../XueTangJiLu/XueTangJiLu/Models/Enums/GlucoseUnit.swift)建议单位。US、JP、IN、CO、IL、TW、DE、AT、ES、MX 默认 mg/dL，其他地区默认 mmol/L。应按血糖仪实际单位选取，已保存的偏好优先。
- 德语和西班牙语支持小数逗号。血糖与剂量均拒绝混用分隔符。示例页使用独立临时单位，退出即丢弃。
- 资源目录 en、de、es 分别对应 App Store 的 en-US、de-DE、es-ES。其他地区可以使用这些通用语言资源。桌面短名、商店名称和商品名分别维护。

## 技术实现与兼容

| 实施范围 | 位置及影响 |
| --- | --- |
| 六语资源 | [工程](../../XueTangJiLu/XueTangJiLu.xcodeproj/project.pbxproj)、[主应用](../../XueTangJiLu/XueTangJiLu/Resources)、[组件](../../XueTangJiLu/XueTangJiLuWidget/Resources)。每语主表 890 个唯一键，组件 49 个。系统表分别有 4 项及 1 项。已去除旧表重复定义，保留原有 810 个键与解析值，核对占位符、内置场景及备注 |
| 指标和设备文案 | [指标解释库](../../XueTangJiLu/XueTangJiLu/Models/MetricExplanation.swift)按类型和字段读取 64 项翻译。修复首页旁白、同步状态、重启提示、低血糖紧急提示、地区日期和系统价格说明。首次引导在小屏可滚动。开发日志、仅调试可用的诊断及造数工具、原文文献和用户内容保持原文 |
| 录入与存储 | [地区初值](../../XueTangJiLu/XueTangJiLu/Models/Enums/GlucoseUnit.swift)、[小数解析](../../XueTangJiLu/XueTangJiLu/Utilities/DecimalEntry.swift)、[单位换算](../../XueTangJiLu/XueTangJiLu/Utilities/GlucoseUnitConverter.swift)。血糖和剂量输入支持点、逗号，拒绝混合分隔或超精度输入。mg/dL 输入为整数。存储保持 mmol/L，换算系数 18.0182。组件读数、图表点、纵轴和参考带使用一致单位 |
| 用户设置 | [内置标签](../../XueTangJiLu/XueTangJiLu/Models/UserSettings.swift)按 ID 和默认文本匹配当前语言，不在读取时回写。新增的可选字段 usesCustomLabel 只在标签 JSON 内，保留旧数据、手动名称和自定义 ID，无 SwiftData 模型迁移。历史用户若恰好把内置标签手动改为另一语言的同 ID 默认名称，旧存档无标志可区分，显示时可能跟随语言改变 |
| 报告和界面 | [图表](../../XueTangJiLu/XueTangJiLu/Services/ChartSnapshotService.swift)的读数、差值和参考带使用用户单位。餐后升幅严格大于 3.0 mmol/L 时才高亮，避免浮点误差使 8.8 − 5.8 误标。窄屏或辅助字号下，[导出筛选器](../../XueTangJiLu/XueTangJiLu/Views/Export/ExportRecordTypePicker.swift)可切换为菜单 |
| 价格与状态 | [购买页](../../XueTangJiLu/XueTangJiLu/Views/Subscription/PaywallView.swift)直接显示 StoreKit 总价与币种，区分折合月价和整期扣费。[订阅卡片](../../XueTangJiLu/XueTangJiLu/Views/Components/SubscriptionStatusCard.swift)在订阅和买断并存时保留管理入口 |

## 修改和复核

1. 检查主应用与组件的 Localizable.strings 和 InfoPlist.strings。运行 [CheckLocalization.py](tools/CheckLocalization.py) 校验键唯一性、静态引用、格式参数、系统表和指标说明。
2. 对照[商店 JSON](../2.0-提审准备/商店资料/)及[商品 CSV](../2.0-提审准备/商品录入清单.csv)，按 [2.0 验收命令](../2.0-提审准备/本地验收.md)核对展示名、文案长度、商品 ID 与截图。系统购买页文案由 App Store Connect 提供，修改应用资源不会同步该字段。
3. 使用 [TestLocales.py](tools/TestLocales.py) 在指定的测试设备上串行运行六语单测。界面测试覆盖[各地区主流程](../../XueTangJiLu/XueTangJiLuUITests/LocalizationUITests.swift)及[周报和购买边界](../../XueTangJiLu/XueTangJiLuUITests/WeeklyReportUITests.swift)。

日德西已完成文本校对、代码对照和模拟器验证，仍需当地母语者与专业人员复核药物分类、急救提示和法律文案。当前公开法律页仅含简繁中文及英语。
