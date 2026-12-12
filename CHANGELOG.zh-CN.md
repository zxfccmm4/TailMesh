# 更新日志

本文件记录 **TailMesh** 的所有重要变更。

[English](./CHANGELOG.md) · **简体中文**

## v0.4.0 - 2026-12-12

### 新功能
- **Apple iOS 26 / macOS 26 原生美学全量重构**：对齐 WWDC25 Liquid Glass 分层规范，引入 `GlassEffectContainer` 全屏拓扑悬浮玻璃 HUD、`ToolbarSpacer` 顶部工具栏岛屿分组、`.scrollEdgeEffectStyle(.soft)` 边缘柔和渐隐、`.buttonStyle(.glassProminent)` 主操作按钮以及 `.widgetAccentable()` 色调小组件适配。
- **内容优先的节点管理与详情页**：iPhone 节点页精简为顶部紧凑控制面健康条与单排水平筛选胶囊，首屏即可浏览核心节点；点击节点升级为原生 `NavigationStack` Push 导航，节点详情采用类似 Find My / 通讯录的身份 Hero 与 4 键快捷操作栏。
- **原生 AI 助手工具栏与底栏附件入口**：将 iPhone AI 助手收拢至右上角 Liquid Glass 工具栏，仅在后台流式回复或任务运行时于 TabBar 上方自动呈现原生 `.tabViewBottomAccessory` 状态胶囊。

### 修复
- **彻底解决在线动画掉帧与乱跑问题**：移除所有滚动列表与表格行内并发运行的 `LivePulseDot`（`repeatForever`）动画，杜绝 Cell 复用及父级隐式动画事务污染引发的状态点漂移、错位与 120Hz 滚动卡顿。
- **消除 `List` 内 30fps `TimelineView` 与滚动状态写入开销**：将路由页内嵌拓扑卡改为零后台重绘的静态矢量预览（展开全屏拓扑后再按需播放轻盈数据流），用原生线性 `ProgressView` 替换所有 `FlowingLinkBeam`，并移除滚动时每帧写入 `@Observable AppStore` 的悬浮球监听。

### 优化
- **单点 GPU 原生呼吸指示与视觉减噪**：全页仅在控制面健康状态保留单点原生 `.symbolEffect(.breathe.plain)`，精简节点、路由、密钥保险库与系统设置页的重复筛选器、外描边与过多胶囊徽章；macOS 26 桌面端通过紧凑筛选栏与可折叠拓扑为表格释放更多工作区高度。
- **5 语种多语言同步**：同步补齐新增界面的英语、简体中文、繁体中文、日语与韩语词条。

## v0.3.1 - 2026-12-12

### 优化
- **升级 AI 助手依赖 `AssistantKit` 至 `v0.3.3`**：引入核心流式引擎、O(1) 会话索引与 LRU 会话缓存、磁盘防抖写入合并及并发全文检索等全链路性能优化。
- **Markdown 渲染、Metal 消散动效与长图导出优化**：启用流式 Markdown 渲染缓存与解码图像缓存，隔离 `@Observable` 视图刷新边界，改为后台异步编译 Metal 管线与后台 PNG 编码，并限制长图导出分辨率上限以降低内存占用。

### 修复
- **底层并发竞态与稳定性加固**：同步 `AssistantKit v0.3.3` 的核心安全修复，涵盖图像与音频处理边界安全、MCP 握手合并与 SSE 帧解析、凭证头优先级修正、防抖索引刷盘以及 `CADisplayLink` 循环引用修复。

## v0.3.0 - 2026-12-12

### 新功能
- **全量 5 语种多语言适配（`.xcstrings`）**：将主 App、`HeadscaleKit`、`TailMeshWidgets`、`Info.plist` 权限文案及 Siri 快捷指令短语全面重构为现代 Xcode String Catalogs，完整支持英语（`en`）、简体中文（`zh-Hans`）、繁体中文（`zh-Hant`）、日语（`ja`）与韩语（`ko`），并内置英文复数规则。
- **多代 Headscale API 自动探测与融合**：自动协商 `/version`、`/api/v1`、`/api/v2` 与 `/api/headscale/v0`，在 `v1` 实例上融合 `v2` 增强遥测（系统发行版、Tailscale 客户端版本、可更新提醒、DERP 中继延迟、直连端点、设备审批、远程客户端更新与 OAuth 2.0 客户端）。
- **实时交互路由拓扑与并发 ICMP 测速**：支持分层路由拓扑与星形在线 Mesh 全景图、全屏缩放拖拽、一键审批待批路由以及非特权 Darwin `SOCK_DGRAM` + `IPPROTO_ICMP` 并发 RTT 探测。
- **HuJSON ACL 策略编辑器与本地回滚快照**：发布前强制服务端 Dry-Run 校验、红/绿逐行 Diff 对比、一键插入标准模板，每个服务器自动保留最多 30 份本地回滚快照。
- **钥匙串凭证保险库与三段式凭证中心**：统一管理 Pre-Auth Keys（含 `tailscale up` 命令与二维码）、API Keys 与 OAuth 2.0 Clients，支持 Apple 钥匙串加密回看与前缀校验补录。
- **AI 网络助手（`AssistantKit`）**：支持 Apple Intelligence、OpenAI、Claude、Gemini、DeepSeek、Ollama 多模型流式诊断，注入实时 Tailnet 上下文，内置 4 套巡检模板并对写操作强制审批门控。
- **内置设备图标库与外部 JSON 图标包**：内置 41 款离线矢量设备/系统图标、自定义 SF Symbols 着色、同前缀批量应用以及兼容 Loon / Quantumult X / Surge / Egern 的 `tubiao.json` 图标包导入。
- **Apple 生态深度集成**：支持 macOS 菜单栏常驻助手（`MenuBarExtra`）、Face ID / Touch ID 应用锁与后台隐私模糊、可选 iCloud 钥匙串同步、主屏与锁屏小组件（`TailMeshWidgets`）以及 4 项原生 Siri 快捷指令。
- **自动化构建与 Release 发布流程**：新增本地一键脚本（`scripts/build-release.sh`、`scripts/publish-release.sh`）与 GitHub Actions 流水线，自动构建未签名 iOS `.ipa`、通用架构 macOS `.dmg` 与 SHA-256 校验文件并发布 GitHub Release。
