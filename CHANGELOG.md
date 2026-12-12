# Changelog

All notable changes to **TailMesh** are documented in this file.

**English** · [简体中文](./CHANGELOG.zh-CN.md)

## v0.3.1 - 2026-12-12

### Improvements
- **Upgrade `AssistantKit` to `v0.3.3`**: Adopts streaming hot-path optimizations, O(1) conversation lookup with LRU session caching, debounced write coalescing, and bounded cancellable full-text search.
- **Markdown, Metal FX & Long-Image Export Performance**: Enables `MarkdownView` render caching and decoded image caching, isolates `@Observable` view invalidation boundaries, compiles Metal disintegration pipelines asynchronously off `@MainActor`, and offloads PNG encoding with bounded image capture ceilings.

### Fixes
- **Core Safety & Concurrency Hardening**: Incorporates `AssistantKit v0.3.3` stability fixes including image/audio buffer safety, coalesced MCP handshakes and SSE framing, credential/header precedence fixes, debounced index flushing, and `CADisplayLink` retain-cycle resolution.

## v0.3.0 - 2026-12-12

### Features
- **Full 5-Language Localization (`.xcstrings`)**: Refactored all SwiftUI views, `HeadscaleKit`, `TailMeshWidgets`, `Info.plist` permission descriptions, and Siri `AppShortcuts` phrases into Xcode String Catalogs covering English (`en`), Simplified Chinese (`zh-Hans`), Traditional Chinese (`zh-Hant`), Japanese (`ja`), and Korean (`ko`) with English pluralization rules.
- **Multi-Generation Headscale API Support**: Auto-negotiates `/version`, `/api/v1`, `/api/v2`, and `/api/headscale/v0`, enriching `v1` deployments with `v2` telemetry (OS/distro, Tailscale version, update availability, DERP relay latencies, direct endpoints, device approval, remote client updates, and OAuth 2.0 Clients).
- **Live Interactive Route Topology & Concurrent Latency Probing**: Layered route topology and radial online mesh map with full-screen zoom/pan, one-tap route approval, and unprivileged Darwin `SOCK_DGRAM` + `IPPROTO_ICMP` concurrent RTT probing.
- **HuJSON ACL Policy Editor & Rollback History**: Mandatory server-side dry-run syntax/semantic validation, line-by-line diff confirmation, starter templates, and up to 30 local rollback snapshots per server.
- **Keychain Secret Vault & Credentials Hub**: Manage Pre-Auth Keys (with `tailscale up` join commands and QR codes), API Keys, and OAuth 2.0 Clients with encrypted Apple Keychain re-viewing and manual prefix-verified backfill.
- **AI Network Assistant (`AssistantKit`)**: Multi-model streaming diagnostics (Apple Intelligence, OpenAI, Claude, Gemini, DeepSeek, Ollama) with live Tailnet context, 4 diagnostic presets, and approval-gated write operations.
- **Device Icon Library & JSON Icon Packs**: 41 built-in vector device/OS icons, custom SF Symbols with tinting, sibling-prefix batch apply, and Loon / Quantumult X / Surge / Egern `tubiao.json` pack imports.
- **Apple Ecosystem Integrations**: macOS `MenuBarExtra` companion, Face ID / Touch ID App Lock with background privacy blur, optional iCloud Keychain sync, WidgetKit Home & Lock Screen widgets, and 4 native Siri Shortcuts (`AppIntents`).
- **Automated Release Packaging**: Added `scripts/build-release.sh`, `scripts/publish-release.sh`, and GitHub Actions release workflow to build unsigned sideloadable iOS `.ipa` and Universal macOS `.dmg` packages with SHA-256 checksums.
