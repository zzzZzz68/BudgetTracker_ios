# 轻记账 (BudgetTracker) - iOS 巨魔版

一款纯本地运行的 iOS 月度预算与日常记账 App（SwiftUI，支持 iOS 15.0+），专为 TrollStore（巨魔）无签名打包安装设计。

## 功能特性
- **月度预算看板**：展示本月剩余额度、今日建议可用额度、进度条与超支预警（绿/黄/红）。
- **单月预算覆盖**：支持设置全局默认月预算，也可针对特定月份单独调整。
- **每日记账**：支持金额、分类、日期时间、备注；支持点击编辑与左滑删除。
- **分类筛选与搜索**：按月切换查看、按天分组汇总、按分类过滤与关键词搜索。
- **统计与导出**：分类支出占比排行，支持一键导出全量 `.csv` 账单。

---

## 如何在 Windows 上打包成 `.ipa`（通过 GitHub Actions）

1. 在 GitHub 上新建一个仓库（例如 `BudgetTracker`），将本目录 `BudgetTracker/` 内的所有文件推送到仓库根目录（确保 `.github/workflows/build-ipa.yml` 位于仓库根目录的 `.github/workflows/` 下）。
2. 推送后，打开 GitHub 仓库的 **Actions** 页面，等待 `Build TrollStore IPA` 工作流运行完成。
3. 在运行完成的页面底部 **Artifacts** 中下载 `BudgetTracker-TrollStore-IPA`。
4. 解压得到 `BudgetTracker.ipa`，发送到 iPhone 并选择**用 TrollStore 安装**即可永久使用。

## 如果你有 Mac（本地打包）

```bash
brew install xcodegen
cd BudgetTracker
xcodegen generate
open BudgetTracker.xcodeproj
```
在 Xcode 中选择 `Any iOS Device (arm64)` -> `Product` -> `Build`，将生成的 `BudgetTracker.app` 放入 `Payload/` 文件夹并压缩为 `.zip`，改后缀为 `.ipa` 后用巨魔安装。
