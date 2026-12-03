# Daylist（待办）iOS 26 原生版构建与安装指南

本目录包含 **Daylist（待办）** 的纯本地 iOS 26 原生 SwiftUI 工程（基于 **XcodeGen** 描述，无需在 Windows 上本地运行 Xcode）。

## 目录结构

```text
ios/
├── project.yml                  # XcodeGen 工程描述（Daylist / DaylistCore / DaylistWidget / DaylistTests）
├── Shared/                      # 主应用与小组件共享代码
│   ├── Models.swift             # SwiftData 模型（TodoRecord / GroupRecord）与 Snapshot
│   ├── SharedModelContainer.swift # App Group 与沙盒自动降级容器
│   ├── DaylistLogic.swift       # 日期、排序、分组、回收站、克隆、总览统计纯逻辑
│   └── Theme.swift              # 暖米纸感纯色 Design Tokens（与网页版 styles.css 一致）
├── Daylist/                     # 主应用源码与资源
│   ├── Info.plist               # 含 UIDesignRequiresCompatibility（禁用 Liquid Glass，保持纯色）
│   ├── DaylistApp.swift         # 入口与纯色不透明 TabBar/NavBar 配置
│   ├── Assets.xcassets/         # AppIcon（由根目录 icon.svg 几何生成）与启动底色 LaunchBg
│   ├── Data/                    # DaylistStore（本地持久化）与 BackupCodec（JSON v3 互通）
│   ├── Services/                # ReminderManager（纯本地每日通知）
│   └── Views/                   # 总览、单日、分组、回收站及 8 个交互 Sheet
├── DaylistWidget/               # WidgetKit 桌面小组件（小/中号，支持桌面直接勾选）
└── DaylistTests/                # Swift Testing 单元测试（验证与网页版规则一致）
```

## 如何在 Windows 上打包并安装到 iPhone（iOS 26）

### 1. 推送到 GitHub 触发云端构建
将整个仓库提交并推送到 GitHub（`main` 或 `master` 分支）：
- GitHub Actions 会自动使用 `macos-26` Runner 安装 `xcodegen`，生成 `Daylist.xcodeproj`，在 iOS Simulator 上运行全部单元测试，并产出两个 `.ipa` 文件（在 Actions 页面底部的 **Artifacts → `daylist-ios26-ipa`** 下载）：
  - **`Daylist-Core-unsigned.ipa`**：纯主应用包（不含 Widget 扩展与 App Group 权限，最适合免费 Apple ID 侧载工具，不易触发 10 App ID 限制或扩展权限冲突）。
  - **`Daylist-Full-unsigned.ipa`**：完整版（包含 `DaylistWidget` 桌面小组件与 App Group 共享）。

### 2. 在 Windows 上签名并安装到 iPhone
未签名的 `.ipa` 不能直接拖进 iPhone 安装，需使用 Windows 侧载工具用你的 Apple ID 重签名后装机：
- **免费个人 Apple ID**：使用 **Sideloadly**、**AltStore** 或 **SideStore** 导入 `Daylist-Core-unsigned.ipa` 并通过数据线 / Wi-Fi 装入 iPhone（每 7 天需续签一次；建议开启 iPhone「设置 → 隐私与安全性 → 开发者模式」）。
- **付费 Apple 开发者账号（\$99/年）**：可在 Mac 上打开 `xcodegen generate` 生成的 `Daylist.xcodeproj` 直接签名装机 / 上传 TestFlight，或直接在云端配置证书后导出签名包以完整使用 `DaylistWidget` 桌面小组件。

## 从网页版迁移数据到手机版

1. 在原网页版侧栏左下角点击 **「导出」**，生成 `待办备份-YYYY-MM-DD.json`。
2. 将该 JSON 文件发送到 iPhone（如微信/QQ 传输「用其他应用打开 → 存储到文件」或 iCloud 云盘）。
3. 打开 iPhone 上的「待办」App，点击右上角设置图标 → **「从 JSON 备份文件导入恢复」**，选中该文件确认即可完整恢复全部待办、分组、备注与回收站记录。
