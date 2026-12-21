# 控糖助手 · XueTangJiLu

iPhone 和 iPad 上的手动血糖日志，包含主应用和 Widget。支持简体中文、繁体中文、英语、日语、德语和西班牙语。最低系统为 iOS 17.0。

**iOS 2.0（6）** 于 2026-12-18 送审。提交时选择手动发布，审核进度以 [App Store Connect](https://appstoreconnect.apple.com/apps/6759715242/distribution/reviewsubmissions) 为准。

## 从这里开始

| 想了解 | 入口 |
| --- | --- |
| 免费与高级功能、报告算法、隐私和存储 | [产品与技术说明](docs/技术架构文档.md) |
| 六种语言、地区单位、医学用语和价格核验 | [国际化](docs/国际化第一阶段/README.md) |
| 商店截图、商品翻译、送审回执和发布前检查 | [2.0 交付索引](docs/2.0-提审准备/README.md) |
| 自动测试、模拟器截图和重跑方法 | [验收记录](docs/2.0-提审准备/本地验收.md) |
| 历史版本和资料位置 | [文档索引](docs/README.md) |
| 用户支持与法律页面 | [支持](https://harrysxu.github.io/show-pages/xuetangjilu/) · [隐私政策](https://harrysxu.github.io/show-pages/xuetangjilu/privacy-policy.html) · [使用条款](https://harrysxu.github.io/show-pages/xuetangjilu/terms-of-service.html) |

## 本地开发

在 Xcode 中打开 [XueTangJiLu.xcodeproj](XueTangJiLu/XueTangJiLu.xcodeproj)，选择 `XueTangJiLu` scheme。仓库中的 [StoreKit 配置](XueTangJiLu/XueTangJiLu/Products.storekit)只供本地测试，正式价格由 StoreKit 返回。

在仓库根目录运行下列命令。第一条核对资源、商品和截图，第二条构建主程序、组件与测试目标。均无需登录 Apple 或启动模拟器。

```sh
python3 docs/2.0-提审准备/tools/CheckRelease.py
xcodebuild build-for-testing -project XueTangJiLu/XueTangJiLu.xcodeproj \
  -scheme XueTangJiLu -configuration Debug -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$PWD/.build/Debug" -jobs 2 -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO
```

## 体验周报

打开「我的 → 血糖周报 → 查看示例周报」。没有个人记录、未授权 Apple 健康或商品加载失败时也能预览。示例只使用一周虚构读数，切换单位不会修改个人设置。记录达标率按读数笔数计算，无法据此推断两次测量之间的血糖变化。应用仅供记录和回顾。
