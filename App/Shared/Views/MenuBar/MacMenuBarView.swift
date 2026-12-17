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
                    AppleSymbolCircle(
                        systemImage: lockManager.biometrySymbol,
                        tint: .accentColor,
                        size: 54
                    )
                    Text("security.locked.title")
                        .font(.headline)
                    Button(String(localized: "security.unlock_with", defaultValue: "Unlock with \(lockManager.biometryLabel)")) {
                        Task { await lockManager.unlock() }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                .padding(28)
                .frame(maxWidth: .infinity)
            } else {
                headerSection

                if store.isLoading || store.isProbingLatency {
                    InlineActivityBar()
                }

                Divider()

                if store.profiles.isEmpty {
                    VStack(spacing: 12) {
                        AppleSymbolCircle(systemImage: "server.rack", tint: .accentColor, size: 44)
                        Text("menubar.no_server")
                            .font(.subheadline.weight(.semibold))
                        Button("menubar.open_main_to_configure") {
                            openMainAppWindow()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    .padding(26)
                    .frame(maxWidth: .infinity)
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
                                .foregroundStyle(.secondary)
                                .padding(.vertical, 26)
                                .frame(maxWidth: .infinity)
                            } else {
                                LazyVStack(spacing: 2) {
                                    ForEach(visibleNodes) { node in
                                        menuBarNodeRow(node)
                                    }
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                            }
                        }
                        .frame(maxHeight: 332)
                    }
                }

                Divider()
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
                    AppleSymbolCircle(
                        systemImage: "server.rack",
                        tint: store.selectedProfile?.badgeColor.swiftUIColor ?? .accentColor,
                        size: 32
                    )
                    VStack(alignment: .leading, spacing: 1.5) {
                        HStack(spacing: 5) {
                            Text(store.selectedProfile?.name ?? "TailMesh")
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                            if store.profiles.count > 1 {
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        HStack(spacing: 5) {
                            ControlPlaneLiveDot(
                                color: healthy ? .green : .orange,
                                isActive: healthy,
                                size: 6.5
                            )
                            Text(String(localized: "menubar.online_ratio", defaultValue: "\(store.onlineNodeCount)/\(store.nodes.count) online"))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .contentTransition(.numericText())
                        }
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
                    .foregroundStyle(.secondary)
                    .symbolEffect(.rotate, value: store.isLoading)
                    .frame(width: 28, height: 28)
                    .background(AppleSurface.subtleFill, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(store.isLoading)
            .help("menubar.refresh_help")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private var pendingRoutesBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.orange)
            Text(String(localized: "menubar.pending_routes_banner", defaultValue: "\(store.pendingRouteCount) pending routes"))
                .font(.caption.weight(.semibold))
            Spacer()
            Button("menubar.approve_all") {
                Task { await store.approveAllPendingRoutes() }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.mini)
            .tint(.orange)
            .disabled(store.isMutating)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .appleCard(cornerRadius: 10, background: Color.orange.opacity(0.12))
    }

    private var filterRow: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("menubar.search_placeholder", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.caption)
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(AppleSurface.subtleFill, in: Capsule())

            Toggle("menubar.online_only", isOn: $onlineOnly)
                .toggleStyle(.checkbox)
                .font(.caption)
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
                NodeStatusDot(status: node.status(), size: 7.5, ringColor: AppleSurface.cardBackground)
                    .offset(x: 2, y: 2)
            }

            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 5) {
                    Text(node.displayName)
                        .font(.callout.weight(node.online ? .semibold : .regular))
                        .foregroundStyle(node.online ? .primary : .secondary)
                        .lineLimit(1)
                    if node.isExitNode {
                        BadgePill(text: String(localized: "common.exit", defaultValue: "Exit"), tone: .accent)
                    }
                }
                if let ip = node.ipv4 {
                    Text(ip)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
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
                        .foregroundStyle(isCopied ? .green : Color.accentColor)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 24, height: 24)
                        .background(
                            isCopied ? Color.green.opacity(0.14) : Color.accentColor.opacity(0.12),
                            in: Circle()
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
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .help(String(localized: "menubar.copy_magicdns_help", defaultValue: "Copy MagicDNS: \(fqdn)"))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            isHovered ? Color.accentColor.opacity(0.10) : Color.clear,
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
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
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(store.isProbingLatency || store.nodes.isEmpty)

            Button {
                store.presentAuthRegistrationSheet = true
                openMainAppWindow()
            } label: {
                Label("menubar.approve", systemImage: "person.badge.key")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(store.selectedProfile == nil)

            Spacer()

            Button("menubar.open_main_window") {
                openMainAppWindow()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private func openMainAppWindow() {
        openWindow(id: "main")
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
}
#endif
