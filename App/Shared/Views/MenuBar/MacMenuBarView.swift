#if os(macOS)
import AppKit
import SwiftUI
import HeadscaleKit

struct MacMenuBarView: View {
    @Environment(AppStore.self) private var store
    @Environment(BiometricLockManager.self) private var lockManager
    @Environment(\.openWindow) private var openWindow

    @State private var searchText = ""
    @State private var onlineOnly = true
    @State private var hoveredNodeID: String?
    @State private var copiedNodeKey: String?

    private var visibleNodes: [HSNode] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return store.nodes
            .filter { node in
                if onlineOnly && !node.online { return false }
                if !q.isEmpty {
                    let hay = "\(node.displayName) \(node.name) \(node.ipv4 ?? "") \(node.userLabel)".lowercased()
                    if !hay.contains(q) { return false }
                }
                return true
            }
            .sorted { a, b in
                if a.online != b.online { return a.online }
                return a.displayName.localizedCaseInsensitiveCompare(b.displayName) == .orderedAscending
            }
    }

    var body: some View {
        VStack(spacing: 0) {
            if lockManager.isLocked {
                VStack(spacing: 14) {
                    SlackStatusCircle(
                        systemImage: lockManager.biometrySymbol,
                        iconColor: SlackWater.blue,
                        fillColor: SlackWater.blueTint,
                        size: 54
                    )
                    Text("security.locked.title")
                        .font(.headline)
                        .foregroundStyle(SlackWater.ink)
                    Button(String(localized: "security.unlock_with", defaultValue: "Unlock with \(lockManager.biometryLabel)")) {
                        Task { await lockManager.unlock() }
                    }
                    .buttonStyle(SlackPrimaryButtonStyle(compact: true))
                }
                .padding(28)
                .frame(maxWidth: .infinity)
                .background(SlackWater.canvas)
            } else {
                // Signature Deep Navy Menu Bar Header
                headerSection

                if store.isLoading || store.isProbingLatency {
                    InlineActivityBar(tint: SlackWater.blue)
                }

                if store.profiles.isEmpty {
                    VStack(spacing: 12) {
                        SlackStatusCircle(systemImage: "server.rack", iconColor: SlackWater.blue, fillColor: SlackWater.blueTint, size: 44)
                        Text("menubar.no_server")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(SlackWater.ink)
                        Button("menubar.open_main_to_configure") {
                            openMainAppWindow()
                        }
                        .buttonStyle(SlackPrimaryButtonStyle(compact: true))
                    }
                    .padding(26)
                    .frame(maxWidth: .infinity)
                    .background(SlackWater.canvas)
                } else {
                    VStack(spacing: 0) {
                        if store.pendingRouteCount > 0 {
                            pendingRoutesBanner
                                .padding(.horizontal, 12)
                                .padding(.top, 10)
                        }

                        filterRow

                        ScrollView {
                            if visibleNodes.isEmpty {
                                Text(
                                    onlineOnly
                                        ? String(localized: "menubar.no_online_nodes", defaultValue: "No online nodes")
                                        : String(localized: "nodes.empty.no_match_title", defaultValue: "No Matching Nodes")
                                )
                                .font(.caption)
                                .foregroundStyle(SlackWater.secondary)
                                .padding(.vertical, 26)
                                .frame(maxWidth: .infinity)
                            } else {
                                LazyVStack(spacing: 0) {
                                    ForEach(Array(visibleNodes.enumerated()), id: \.element.id) { idx, node in
                                        if idx > 0 { SlackHairline(leadingInset: 46) }
                                        menuBarNodeRow(node)
                                    }
                                }
                                .slackCard(cornerRadius: 14)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                            }
                        }
                        .frame(maxHeight: 332)
                    }
                    .background(SlackWater.canvas)
                }

                SlackHairline()
                footerActions
            }
        }
        .frame(width: 392)
        .animation(AppleMotion.snappy, value: store.pendingRouteCount)
    }

    private var headerSection: some View {
        let healthy = store.overview?.healthy == true
        return HStack(spacing: 10) {
            Menu {
                ForEach(store.profiles) { profile in
                    Button {
                        Task { await store.selectServer(profile.id) }
                    } label: {
                        HStack {
                            Text(profile.name)
                            if profile.id == store.selectedServerID {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 9) {
                    ControlPlaneLiveDot(
                        color: healthy ? SlackWater.navyGlyph : SlackWater.sunAmber,
                        isActive: healthy,
                        size: 7.5
                    )
                    VStack(alignment: .leading, spacing: 1.5) {
                        HStack(spacing: 5) {
                            Text(store.selectedProfile?.name ?? "TailMesh")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            if store.profiles.count > 1 {
                                Image(systemName: "chevron.down")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(SlackWater.navySubtext)
                            }
                        }
                        Text(String(localized: "menubar.online_ratio", defaultValue: "\(store.onlineNodeCount)/\(store.nodes.count) online"))
                            .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                            .foregroundStyle(SlackWater.navySubtext)
                            .contentTransition(.numericText())
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                Task { await store.refreshAll(silent: true) }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(SlackWater.navyGlyph)
                    .symbolEffect(.rotate, value: store.isLoading)
                    .frame(width: 28, height: 28)
                    .background(Color.white.opacity(0.11), in: RoundedRectangle(cornerRadius: SlackRadius.button, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(store.isLoading)
            .help("menubar.refresh_help")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(SlackWater.navyPanelGradient)
    }

    private var pendingRoutesBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(SlackWater.sunAmber)
            Text(String(localized: "menubar.pending_routes_banner", defaultValue: "\(store.pendingRouteCount) pending routes"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(SlackWater.ink)
            Spacer()
            Button("menubar.approve_all") {
                Task { await store.approveAllPendingRoutes() }
            }
            .buttonStyle(SlackPrimaryButtonStyle(compact: true))
            .disabled(store.isMutating)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .slackBanner()
    }

    private var filterRow: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(SlackWater.secondary)
                TextField("menubar.search_placeholder", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.caption)
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(SlackWater.tertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(SlackWater.surface, in: RoundedRectangle(cornerRadius: SlackRadius.control, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: SlackRadius.control, style: .continuous)
                    .strokeBorder(SlackWater.hairline, lineWidth: 0.5)
            )

            Toggle("menubar.online_only", isOn: $onlineOnly)
                .toggleStyle(.checkbox)
                .font(.caption)
                .tint(SlackWater.blue)
        }
        .padding(.horizontal, 12)
        .padding(.top, 9)
        .padding(.bottom, 5)
    }

    private func menuBarNodeRow(_ node: HSNode) -> some View {
        let isHovered = hoveredNodeID == node.id
        let isCopied = copiedNodeKey == node.id

        return HStack(spacing: 9) {
            ZStack(alignment: .bottomTrailing) {
                NodeIconAvatar(
                    node: node,
                    assignment: store.nodeIconAssignment(for: node),
                    size: 28
                )
                .opacity(node.online ? 1.0 : 0.55)
                NodeStatusDot(status: node.status(), size: 7.5, ringColor: SlackWater.surface)
                    .offset(x: 2, y: 2)
            }

            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 5) {
                    Text(node.displayName)
                        .font(.system(size: 13.5, weight: node.online ? .semibold : .regular))
                        .foregroundStyle(node.online ? SlackWater.ink : SlackWater.secondary)
                        .lineLimit(1)
                    if node.isExitNode {
                        BadgePill(text: String(localized: "common.exit", defaultValue: "Exit"), tone: .accent)
                    }
                }
                if let ip = node.ipv4 {
                    Text(ip)
                        .font(SlackType.monoMicro)
                        .foregroundStyle(SlackWater.secondary)
                }
            }

            Spacer(minLength: 4)

            LatencyBadge(
                online: node.online,
                result: node.ipv4.flatMap { store.latencies[$0] },
                isProbing: store.isProbingLatency,
                compactPlain: true
            )

            if let ip = node.ipv4 {
                Button {
                    store.copyToClipboard(ip, label: ip)
                    copiedNodeKey = node.id
                    Task { @MainActor in
                        try? await Task.sleep(for: .seconds(1.2))
                        if copiedNodeKey == node.id { copiedNodeKey = nil }
                    }
                } label: {
                    Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(isCopied ? SlackWater.healthyGreen : SlackWater.blue)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 24, height: 24)
                        .background(
                            isCopied ? SlackWater.windChip.opacity(0.55) : SlackWater.blueTint,
                            in: RoundedRectangle(cornerRadius: SlackRadius.chip, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .help(String(localized: "common.copy_item", defaultValue: "Copy \(ip)"))
            }

            if let fqdn = node.magicDNSName(baseDomain: store.effectiveMagicDNSDomain) {
                Button {
                    store.copyToClipboard(fqdn, label: fqdn)
                } label: {
                    Image(systemName: "globe")
                        .font(.caption)
                        .foregroundStyle(SlackWater.secondary)
                }
                .buttonStyle(.borderless)
                .help(String(localized: "menubar.copy_magicdns_help", defaultValue: "Copy MagicDNS: \(fqdn)"))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(isHovered ? SlackWater.blueTint.opacity(0.35) : Color.clear)
        .onHover { hovering in
            withAnimation(AppleMotion.snappy) {
                hoveredNodeID = hovering ? node.id : (hoveredNodeID == node.id ? nil : hoveredNodeID)
            }
        }
    }

    private var footerActions: some View {
        HStack(spacing: 8) {
            Button {
                Task { await store.probeLatencies() }
            } label: {
                Label("menubar.probe_latency", systemImage: "waveform.path.ecg")
            }
            .buttonStyle(SlackSecondaryButtonStyle(compact: true))
            .disabled(store.isProbingLatency || store.nodes.isEmpty)

            Button {
                store.presentAuthRegistrationSheet = true
                openMainAppWindow()
            } label: {
                Label("menubar.approve", systemImage: "person.badge.key")
            }
            .buttonStyle(SlackSecondaryButtonStyle(compact: true))
            .disabled(store.selectedProfile == nil)

            Spacer()

            Button("menubar.open_main_window") {
                openMainAppWindow()
            }
            .buttonStyle(SlackPrimaryButtonStyle(compact: true))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(SlackWater.tabBar)
    }

    private func openMainAppWindow() {
        openWindow(id: "main")
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
}
#endif
