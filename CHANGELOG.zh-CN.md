# 更新日志

本文件记录 **TailMesh** 的所有重要变更。

[English](./CHANGELOG.md) · **简体中文**

## v0.7.0 - 2026-12-17

### 新功能
- **纯粹 Apple HIG 原生视觉体系全面重构（iOS 26 / macOS 26 Tahoe）**：回归苹果第一方系统级设计语言与标准系统蓝（`#007AFF` / 深色 `#0A84FF`），严格区分系统交互层（原生 iOS 26 Liquid Glass 标签栏、导航工具栏、全屏拓扑悬浮 HUD、浮层 Toast 与应用锁）与内容展示层（对比度驱动的纯白卡片 `#FFFFFF` 置于 `#F2F2F7` 分组背景之上，深色模式为 `#1C1C1E` 置于 `#000000` OLED 纯黑之上），去除人工描边、冗余装饰与非原生皮肤。
- **提醒事项 / 密码风格 2×2 交互摘要磁贴与联系人风格节点详情**：iOS 节点首页升级为大标题导航（`.large` + `.navigationSubtitle`）、柔和控制面状态栏、2×2 可点击汇总磁贴（在线数 / 一键测速延迟 / 出口节点 / 待核准路由）与内容层实心筛选胶囊；节点详情页采用苹果通讯录 / 查找风格居中设备头像、4 枚独立白底快捷操作磁贴、连接路径图与全屏沉浸展示（隐藏底部 TabBar）。
- **原生化路由拓扑、三段式凭证中心与系统设置**：路由页升级为简洁点阵画布拓扑预览与苹果地图风格全屏 Liquid Glass 缩放 HUD；凭证中心、ACL 策略编辑器、节点图标选择器与设备授权页全面采用原生 `.pickerStyle(.segmented)` 与纯色语义化图标圆徽（`AppleSymbolCircle` / `AppleRowSymbol`）；系统页改为类似 Apple Account 的纯白控制面身份卡、AI 助手入口与分组设置项。

### 优化
- **全端弹窗、欢迎页、菜单栏与小组件统一**：欢迎页采用苹果原生无框白底三特征行布局配底部固定主按钮；macOS 侧边栏与菜单栏弹窗恢复原生半透明质感与简洁交互控件；WidgetKit 小组件全面改用 `.containerBackground(.fill.tertiary, for: .widget)` 与 `.widgetAccentable()`，原生适配浅色、深色、透明与着色主屏幕模式。

## v0.6.0 - 2026-12-17

### 新功能
- **全面重构为 Slack Water 海洋仪表盘视觉系统（`DESIGN.md`）**：以暖纸白画布（`#F4F4F1` / 深色 `#0B1118`）、纯白 18pt 极细描边数据卡片与海洋蓝交互色板（`#2C86E0` / `#1D4FA6`）重新设计全部页面，彻底告别通用系统设置页模板与堆叠彩虹方块图标。
- **节点封面遥测曲线与四分信息条**：iOS 节点首页采用大号中性在线计数、42pt 浅蓝状态圆钮、四分细线遥测条（在线率 / 平均延迟 / 出口节点 / 待审路由）与通栏双色海洋波浪延迟曲线（含单点红芯白环实时标记与 26pt 上浮数据抽屉）。
- **深海蓝控制面实况面板**：系统与用户页顶部、macOS 侧边栏及菜单栏引入标志性深海蓝实况面板（`#0D3B63 → #092C4C`），集中呈现控制面健康状态、在线节点进度条、版本运行时、一键复制服务器地址与 MagicDNS，并搭配 `#EAF1F8` AI 助手横幅卡。

### 优化
- **全端页面与组件深度统一**：同步重构欢迎引导页、节点详情检查器（四键细线快捷栏与紧凑连接路径）、路由中心与海图网格拓扑画布、三段式凭证中心（扁平分段控件与高/低状态三角标记）、HuJSON 策略编辑器、关于页、应用锁、macOS 菜单栏及 WidgetKit 小组件。
- **顶栏对称排版与多语言同步**：iPhone 根页面将服务器切换器移至导航栏居中位置并将 AI 助手置于左侧，彻底消除窄屏下标题挤压与工具栏溢出折叠问题；同步补齐 5 语种本地化词条。

## v0.5.0 - 2026-12-13

### 新功能
- **iOS 26 / macOS 26 Tahoe 精致视觉体系重构**：建立统一的自适应高光描边与同心圆角卡片系统（`TailMeshCard` / `AppleRadius.concentric`），将节点、路由与密钥页筛选条全面升级为 `GlassEffectContainer` 液态玻璃交互胶囊（`GlassFilterRail`），全线支持原生 `.navigationSubtitle` 实时状态副标题。
- **节点仪表盘可用性环形仪表与联系人风格详情页**：iPhone 节点页顶部新增紧凑型控制面健康 Hero 卡片（含在线率环形进度环、实时平均延迟、出口节点与待审路由快捷胶囊及玻璃测速按钮）；节点详情页升级为带状态氛围光晕的头像 Hero、4 键 Liquid Glass 快捷操作栏，以及采用流式标签布局（`FlowTagLayout`）的可点按复制路由与 ACL 标签胶囊。
- **路由中心待批路由行动卡与拓扑画布精修**：存在待核准路由时于路由中心呈现琥珀色一键核准行动卡片；路由拓扑卡片采用同心圆角内嵌画布、柔和双层贝塞尔发光连线、清晰节点胶囊标签与底边距优化，全屏拓扑新增居中氛围景深背景。

### 优化
- **macOS 26 Tahoe 桌面体验与菜单栏精修**：升级主窗口默认尺寸与统一工具栏（`.windowToolbarStyle(.unified)`），侧边栏引入服务器徽章切换器与底部控制面在线率进度条遥测卡；移除各页面厚重 `.bar` 工具条并替换为轻盈的玻璃筛选栏与半透明状态底栏；重构 `MenuBarExtra` 弹窗的搜索胶囊、悬浮卡片与玻璃底栏按钮。
- **凭证保险库、ACL 策略编辑器与系统体验升级**：密钥明文与 `tailscale up` 命令升级为带隐私高斯模糊遮罩的 `CodeSurfaceCard` 与质感二维码框；ACL 差异比对新增行号分隔线；系统页集成控制面环形仪表、Apple Intelligence 风格渐彩 AI 助手图标及多色用户首字母渐变头像；欢迎引导页与隐私遮罩直接展示 TailMesh 原生 `AppLogo` 与轨道玻璃节点。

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
