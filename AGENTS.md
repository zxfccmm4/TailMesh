# AGENTS.md — TailMesh

本项目为原生 Swift 6 / SwiftUI 的 Headscale 控制面客户端（iOS 26 / iPadOS 26 / macOS 26，Bundle ID `xyz.2020713.headscale`），仓库地址：`https://github.com/zxfccmm4/TailMesh`。

---

## 项目结构

- `project.yml`：XcodeGen 工程定义（版本字段 `MARKETING_VERSION`、`CURRENT_PROJECT_VERSION`）
- `App/Shared/`：主应用代码（节点、路由与拓扑、密钥与凭证、ACL 策略、AI 助手、App Intents、安全锁）
- `App/Resources/`：资源与多语言目录（`Localizable.xcstrings`、`InfoPlist.xcstrings`、`AppShortcuts.xcstrings`）
- `Widgets/TailMeshWidget/`：WidgetKit 小组件及独立 `.xcstrings`
- `Packages/HeadscaleKit/`：核心 Swift Package（多代 API 适配、ICMP 测速、钥匙串保险库、图标包、单元测试与 `.xcstrings`）
- `.github/workflows/release.yml`：GitHub Actions 自动构建、打 Tag 并发布未签名 IPA + macOS DMG 的主流水线
- `scripts/`：CI 与本地共用的构建发布脚本（`build-release.sh`、`extract-release-notes.py`、`publish-release.sh`）

---

## 常用命令

| 目的 | 命令 |
| --- | --- |
| 重新生成 Xcode 工程 | `xcodegen generate` |
| 运行单元测试 | `swift test --package-path Packages/HeadscaleKit` |
| 本地打包未签名 IPA + macOS DMG（可选） | `bash scripts/build-release.sh all` |
| 查看 CI 构建与 Release 状态 | `gh run list --limit 5` / `gh release list --limit 5` |

> 本机若默认 `xcode-select` 指向 CommandLineTools，手动执行 `xcodebuild` / `swift test` 时请显式传入 `DEVELOPER_DIR`（`scripts/build-release.sh` 会自动探测 `/Applications/Xcode*.app`）。

---

## 强制约定：每次代码改动后自动触发 GitHub CI 打包并发布 Release

每次完成代码改动并通过验证后（非纯文档微调时；若用户明确要求仅本地修改除外），**必须自动执行以下完整发布流程**，不得遗漏：

1. **升级版本**：在 `project.yml` 中递增 `MARKETING_VERSION`（修复用 patch，新功能用 minor）并将 `CURRENT_PROJECT_VERSION` 加 1，随后运行 `xcodegen generate` 同步 `TailMesh.xcodeproj` 与 `Info.plist`。
2. **更新双语更新日志**：在 `CHANGELOG.zh-CN.md` 与 `CHANGELOG.md` 顶部写入本次版本的清晰更新内容（按 `新功能 / 修复 / 优化` 分类，不堆砌原始 commit hash）。
3. **本地快速验证**：运行 `swift test --package-path Packages/HeadscaleKit` 确认单元测试通过。
4. **推送至 `main` 由 GitHub Actions 自动打包发布**：
   - 使用 `gh` CLI 当前账号 `zxfccmm4`（不要使用其他账号）提交并推送到 `origin main`（**不要加 `[skip ci]`**）。
   - `.github/workflows/release.yml` 会自动在 GitHub CI（`macos-26-intel`）上完成：
     - 编译未签名 iOS / iPadOS 安装包：`TailMesh-v<version>.ipa`
     - 编译通用架构（arm64 + x86_64）Ad-Hoc 签名 macOS 镜像：`TailMesh-v<version>-macOS.dmg`
     - 生成 `SHA256SUMS.txt`、从 `CHANGELOG*.md` 提取双语更新内容、打 Annotated Tag `v<version>` 并发布 GitHub Release。
   - 推送后使用 `gh run watch` 或 `gh run list` 跟踪 CI 完成并确认 GitHub Release 附件齐全；若 CI 因外部 runner 故障不可用，可回退执行 `bash scripts/publish-release.sh` 在本地完成打包发布。
5. **本地化同步**：任何新增用户可见文案不得硬编码中文，须按业务域英文 Key 同步维护对应目标的 `.xcstrings`（`en`、`zh-Hans`、`zh-Hant`、`ja`、`ko`）。
