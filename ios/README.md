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
