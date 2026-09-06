# UI/UX 优化记录（2026-09-06）

本轮采用渐进式优化，保留现有导航、数据模型和用户记录。

- 首页把血糖、用药、饮食三个高频入口置于统计摘要之前，空状态首屏也能直接开始记录。
- 录入页增加底部固定保存按钮，保留顶部保存入口；按钮随输入状态禁用，适合单手操作。
- 统计页在简化模式隐藏 eA1C、CV 和深入分析标题，专业模式显示完整分析内容。
- 趋势图的目标区间、纵轴范围和无障碍摘要统一跟随 mmol/L / mg/dL 单位换算。
- 统计页餐前餐后配对、场景分布和时段分布的数值统一跟随单位显示。

验证：模拟器编译通过；`ChartViewModelTests` 13 个测试、14 次执行通过。iPhone 14 真机 4/4 通过：`RecordFlowUITests/testQuickRecordFlow`、`SettingsUITests/testDisplayModeToggle`、`SubscriptionUITests/testCancelledAndPendingPurchaseStayOnPaywall`、`SubscriptionUITests/testPurchaseStatisticsAndRefund`（结果：`/tmp/xuetang-final-device-ui3.xcresult`）。三种语言 strings 语法检查和 `git diff --check` 通过。UI 优化后的 Release 归档为 `/tmp/XueTangJiLu-v3-ui-refresh2.xcarchive`，已深度签名校验并覆盖安装到 iPhone 14，安装后启动成功。

后续可单独评估购买页压缩、设置入口合并以及动态字体下的细节排版，不与本轮功能修复混合发布。
