<div align="center">

<img src="./App/Resources/Assets.xcassets/AppLogo.imageset/AppLogo.png" width="104" height="104" alt="TailMesh App Icon" />

# TailMesh

**原生 iOS / iPadOS / macOS Headscale 控制面客户端**

<p>
  <a href="./README.md">English</a> &nbsp;·&nbsp; <strong>简体中文</strong>
</p>

<p>
  <a href="https://github.com/zxfccmm4/TailMesh/releases/latest"><img src="https://img.shields.io/github/v/release/zxfccmm4/TailMesh?style=flat-square&color=007AFF&label=Release" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/Platform-iOS%2026%20%7C%20iPadOS%2026%20%7C%20macOS%2026-1C1C1E?style=flat-square" alt="Platform" />
  <img src="https://img.shields.io/badge/Swift-6.0%20Strict%20Concurrency-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6" />
  <img src="https://img.shields.io/badge/Languages-EN%20%7C%20%E7%AE%80%E4%B8%AD%20%7C%20%E7%B9%81%E4%B8%AD%20%7C%20JA%20%7C%20KO-007AFF?style=flat-square" alt="Languages" />
  <a href="./LICENSE"><img src="https://img.shields.io/badge/License-MIT-34C759?style=flat-square" alt="MIT License" /></a>
</p>

<p>
  <a href="#核心特性">核心特性</a> &nbsp;·&nbsp;
  <a href="#平台支持">平台支持</a> &nbsp;·&nbsp;
  <a href="#多语言支持">多语言</a> &nbsp;·&nbsp;
  <a href="#下载安装">下载安装</a> &nbsp;·&nbsp;
  <a href="#源码构建">源码构建</a> &nbsp;·&nbsp;
  <a href="./CHANGELOG.zh-CN.md">更新日志</a>
</p>

</div>

---

TailMesh 是专为自托管 [Headscale](https://github.com/juanfont/headscale) 控制面打造的原生 **Swift 6 / SwiftUI** 管理客户端，覆盖 **iOS 26、iPadOS 26 与 macOS 26**。应用集实时节点监控、交互式路由拓扑、带 Dry-Run 校验的 HuJSON ACL 策略编辑、Apple 钥匙串凭证保险库、自定义设备图标包以及审批门控 **AI 网络助手**于一体——零第三方中转，所有请求直连你自己的 Headscale 实例。

## 核心特性

- **多代 Headscale API 自动探测与融合（`HeadscaleKit`）**
  - 自动探测 `/version`、`/api/v1`、`/api/v2` 与 `/api/headscale/v0` 端点并协商最优能力集。
  - 对 `0.25–0.30.0-dev` 系列实例使用 `v1 + v2` 融合增强（OS/发行版信息、Tailscale 客户端版本、可更新提醒、DERP 中继延迟、直连端点、设备审批状态、远程触发客户端升级、OAuth 2.0 客户端）；服务端升级至 `headscale/v0` 时自动无缝切换。
  - 内置 Darwin 非特权 `SOCK_DGRAM` + `IPPROTO_ICMP` 并发延迟探测与离线快照缓存。
- **实时路由拓扑与节点管理**
  - 交互式分层路由拓扑与星形在线 Mesh 全景图，采用端口锚定三次贝塞尔流光曲线，支持全屏缩放拖拽与一键批准路由。
  - 5 张联动 KPI 卡片、多维度搜索排序、macOS 多列 `Table` + Inspector 详情面板、iOS 滑动快捷操作以及 30 秒自动轮询。
  - 完整节点生命周期管理：重命名、编辑 ACL 标签、设置或禁用过期时间、批准/撤销子网与出口路由、远程触发 Tailscale 客户端更新。
- **HuJSON ACL 策略编辑器与本地回滚快照**
  - 内置标准策略模板，发布前强制执行服务端语法与语义 Dry-Run 校验，提供红/绿逐行 Diff 确认，每个服务器自动保留最多 30 份本地回滚快照。
- **钥匙串凭证保险库与设备注册审批**
  - 三段式凭证中心：**Pre-Auth Keys**（自动生成 `tailscale up` 加入命令与二维码）、**API Keys** 以及 **OAuth 2.0 Clients**（自动生成带 `?baseURL` 的 `tskey-client-...`）。
  - 新建密钥自动加密存入 Apple 钥匙串支持随时回看明文与二维码；支持对外部创建的密钥进行前缀校验补录，并自动关联当前服务器的 API Key。
  - 剪贴板智能解析 `/register/...`、`/auth/...`、CLI 命令以及旧版 `mkey:` / `nodekey:` 标识。
- **AI 网络助手（`AssistantKit`）**
  - 支持 Apple Intelligence、OpenAI、Claude、Gemini、DeepSeek 与 Ollama 多模型流式对话，自动注入实时 Tailnet 上下文。
  - 内置「全网健康巡检」「延迟与 DERP 诊断」「路由拓扑分析」「ACL 安全审计」快捷模板；批准路由等写操作强制弹出审批卡片，绝不向模型发送任何 API Key 或密钥明文。
- **内置设备图标库与外部 JSON 图标包**
  - 内置 41 款离线矢量设备与系统图标并支持名称/发行版智能匹配，支持任意 SF Symbols 自定义着色，以及对同前缀节点（如 `egern-*`、`surge-mac-*`）一键批量应用。
  - 兼容 Loon / Quantumult X / Surge / Egern 标准 `tubiao.json` 图标包，支持远程 URL、本地 JSON 文件与粘贴文本导入，具备内存与磁盘双层缓存。
- **Apple 系统生态深度集成**
  - **macOS `MenuBarExtra`**：菜单栏常驻展示在线节点、延迟测速、一键复制 IP / MagicDNS 以及一键批准待批路由。
  - **生物识别应用锁**：支持 Face ID / Touch ID / Optic ID 应用锁、可配置重锁延迟、切后台隐私模糊遮罩与 `⌘L` 立即锁定（菜单栏同步受保护）。
  - **iCloud 钥匙串同步**：可选端到端加密同步服务器配置与密钥保险库至你的 iPhone、iPad 与 Mac。
  - **WidgetKit 桌面与锁屏小组件（`TailMeshWidgets`）**：提供小/中/大号桌面小组件及 iOS 锁屏圆形/矩形小组件，点击通过 `tailmesh://` 深度链接直达对应页面。
  - **App Intents / Siri 快捷指令**：内置「查询 Tailnet 状态」「列出在线节点」「创建 Headscale 预授权密钥」「一键审批全部待批路由」4 项快捷指令。

## 平台支持

| 功能模块 | iOS / iPadOS 26 | macOS 26 |
| :--- | :---: | :---: |
| 节点列表、KPI、路由中心与交互式拓扑图 | 支持 | 支持（多列 Table + Inspector） |
| ACL 策略编辑、Dry-Run 校验与历史 Diff | 支持 | 支持 |
| 钥匙串凭证中心（Pre-Auth / API Key / OAuth）与二维码 | 支持 | 支持 |
| AI 网络助手（`AssistantKit`）与悬浮入口 | 支持 | 支持 |
| 内置设备图标库与 `tubiao.json` 外部图标包 | 支持 | 支持 |
| 生物识别应用锁、隐私模糊与 iCloud 钥匙串同步 | 支持 | 支持 |
| WidgetKit 小组件 | 支持（主屏 + 锁屏） | 支持（桌面小组件） |
| 菜单栏常驻助手（`MenuBarExtra`） | — | 支持 |
| Siri 与快捷指令（`AppIntents`） | 支持 | 支持 |

## 多语言支持

全项目采用现代 Xcode String Catalogs（`.xcstrings`），按目标拆分维护（`TailMesh`、`TailMeshWidgets`、`HeadscaleKit` 及权限文案 `InfoPlist.xcstrings`、Siri 短语 `AppShortcuts.xcstrings`），完整支持 5 种语言：

| 语言 | 语言代码 | 覆盖范围 |
| :--- | :---: | :--- |
| English（源语言） | `en` | 全部 UI、小组件、权限说明、Siri 短语及复数规则 |
| 简体中文 | `zh-Hans` | 全部 UI、小组件、权限说明与 Siri 短语 |
| 繁體中文 | `zh-Hant` | 全部 UI、小组件、权限说明与 Siri 短语 |
| 日本語 | `ja` | 全部 UI、小组件、权限说明与 Siri 短语 |
| 한국어 | `ko` | 全部 UI、小组件、权限说明与 Siri 短语 |

## 项目架构

```text
TailMesh
├── project.yml                         # XcodeGen 工程描述（iOS 26 + macOS 26）
├── App/
│   ├── Resources/
│   │   ├── Assets.xcassets             # AppIcon、AppLogo、AccentColor
│   │   ├── Localizable.xcstrings       # 主 App 多语言目录（883 词条 × 5 语种）
│   │   ├── InfoPlist.xcstrings         # Face ID 与局域网权限说明
│   │   ├── AppShortcuts.xcstrings      # Siri 快捷指令短语本地化
│   │   └── TailMesh.entitlements
│   └── Shared/
│       ├── TailMeshApp.swift           # 应用入口、菜单命令与 macOS MenuBarExtra
│       ├── AppStore.swift              # 全局状态、轮询与变更操作
│       ├── Assistant/                  # AssistantKit 控制器、诊断工具与悬浮按钮
│       ├── Components/                 # 状态组件、二维码、节点图标引擎
│       ├── Intents/                    # AppIntents 与 TailMeshShortcutsProvider
│       ├── Security/                   # BiometricLockManager 与隐私遮罩
│       └── Views/                      # 节点、路由/拓扑、密钥、策略、认证与系统页面
├── Widgets/
│   └── TailMeshWidget/
│       ├── TailMeshWidget.swift        # 主屏与锁屏 WidgetKit 扩展
│       ├── Localizable.xcstrings       # 小组件多语言目录（19 词条 × 5 语种）
│       └── InfoPlist.xcstrings         # 小组件显示名称本地化
└── Packages/
    └── HeadscaleKit/                   # 独立 Swift 6.2 本地包
        ├── Sources/HeadscaleKit/
        │   ├── Domain/                 # 领域模型、错误类型、服务器配置与能力协商
        │   ├── Transport/              # HTTPTransport 与 HeadscaleClient
        │   ├── Adapters/               # v1、v2 融合增强与 headscale/v0 适配器
        │   ├── Diagnostics/            # ICMP 测速、PolicyDiffEngine、AuthInputParser
        │   ├── Storage/                # Keychain、KeySecretVault、NodeIconStore、缓存
        │   └── Resources/
        │       └── Localizable.xcstrings # 核心包多语言目录（117 词条 × 5 语种）
        └── Tests/HeadscaleKitTests/    # Swift Testing 测试套件（25 项测试 / 6 个套件）
```

## 下载安装

前往 [GitHub Releases](https://github.com/zxfccmm4/TailMesh/releases/latest) 下载最新版本的预编译安装包：

- **iOS / iPadOS（`TailMesh-v*.ipa`）**：未签名侧载安装包，支持 TrollStore、AltStore、SideStore、Sideloadly 或 Feather 签名安装。
- **macOS（`TailMesh-v*-macOS.dmg`）**：通用架构（Apple Silicon + Intel）Ad-Hoc 签名镜像；首次打开如遇 Gatekeeper 提示，请右键选择「打开」或在终端执行 `xattr -cr /Applications/TailMesh.app`。

## 源码构建

### 环境要求

- **macOS** + **Xcode 26+**（Swift 6.0，含 iOS 26 与 macOS 26 SDK）
- 如需修改 `project.yml`，请安装 **[XcodeGen](https://github.com/yonaskolb/XcodeGen)**（`brew install xcodegen`）

### 常用命令

```bash
# 1. 修改 project.yml 后重新生成 TailMesh.xcodeproj
xcodegen generate

# 2. 运行 HeadscaleKit 单元测试
swift test --package-path Packages/HeadscaleKit

# 3. 构建 macOS（含 TailMeshWidgets 扩展）
xcodebuild -project TailMesh.xcodeproj \
  -scheme TailMesh \
  -destination 'generic/platform=macOS' \
  CODE_SIGNING_ALLOWED=NO \
  build

# 4. 构建 iOS 模拟器（含 TailMeshWidgets 扩展）
xcodebuild -project TailMesh.xcodeproj \
  -scheme TailMesh \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

> [!TIP]
> 真机签名运行时，请在 Xcode 的 Signing & Capabilities 中为 `TailMesh` 与 `TailMeshWidgets` 两个 Target 选择同一 **Development Team**；若要启用跨设备服务器元数据同步（`NSUbiquitousKeyValueStore`），可在 `TailMesh` Target 中勾选 **iCloud Key-Value Storage**。

## 隐私与安全

- **直连自托管控制面**：所有节点查询、ACL 变更、路由调整与 ICMP 延迟探测均直接连接你的 Headscale 服务器，不经过任何第三方中转。
- **Apple 钥匙串加密存储**：Headscale API Key、预授权密钥备份、OAuth Secret 与 AI 服务密钥仅加密保存在 Apple 钥匙串中。
- **审批门控 AI 诊断**：AI 对话仅发送你的问题与实时网络摘要，绝不附带任何密钥明文；任何修改控制面状态的操作均需你明确审批。
- **零统计与零追踪**：不含任何第三方分析 SDK、广告追踪器或后台遥测。

## 致谢

- [juanfont/headscale](https://github.com/juanfont/headscale) — 开源自托管 Tailscale 控制服务器
- [zxfccmm4/AssistantKit](https://github.com/zxfccmm4/AssistantKit) — 原生 Swift 6 AI 助手引擎与 SwiftUI 框架
- [Lakr233/MarkdownView](https://github.com/Lakr233/MarkdownView) — 高性能原生 SwiftUI Markdown 渲染组件

## 许可证

本项目基于 [MIT License](./LICENSE) 开源。TailMesh 是面向 Headscale 的独立原生客户端，与 Tailscale Inc. 无官方关联。
