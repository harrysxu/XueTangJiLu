# 2026-09-06 发布前验证

验证设备：iPhone 14，iOS 26.6.1。分支：`upgrade/app-v3`。

## 已通过

| 流程 | 结果与证据 |
| --- | --- |
| 真机录入 | 录入并保存 5.6 mmol/L；后续多次重启仍可见。`/tmp/xuetang-device-ui-quick3.xcresult` |
| 专业模式 | 简洁/专业切换、返回、重启后保持专业模式。`/tmp/xuetang-device-settings-premium7.xcresult` 中 `SettingsUITests/testDisplayModeToggle` 通过；该历史 bundle 另一个订阅测试当时失败，现已在下述最终测试中通过。 |
| 高级功能 | 本地 StoreKit 买断购买、立即解锁、重启后保留权益、自定义历史日期、场景达标率、餐前餐后配对、mg/dL 切换、退款后重新锁定。`/tmp/xuetang-device-premium13.xcresult` |
| 取消与待批准购买 | 取消保留购买页；待批准显示提示、不授予权益。与高级功能流程共 2 项真机测试全部通过，结果同上。 |
| 免费历史与统计 | 退款后仍可查看 1268 条历史记录及基础统计，高级图表显示锁定。 |
| 数据库与同步设置回归 | 18 项通过，含真实 SQLite V3 到 V4 迁移及隔离 UserDefaults 的同步设置测试。`/tmp/xuetang-isolated-regression-sep06.xcresult` |
| 日期与图表回归 | 13 个测试、14 次执行通过，含同日/跨日自定义日期完整边界。`/tmp/xuetang-chart-boundaries-sep06.xcresult` |
| Release | 1.6（1）归档、深度签名检查、覆盖安装及启动成功。 |

## 本轮修正

- 专业模式显式保存，避免返回或重启后丢失；修复 UI 测试启动时重复写入引导状态。
- 已验证购买即时更新权益；取消和待批准不会错误关闭购买页；退款及时回收权益。
- 自定义日期包含首尾整天，避免隐藏的时分秒漏算记录。
- 高级统计中的血糖数值、差值及升幅提示跟随单位换算；下降值不再显示 `+-1.0`。
- 磁盘数据库完全无法打开时暂停录入并明确提示，避免内存数据被误认为已持久保存。
- 同步单元测试改用独立 UserDefaults，避免再次清理手机真实同步设置。

## 安装与范围

- 真机验证归档：`/tmp/XueTangJiLu-v3-20260906-final.xcarchive`。后续上传版本见下方发布记录。
- 真机截图：`/tmp/xuetang-premium13-inspect/`，包括两种单位的高级统计和退款后锁定状态。
- 安装采用覆盖方式，未卸载应用、未删除用户数据库；5.6 mmol/L 测试记录保留。
- 单位已恢复为 mmol/L。StoreKit 使用本地测试，无真实扣费，测试交易已退款并清理。
- 当前手机 iCloud 同步为关闭状态。早期未隔离的同步单元测试影响过真实同步偏好；此前设置无法确认，本轮未擅自重新开启。
- 按用户要求跳过多设备 CloudKit 验证。本次不包含 App Store 服务器购买验证。
- 真机验证归档使用 Apple Development 签名；下方另行记录 App Store 分发及上传结果。
- 极端存储失败保护已通过编译检查，未在用户真机上人为破坏数据库来触发此分支。
- `git diff --check` 及三种语言的 strings 文件语法检查通过。

订阅真机测试使用中文界面、已有的近期记录及 2025 年历史场景记录。它是本机人工触发的冒烟验证，运行于空数据库或其他语言环境时需要对应测试数据和选择器。

## 发布进度（2026-09-06 18:32）

- Apple 拒绝原 `1.6 (1)` 上传：已批准构建的 `CFBundleShortVersionString` 为 `1.8`，并且 `1.6` 已关闭新构建提交。商店旧版本页面标为 `1.0`，关联的二进制版本实际为 `1.8 (1)`。此前仅凭本地版本配置判断可上传不充分。
- 主 App 和 Widget 的 Debug/Release 配置现均为 `1.9 (5)`。归档：`/tmp/XueTangJiLu-1_9-5.xcarchive`。
- `1.9 (1)` 先上传成功并关联到新建的商店 `1.9` 草稿。随后发现统计帮助中的旧文案仍有自行调整药物的建议，且混用手动采样比例与连续监测时间指标，已修正 `MetricExplanation.swift`。
- 修正后使用构建 `5`，因为商店还存在 `1.9 (4)`。本次不改统计计算逻辑。Release 归档、主 App/Widget 包内版本核对、深度签名校验及 `git diff --check` 通过；未对本次纯文案修改重新执行完整真机回归。
- `1.9 (5)` 已通过 Xcode Organizer 上传。上传日志在 18:31:57 明确返回 `UPLOAD SUCCEEDED with no errors`，并包含 `cfBundleShortVersionString = 1.9`、`cfBundleVersion = 5`。
- 上传证据：`/var/folders/yg/g1m2509n60z00vz9dy7gycpc0000gn/T/XueTangJiLu_2026-09-06_18-30-33.197.xcdistributionlogs/ContentDelivery.log`。命令行导出曾报 `No Accounts`，但 Xcode 界面的现有账号成功完成上传，无需创建新的 API 密钥。
- 商店 `1.9` 草稿已保存简体中文、繁体中文及英语的描述和更新日志，并更新通用审核备注，移除“每天 5 条、仅 7 天历史”的过期限制说明。
- 年龄问卷填写为无社交媒体、无聊天、无广告，医疗信息为偶尔、包含健康主题。Apple 计算结果为 `13+`，已重新读取确认，覆盖 172 个国家或地区。
- 商店版本 `1.9` 已切换并保存构建 `1.9 (5)`；页面显示构建版本 `5`、版本号 `1.9`，包含 App 图标。
- **已提交审核。** 2026-09-06 22:53，App Store Connect 的审核项目显示 `iOS App 1.9 (5)`，版本状态为“正在等待审核”，并确认“已提交 1 个项目”。Apple 提示审核最多可能需要 48 小时。
- 发布方式保持“立即向所有用户发布更新”，审核通过后将自动发布到 App Store；当前仍需等待 Apple 审核，尚未进入 App Store 可下载状态。
- App Store Connect 首页提示《Apple Developer Program 许可协议》已更新，账户持有人需在 Apple Developer 账户查看并接受；本轮提交流程未弹出协议接受步骤。
