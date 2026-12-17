# Changelog

All notable changes to **TailMesh** are documented in this file.

**English** · [简体中文](./CHANGELOG.zh-CN.md)

## v0.7.0 - 2026-12-17

### Features
- **Authentic Apple HIG Visual System Redesign (iOS 26 / macOS 26 Tahoe)**: Rebuilt every view around first-party Apple design principles and authentic System Blue (`#007AFF` / Dark `#0A84FF`), separating system chrome (native iOS 26 Liquid Glass TabBar, toolbars, full-screen topology HUD, floating Toast, and App Lock) from clean contrast-driven content surfaces (`#FFFFFF` cards on `#F2F2F7` grouped canvas in Light Mode; `#1C1C1E` on true `#000000` OLED black in Dark Mode) with zero artificial borders or custom non-Apple skins.
- **Reminders-Style 2×2 Interactive Metric Tiles & Contacts-Style Node Detail**: Upgraded the iOS Nodes overview with Large Titles + native `.navigationSubtitle`, calm control-plane telemetry strip, interactive 2×2 `AppleMetricTile` grid (Online, tap-to-probe Latency, Exit Node, Pending), and solid content-layer filter pills; redesigned `NodeDetailInspector` with a centered device hero, 4 discrete quick-action tiles, clean connection path visualization, and full-screen focus (hiding the TabBar when pushed).
- **Native Routes Topology, Credentials Hub & Settings Hierarchy**: Upgraded Routes with a neutral Freeform-style dot-grid topology card and Apple Maps–style full-screen `GlassEffectContainer` HUD; moved Credentials Hub, Policy Editor, Node Icon Picker, and Auth Registration to native `.pickerStyle(.segmented)` and restrained SF Symbol hierarchy (`AppleSymbolCircle` / `AppleRowSymbol`); redesigned System & Users with an Apple Account–style Control Plane identity card, AI Assistant row, and grouped settings cards.

### Improvements
- **Cohesive Polish Across Onboarding, Modals, macOS Menu Bar & Widgets**: Rebuilt Welcome Onboarding in Apple's frameless plain-background feature list pattern with a pinned full-width primary CTA; restored native grouped `.formStyle(.grouped)` sheets, translucent macOS sidebar & menu bar styling, and adaptive `.containerBackground(.fill.tertiary, for: .widget)` + `.widgetAccentable()` WidgetKit cards across Light, Dark, Clear, and Tinted Home Screen appearances.

## v0.6.0 - 2026-12-17

### Features
- **Complete Slack Water Marine-Instrument UI Redesign (`DESIGN.md`)**: Rebuilt every screen around a warm paper-white canvas (`#F4F4F1` / dark `#0B1118`), crisp pure-white 18pt hairline data cards, and a marine blue palette (`#2C86E0` / `#1D4FA6`), removing generic system-settings styling and rainbow icon tiles.
- **Edge-to-Edge Live Telemetry Curve & 4-Part Strip**: Redesigned the iOS Nodes cover with a bold neutral online counter, 42pt blue-tint status circle, hairline-divided 4-metric strip (uptime, average latency, exit nodes, pending routes), and an edge-to-edge two-tone latency wave with a single white-ringed red live marker tucked beneath an overlapping 26pt data sheet.
- **Signature Deep Navy Control-Plane Conditions Slab**: Introduced the `#0D3B63 → #092C4C` live-conditions slab across System & Users, the macOS sidebar, and the macOS menu bar popover with high-contrast white numerals, `#7CC4F4` line glyphs, one-tap Server URL / MagicDNS copy buttons, and a `#EAF1F8` AI Assistant banner.

### Improvements
- **Unified Craft Across Every Screen & Extension**: Redesigned Welcome Onboarding, Node Detail Inspector (hairline-split 4-action bar and crisp connection path), Routes Center & nautical-grid Topology Canvas, Credentials Hub (paper-track segmented control and directional status triangles), HuJSON Policy Editor, About, App Lock, macOS Menu Bar, and WidgetKit widgets.
- **Balanced iOS Top Bar & Localization Sync**: Centered the server switcher in `.principal` and placed the AI Assistant button in `.topBarLeading` across compact tabs to eliminate title squeezing and toolbar overflow collapse, with synchronized 5-language `.xcstrings` entries.

## v0.5.0 - 2026-12-13

### Features
- **Refined Apple iOS 26 / macOS 26 Tahoe Visual Design System**: Introduced a cohesive layered surface system (`TailMeshCard` with adaptive top-lit specular rims and concentric corner geometry), upgraded filter rails across Nodes, Routes, and Credentials to `GlassEffectContainer`-backed interactive Liquid Glass capsules (`GlassFilterRail`), and added live `.navigationSubtitle` status subtitles across all core screens.
- **Mesh Availability Ring Hero & Contacts-Style Node Inspector**: Upgraded the iOS Nodes overview with a sculptural control-plane hero card featuring a live online-ratio ring gauge, average mesh RTT / exit / pending telemetry chips, and a circular Liquid Glass latency probe control; redesigned `NodeDetailInspector` with an atmospheric status-tinted identity hero, a 4-tile `GlassEffectContainer` quick action bar, and responsive wrapping `FlowTagLayout` pills for approved routes, pending routes, and ACL tags.
- **Actionable Pending-Routes Callout & Elevated Topology Canvas**: Added an amber tinted one-tap Approve All action card in Routes Center whenever pending routes exist; upgraded `RouteTopologyCard` and `FullScreenTopologySheet` with concentric canvas framing, softly glowing cubic Bézier links, crisp capsule-backed node labels, balanced bottom margins, and ambient depth gradients.

### Improvements
- **macOS 26 Tahoe Window, Sidebar & Menu Bar Craft**: Configured unified macOS window chrome and generous default sizing, upgraded the split-view sidebar with a server icon switcher and live availability-bar telemetry card, replaced heavy `.bar` chrome with airy Liquid Glass filter headers and ultra-thin status footers, and refined `MacMenuBarView` with capsule search, hover-bordered node cards, and glass action controls.
- **Credentials Vault, ACL Diff, Onboarding & Widgets Polish**: Upgraded secret and join-command blocks to `CodeSurfaceCard` with smooth blur redaction and framed QR cards, added a gutter divider to the HuJSON diff viewer, introduced deterministic gradient monogram user avatars and an iridescent AI Assistant badge in System Settings, and showcased TailMesh's native `AppLogo` in Onboarding, Privacy Shield, and refreshed Widgets.

## v0.4.0 - 2026-12-12

### Features
- **Full Apple iOS 26 / macOS 26 Native UI Redesign**: Aligned across all screens with WWDC25 Liquid Glass layering, adopting `GlassEffectContainer` for the full-screen topology HUD, `ToolbarSpacer` grouped glass toolbars, `.scrollEdgeEffectStyle(.soft)` scroll transitions, `.buttonStyle(.glassProminent)` primary actions, and `.widgetAccentable()` tinted widget support.
- **Content-First Nodes & Contacts/Find My-Inspired Detail Inspector**: Replaced oversized 2x2 KPI tile walls on iPhone with a single compact control-plane health strip and horizontal filter chip rail so nodes appear immediately above the fold; upgraded iPhone node details to native `NavigationStack` push navigation with a centered identity hero and 4-button quick action bar.
- **Native AI Toolbar & Tab Bottom Accessory**: Moved the iPhone AI Assistant trigger into the native Liquid Glass toolbar and added an automatic `.tabViewBottomAccessory` live status capsule when the assistant is streaming or running background tasks.

### Fixes
- **Eliminated Online Indicator Frame Drops & Jumping Animations**: Removed per-row `LivePulseDot` (`repeatForever`) animations across node lists, route rows, server lists, and macOS menu bar items, preventing cell-reuse transaction leakage, offset drift, and 120Hz scrolling stutter.
- **Removed Idle 30fps `TimelineView` & Per-Frame Scroll Store Writes**: Switched inline route topology previews to zero-CPU static vector rendering (reserving live packet flow for full-screen topology when active), replaced `FlowingLinkBeam` with native linear `ProgressView`, and removed scroll-geometry mutations on `@Observable AppStore`.

### Improvements
- **GPU-Native Status Motion & Reduced Visual Clutter**: Replaced custom pulse loops with a single GPU-accelerated `.symbolEffect(.breathe.plain)` on control-plane status headers, streamlined duplicate filters and excessive pill badges across Routes, Keys Vault, ACL Policy, and System Settings, and reclaimed vertical workspace height for macOS 26 tables.
- **5-Language Localization Sync**: Added complete `en`, `zh-Hans`, `zh-Hant`, `ja`, and `ko` translations for all new UI strings.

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
