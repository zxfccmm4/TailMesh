<div align="center">

<img src="./App/Resources/Assets.xcassets/AppLogo.imageset/AppLogo.png" width="104" height="104" alt="TailMesh App Icon" />

# TailMesh

**Native Headscale Control Plane Console for iOS, iPadOS & macOS**

<p>
  <strong>English</strong> &nbsp;·&nbsp; <a href="./README.zh-CN.md">简体中文</a>
</p>

<p>
  <a href="https://github.com/zxfccmm4/TailMesh/releases/latest"><img src="https://img.shields.io/github/v/release/zxfccmm4/TailMesh?style=flat-square&color=007AFF&label=Release" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/Platform-iOS%2026%20%7C%20iPadOS%2026%20%7C%20macOS%2026-1C1C1E?style=flat-square" alt="Platform" />
  <img src="https://img.shields.io/badge/Swift-6.0%20Strict%20Concurrency-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6" />
  <img src="https://img.shields.io/badge/Languages-EN%20%7C%20%E7%AE%80%E4%B8%AD%20%7C%20%E7%B9%81%E4%B8%AD%20%7C%20JA%20%7C%20KO-007AFF?style=flat-square" alt="Languages" />
  <a href="./LICENSE"><img src="https://img.shields.io/badge/License-MIT-34C759?style=flat-square" alt="MIT License" /></a>
</p>

<p>
  <a href="#highlights">Highlights</a> &nbsp;·&nbsp;
  <a href="#platform-coverage">Platform Coverage</a> &nbsp;·&nbsp;
  <a href="#localization">Localization</a> &nbsp;·&nbsp;
  <a href="#install">Install</a> &nbsp;·&nbsp;
  <a href="#build-from-source">Build</a> &nbsp;·&nbsp;
  <a href="./CHANGELOG.md">Changelog</a>
</p>

</div>

---

TailMesh is a native **Swift 6 / SwiftUI** client for self-hosted [Headscale](https://github.com/juanfont/headscale) control planes across **iOS 26, iPadOS 26, and macOS 26**. It brings live node monitoring, interactive route topology, HuJSON ACL policy editing with dry-run validation, an encrypted Apple Keychain credential vault, custom device icon packs, and an approval-gated **AI Network Assistant** into a single Apple-native workspace — communicating directly with your own Headscale instance with zero third-party relays.

## Highlights

- **Multi-Generation Headscale API Auto-Negotiation (`HeadscaleKit`)**
  - Automatically probes `/version`, `/api/v1`, `/api/v2`, and `/api/headscale/v0` to select the optimal capability set.
  - Enriches `v1` deployments (Headscale `0.25–0.30.0-dev`) with `v2` telemetry including OS/distro metadata, Tailscale client versions, update notices, DERP relay latencies, direct endpoints, device approval status, remote client updates, and OAuth 2.0 Clients — and seamlessly switches when servers upgrade to `headscale/v0`.
  - Includes unprivileged Darwin `SOCK_DGRAM` + `IPPROTO_ICMP` concurrent RTT latency probing and offline snapshot caching.
- **Live Route Topology & Node Management**
  - Interactive layered route topology and radial online mesh map with port-anchored cubic Bézier streams, full-screen pinch-zoom/pan, and one-tap route approval.
  - Five linked KPI cards, multi-field search & sorting, macOS multi-column `Table` + Inspector, iOS swipe shortcuts, and 30-second background polling.
  - Full node lifecycle controls: rename, edit ACL tags, configure or disable expiry, approve/revoke subnet & exit routes, and trigger remote Tailscale client updates.
- **ACL Policy Editor & Local Rollback Snapshots**
  - Built-in HuJSON editor with starter templates, mandatory server-side dry-run syntax/semantic validation before publish, red/green line-by-line diff review, and up to 30 automatic local rollback snapshots per server.
- **Keychain Secret Vault & Device Registration**
  - Three-tab Credentials Hub covering **Pre-Auth Keys** (auto-generated `tailscale up` join commands & QR codes), **API Keys**, and **OAuth 2.0 Clients** (`tskey-client-...` with `?baseURL`).
  - Newly created secrets are encrypted in Apple Keychain for later plaintext/QR re-viewing, with prefix-verified manual backfill for keys created externally and automatic linking of the active server's API Key.
  - Smart clipboard parser for `/register/...`, `/auth/...`, CLI commands, and legacy `mkey:` / `nodekey:` identifiers.
- **AI Network Assistant (`AssistantKit`)**
  - Multi-model streaming analysis supporting Apple Intelligence, OpenAI, Claude, Gemini, DeepSeek, and Ollama with live Tailnet context injection.
  - Built-in diagnostic presets (*Network Health Check*, *Latency & DERP Diagnostics*, *Route Topology Analysis*, *ACL Security Audit*) and approval-gated write tools — API keys and credentials are never sent to AI providers.
- **Device Icon Library & External JSON Icon Packs**
  - 41 built-in offline vector device & OS icons with smart name/distro auto-matching, arbitrary SF Symbols with custom tint colors, and sibling-prefix batch assignment (e.g. `egern-*`, `surge-mac-*`).
  - Imports community `tubiao.json` icon packs (compatible with Loon, Quantumult X, Surge, and Egern) via URL, local file, or pasted JSON with memory and disk caching.
- **Deep Apple Ecosystem Integration**
  - **macOS `MenuBarExtra`**: Live node list, latency probe, quick IP / MagicDNS copy, and one-click pending route approval directly from the menu bar.
  - **Biometric App Lock**: Face ID / Touch ID / Optic ID lock with configurable grace period, background privacy blur, and `⌘L` instant lock (protecting the menu bar companion too).
  - **iCloud Keychain Sync**: Optional end-to-end encrypted sync of server profiles and your secret vault across your Apple devices.
  - **WidgetKit (`TailMeshWidgets`)**: Small, Medium, and Large Home Screen widgets plus iOS Lock Screen circular & rectangular widgets with `tailmesh://` deep links.
  - **App Intents & Siri Shortcuts**: 4 built-in shortcuts (*Check Tailnet Status*, *List Online Nodes*, *Create Headscale Auth Key*, *Approve All Pending Routes*).

## Platform Coverage

| Capability | iOS / iPadOS 26 | macOS 26 |
| :--- | :---: | :---: |
| Nodes, KPIs, Routes Center & Interactive Topology | Yes | Yes (Multi-column Table + Inspector) |
| ACL Policy Editor, Dry-Run Validation & Diff History | Yes | Yes |
| Credentials Vault (Pre-Auth, API Keys, OAuth) & QR Codes | Yes | Yes |
| AI Network Assistant (`AssistantKit`) & Floating Trigger | Yes | Yes |
| Built-in Device Icons & `tubiao.json` Icon Packs | Yes | Yes |
| Biometric App Lock, Privacy Blur & iCloud Keychain Sync | Yes | Yes |
| WidgetKit Home & Lock Screen Widgets | Yes (Home + Lock Screen) | Yes (Desktop Widgets) |
| Menu Bar Companion (`MenuBarExtra`) | — | Yes |
| Siri & Shortcuts (`AppIntents`) | Yes | Yes |

## Localization

TailMesh uses modern Xcode String Catalogs (`.xcstrings`) across all targets (`TailMesh`, `TailMeshWidgets`, and `HeadscaleKit`, including `InfoPlist.xcstrings` and `AppShortcuts.xcstrings`) with full translations in 5 languages:

| Language | Locale Code | Coverage |
| :--- | :---: | :--- |
| English (source) | `en` | Full UI, widgets, permissions, Siri phrases & plural rules |
| Simplified Chinese | `zh-Hans` | Full UI, widgets, permissions & Siri phrases |
| Traditional Chinese | `zh-Hant` | Full UI, widgets, permissions & Siri phrases |
| Japanese | `ja` | Full UI, widgets, permissions & Siri phrases |
| Korean | `ko` | Full UI, widgets, permissions & Siri phrases |

## Architecture

```text
TailMesh
├── project.yml                         # XcodeGen specification (iOS 26 + macOS 26)
├── App/
│   ├── Resources/
│   │   ├── Assets.xcassets             # AppIcon, AppLogo, AccentColor
│   │   ├── Localizable.xcstrings       # Main app String Catalog (883 keys × 5 locales)
│   │   ├── InfoPlist.xcstrings         # Face ID & Local Network permission strings
│   │   ├── AppShortcuts.xcstrings      # Localized Siri Shortcuts phrases
│   │   └── TailMesh.entitlements
│   └── Shared/
│       ├── TailMeshApp.swift           # App entry, commands, macOS MenuBarExtra
│       ├── AppStore.swift              # Observable state, polling & mutations
│       ├── Assistant/                  # AssistantKit controller, tools & floating FAB
│       ├── Components/                 # Status indicators, QR code, node icon engine
│       ├── Intents/                    # AppIntents & TailMeshShortcutsProvider
│       ├── Security/                   # BiometricLockManager & privacy overlay
│       └── Views/                      # Nodes, Routes/Topology, Keys, Policy, Auth, System
├── Widgets/
│   └── TailMeshWidget/
│       ├── TailMeshWidget.swift        # Home & Lock Screen WidgetKit extension
│       ├── Localizable.xcstrings       # Widget String Catalog (19 keys × 5 locales)
│       └── InfoPlist.xcstrings         # Localized widget display name
└── Packages/
    └── HeadscaleKit/                   # Standalone Swift 6.2 package
        ├── Sources/HeadscaleKit/
        │   ├── Domain/                 # Models, errors, server profiles, capabilities
        │   ├── Transport/              # HTTPTransport & HeadscaleClient
        │   ├── Adapters/               # v1, v2 enricher & headscale/v0 adapters
        │   ├── Diagnostics/            # ICMP prober, PolicyDiffEngine, AuthInputParser
        │   ├── Storage/                # Keychain, KeySecretVault, NodeIconStore, caches
        │   └── Resources/
        │       └── Localizable.xcstrings # Package String Catalog (117 keys × 5 locales)
        └── Tests/HeadscaleKitTests/    # Swift Testing suite (25 tests / 6 suites)
```

## Install

Download the latest release packages from [GitHub Releases](https://github.com/zxfccmm4/TailMesh/releases/latest):

- **iOS / iPadOS (`TailMesh-v*.ipa`)**: Unsigned sideloadable IPA for TrollStore, AltStore, SideStore, Sideloadly, or Feather.
- **macOS (`TailMesh-v*-macOS.dmg`)**: Universal (Apple Silicon + Intel) ad-hoc signed disk image. On first launch, if Gatekeeper prompts, right-click → **Open** or run `xattr -cr /Applications/TailMesh.app`.

## Build from Source

### Prerequisites

- **macOS** with **Xcode 26+** (Swift 6.0 / iOS 26 & macOS 26 SDKs)
- **[XcodeGen](https://github.com/yonaskolb/XcodeGen)** (`brew install xcodegen`) if you modify `project.yml`

### Commands

```bash
# 1. Regenerate TailMesh.xcodeproj after editing project.yml
xcodegen generate

# 2. Run HeadscaleKit unit tests
swift test --package-path Packages/HeadscaleKit

# 3. Build for macOS (includes TailMeshWidgets)
xcodebuild -project TailMesh.xcodeproj \
  -scheme TailMesh \
  -destination 'generic/platform=macOS' \
  CODE_SIGNING_ALLOWED=NO \
  build

# 4. Build for iOS Simulator (includes TailMeshWidgets)
xcodebuild -project TailMesh.xcodeproj \
  -scheme TailMesh \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

> [!TIP]
> When running on physical devices, select the same **Development Team** for both `TailMesh` and `TailMeshWidgets` in Xcode Signing & Capabilities. To enable cross-device server profile metadata sync (`NSUbiquitousKeyValueStore`), enable **iCloud Key-Value Storage** on the `TailMesh` target.

## Privacy & Security

- **Direct Control-Plane Connections**: All API queries, ACL updates, route changes, and ICMP probes talk directly to your configured Headscale server without third-party relays.
- **Apple Keychain Storage**: Headscale API Keys, saved Pre-Auth Keys, OAuth Client Secrets, and AI provider keys are stored exclusively encrypted in Apple Keychain.
- **Approval-Gated AI Operations**: AI diagnostic chats only share your prompts and live network summaries — never credentials — and state-changing actions require explicit inline approval.
- **Zero Telemetry**: No third-party analytics SDKs, ad trackers, or background telemetry.

## Acknowledgements

- [juanfont/headscale](https://github.com/juanfont/headscale) — Open-source, self-hosted implementation of the Tailscale control server
- [zxfccmm4/AssistantKit](https://github.com/zxfccmm4/AssistantKit) — Native Swift 6 AI assistant engine & SwiftUI workspace
- [Lakr233/MarkdownView](https://github.com/Lakr233/MarkdownView) — High-performance native SwiftUI Markdown rendering

## License

TailMesh is released under the [MIT License](./LICENSE). TailMesh is an independent native client for Headscale and is not affiliated with Tailscale Inc.
