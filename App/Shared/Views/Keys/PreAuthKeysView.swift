import SwiftUI
import HeadscaleKit

enum KeyFilter: String, CaseIterable, Identifiable {
    case all
    case active
    case used
    case expired

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return String(localized: "common.all", defaultValue: "All")
        case .active: return String(localized: "common.active", defaultValue: "Active")
        case .used: return String(localized: "common.used", defaultValue: "Used")
        case .expired: return String(localized: "common.expired", defaultValue: "Expired")
        }
    }
}

struct PreAuthKeysView: View {
    @Environment(AppStore.self) private var store

    @State private var filter: KeyFilter = .all
    @State private var revokingKey: HSPreAuthKey?
    @State private var inspectingKey: HSPreAuthKey?

    private var filteredKeys: [HSPreAuthKey] {
        store.preAuthKeys
            .filter { key in
                switch filter {
                case .all: return true
                case .active: return key.status() == .active
                case .used: return key.status() == .used
                case .expired: return key.status() == .expired
                }
            }
            .sorted { (Int($0.id) ?? 0) > (Int($1.id) ?? 0) }
    }

    var body: some View {
        VStack(spacing: 0) {
            filterStrip
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(SlackWater.canvas)

            SlackHairline()

            if filteredKeys.isEmpty {
                ContentUnavailableView(
                    store.preAuthKeys.isEmpty
                        ? String(localized: "keys.preauth.empty_title", defaultValue: "No Pre-Auth Keys")
                        : String(localized: "keys.preauth.empty_filtered_title", defaultValue: "No Keys Match Filter"),
                    systemImage: "key",
                    description: Text(
                        store.preAuthKeys.isEmpty
                            ? String(localized: "keys.preauth.empty_mac_desc", defaultValue: "Click the top-right button to create a Pre-Auth Key with a tailscale up command and QR code.")
                            : String(localized: "keys.preauth.empty_filtered_desc", defaultValue: "Switch filters to view keys in other states.")
                    )
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(SlackWater.canvas)
            } else {
                #if os(macOS)
                macOSTable
                #else
                iOSList
                #endif
            }

            footerNotice
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    Task { await store.refreshAll(silent: false) }
                } label: {
                    Label("common.refresh", systemImage: "arrow.clockwise")
                        .symbolEffect(.rotate, value: store.isLoading)
                }
                .disabled(store.isLoading)

                Button {
                    store.presentCreateKeySheet = true
                } label: {
                    Label("keys.create.title", systemImage: "plus")
                }
                .disabled(store.users.isEmpty)
            }
        }
        .sheet(item: $inspectingKey) { key in
            CredentialSecretSheet(target: .preAuth(key))
                .environment(store)
        }
        .confirmationDialog(
            String(localized: "keys.preauth.revoke_confirm.title", defaultValue: "Revoke Pre-Auth Key #\(revokingKey?.id ?? "")?"),
            isPresented: Binding(
                get: { revokingKey != nil },
                set: { if !$0 { revokingKey = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("common.confirm_revoke", role: .destructive) {
                if let key = revokingKey {
                    Task { await store.expirePreAuthKey(key) }
                }
            }
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("keys.preauth.revoke_confirm.message")
        }
    }

    private var filterStrip: some View {
        SlackFilterRail(spacing: 6) {
            ForEach(KeyFilter.allCases) { item in
                let dot: Color? = {
                    switch item {
                    case .all: return nil
                    case .active: return SlackWater.healthyGreen
                    case .used: return SlackWater.tertiary
                    case .expired: return SlackWater.nowRed
                    }
                }()
                SlackFilterChip(
                    title: item.title,
                    count: count(for: item),
                    dotColor: dot,
                    isSelected: filter == item
                ) {
                    filter = (filter == item && item != .all) ? .all : item
                }
            }
        }
    }

    #if os(macOS)
    private var macOSTable: some View {
        Table(filteredKeys) {
            TableColumn("ID") { key in
                Text("#\(key.id)")
                    .font(SlackType.monoMicro)
                    .foregroundStyle(SlackWater.secondary)
            }
            .width(min: 46, ideal: 56)

            TableColumn("keys.col.prefix") { key in
                Text(key.displayPrefix.isEmpty ? "—" : key.displayPrefix)
                    .font(SlackType.monoCaption)
                    .foregroundStyle(SlackWater.ink)
                    .textSelection(.enabled)
            }
            .width(min: 150, ideal: 210)

            TableColumn("nodes.col.user") { key in
                Text(key.user?.primaryLabel ?? "—")
                    .font(.callout)
            }
            .width(min: 80, ideal: 110)

            TableColumn("keys.col.type") { key in
                HStack(spacing: 4) {
                    BadgePill(
                        text: key.reusable
                            ? String(localized: "keys.flag.reusable", defaultValue: "Reusable")
                            : String(localized: "keys.flag.one_off", defaultValue: "One-off"),
                        tone: key.reusable ? .accent : .neutral
                    )
                    if key.ephemeral {
                        BadgePill(text: String(localized: "keys.flag.ephemeral", defaultValue: "Ephemeral"), tone: .warning)
                    }
                }
            }
            .width(min: 100, ideal: 130)

            TableColumn("nodes.field.acl_tags") { key in
                if key.aclTags.isEmpty {
                    Text("—").foregroundStyle(SlackWater.tertiary)
                } else {
                    HStack(spacing: 4) {
                        ForEach(key.aclTags.prefix(2), id: \.self) { tag in
                            BadgePill(text: tag, tone: .neutral, monospaced: true)
                        }
                        if key.aclTags.count > 2 {
                            BadgePill(text: "+\(key.aclTags.count - 2)", tone: .neutral)
                        }
                    }
                }
            }
            .width(min: 110, ideal: 150)

            TableColumn("nodes.col.status") { key in
                PreAuthStatusBadge(status: key.status())
            }
            .width(min: 66, ideal: 78)

            TableColumn("keys.field.expires_at") { key in
                Text(TimeDisplay.absolute(key.expiration))
                    .font(.caption)
                    .foregroundStyle(SlackWater.secondary)
            }
            .width(min: 130, ideal: 155)

            TableColumn("nodes.col.actions") { key in
                HStack(spacing: 6) {
                    Button(
                        store.savedSecret(for: key) != nil
                            ? String(localized: "keys.action.view", defaultValue: "View")
                            : String(localized: "keys.action.backfill", defaultValue: "Backfill")
                    ) {
                        inspectingKey = key
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    if key.status() == .active {
                        Button("common.revoke", role: .destructive) {
                            revokingKey = key
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }
            .width(min: 122, ideal: 138)
        }
    }
    #endif

    #if os(iOS)
    private var iOSList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(filteredKeys.enumerated()), id: \.element.id) { idx, key in
                    if idx > 0 { SlackHairline(leadingInset: 16) }
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("#\(key.id)")
                                .font(SlackType.monoMicro)
                                .foregroundStyle(SlackWater.secondary)
                            Text(key.user?.primaryLabel ?? "—")
                                .font(SlackType.primaryRow)
                                .foregroundStyle(SlackWater.ink)
                            Spacer()
                            PreAuthStatusBadge(status: key.status())
                        }
                        Text(key.displayPrefix.isEmpty ? "—" : key.displayPrefix)
                            .font(SlackType.monoCaption)
                            .foregroundStyle(SlackWater.secondary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }
            }
            .slackCard()
            .padding(16)
        }
        .background(SlackWater.canvas)
    }
    #endif

    private var footerNotice: some View {
        VStack(spacing: 0) {
            SlackHairline()
            HStack {
                Text(String(localized: "keys.preauth.footer_count", defaultValue: "\(filteredKeys.count) key records"))
                Spacer()
                Text("keys.preauth.footer_mac_hint")
            }
            .font(.caption)
            .foregroundStyle(SlackWater.secondary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(SlackWater.tabBar)
        }
    }

    private func count(for filter: KeyFilter) -> Int {
        switch filter {
        case .all: return store.preAuthKeys.count
        case .active: return store.preAuthKeys.filter { $0.status() == .active }.count
        case .used: return store.preAuthKeys.filter { $0.status() == .used }.count
        case .expired: return store.preAuthKeys.filter { $0.status() == .expired }.count
        }
    }
}
