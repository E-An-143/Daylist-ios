# 待办 · Daylist（iOS 26 原生版）

一个轻量的每日待办 iOS 原生应用（SwiftUI + SwiftData + WidgetKit）：按天安排事项，支持分组、备注、重点标记、批量克隆、超期提醒、月历与统计总览，数据纯本地存储并支持 JSON v3 备份导入/导出。

## 仓库结构

```text
.
├── .github/workflows/ios-build.yml  # GitHub Actions 云端自动测试与打包 .ipa
├── .gitignore                       # Xcode / 构建产物忽略规则
└── ios/                             # XcodeGen 描述的 iOS 26 工程源码
    ├── project.yml                  # 工程配置（Daylist / DaylistCore / DaylistWidget / DaylistTests）
    ├── Shared/                      # 主应用与小组件共享模型、纯逻辑与主题 Tokens
    ├── Daylist/                     # 主应用源码、持久化、本地通知、资源与视图
    ├── DaylistWidget/               # 桌面小组件（小/中号，支持桌面直接勾选）
    ├── DaylistTests/                # Swift Testing 单元测试
    └── README.md                    # 详细构建与侧载安装指南
```

## 云端打包与安装

将仓库推送至 GitHub 的 `main` 或 `master` 分支后，`.github/workflows/ios-build.yml` 会自动在 `macos-26` Runner 上运行单元测试并生成未签名的 `.ipa` 产物（Artifacts 中的 `daylist-ios26-ipa`）：

- `Daylist-Core-unsigned.ipa`：纯主应用包（不含 Widget 扩展与 App Group，适合免费个人 Apple ID 通过 Sideloadly / AltStore / SideStore 侧载）
- `Daylist-Full-unsigned.ipa`：完整版（含 `DaylistWidget` 桌面小组件与 App Group 共享容器）

详细步骤与备份导入说明见 [ios/README.md](ios/README.md)。
