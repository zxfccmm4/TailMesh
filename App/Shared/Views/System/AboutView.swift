import SwiftUI
import HeadscaleKit
#if os(iOS)
import UIKit
#endif

// MARK: - TailMesh About Screen (Slack Water Calm Editorial Paper Layout)

struct TailMeshAboutView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var loveCount = 0
    @State private var showingWhatsNew = false
    @State private var copiedDiagnostics = false

    private var shortVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.6.0"
    }

    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "7"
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
        ScrollView {
            VStack(alignment: .leading, spacing: SlackSpacing.cardGap) {
                // 1. Clean Emblem Header (Warm Paper Canvas, Zero Glow Blobs)
                TailMeshAboutHeaderView(
                    shortVersion: shortVersion,
                    buildNumber: buildNumber,
                    diagnosticsString: diagnosticsString,
                    onCopy: { text, label in
                        store.copyToClipboard(text, label: label)
                    }
                )

                // 2. Overview Card
                aboutCard(title: String(localized: "about.section.overview", defaultValue: "Overview")) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("about.overview.primary")
                            .font(.system(size: 15))
                            .foregroundStyle(SlackWater.ink)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)

                        Text("about.overview.secondary")
                            .font(SlackType.meta)
                            .foregroundStyle(SlackWater.secondary)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                // 3. Release & Diagnostics Card
                aboutCard(title: String(localized: "about.section.release_diagnostics", defaultValue: "Release & Diagnostics")) {
                    VStack(spacing: 0) {
                        Button {
                            AppleHaptics.light()
                            showingWhatsNew = true
                        } label: {
                            HStack(spacing: 12) {
                                SlackRowGlyph(systemImage: "sparkles", color: SlackWater.blue)
                                Text("about.whats_new")
                                    .font(SlackType.row)
                                    .foregroundStyle(SlackWater.ink)
                                Spacer(minLength: 8)
                                BadgePill(text: "v\(shortVersion)", tone: .accent, monospaced: true)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(SlackWater.tertiary)
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: SlackSpacing.rowHeight + 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(SlackQuietButtonStyle())

                        SlackHairline(leadingInset: 52)

                        Button {
                            AppleHaptics.light()
                            store.copyToClipboard(diagnosticsString, label: String(localized: "about.label.diagnostics", defaultValue: "System Diagnostics"))
                            withAnimation(reduceMotion ? nil : AppleMotion.snappy) {
                                copiedDiagnostics = true
                            }
                        } label: {
                            HStack(spacing: 12) {
                                SlackRowGlyph(
                                    systemImage: copiedDiagnostics ? "checkmark.circle.fill" : "cpu",
                                    color: copiedDiagnostics ? SlackWater.healthyGreen : SlackWater.secondary
                                )
                                .contentTransition(.symbolEffect(.replace))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("about.copy_diagnostics")
                                        .font(SlackType.row)
                                        .foregroundStyle(SlackWater.ink)
                                    Text(diagnosticsString)
                                        .font(SlackType.monoMicro)
                                        .foregroundStyle(SlackWater.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }

                                Spacer(minLength: 8)

                                if copiedDiagnostics {
                                    Text("common.copied")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(SlackWater.healthyGreen)
                                } else {
                                    Image(systemName: "doc.on.doc")
                                        .font(.system(size: 12.5, weight: .medium))
                                        .foregroundStyle(SlackWater.blue)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(SlackQuietButtonStyle())
                        .task(id: copiedDiagnostics) {
                            guard copiedDiagnostics else { return }
                            try? await Task.sleep(for: .seconds(1.6))
                            guard !Task.isCancelled else { return }
                            withAnimation(reduceMotion ? nil : AppleMotion.snappy) {
                                copiedDiagnostics = false
                            }
                        }
                    }
                }

                // 4. Core Capabilities Card
                aboutCard(title: String(localized: "about.section.capabilities", defaultValue: "Core Capabilities")) {
                    VStack(spacing: 0) {
                        ForEach(Array(TailMeshCapability.all.enumerated()), id: \.element.id) { idx, capability in
                            if idx > 0 { SlackHairline(leadingInset: 52) }
                            NavigationLink {
                                TailMeshCapabilityDetailView(capability: capability)
                            } label: {
                                HStack(spacing: 12) {
                                    SlackRowGlyph(systemImage: capability.systemImage, color: SlackWater.blue)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(capability.title)
                                            .font(.system(size: 15.5, weight: .medium))
                                            .foregroundStyle(SlackWater.ink)
                                        Text(capability.subtitle)
                                            .font(SlackType.meta)
                                            .foregroundStyle(SlackWater.secondary)
                                            .lineLimit(2)
                                    }
                                    Spacer(minLength: 6)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(SlackWater.tertiary)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(SlackQuietButtonStyle())
                        }
                    }
                }

                // 5. Special Thanks & Open Source
                aboutCard(title: String(localized: "about.section.acknowledgements", defaultValue: "Acknowledgements")) {
                    VStack(spacing: 0) {
                        ForEach(Array(TailMeshLinkItem.acknowledgements.enumerated()), id: \.element.id) { idx, link in
                            if idx > 0 { SlackHairline(leadingInset: 52) }
                            TailMeshAboutLinkRow(link: link)
                        }
                    }
                }

                // 6. Legal & Privacy
                aboutCard(title: String(localized: "about.section.legal_privacy", defaultValue: "Legal & Privacy")) {
                    VStack(spacing: 0) {
                        NavigationLink {
                            TailMeshPrivacyPolicyView()
                        } label: {
                            HStack(spacing: 12) {
                                SlackRowGlyph(systemImage: "hand.raised", color: SlackWater.secondary)
                                Text("about.privacy_policy")
                                    .font(SlackType.row)
                                    .foregroundStyle(SlackWater.ink)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(SlackWater.tertiary)
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: SlackSpacing.rowHeight + 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(SlackQuietButtonStyle())

                        SlackHairline(leadingInset: 52)

                        NavigationLink {
                            TailMeshLicenseView()
                        } label: {
                            HStack(spacing: 12) {
                                SlackRowGlyph(systemImage: "doc.text", color: SlackWater.secondary)
                                Text("about.license_mit")
                                    .font(SlackType.row)
                                    .foregroundStyle(SlackWater.ink)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(SlackWater.tertiary)
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: SlackSpacing.rowHeight + 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(SlackQuietButtonStyle())
                    }
                }

                // 7. Quiet Footer
                VStack(spacing: 6) {
                    Button {
                        AppleHaptics.success()
                        loveCount += 1
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "heart.fill")
                                .foregroundStyle(SlackWater.nowRed)
                                .symbolEffect(.bounce, value: reduceMotion ? 0 : loveCount)
                            Text("Made with love for Headscale & Apple")
                                .foregroundStyle(SlackWater.secondary)
                        }
                        .font(.footnote)
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)

                    Text("© 2026 TailMesh · xyz.2020713.headscale")
                        .font(.caption2)
                        .foregroundStyle(SlackWater.tertiary)
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, SlackSpacing.screenMargin)
            .padding(.top, 12)
            .padding(.bottom, 32)
            .frame(maxWidth: 740)
            .frame(maxWidth: .infinity)
        }
        .background(SlackWater.canvas.ignoresSafeArea())
        .navigationTitle("about.title")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        #endif
        .sheet(isPresented: $showingWhatsNew) {
            TailMeshWhatsNewSheet(version: shortVersion)
        }
    }

    private func aboutCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(SlackWater.secondary)
                .padding(.horizontal, 4)

            content()
                .slackCard()
        }
    }
}

// MARK: - Clean Header View

private struct TailMeshAboutHeaderView: View {
    let shortVersion: String
    let buildNumber: String
    let diagnosticsString: String
    let onCopy: (String, String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric private var logoSize: CGFloat = 76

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

    var body: some View {
        let clampedLogo = min(logoSize, 96)
        let cornerRadius = clampedLogo * 0.225

        VStack(spacing: 10) {
            Button {
                AppleHaptics.light()
                iconTapCount += 1
                guard !reduceMotion else { return }
                withAnimation(.spring(duration: 0.22, bounce: 0.5)) {
                    iconWiggling = true
                }
            } label: {
                Image("AppLogo")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: clampedLogo, height: clampedLogo)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(SlackWater.hairline, lineWidth: 0.5)
                    }
                    .shadow(color: Color.black.opacity(0.10), radius: 10, y: 4)
                    .rotationEffect(.degrees(iconWiggling && !reduceMotion ? 8 : 0))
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

            VStack(spacing: 3) {
                Text("TailMesh")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(SlackWater.ink)

                Text("about.header.subtitle")
                    .font(SlackType.meta)
                    .foregroundStyle(SlackWater.secondary)
            }

            Button {
                copyVersion()
            } label: {
                HStack(spacing: 6) {
                    Text(String(localized: "about.header.version", defaultValue: "Version \(formattedVersion)"))
                        .font(SlackType.monoCaption)
                        .foregroundStyle(copiedVersion ? SlackWater.healthyGreen : SlackWater.text)

                    Image(systemName: copiedVersion ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(copiedVersion ? SlackWater.healthyGreen : SlackWater.blue)
                        .contentTransition(.symbolEffect(.replace))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    copiedVersion ? SlackWater.windChip.opacity(0.45) : SlackWater.surface,
                    in: RoundedRectangle(cornerRadius: SlackRadius.button, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: SlackRadius.button, style: .continuous)
                        .strokeBorder(SlackWater.hairline, lineWidth: 0.5)
                )
            }
            .buttonStyle(SlackQuietButtonStyle())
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
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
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
                systemImage: "point.3.connected.trianglepath.dotted"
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
                systemImage: "sparkles"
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
                systemImage: "key"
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
                systemImage: "photo.stack"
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
                systemImage: "lock.shield"
            )
        ]
    }
}

private struct TailMeshCapabilityDetailView: View {
    let capability: TailMeshCapability

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SlackSpacing.cardGap) {
                HStack(spacing: 14) {
                    SlackStatusCircle(systemImage: capability.systemImage, iconColor: SlackWater.blue, fillColor: SlackWater.blueTint, size: 48)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(capability.title)
                            .font(SlackType.cardTitle)
                            .foregroundStyle(SlackWater.ink)
                        Text(capability.subtitle)
                            .font(SlackType.meta)
                            .foregroundStyle(SlackWater.secondary)
                    }
                }
                .padding(.vertical, 4)

                VStack(alignment: .leading, spacing: 8) {
                    Text("about.cap.section.description")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(SlackWater.secondary)
                        .padding(.horizontal, 4)
                    Text(capability.detail)
                        .font(.system(size: 15))
                        .foregroundStyle(SlackWater.ink)
                        .lineSpacing(3)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .slackCard()
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("about.cap.section.highlights")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(SlackWater.secondary)
                        .padding(.horizontal, 4)
                    VStack(spacing: 0) {
                        ForEach(Array(capability.highlights.enumerated()), id: \.offset) { idx, item in
                            if idx > 0 { SlackHairline(leadingInset: 48) }
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 15))
                                    .foregroundStyle(SlackWater.blue)
                                    .padding(.top, 2)
                                Text(item)
                                    .font(.system(size: 15))
                                    .foregroundStyle(SlackWater.ink)
                                Spacer(minLength: 0)
                            }
                            .padding(14)
                        }
                    }
                    .slackCard()
                }
            }
            .padding(16)
        }
        .background(SlackWater.canvas.ignoresSafeArea())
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
    let url: URL

    static var acknowledgements: [TailMeshLinkItem] {
        [
            TailMeshLinkItem(
                id: "headscale",
                title: "Headscale",
                subtitle: String(localized: "about.ack.headscale", defaultValue: "juanfont/headscale — Open-source, self-hosted Tailscale control server"),
                icon: "server.rack",
                url: URL(string: "https://github.com/juanfont/headscale")!
            ),
            TailMeshLinkItem(
                id: "assistantkit",
                title: "AssistantKit",
                subtitle: String(localized: "about.ack.assistantkit", defaultValue: "zxfccmm4/AssistantKit — Native Swift 6 AI assistant engine & UI framework"),
                icon: "sparkles",
                url: URL(string: "https://github.com/zxfccmm4/AssistantKit")!
            ),
            TailMeshLinkItem(
                id: "tailscale",
                title: "Tailscale",
                subtitle: String(localized: "about.ack.tailscale", defaultValue: "Modern zero-config mesh VPN built on WireGuard"),
                icon: "network",
                url: URL(string: "https://tailscale.com")!
            ),
            TailMeshLinkItem(
                id: "markdownview",
                title: "MarkdownView",
                subtitle: String(localized: "about.ack.markdownview", defaultValue: "Lakr233/MarkdownView — High-performance native SwiftUI Markdown rendering"),
                icon: "doc.richtext",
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
                SlackRowGlyph(systemImage: link.icon, color: SlackWater.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(link.title)
                        .font(.system(size: 15.5, weight: .medium))
                        .foregroundStyle(SlackWater.ink)
                    Text(link.subtitle)
                        .font(SlackType.meta)
                        .foregroundStyle(SlackWater.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(SlackWater.blue)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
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
        let title: String
        let summary: String
    }

    private var items: [FeatureItem] {
        [
            .init(
                icon: "sparkles",
                title: String(localized: "about.whats_new.ai.title", defaultValue: "AI Network Assistant"),
                summary: String(localized: "about.whats_new.ai.summary", defaultValue: "Powered by AssistantKit with multi-model streaming chat, node health & latency diagnostics, ACL security audits, and approval-gated route operations.")
            ),
            .init(
                icon: "point.3.connected.trianglepath.dotted",
                title: String(localized: "about.whats_new.topology.title", defaultValue: "Live Interactive Route Topology"),
                summary: String(localized: "about.whats_new.topology.summary", defaultValue: "Port-anchored cubic Bézier streams with layered route, online, and all-node views plus full-screen zoom and pan.")
            ),
            .init(
                icon: "photo.stack",
                title: String(localized: "about.whats_new.icons.title", defaultValue: "Device Icon Library & Icon Packs"),
                summary: String(localized: "about.whats_new.icons.summary", defaultValue: "Built-in vector icons for Apple, Windows, Linux, and Android devices, plus custom SF Symbols and tubiao.json icon pack imports.")
            ),
            .init(
                icon: "key",
                title: String(localized: "about.whats_new.vault.title", defaultValue: "Keychain Secret Vault"),
                summary: String(localized: "about.whats_new.vault.summary", defaultValue: "Newly created Pre-Auth Keys, API Keys, and OAuth Secrets are encrypted in Apple Keychain for re-viewing plaintext, commands, and QR codes anytime.")
            )
        ]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("TailMesh v\(version)")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(SlackWater.ink)
                        Text("about.whats_new.subtitle")
                            .font(SlackType.meta)
                            .foregroundStyle(SlackWater.secondary)
                    }
                    .padding(.top, 8)

                    VStack(spacing: 0) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                            if idx > 0 { SlackHairline(leadingInset: 50) }
                            HStack(alignment: .top, spacing: 14) {
                                SlackRowGlyph(systemImage: item.icon, color: SlackWater.blue, size: 18, frameWidth: 24)
                                    .padding(.top, 2)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title)
                                        .font(.system(size: 15.5, weight: .semibold))
                                        .foregroundStyle(SlackWater.ink)
                                    Text(item.summary)
                                        .font(SlackType.meta)
                                        .foregroundStyle(SlackWater.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .padding(16)
                        }
                    }
                    .slackCard()

                    Button("about.whats_new.get_started") {
                        dismiss()
                    }
                    .buttonStyle(SlackPrimaryButtonStyle())
                    .frame(maxWidth: .infinity)
                }
                .padding(16)
            }
            .background(SlackWater.canvas.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.done") { dismiss() }
                }
            }
        }
        .tint(SlackWater.blue)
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
        let title: String
        let text: String
    }

    private var commitments: [Commitment] {
        [
            .init(
                id: 1,
                icon: "key",
                title: String(localized: "about.privacy.c1.title", defaultValue: "Keychain-Only Storage"),
                text: String(localized: "about.privacy.c1.text", defaultValue: "All Headscale API Keys, Pre-Auth Key backups, OAuth Secrets, and AI provider keys are stored encrypted only in your device's Apple Keychain.")
            ),
            .init(
                id: 2,
                icon: "network",
                title: String(localized: "about.privacy.c2.title", defaultValue: "Direct Connection to Your Headscale"),
                text: String(localized: "about.privacy.c2.text", defaultValue: "All node queries, route changes, ACL edits, and latency probes communicate directly with your configured Headscale server without third-party relays.")
            ),
            .init(
                id: 3,
                icon: "sparkles",
                title: String(localized: "about.privacy.c3.title", defaultValue: "Approval-Gated AI Diagnostics"),
                text: String(localized: "about.privacy.c3.text", defaultValue: "When using the AI assistant, only your prompts and live network summaries are sent to your chosen model provider—never any API keys or secrets; write tools require explicit approval.")
            ),
            .init(
                id: 4,
                icon: "icloud",
                title: String(localized: "about.privacy.c4.title", defaultValue: "Optional End-to-End iCloud Sync"),
                text: String(localized: "about.privacy.c4.text", defaultValue: "When iCloud Keychain sync is enabled, server profiles and your secret vault sync encrypted strictly across your own devices via your Apple Account.")
            ),
            .init(
                id: 5,
                icon: "hand.raised",
                title: String(localized: "about.privacy.c5.title", defaultValue: "Zero Analytics & Zero Tracking"),
                text: String(localized: "about.privacy.c5.text", defaultValue: "TailMesh includes no third-party analytics SDKs, ad trackers, or telemetry.")
            )
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SlackSpacing.cardGap) {
                HStack(spacing: 14) {
                    SlackStatusCircle(systemImage: "hand.raised", iconColor: SlackWater.blue, fillColor: SlackWater.blueTint, size: 46)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("about.privacy_policy")
                            .font(SlackType.cardTitle)
                            .foregroundStyle(SlackWater.ink)
                        Text("about.privacy.subtitle")
                            .font(SlackType.meta)
                            .foregroundStyle(SlackWater.secondary)
                    }
                }
                .padding(.vertical, 4)

                VStack(spacing: 0) {
                    ForEach(Array(commitments.enumerated()), id: \.element.id) { idx, item in
                        if idx > 0 { SlackHairline(leadingInset: 50) }
                        HStack(alignment: .top, spacing: 14) {
                            SlackRowGlyph(systemImage: item.icon, color: SlackWater.blue, size: 17, frameWidth: 22)
                                .padding(.top, 2)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.title)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(SlackWater.ink)
                                Text(item.text)
                                    .font(SlackType.meta)
                                    .foregroundStyle(SlackWater.secondary)
                                    .lineSpacing(3)
                            }
                        }
                        .padding(15)
                    }
                }
                .slackCard()
            }
            .padding(16)
        }
        .background(SlackWater.canvas.ignoresSafeArea())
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
                .font(SlackType.monoCaption)
                .foregroundStyle(SlackWater.secondary)
                .lineSpacing(3)
                .textSelection(.enabled)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .slackCard()
                .padding(16)
        }
        .background(SlackWater.canvas.ignoresSafeArea())
        .navigationTitle("MIT License")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}
