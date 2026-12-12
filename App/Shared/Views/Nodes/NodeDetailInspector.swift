import SwiftUI
import HeadscaleKit

struct NodeDetailInspector: View {
    @Environment(AppStore.self) private var store

    let node: HSNode
    let onCustomizeIcon: (HSNode) -> Void
    let onRename: (HSNode) -> Void
    let onRoutes: (HSNode) -> Void
    let onTags: (HSNode) -> Void
    let onExpiry: (HSNode) -> Void
    let onDelete: (HSNode) -> Void

    @State private var copiedField: String?
    @State private var copiedPrimaryIP = false

    private var currentLatency: LatencyProbeResult? {
        node.ipv4.flatMap { store.latencies[$0] }
    }

    var body: some View {
        Form {
            // 1. Find My / Apple Contacts Identity Hero + 4-Button Quick Action Bar
            Section {
                VStack(spacing: 14) {
                    heroHeader

                    // Compact 4-Tile Action Grid
                    HStack(spacing: 8) {
                        quickActionTile(
                            title: copiedPrimaryIP
                                ? String(localized: "common.copied", defaultValue: "Copied")
                                : String(localized: "common.copy_ip", defaultValue: "Copy IP"),
                            systemImage: copiedPrimaryIP ? "checkmark" : "doc.on.doc",
                            tint: copiedPrimaryIP ? .green : .blue,
                            disabled: node.ipv4 == nil
                        ) {
                            if let ip = node.ipv4 {
                                AppleHaptics.light()
                                store.copyToClipboard(ip, label: ip)
                                copiedPrimaryIP = true
                                Task { @MainActor in
                                    try? await Task.sleep(for: .seconds(1.4))
                                    copiedPrimaryIP = false
                                }
                            }
                        }

                        quickActionTile(
                            title: String(localized: "nav.tab.routes", defaultValue: "Routes"),
                            systemImage: "point.3.connected.trianglepath.dotted",
                            tint: node.pendingRoutes.isEmpty ? .teal : .orange,
                            badgeCount: node.pendingRoutes.count,
                            disabled: !node.hasAnyRoutes
                        ) {
                            AppleHaptics.light()
                            onRoutes(node)
                        }

                        quickActionTile(
                            title: String(localized: "nodes.detail.quick.tags", defaultValue: "Tags"),
                            systemImage: "tag.fill",
                            tint: .indigo,
                            badgeCount: node.tags.count
                        ) {
                            AppleHaptics.light()
                            onTags(node)
                        }

                        quickActionTile(
                            title: String(localized: "nodes.field.expiry", defaultValue: "Expiry"),
                            systemImage: "clock.fill",
                            tint: .orange
                        ) {
                            AppleHaptics.light()
                            onExpiry(node)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))

            // 2. Calm Connection Path Summary
            Section("nodes.detail.section.connection_path") {
                NodeConnectionPathCard(
                    node: node,
                    serverName: store.selectedProfile?.name ?? "Headscale",
                    latency: currentLatency,
                    isProbing: store.isProbingLatency,
                    iconAssignment: store.nodeIconAssignment(for: node)
                )
            }

            // 3. Network & Routes
            Section("nodes.detail.section.network_routes") {
                if let ipv4 = node.ipv4 {
                    copyableRow("IPv4", value: ipv4)
                }
                if let ipv6 = node.ipv6 {
                    copyableRow("IPv6", value: ipv6)
                }
                if let fqdn = node.magicDNSName(baseDomain: store.effectiveMagicDNSDomain) {
                    copyableRow("MagicDNS", value: fqdn)
                }
                let noneText = String(localized: "common.none", defaultValue: "None")
                LabeledContent("nodes.field.approved_routes", value: node.approvedRoutes.isEmpty ? noneText : node.approvedRoutes.joined(separator: ", "))
                LabeledContent("nodes.field.pending_routes", value: node.pendingRoutes.isEmpty ? noneText : node.pendingRoutes.joined(separator: ", "))
                LabeledContent("nodes.field.acl_tags", value: node.tags.isEmpty ? noneText : node.tags.joined(separator: ", "))
            }

            // 4. DERP & Direct Endpoints
            if let e = node.enrichment, (!e.derpLatencies.isEmpty || !e.endpoints.isEmpty) {
                Section("nodes.detail.section.derp_endpoints") {
                    ForEach(e.derpLatencies.prefix(5), id: \.regionName) { derp in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) {
                                Text(derp.regionName)
                                    .font(.subheadline)
                                if derp.preferred {
                                    BadgePill(text: String(localized: "nodes.detail.primary_relay", defaultValue: "Preferred"), tone: .accent)
                                }
                                Spacer()
                                Text(String(format: "%.1f ms", derp.latencyMs))
                                    .font(.callout.monospacedDigit().weight(.medium))
                                    .foregroundStyle(derp.latencyMs < 50 ? .green : (derp.latencyMs < 120 ? .primary : .orange))
                            }
                            LatencyQualityBar(latencyMs: derp.latencyMs)
                        }
                        .padding(.vertical, 2)
                    }
                    ForEach(e.endpoints.prefix(3), id: \.self) { ep in
                        copyableRow(String(localized: "nodes.field.direct_endpoint", defaultValue: "Direct Endpoint"), value: ep)
                    }
                }
            }

            // 5. Device & Management
            Section("nodes.detail.section.basic_info") {
                LabeledContent("nodes.field.id", value: "#\(node.id)")
                LabeledContent("nodes.field.hostname", value: node.name.isEmpty ? "—" : node.name)
                LabeledContent("nodes.field.owner_user", value: node.userLabel)
                LabeledContent("nodes.field.register_method", value: node.registerMethod.localizedLabel)
                LabeledContent("nodes.field.created_at", value: TimeDisplay.absolute(node.createdAt))
                LabeledContent(
                    "nodes.field.last_seen",
                    value: node.online
                        ? String(localized: "nodes.detail.currently_online", defaultValue: "Online now")
                        : TimeDisplay.absolute(node.lastSeen)
                )
                LabeledContent(
                    "nodes.field.expiry",
                    value: node.enrichment?.keyExpiryDisabled == true || node.expiry == nil
                        ? String(localized: "nodes.detail.never_expires", defaultValue: "Never (Disabled)")
                        : TimeDisplay.absolute(node.expiry)
                )
            }

            if let e = node.enrichment {
                Section("nodes.detail.section.client_env") {
                    if let osName = e.osDisplayName {
                        LabeledContent("nodes.field.os", value: osName)
                    }
                    if let ver = e.clientVersion {
                        let suffix = e.updateAvailable
                            ? String(localized: "nodes.detail.update_available_suffix", defaultValue: " (Update Available)")
                            : ""
                        LabeledContent("nodes.field.tailscale_version", value: ver + suffix)
                    }
                    LabeledContent(
                        "Tailscale SSH",
                        value: e.sshEnabled
                            ? String(localized: "common.enabled", defaultValue: "Enabled")
                            : String(localized: "common.disabled", defaultValue: "Disabled")
                    )
                    if store.capabilities.supportsDeviceApproval {
                        Toggle("nodes.field.device_authorized", isOn: Binding(
                            get: { e.authorized },
                            set: { next in
                                AppleHaptics.medium()
                                Task { await store.setAuthorized(for: node, authorized: next) }
                            }
                        ))
                    }
                }
            }

            Section("nodes.detail.section.quick_actions") {
                Button {
                    AppleHaptics.light()
                    onRename(node)
                } label: {
                    Label("nodes.action.rename", systemImage: "pencil")
                }

                Button {
                    AppleHaptics.light()
                    onCustomizeIcon(node)
                } label: {
                    Label("nodes.action.customize_icon", systemImage: "sparkles.rectangle.stack")
                }

                if store.capabilities.supportsRemoteClientUpdate && node.online {
                    Button {
                        AppleHaptics.medium()
                        Task { await store.triggerClientUpdate(for: node) }
                    } label: {
                        Label("nodes.action.remote_update_client", systemImage: "arrow.down.circle")
                    }
                }
            }

            Section("nodes.detail.section.keys") {
                if !node.machineKey.isEmpty { copyableRow("Machine Key", value: node.machineKey) }
                if !node.nodeKey.isEmpty { copyableRow("Node Key", value: node.nodeKey) }
                if !node.discoKey.isEmpty { copyableRow("Disco Key", value: node.discoKey) }
                if let pk = node.preAuthKey {
                    let flags = [
                        pk.reusable
                            ? String(localized: "keys.flag.reusable", defaultValue: "Reusable")
                            : String(localized: "keys.flag.one_off", defaultValue: "One-off"),
                        pk.ephemeral
                            ? String(localized: "keys.flag.ephemeral", defaultValue: "Ephemeral")
                            : nil
                    ]
                    .compactMap { $0 }
                    .joined(separator: " · ")
                    LabeledContent("nodes.field.preauth_key", value: "#\(pk.id) · \(flags)")
                }
            }

            Section {
                Button(role: .destructive) {
                    AppleHaptics.warning()
                    onDelete(node)
                } label: {
                    HStack {
                        Spacer()
                        Label("nodes.detail.delete_node", systemImage: "trash")
                        Spacer()
                    }
                }
            }
        }
        .formStyle(.grouped)
        .scrollEdgeEffectStyle(.soft, for: .all)
        .navigationTitle(node.displayName)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { onRename(node) } label: {
                        Label("nodes.action.rename", systemImage: "pencil")
                    }
                    Button { onCustomizeIcon(node) } label: {
                        Label("nodes.action.customize_icon", systemImage: "sparkles.rectangle.stack")
                    }
                    Button {
                        Task { await store.probeLatencies() }
                    } label: {
                        Label("menu.probe_latency", systemImage: "waveform.path.ecg")
                    }
                    .disabled(store.isProbingLatency)
                } label: {
                    Label("common.more_actions", systemImage: "ellipsis.circle")
                }
            }
        }
        #endif
    }

    // MARK: - Identity Hero

    private var heroHeader: some View {
        VStack(spacing: 8) {
            Button {
                AppleHaptics.light()
                onCustomizeIcon(node)
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    NodeIconAvatar(
                        node: node,
                        assignment: store.nodeIconAssignment(for: node),
                        size: 58
                    )
                    NodeStatusDot(
                        status: node.status(),
                        size: 13,
                        ringColor: AppleSurface.groupedBackground
                    )
                    .offset(x: 3, y: 3)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("nodes.action.customize_icon")

            VStack(spacing: 3) {
                HStack(spacing: 6) {
                    Text(node.displayName)
                        .font(.title3.weight(.bold))
                        .lineLimit(1)
                    if node.isExitNode {
                        BadgePill(text: String(localized: "common.exit", defaultValue: "Exit"), tone: .accent)
                    }
                }

                HStack(spacing: 6) {
                    if let ip = node.ipv4 {
                        Text(ip)
                            .font(.footnote.monospaced().monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Text("·")
                        .foregroundStyle(.tertiary)
                    LatencyBadge(
                        online: node.online,
                        result: currentLatency,
                        isProbing: store.isProbingLatency,
                        compactPlain: true
                    )
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func quickActionTile(
        title: String,
        systemImage: String,
        tint: Color,
        badgeCount: Int = 0,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: systemImage)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(disabled ? Color.secondary.opacity(0.45) : tint)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 24, height: 22)

                    if badgeCount > 0 && !disabled {
                        Text("\(badgeCount)")
                            .font(.system(size: 9, weight: .bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(tint, in: Capsule())
                            .offset(x: 10, y: -4)
                    }
                }

                Text(title)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(disabled ? .tertiary : .primary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(AppleCardButtonStyle(pressedScale: 0.96))
        .disabled(disabled)
    }

    private func copyableRow(_ title: String, value: String) -> some View {
        let isCopied = copiedField == "\(title):\(value)"
        return LabeledContent(title) {
            Button {
                AppleHaptics.light()
                store.copyToClipboard(value, label: title)
                copiedField = "\(title):\(value)"
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(1.4))
                    if copiedField == "\(title):\(value)" {
                        copiedField = nil
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(value)
                        .font(.caption.monospaced())
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(isCopied ? .green : .secondary)
                        .contentTransition(.symbolEffect(.replace))
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(isCopied ? .green : .secondary)
            .animation(AppleMotion.snappy, value: isCopied)
        }
    }
}
