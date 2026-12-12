import SwiftUI
import HeadscaleKit
#if os(iOS)
import UIKit
#endif

// MARK: - TailMesh About Screen (Modeled on TamioMobile Apple HIG AboutView)

struct TailMeshAboutView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var loveCount = 0
    @State private var showingWhatsNew = false
    @State private var copiedDiagnostics = false

    private var shortVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.3.0"
    }

    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "3"
    }

    private var diagnosticsString: String {
        let ver = (buildNumber == shortVersion || buildNumber.isEmpty) ? shortVersion : "\(shortVersion) (\(buildNumber))"
        #if os(iOS)
        let device = UIDevice.current
        let platform = "\(device.systemName) \(device.systemVersion) (\(device.model))"
        #else
        let osVer = ProcessInfo.processInfo.operatingSystemVersionString
        let platform = "macOS \(osVer)"
        #endif
        var parts = ["TailMesh \(ver)", platform]
        if let hsVer = store.overview?.version?.displayVersion {
            parts.append("Headscale \(hsVer) (\(store.capabilities.preferredPrimaryAPI))")
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        Group {
            #if os(iOS)
            List {
                aboutSections
            }
            .listStyle(.insetGrouped)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .tabBar)
            #else
            Form {
                aboutSections
            }
            .formStyle(.grouped)
            #endif
        }
        .navigationTitle("about.title")
        .sheet(isPresented: $showingWhatsNew) {
            TailMeshWhatsNewSheet(version: shortVersion)
        }
    }

    @ViewBuilder
    private var aboutSections: some View {
        // 1. Interactive App Emblem Header
        Section {
            TailMeshAboutHeaderView(
                shortVersion: shortVersion,
                buildNumber: buildNumber,
                diagnosticsString: diagnosticsString,
                onCopy: { text, label in
                    store.copyToClipboard(text, label: label)
                }
            )
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 4, trailing: 16))

        // 2. Overview
        Section("about.section.overview") {
            VStack(alignment: .leading, spacing: 8) {
                Text("about.overview.primary")
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                Text("about.overview.secondary")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 2)
        }

        // 3. Release & Diagnostics
        Section("about.section.release_diagnostics") {
            Button {
                AppleHaptics.light()
                showingWhatsNew = true
            } label: {
                HStack(spacing: 12) {
                    SettingsIconBadge(systemImage: "sparkles", tint: .indigo, size: 30)
                        .accessibilityHidden(true)

                    Text("about.whats_new")
                        .font(.body)
                        .foregroundStyle(.primary)

                    Spacer(minLength: 8)

                    Text("v\(shortVersion)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.accentColor.opacity(0.12), in: Capsule())

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.vertical, 1)
            }
            .buttonStyle(.plain)

            Button {
                AppleHaptics.light()
                store.copyToClipboard(diagnosticsString, label: String(localized: "about.label.diagnostics", defaultValue: "System Diagnostics"))
                withAnimation(reduceMotion ? nil : AppleMotion.snappy) {
                    copiedDiagnostics = true
                }
            } label: {
                HStack(spacing: 12) {
                    SettingsIconBadge(
                        systemImage: copiedDiagnostics ? "checkmark.circle.fill" : "cpu.fill",
                        tint: copiedDiagnostics ? .green : .teal,
                        size: 30
                    )
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("about.copy_diagnostics")
                            .font(.body)
                            .foregroundStyle(.primary)
                        Text(diagnosticsString)
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 8)

                    if copiedDiagnostics {
                        Text("common.copied")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.green)
                    } else {
                        Image(systemName: "doc.on.doc")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.vertical, 1)
            }
            .buttonStyle(.plain)
            .task(id: copiedDiagnostics) {
                guard copiedDiagnostics else { return }
                try? await Task.sleep(for: .seconds(1.6))
                guard !Task.isCancelled else { return }
                withAnimation(reduceMotion ? nil : AppleMotion.snappy) {
                    copiedDiagnostics = false
                }
            }
        }

        // 4. Core Capabilities
        Section("about.section.capabilities") {
            ForEach(TailMeshCapability.all) { capability in
                NavigationLink {
                    TailMeshCapabilityDetailView(capability: capability)
                } label: {
                    HStack(spacing: 12) {
                        SettingsIconBadge(systemImage: capability.systemImage, tint: capability.tint, size: 30)
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(capability.title)
                                .font(.body)
                                .foregroundStyle(.primary)
                            Text(capability.subtitle)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                    .padding(.vertical, 1)
                }
            }
        }

        // 5. Special Thanks & Open Source
        Section("about.section.acknowledgements") {
            ForEach(TailMeshLinkItem.acknowledgements) { link in
                TailMeshAboutLinkRow(link: link)
            }
        }

        // 6. Legal & Privacy
        Section {
            NavigationLink {
                TailMeshPrivacyPolicyView()
            } label: {
                HStack(spacing: 12) {
                    SettingsIconBadge(systemImage: "hand.raised.fill", tint: .blue, size: 30)
                        .accessibilityHidden(true)
                    Text("about.privacy_policy")
                        .font(.body)
                        .foregroundStyle(.primary)
                }
                .padding(.vertical, 1)
            }

            NavigationLink {
                TailMeshLicenseView()
            } label: {
                HStack(spacing: 12) {
                    SettingsIconBadge(systemImage: "doc.text.fill", tint: .indigo, size: 30)
                        .accessibilityHidden(true)
                    Text("about.license_mit")
                        .font(.body)
                        .foregroundStyle(.primary)
                }
                .padding(.vertical, 1)
            }
        } header: {
            Text("about.section.legal_privacy")
        } footer: {
            Text("about.legal_footer")
        }

        // 7. Interactive Made-With-Love Footer
        Section {
            VStack(spacing: 6) {
                Button {
                    AppleHaptics.success()
                    loveCount += 1
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "heart.fill")
                            .foregroundStyle(.red)
                            .symbolEffect(.bounce, value: reduceMotion ? 0 : loveCount)
                        Text("Made with love for Headscale & Apple")
                            .foregroundStyle(.secondary)
                    }
                    .font(.footnote)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)

                Text("© 2026 TailMesh · xyz.2020713.headscale")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity)
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 10, trailing: 16))
    }
}

// MARK: - Interactive Header View

private struct TailMeshAboutHeaderView: View {
    let shortVersion: String
    let buildNumber: String
    let diagnosticsString: String
    let onCopy: (String, String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric private var logoSize: CGFloat = 84

    @State private var iconTapCount = 0
    @State private var iconWiggling = false
    @State private var copyTrigger = 0
    @State private var copiedVersion = false

    private var formattedVersion: String {
        let base = (buildNumber == shortVersion || buildNumber.isEmpty) ? shortVersion : "\(shortVersion) (\(buildNumber))"
        #if DEBUG
        return "\(base) · Debug"
        #else
        return base
        #endif
    }

    private var highlights: [(label: String, tint: Color)] {
        [
            ("API v1/v2/v0", .blue),
            (String(localized: "about.highlight.topology", defaultValue: "Route Topology"), .teal),
            (String(localized: "about.highlight.ai", defaultValue: "AI Analysis"), .purple),
            (String(localized: "about.highlight.keychain_sync", defaultValue: "Keychain Sync"), .green)
        ]
    }

    var body: some View {
        let clampedLogo = min(logoSize, 108)
        let cornerRadius = clampedLogo * 0.225

        VStack(spacing: 8) {
            Button {
                AppleHaptics.light()
                iconTapCount += 1
                guard !reduceMotion else { return }
                withAnimation(.spring(duration: 0.22, bounce: 0.5)) {
                    iconWiggling = true
                }
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color.pink.opacity(colorScheme == .dark ? 0.22 : 0.10),
                                    Color.clear
                                ],
                                center: .center,
                                startRadius: clampedLogo * 0.15,
                                endRadius: clampedLogo * 0.68
                            )
                        )
                        .frame(width: clampedLogo * 1.38, height: clampedLogo * 1.38)

                    Image("AppLogo")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()
                        .frame(width: clampedLogo, height: clampedLogo)
                        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .strokeBorder(.primary.opacity(colorScheme == .dark ? 0.16 : 0.10), lineWidth: 0.6)
                        }
                        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.22), radius: 14, y: 6)
                        .rotationEffect(.degrees(iconWiggling && !reduceMotion ? 8 : 0))
                        .scaleEffect(iconWiggling && !reduceMotion ? 1.05 : 1.0)
                }
            }
            .buttonStyle(.plain)
            .task(id: iconTapCount) {
                guard iconTapCount > 0, !reduceMotion else { return }
                try? await Task.sleep(for: .milliseconds(220))
                guard !Task.isCancelled else { return }
                withAnimation(.spring(duration: 0.45, bounce: 0.55)) {
                    iconWiggling = false
                }
            }

            VStack(spacing: 4) {
                Text("TailMesh")
                    .font(.title2.bold())
                    .foregroundStyle(.primary)

                Text("about.header.subtitle")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Button {
                copyVersion()
            } label: {
                HStack(spacing: 6) {
                    Text(String(localized: "about.header.version", defaultValue: "Version \(formattedVersion)"))
                        .font(.footnote.weight(.medium).monospacedDigit())
                        .foregroundStyle(.secondary)

                    Image(systemName: copiedVersion ? "checkmark.circle.fill" : "doc.on.doc")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(copiedVersion ? Color.green : Color.secondary)
                        .contentTransition(.symbolEffect(.replace))

                    if copiedVersion {
                        Text("common.copied")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.green)
                    }
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 6)
                .background(AppleSurface.cardBackground, in: Capsule())
                .overlay(
                    Capsule().strokeBorder(
                        copiedVersion ? Color.green.opacity(0.45) : Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08),
                        lineWidth: 0.6
                    )
                )
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button { copyVersion() } label: {
                    Label("about.action.copy_version", systemImage: "doc.on.doc")
                }
                Button {
                    onCopy(diagnosticsString, String(localized: "about.label.diagnostics", defaultValue: "System Diagnostics"))
                    copyTrigger += 1
                    withAnimation(reduceMotion ? nil : AppleMotion.snappy) { copiedVersion = true }
                } label: {
                    Label("about.action.copy_full_diagnostics", systemImage: "cpu")
                }
            }
            .padding(.top, 2)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(highlights, id: \.label) { item in
                        HStack(spacing: 4) {
                            Circle()
                                .fill(item.tint)
                                .frame(width: 5, height: 5)
                            Text(item.label)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(AppleSurface.cardBackground, in: Capsule())
                        .overlay(
                            Capsule().strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.06), lineWidth: 0.5)
                        )
                    }
                }
                .padding(.horizontal, 4)
            }
            .padding(.top, 4)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .task(id: copyTrigger) {
            guard copyTrigger > 0 else { return }
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : AppleMotion.snappy) {
                copiedVersion = false
            }
        }
    }

    private func copyVersion() {
        AppleHaptics.light()
        onCopy("TailMesh \(formattedVersion)", String(localized: "about.label.version", defaultValue: "Version"))
        copyTrigger += 1
        withAnimation(reduceMotion ? nil : AppleMotion.snappy) {
            copiedVersion = true
        }
    }
}

// MARK: - Core Capabilities & Detail View

private struct TailMeshCapability: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let detail: String
    let highlights: [String]
    let systemImage: String
    let tint: Color

    static var all: [TailMeshCapability] {
        [
            TailMeshCapability(
                id: "topology",
                title: String(localized: "about.cap.topology.title", defaultValue: "Live Route Topology & Node Monitoring"),
                subtitle: String(localized: "about.cap.topology.subtitle", defaultValue: "Layered route topology, radial mesh map, and concurrent ICMP latency probing"),
                detail: String(localized: "about.cap.topology.detail", defaultValue: "Visualizes peers, control plane, gateways, and exit/subnet routes with port-anchored cubic Bézier streams, supporting full-screen zoom/pan, one-tap route approval, and concurrent latency probing."),
                highlights: [
                    String(localized: "about.cap.topology.h1", defaultValue: "Automatically adapts to Headscale API v1, v2, and headscale/v0"),
                    String(localized: "about.cap.topology.h2", defaultValue: "Supports node renaming, ACL tags, expiry control, and remote Tailscale client updates")
                ],
                systemImage: "point.3.connected.trianglepath.dotted",
                tint: .teal
            ),
            TailMeshCapability(
                id: "assistant",
                title: String(localized: "about.cap.assistant.title", defaultValue: "AI Network Assistant (AssistantKit)"),
                subtitle: String(localized: "about.cap.assistant.subtitle", defaultValue: "Multi-model streaming analysis, live node/latency/ACL diagnostics, and approval-gated ops"),
                detail: String(localized: "about.cap.assistant.detail", defaultValue: "Built natively on AssistantKit with support for Apple Intelligence, OpenAI, Claude, Gemini, DeepSeek, and Ollama, injecting live Tailnet context with read-only diagnostics and approval-gated tools."),
                highlights: [
                    String(localized: "about.cap.assistant.h1", defaultValue: "One-tap health checks, high-latency & DERP relay diagnostics, and ACL security audits"),
                    String(localized: "about.cap.assistant.h2", defaultValue: "Write actions like route approval require inline approval cards; API keys are never sent to models")
                ],
                systemImage: "sparkles",
                tint: .purple
            ),
            TailMeshCapability(
                id: "vault",
                title: String(localized: "about.cap.vault.title", defaultValue: "Keychain Vault & ACL Policy Editor"),
                subtitle: String(localized: "about.cap.vault.subtitle", defaultValue: "Keychain plaintext/QR re-viewing, HuJSON dry-run checks, and line-by-line diffs"),
                detail: String(localized: "about.cap.vault.detail", defaultValue: "Automatically stores newly created Pre-Auth Keys, API Keys, and OAuth Client Secrets encrypted in Apple Keychain for re-viewing plaintext, tailscale up commands, and QR codes, plus dry-run ACL checks and 30 local rollback snapshots."),
                highlights: [
                    String(localized: "about.cap.vault.h1", defaultValue: "Manually backfill existing keys into local Keychain and auto-link the active server API Key"),
                    String(localized: "about.cap.vault.h2", defaultValue: "Mandatory server-side syntax and semantic dry-run validation before publishing ACLs")
                ],
                systemImage: "key.fill",
                tint: .green
            ),
            TailMeshCapability(
                id: "icons",
                title: String(localized: "about.cap.icons.title", defaultValue: "Built-in Device Icons & JSON Icon Packs"),
                subtitle: String(localized: "about.cap.icons.subtitle", defaultValue: "Vector badges for Apple, Windows, Linux, Android, plus external icon packs"),
                detail: String(localized: "about.cap.icons.detail", defaultValue: "Includes 41 offline vector device & OS icons with smart name/distro matching, plus arbitrary SF Symbols and standard tubiao.json external icon packs with memory and disk caching."),
                highlights: [
                    String(localized: "about.cap.icons.h1", defaultValue: "Batch-apply icons across sibling prefix nodes (such as egern-* or surge-mac-*)"),
                    String(localized: "about.cap.icons.h2", defaultValue: "Compatible with Loon, Quantumult X, and Surge community JSON icon packs")
                ],
                systemImage: "photo.stack.fill",
                tint: .pink
            ),
            TailMeshCapability(
                id: "security",
                title: String(localized: "about.cap.security.title", defaultValue: "Native Security & Apple Ecosystem"),
                subtitle: String(localized: "about.cap.security.subtitle", defaultValue: "Face ID App Lock, iCloud Keychain sync, widgets, and Siri Shortcuts"),
                detail: String(localized: "about.cap.security.detail", defaultValue: "Built to Apple HIG and system security boundaries with Face ID / Touch ID App Lock, background privacy blur, iCloud Keychain sync, Home & Lock Screen widgets, and 4 native App Intents shortcuts."),
                highlights: [
                    String(localized: "about.cap.security.h1", defaultValue: "macOS menu bar companion for quick IP / MagicDNS copy and one-click pending route approval"),
                    String(localized: "about.cap.security.h2", defaultValue: "Full offline snapshot cache so you can inspect the latest Tailnet state without connectivity")
                ],
                systemImage: "lock.shield.fill",
                tint: .blue
            )
        ]
    }
}

private struct TailMeshCapabilityDetailView: View {
    let capability: TailMeshCapability

    var body: some View {
        Form {
            Section {
                VStack(spacing: 8) {
                    SettingsIconBadge(systemImage: capability.systemImage, tint: capability.tint, size: 54)
                        .padding(.bottom, 4)
                    Text(capability.title)
                        .font(.title2.bold())
                    Text(capability.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }
            .listRowBackground(Color.clear)

            Section("about.cap.section.description") {
                Text(capability.detail)
                    .font(.body)
                    .lineSpacing(3)
            }

            Section("about.cap.section.highlights") {
                ForEach(capability.highlights, id: \.self) { item in
                    Label {
                        Text(item)
                            .font(.body)
                    } icon: {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(capability.tint)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(capability.title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

// MARK: - Links & Acknowledgements

private struct TailMeshLinkItem: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let icon: String
    let tint: Color
    let url: URL

    static var acknowledgements: [TailMeshLinkItem] {
        [
            TailMeshLinkItem(
                id: "headscale",
                title: "Headscale",
                subtitle: String(localized: "about.ack.headscale", defaultValue: "juanfont/headscale — Open-source, self-hosted Tailscale control server"),
                icon: "server.rack",
                tint: .blue,
                url: URL(string: "https://github.com/juanfont/headscale")!
            ),
            TailMeshLinkItem(
                id: "assistantkit",
                title: "AssistantKit",
                subtitle: String(localized: "about.ack.assistantkit", defaultValue: "zxfccmm4/AssistantKit — Native Swift 6 AI assistant engine & UI framework"),
                icon: "sparkles",
                tint: .purple,
                url: URL(string: "https://github.com/zxfccmm4/AssistantKit")!
            ),
            TailMeshLinkItem(
                id: "tailscale",
                title: "Tailscale",
                subtitle: String(localized: "about.ack.tailscale", defaultValue: "Modern zero-config mesh VPN built on WireGuard"),
                icon: "network",
                tint: .teal,
                url: URL(string: "https://tailscale.com")!
            ),
            TailMeshLinkItem(
                id: "markdownview",
                title: "MarkdownView",
                subtitle: String(localized: "about.ack.markdownview", defaultValue: "Lakr233/MarkdownView — High-performance native SwiftUI Markdown rendering"),
                icon: "doc.richtext",
                tint: .indigo,
                url: URL(string: "https://github.com/Lakr233/MarkdownView")!
            )
        ]
    }
}

private struct TailMeshAboutLinkRow: View {
    let link: TailMeshLinkItem

    var body: some View {
        Link(destination: link.url) {
            HStack(spacing: 12) {
                SettingsIconBadge(systemImage: link.icon, tint: link.tint, size: 30)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(link.title)
                        .font(.body)
                        .foregroundStyle(.primary)
                    Text(link.subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 8)

                Image(systemName: "arrow.up.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 1)
        }
    }
}

// MARK: - What's New Sheet

private struct TailMeshWhatsNewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let version: String

    private struct FeatureItem: Identifiable {
        let id = UUID()
        let icon: String
        let tint: Color
        let title: String
        let summary: String
    }

    private var items: [FeatureItem] {
        [
            .init(
                icon: "sparkles",
                tint: .purple,
                title: String(localized: "about.whats_new.ai.title", defaultValue: "AI Network Assistant"),
                summary: String(localized: "about.whats_new.ai.summary", defaultValue: "Powered by AssistantKit with multi-model streaming chat, node health & latency diagnostics, ACL security audits, and approval-gated route operations.")
            ),
            .init(
                icon: "point.3.connected.trianglepath.dotted",
                tint: .teal,
                title: String(localized: "about.whats_new.topology.title", defaultValue: "Live Interactive Route Topology"),
                summary: String(localized: "about.whats_new.topology.summary", defaultValue: "Port-anchored cubic Bézier streams with layered route, online, and all-node views plus full-screen zoom and pan.")
            ),
            .init(
                icon: "photo.stack.fill",
                tint: .pink,
                title: String(localized: "about.whats_new.icons.title", defaultValue: "Device Icon Library & Icon Packs"),
                summary: String(localized: "about.whats_new.icons.summary", defaultValue: "Built-in vector icons for Apple, Windows, Linux, and Android devices, plus custom SF Symbols and tubiao.json icon pack imports.")
            ),
            .init(
                icon: "key.fill",
                tint: .green,
                title: String(localized: "about.whats_new.vault.title", defaultValue: "Keychain Secret Vault"),
                summary: String(localized: "about.whats_new.vault.summary", defaultValue: "Newly created Pre-Auth Keys, API Keys, and OAuth Secrets are encrypted in Apple Keychain for re-viewing plaintext, commands, and QR codes anytime.")
            )
        ]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(spacing: 6) {
                        Text("TailMesh v\(version)")
                            .font(.largeTitle.bold())
                        Text("about.whats_new.subtitle")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)

                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(items) { item in
                            HStack(alignment: .top, spacing: 14) {
                                SettingsIconBadge(systemImage: item.icon, tint: item.tint, size: 38)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title)
                                        .font(.headline)
                                    Text(item.summary)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    .padding(18)
                    .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .padding(20)
            }
            .background(AppleSurface.groupedBackground.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("about.whats_new.get_started") { dismiss() }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        #if os(iOS)
        .presentationDragIndicator(.visible)
        #elseif os(macOS)
        .frame(minWidth: 460, minHeight: 440)
        #endif
    }
}

// MARK: - Privacy Policy & License Views

private struct TailMeshPrivacyPolicyView: View {
    private struct Commitment: Identifiable {
        let id: Int
        let icon: String
        let tint: Color
        let title: String
        let text: String
    }

    private var commitments: [Commitment] {
        [
            .init(
                id: 1,
                icon: "key.fill",
                tint: .orange,
                title: String(localized: "about.privacy.c1.title", defaultValue: "Keychain-Only Storage"),
                text: String(localized: "about.privacy.c1.text", defaultValue: "All Headscale API Keys, Pre-Auth Key backups, OAuth Secrets, and AI provider keys are stored encrypted only in your device's Apple Keychain.")
            ),
            .init(
                id: 2,
                icon: "network",
                tint: .blue,
                title: String(localized: "about.privacy.c2.title", defaultValue: "Direct Connection to Your Headscale"),
                text: String(localized: "about.privacy.c2.text", defaultValue: "All node queries, route changes, ACL edits, and latency probes communicate directly with your configured Headscale server without third-party relays.")
            ),
            .init(
                id: 3,
                icon: "sparkles",
                tint: .purple,
                title: String(localized: "about.privacy.c3.title", defaultValue: "Approval-Gated AI Diagnostics"),
                text: String(localized: "about.privacy.c3.text", defaultValue: "When using the AI assistant, only your prompts and live network summaries are sent to your chosen model provider—never any API keys or secrets; write tools require explicit approval.")
            ),
            .init(
                id: 4,
                icon: "icloud.fill",
                tint: .teal,
                title: String(localized: "about.privacy.c4.title", defaultValue: "Optional End-to-End iCloud Sync"),
                text: String(localized: "about.privacy.c4.text", defaultValue: "When iCloud Keychain sync is enabled, server profiles and your secret vault sync encrypted strictly across your own devices via your Apple Account.")
            ),
            .init(
                id: 5,
                icon: "hand.raised.fill",
                tint: .green,
                title: String(localized: "about.privacy.c5.title", defaultValue: "Zero Analytics & Zero Tracking"),
                text: String(localized: "about.privacy.c5.text", defaultValue: "TailMesh includes no third-party analytics SDKs, ad trackers, or telemetry.")
            )
        ]
    }

    var body: some View {
        Form {
            Section {
                VStack(spacing: 10) {
                    SettingsIconBadge(systemImage: "hand.raised.fill", tint: .blue, size: 54)
                    Text("about.privacy_policy")
                        .font(.title2.bold())
                    Text("about.privacy.subtitle")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            }
            .listRowBackground(Color.clear)

            Section {
                ForEach(commitments) { item in
                    HStack(alignment: .top, spacing: 12) {
                        SettingsIconBadge(systemImage: item.icon, tint: item.tint, size: 30)
                            .padding(.top, 2)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.title)
                                .font(.subheadline.weight(.semibold))
                            Text(item.text)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineSpacing(3)
                        }
                    }
                    .padding(.vertical, 3)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("about.privacy_policy")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

private struct TailMeshLicenseView: View {
    private let mitText = """
    MIT License

    Copyright (c) 2026 TailMesh

    Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

    The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

    THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
    """

    var body: some View {
        ScrollView {
            Text(mitText)
                .font(.footnote.monospaced())
                .foregroundStyle(.secondary)
                .lineSpacing(3)
                .textSelection(.enabled)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(16)
        }
        .background(AppleSurface.groupedBackground.ignoresSafeArea())
        .navigationTitle("MIT License")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}
