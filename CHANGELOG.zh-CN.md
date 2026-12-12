# 更新日志

本文件记录 **TailMesh** 的所有重要变更。

[English](./CHANGELOG.md) · **简体中文**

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
