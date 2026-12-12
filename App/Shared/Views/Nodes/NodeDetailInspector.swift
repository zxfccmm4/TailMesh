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

    var body: some View {
        Form {
            // Live Connection Path Hero
            Section {
                NodeConnectionPathCard(
                    node: node,
                    serverName: store.selectedProfile?.name ?? "Headscale",
                    latency: node.ipv4.flatMap { store.latencies[$0] },
                    isProbing: store.isProbingLatency,
                    iconAssignment: store.nodeIconAssignment(for: node)
                )

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(node.displayName)
                                .font(.headline)
                            if node.isExitNode {
                                BadgePill(text: String(localized: "common.exit_node", defaultValue: "Exit Node"), tone: .accent)
                            }
                        }
                        Text("#\(node.id)" + (node.name != node.displayName && !node.name.isEmpty ? " · \(node.name)" : ""))
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    LatencyBadge(
                        online: node.online,
                        result: node.ipv4.flatMap { store.latencies[$0] },
                        isProbing: store.isProbingLatency
                    )
                }
                .padding(.vertical, 2)
            }

            Section("nodes.detail.section.quick_actions") {
                Button {
                    AppleHaptics.light()
                    onCustomizeIcon(node)
                } label: {
                    HStack(spacing: 12) {
                        SettingsIconBadge(systemImage: "sparkles.rectangle.stack.fill", tint: .purple)
                        Text("nodes.action.customize_icon")
                            .foregroundStyle(.primary)
                        Spacer()
                        NodeIconAvatar(
                            node: node,
                            assignment: store.nodeIconAssignment(for: node),
                            size: 26
                        )
                    }
                }

                Button {
                    AppleHaptics.light()
                    onRename(node)
                } label: {
                    HStack(spacing: 12) {
                        SettingsIconBadge(systemImage: "pencil", tint: .blue)
                        Text("nodes.action.rename")
                            .foregroundStyle(.primary)
                        Spacer()
                    }
                }

                Button {
                    AppleHaptics.light()
                    onRoutes(node)
                } label: {
                    HStack(spacing: 12) {
                        SettingsIconBadge(systemImage: "point.3.connected.trianglepath.dotted", tint: .teal)
                        Text("nodes.action.routes")
                            .foregroundStyle(node.hasAnyRoutes ? .primary : .secondary)
                        Spacer()
                        if !node.pendingRoutes.isEmpty {
                            BadgePill(text: String(localized: "nodes.badge.pending_count", defaultValue: "\(node.pendingRoutes.count) pending"), tone: .warning)
                        } else if !node.approvedRoutes.isEmpty {
                            BadgePill(text: String(localized: "nodes.detail.routes_count", defaultValue: "\(node.approvedRoutes.count) routes"), tone: .success)
                        }
                    }
                }
                .disabled(!node.hasAnyRoutes)

                Button {
                    AppleHaptics.light()
                    onTags(node)
                } label: {
                    HStack(spacing: 12) {
                        SettingsIconBadge(systemImage: "tag.fill", tint: .indigo)
                        Text("nodes.action.edit_tags")
                            .foregroundStyle(.primary)
                        Spacer()
                        if !node.tags.isEmpty {
                            Text(String(localized: "nodes.detail.tags_count", defaultValue: "\(node.tags.count) tags"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Button {
                    AppleHaptics.light()
                    onExpiry(node)
                } label: {
                    HStack(spacing: 12) {
                        SettingsIconBadge(systemImage: "clock.fill", tint: .orange)
                        Text("nodes.action.manage_expiry")
                            .foregroundStyle(.primary)
                        Spacer()
                    }
                }

                if store.capabilities.supportsRemoteClientUpdate && node.online {
                    Button {
                        AppleHaptics.medium()
                        Task { await store.triggerClientUpdate(for: node) }
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIconBadge(systemImage: "arrow.down.circle.fill", tint: .green)
                            Text("nodes.action.remote_update_client")
                                .foregroundStyle(.primary)
                            Spacer()
                        }
                    }
                }
            }

            Section("nodes.detail.section.basic_info") {
                LabeledContent("nodes.field.id", value: "#\(node.id)")
                LabeledContent("nodes.field.hostname", value: node.name.isEmpty ? "—" : node.name)
                if let fqdn = node.magicDNSName(baseDomain: store.effectiveMagicDNSDomain) {
                    copyableRow("MagicDNS", value: fqdn)
                }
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

            Section("nodes.detail.section.network_routes") {
                if let ipv4 = node.ipv4 {
                    copyableRow("IPv4", value: ipv4)
                }
                if let ipv6 = node.ipv6 {
                    copyableRow("IPv6", value: ipv6)
                }
                let noneText = String(localized: "common.none", defaultValue: "None")
                LabeledContent("nodes.field.approved_routes", value: node.approvedRoutes.isEmpty ? noneText : node.approvedRoutes.joined(separator: ", "))
                LabeledContent("nodes.field.pending_routes", value: node.pendingRoutes.isEmpty ? noneText : node.pendingRoutes.joined(separator: ", "))
                LabeledContent("nodes.field.acl_tags", value: node.tags.isEmpty ? noneText : node.tags.joined(separator: ", "))
            }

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
        .navigationTitle(node.displayName)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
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
