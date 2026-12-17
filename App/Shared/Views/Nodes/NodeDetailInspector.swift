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
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // 1. Centered Apple Contacts / Find My Identity Hero
                heroHeader

                // 2. 4-Button Apple Contacts Quick Action Row
                quickActionDeck

                // 3. Connection Path Card
                sectionBlock(title: String(localized: "nodes.detail.section.connection_path", defaultValue: "Connection Path")) {
                    NodeConnectionPathCard(
                        node: node,
                        serverName: store.selectedProfile?.name ?? "Headscale",
                        latency: currentLatency,
                        isProbing: store.isProbingLatency,
                        iconAssignment: store.nodeIconAssignment(for: node)
                    )
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }

                // 4. Network & Routes Card
                sectionBlock(title: String(localized: "nodes.detail.section.network_routes", defaultValue: "Network & Routes")) {
                    VStack(spacing: 0) {
                        var hasPreceding = false
                        if let ipv4 = node.ipv4 {
                            let _ = (hasPreceding = true)
                            copyableRow("IPv4", value: ipv4)
                        }
                        if let ipv6 = node.ipv6 {
                            if hasPreceding { AppleDivider(leadingInset: 16) }
                            let _ = (hasPreceding = true)
                            copyableRow("IPv6", value: ipv6)
                        }
                        if let fqdn = node.magicDNSName(baseDomain: store.effectiveMagicDNSDomain) {
                            if hasPreceding { AppleDivider(leadingInset: 16) }
                            let _ = (hasPreceding = true)
                            copyableRow("MagicDNS", value: fqdn)
                        }

                        if hasPreceding { AppleDivider(leadingInset: 16) }
                        approvedRoutesBlock

                        if !node.pendingRoutes.isEmpty {
                            AppleDivider(leadingInset: 16)
                            pendingRoutesBlock
                        }

                        AppleDivider(leadingInset: 16)
                        tagsBlock
                    }
                }

                // 5. DERP Relays & Direct Endpoints
                if let e = node.enrichment, (!e.derpLatencies.isEmpty || !e.endpoints.isEmpty) {
                    sectionBlock(title: String(localized: "nodes.detail.section.derp_endpoints", defaultValue: "DERP Relays & Endpoints")) {
                        VStack(spacing: 0) {
                            ForEach(Array(e.derpLatencies.prefix(5).enumerated()), id: \.element.regionName) { idx, derp in
                                if idx > 0 { AppleDivider(leadingInset: 16) }
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 6) {
                                        Text(derp.regionName)
                                            .font(.subheadline.weight(derp.preferred ? .semibold : .regular))
                                        if derp.preferred {
                                            BadgePill(text: String(localized: "nodes.detail.primary_relay", defaultValue: "Preferred"), tone: .accent)
                                        }
                                        Spacer()
                                        Text(String(format: "%.1f ms", derp.latencyMs))
                                            .font(.callout.monospacedDigit().weight(.semibold))
                                            .foregroundStyle(derp.latencyMs < 50 ? .green : (derp.latencyMs < 120 ? .primary : .orange))
                                    }
                                    LatencyQualityBar(latencyMs: derp.latencyMs)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                            }
                            ForEach(Array(e.endpoints.prefix(3).enumerated()), id: \.element) { idx, ep in
                                if !e.derpLatencies.isEmpty || idx > 0 { AppleDivider(leadingInset: 16) }
                                copyableRow(String(localized: "nodes.field.direct_endpoint", defaultValue: "Direct Endpoint"), value: ep)
                            }
                        }
                    }
                }

                // 6. Basic Device Metadata
                sectionBlock(title: String(localized: "nodes.detail.section.basic_info", defaultValue: "Device Info")) {
                    VStack(spacing: 0) {
                        keyValueRow(String(localized: "nodes.field.id", defaultValue: "ID"), value: "#\(node.id)", monospaced: true)
                        AppleDivider(leadingInset: 16)
                        keyValueRow(String(localized: "nodes.field.hostname", defaultValue: "Hostname"), value: node.name.isEmpty ? "—" : node.name, monospaced: true)
                        AppleDivider(leadingInset: 16)
                        keyValueRow(String(localized: "nodes.field.owner_user", defaultValue: "User"), value: node.userLabel)
                        AppleDivider(leadingInset: 16)
                        keyValueRow(String(localized: "nodes.field.register_method", defaultValue: "Registration"), value: node.registerMethod.localizedLabel)
                        AppleDivider(leadingInset: 16)
                        keyValueRow(String(localized: "nodes.field.created_at", defaultValue: "Created"), value: TimeDisplay.absolute(node.createdAt))
                        AppleDivider(leadingInset: 16)
                        keyValueRow(
                            String(localized: "nodes.field.last_seen", defaultValue: "Last Seen"),
                            value: node.online
                                ? String(localized: "nodes.detail.currently_online", defaultValue: "Online now")
                                : TimeDisplay.absolute(node.lastSeen)
                        )
                        AppleDivider(leadingInset: 16)
                        keyValueRow(
                            String(localized: "nodes.field.expiry", defaultValue: "Expiry"),
                            value: node.enrichment?.keyExpiryDisabled == true || node.expiry == nil
                                ? String(localized: "nodes.detail.never_expires", defaultValue: "Never (Disabled)")
                                : TimeDisplay.absolute(node.expiry)
                        )
                    }
                }

                // 7. Client Environment
                if let e = node.enrichment {
                    sectionBlock(title: String(localized: "nodes.detail.section.client_env", defaultValue: "Client Environment")) {
                        VStack(spacing: 0) {
                            if let osName = e.osDisplayName {
                                keyValueRow(String(localized: "nodes.field.os", defaultValue: "OS"), value: osName)
                                AppleDivider(leadingInset: 16)
                            }
                            if let ver = e.clientVersion {
                                let suffix = e.updateAvailable
                                    ? String(localized: "nodes.detail.update_available_suffix", defaultValue: " (Update Available)")
                                    : ""
                                keyValueRow(String(localized: "nodes.field.tailscale_version", defaultValue: "Client Version"), value: ver + suffix, monospaced: true)
                                AppleDivider(leadingInset: 16)
                            }
                            keyValueRow(
                                "Tailscale SSH",
                                value: e.sshEnabled
                                    ? String(localized: "common.enabled", defaultValue: "Enabled")
                                    : String(localized: "common.disabled", defaultValue: "Disabled")
                            )
                            if store.capabilities.supportsDeviceApproval {
                                AppleDivider(leadingInset: 16)
                                HStack {
                                    Text("nodes.field.device_authorized")
                                        .font(.body)
                                    Spacer()
                                    Toggle("", isOn: Binding(
                                        get: { e.authorized },
                                        set: { next in
                                            AppleHaptics.medium()
                                            Task { await store.setAuthorized(for: node, authorized: next) }
                                        }
                                    ))
                                    .labelsHidden()
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                            }
                        }
                    }
                }

                // 8. Management Actions
                sectionBlock(title: String(localized: "nodes.detail.section.quick_actions", defaultValue: "Management")) {
                    VStack(spacing: 0) {
                        actionListRow(title: String(localized: "nodes.action.rename", defaultValue: "Rename Node"), icon: "pencil") {
                            onRename(node)
                        }
                        AppleDivider(leadingInset: 50)
                        actionListRow(title: String(localized: "nodes.action.customize_icon", defaultValue: "Customize Icon"), icon: "sparkles.rectangle.stack") {
                            onCustomizeIcon(node)
                        }
                        if store.capabilities.supportsRemoteClientUpdate && node.online {
                            AppleDivider(leadingInset: 50)
                            actionListRow(title: String(localized: "nodes.action.remote_update_client", defaultValue: "Update Client Remotely"), icon: "arrow.down.circle") {
                                Task { await store.triggerClientUpdate(for: node) }
                            }
                        }
                    }
                }

                // 9. Cryptographic Keys
                sectionBlock(title: String(localized: "nodes.detail.section.keys", defaultValue: "Keys")) {
                    VStack(spacing: 0) {
                        var hasKey = false
                        if !node.machineKey.isEmpty {
                            let _ = (hasKey = true)
                            copyableRow("Machine Key", value: node.machineKey)
                        }
                        if !node.nodeKey.isEmpty {
                            if hasKey { AppleDivider(leadingInset: 16) }
                            let _ = (hasKey = true)
                            copyableRow("Node Key", value: node.nodeKey)
                        }
                        if !node.discoKey.isEmpty {
                            if hasKey { AppleDivider(leadingInset: 16) }
                            let _ = (hasKey = true)
                            copyableRow("Disco Key", value: node.discoKey)
                        }
                        if let pk = node.preAuthKey {
                            if hasKey { AppleDivider(leadingInset: 16) }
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
                            keyValueRow(String(localized: "nodes.field.preauth_key", defaultValue: "Pre-Auth Key"), value: "#\(pk.id) · \(flags)")
                        }
                    }
                }

                // 10. Destructive Action
                Button(role: .destructive) {
                    AppleHaptics.warning()
                    onDelete(node)
                } label: {
                    HStack(spacing: 7) {
                        Spacer()
                        Label("nodes.detail.delete_node", systemImage: "trash")
                            .font(.body.weight(.medium))
                        Spacer()
                    }
                    .foregroundStyle(.red)
                    .padding(.vertical, 14)
                    .appleCard()
                }
                .buttonStyle(AppleCardButtonStyle(pressedScale: 0.98))
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 36)
        }
        .background(AppleSurface.groupedBackground.ignoresSafeArea())
        .scrollEdgeEffectStyle(.soft, for: .all)
        .navigationTitle(node.displayName)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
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

    // MARK: - Centered Apple Contacts Hero Header

    private var heroHeader: some View {
        VStack(spacing: 10) {
            Button {
                AppleHaptics.light()
                onCustomizeIcon(node)
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    NodeIconAvatar(
                        node: node,
                        assignment: store.nodeIconAssignment(for: node),
                        size: 72
                    )
                    NodeStatusDot(
                        status: node.status(),
                        size: 15,
                        ringColor: AppleSurface.groupedBackground
                    )
                    .offset(x: 3, y: 3)
                }
            }
            .buttonStyle(AppleCardButtonStyle(pressedScale: 0.95))
            .accessibilityLabel("nodes.action.customize_icon")

            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Text(node.displayName)
                        .font(.title2.bold())
                        .lineLimit(1)
                    if node.isExitNode {
                        BadgePill(text: String(localized: "common.exit", defaultValue: "Exit"), tone: .accent, icon: "globe")
                    }
                }

                HStack(spacing: 8) {
                    if let ip = node.ipv4 {
                        CopyableIPButton(text: ip) {
                            store.copyToClipboard(ip, label: ip)
                        }
                    }

                    LatencyBadge(
                        online: node.online,
                        result: currentLatency,
                        isProbing: store.isProbingLatency
                    )
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    // MARK: - 4-Card Apple Contacts Quick Action Row

    private var quickActionDeck: some View {
        HStack(spacing: 10) {
            quickActionTile(
                title: copiedPrimaryIP
                    ? String(localized: "common.copied", defaultValue: "Copied")
                    : String(localized: "common.copy_ip", defaultValue: "Copy IP"),
                systemImage: copiedPrimaryIP ? "checkmark" : "doc.on.doc",
                tint: copiedPrimaryIP ? .green : .accentColor,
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
                tint: node.pendingRoutes.isEmpty ? .accentColor : .orange,
                badgeCount: node.pendingRoutes.count,
                disabled: !node.hasAnyRoutes
            ) {
                AppleHaptics.light()
                onRoutes(node)
            }

            quickActionTile(
                title: String(localized: "nodes.detail.quick.tags", defaultValue: "Tags"),
                systemImage: "tag.fill",
                tint: .accentColor,
                badgeCount: node.tags.count
            ) {
                AppleHaptics.light()
                onTags(node)
            }

            quickActionTile(
                title: String(localized: "nodes.field.expiry", defaultValue: "Expiry"),
                systemImage: "clock.fill",
                tint: .accentColor
            ) {
                AppleHaptics.light()
                onExpiry(node)
            }
        }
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
            VStack(spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: systemImage)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(disabled ? Color.secondary.opacity(0.4) : tint)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 26, height: 22)

                    if badgeCount > 0 && !disabled {
                        Text("\(badgeCount)")
                            .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4.5)
                            .padding(.vertical, 1)
                            .background(tint, in: Capsule())
                            .offset(x: 11, y: -5)
                    }
                }

                Text(title)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(disabled ? .tertiary : .primary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .appleCard(cornerRadius: 16)
            .opacity(disabled ? 0.55 : 1.0)
        }
        .buttonStyle(AppleCardButtonStyle(pressedScale: 0.96))
        .disabled(disabled)
    }

    // MARK: - Routes & Tags Blocks

    private var approvedRoutesBlock: some View {
        Group {
            if node.approvedRoutes.isEmpty {
                keyValueRow(String(localized: "nodes.field.approved_routes", defaultValue: "Approved Routes"), value: String(localized: "common.none", defaultValue: "None"))
            } else {
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Text("nodes.field.approved_routes")
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("\(node.approvedRoutes.count)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    FlowTagLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                        ForEach(node.approvedRoutes, id: \.self) { route in
                            Button {
                                AppleHaptics.light()
                                store.copyToClipboard(route, label: route)
                            } label: {
                                let isExit = route == "0.0.0.0/0" || route == "::/0"
                                BadgePill(
                                    text: route,
                                    tone: isExit ? .accent : .success,
                                    icon: isExit ? "globe" : "checkmark",
                                    monospaced: true
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
        }
    }

    private var pendingRoutesBlock: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("nodes.field.pending_routes")
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                Spacer()
                Button("nav.tab.routes") {
                    AppleHaptics.light()
                    onRoutes(node)
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.bordered)
                .tint(.orange)
                .controlSize(.mini)
            }
            FlowTagLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                ForEach(node.pendingRoutes, id: \.self) { route in
                    BadgePill(text: route, tone: .warning, icon: "clock", monospaced: true)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var tagsBlock: some View {
        Group {
            if node.tags.isEmpty {
                keyValueRow(String(localized: "nodes.field.acl_tags", defaultValue: "ACL Tags"), value: String(localized: "common.none", defaultValue: "None"))
            } else {
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Text("nodes.field.acl_tags")
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("\(node.tags.count)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    FlowTagLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                        ForEach(node.tags, id: \.self) { tag in
                            Button {
                                AppleHaptics.light()
                                store.copyToClipboard(tag, label: tag)
                            } label: {
                                BadgePill(text: tag, tone: .accent, icon: "tag.fill", monospaced: true)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
        }
    }

    // MARK: - Section & Row Helpers

    private func sectionBlock<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 12)

            content()
                .appleCard()
        }
    }

    private func keyValueRow(_ title: String, value: String, monospaced: Bool = false) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.body)
                .foregroundStyle(.primary)
            Spacer(minLength: 8)
            Text(value)
                .font(monospaced ? .footnote.monospaced() : .body)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 44)
    }

    private func actionListRow(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button {
            AppleHaptics.light()
            action()
        } label: {
            HStack(spacing: 12) {
                AppleRowSymbol(systemImage: icon, tint: .accentColor)
                Text(title)
                    .font(.body)
                    .foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func copyableRow(_ title: String, value: String) -> some View {
        let isCopied = copiedField == "\(title):\(value)"
        return HStack(spacing: 10) {
            Text(title)
                .font(.body)
                .foregroundStyle(.primary)
                .layoutPriority(1)
            Spacer(minLength: 8)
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
                HStack(spacing: 5) {
                    Text(value)
                        .font(.caption.monospaced())
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(isCopied ? .green : .secondary)
                        .contentTransition(.symbolEffect(.replace))
                }
                .padding(.horizontal, 8.5)
                .padding(.vertical, 4)
                .background(
                    isCopied ? Color.green.opacity(0.13) : AppleSurface.subtleFill,
                    in: Capsule()
                )
            }
            .buttonStyle(.plain)
            .foregroundStyle(isCopied ? .green : .secondary)
            .animation(AppleMotion.snappy, value: isCopied)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 44)
    }
}
