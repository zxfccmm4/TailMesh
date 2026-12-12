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
                VStack(spacing: 12) {
                    Image(systemName: lockManager.biometrySymbol)
                        .font(.title)
                        .foregroundStyle(Color.accentColor)
                    Text("security.locked.title")
                        .font(.headline)
                    Button(String(localized: "security.unlock_with", defaultValue: "Unlock with \(lockManager.biometryLabel)")) {
                        Task { await lockManager.unlock() }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                .padding(28)
            } else {
                headerSection
                if store.isLoading || store.isProbingLatency {
                    InlineActivityBar()
                        .padding(.horizontal, 12)
                        .padding(.bottom, 6)
                }
                Divider()

                if store.profiles.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "server.rack")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text("menubar.no_server")
                            .font(.subheadline.weight(.medium))
                        Button("menubar.open_main_to_configure") {
                            openMainAppWindow()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    .padding(24)
                } else {
                    if store.pendingRouteCount > 0 {
                        pendingRoutesBanner
                        Divider()
                    }

                    filterRow

                    ScrollView {
                        LazyVStack(spacing: 4) {
                            if visibleNodes.isEmpty {
                                Text(
                                    onlineOnly
                                        ? String(localized: "menubar.no_online_nodes", defaultValue: "No online nodes")
                                        : String(localized: "nodes.empty.no_match_title", defaultValue: "No Matching Nodes")
                                )
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.vertical, 24)
                            } else {
                                ForEach(visibleNodes) { node in
                                    menuBarNodeRow(node)
                                }
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                    }
                    .frame(maxHeight: 320)
                }

                Divider()
                footerActions
            }
        }
        .frame(width: 372)
        .animation(AppleMotion.snappy, value: store.pendingRouteCount)
    }

    private var headerSection: some View {
        HStack(spacing: 8) {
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
                HStack(spacing: 6) {
                    ControlPlaneLiveDot(
                        color: store.overview?.healthy == true ? .green : .orange,
                        isActive: store.overview?.healthy == true,
                        size: 8
                    )
                    Text(store.selectedProfile?.name ?? "TailMesh")
                        .font(.headline)
                        .lineLimit(1)
                    if store.profiles.count > 1 {
                        Image(systemName: "chevron.down")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Text(String(localized: "menubar.online_ratio", defaultValue: "\(store.onlineNodeCount)/\(store.nodes.count) online"))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())

            Button {
                Task { await store.refreshAll(silent: true) }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.caption.weight(.semibold))
                    .symbolEffect(.rotate, value: store.isLoading)
            }
            .buttonStyle(.borderless)
            .disabled(store.isLoading)
            .help("menubar.refresh_help")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var pendingRoutesBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(String(localized: "menubar.pending_routes_banner", defaultValue: "\(store.pendingRouteCount) pending routes"))
                .font(.caption.weight(.semibold))
            Spacer()
            Button("menubar.approve_all") {
                Task { await store.approveAllPendingRoutes() }
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            .controlSize(.mini)
            .disabled(store.isMutating)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.12))
    }

    private var filterRow: some View {
        HStack(spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("menubar.search_placeholder", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.caption)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))

            Toggle("menubar.online_only", isOn: $onlineOnly)
                .toggleStyle(.checkbox)
                .font(.caption)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func menuBarNodeRow(_ node: HSNode) -> some View {
        let isHovered = hoveredNodeID == node.id
        let isCopied = copiedNodeKey == node.id

        return HStack(spacing: 8) {
            ZStack(alignment: .bottomTrailing) {
                NodeIconAvatar(
                    node: node,
                    assignment: store.nodeIconAssignment(for: node),
                    size: 26
                )
                NodeStatusDot(status: node.status(), size: 7)
                    .offset(x: 2, y: 2)
            }

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(node.displayName)
                        .font(.callout.weight(.medium))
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
                        .font(.caption)
                        .foregroundStyle(isCopied ? .green : .primary)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .help(String(localized: "common.copy_item", defaultValue: "Copy \(ip)"))
            }

            if let fqdn = node.magicDNSName(baseDomain: store.effectiveMagicDNSDomain) {
                Button {
                    store.copyToClipboard(fqdn, label: fqdn)
                } label: {
                    Image(systemName: "globe")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .help(String(localized: "menubar.copy_magicdns_help", defaultValue: "Copy MagicDNS: \(fqdn)"))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            Color.primary.opacity(isHovered ? 0.08 : 0.03),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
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
                    .font(.caption)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(store.isProbingLatency || store.nodes.isEmpty)

            Button {
                store.presentAuthRegistrationSheet = true
                openMainAppWindow()
            } label: {
                Label("menubar.approve", systemImage: "person.badge.key")
                    .font(.caption)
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
        .padding(.vertical, 9)
    }

    private func openMainAppWindow() {
        openWindow(id: "main")
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
}
#endif
