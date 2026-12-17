import SwiftUI
import HeadscaleKit

struct CredentialsHubView: View {
    enum TabKind: String, CaseIterable, Identifiable {
        case preAuth
        case apiKeys
        case oauthClients

        var id: String { rawValue }

        var title: String {
            switch self {
            case .preAuth: return String(localized: "keys.tab.preauth", defaultValue: "Pre-Auth")
            case .apiKeys: return String(localized: "keys.tab.api_keys", defaultValue: "API Keys")
            case .oauthClients: return "OAuth"
            }
        }
    }

    @Environment(AppStore.self) private var store
    @Environment(TailMeshAssistantController.self) private var assistantController
    @State private var selectedTab: TabKind = .preAuth
    @State private var showCreateAPIKey = false
    @State private var showCreateOAuthClient = false

    @State private var revokingPreAuthKey: HSPreAuthKey?
    @State private var expiringAPIKey: HSAPIKey?
    @State private var deletingAPIKey: HSAPIKey?
    @State private var revokingOAuthClient: HSOAuthClient?
    @State private var preAuthFilter: KeyFilter = .all
    @State private var inspectingCredential: InspectableCredential?

    private var navigationSubtitleText: String {
        switch selectedTab {
        case .preAuth:
            return String(localized: "keys.preauth.footer_count", defaultValue: "\(store.preAuthKeys.count) key records")
        case .apiKeys:
            return String(localized: "keys.apikey.footer_count", defaultValue: "\(store.apiKeys.count) API keys")
        case .oauthClients:
            return String(localized: "keys.oauth.section_header", defaultValue: "OAuth 2.0 Clients (\(store.oauthClients.count))")
        }
    }

    var body: some View {
        Group {
            #if os(macOS)
            macOSContent
            #else
            iOSContent
            #endif
        }
        .navigationTitle("nav.tab.keys")
        #if os(macOS)
        .navigationSubtitle(navigationSubtitleText)
        #endif
        .sheet(isPresented: $showCreateAPIKey) {
            CreateAPIKeySheet()
                .environment(store)
        }
        .sheet(isPresented: $showCreateOAuthClient) {
            CreateOAuthClientSheet()
                .environment(store)
        }
        .sheet(item: $inspectingCredential) { item in
            CredentialSecretSheet(target: item)
                .environment(store)
        }
    }

    // MARK: - iOS Slack Water Unified Credentials Hub

    #if os(iOS)
    private var iOSContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SlackSegmentedControl(
                    items: TabKind.allCases,
                    selection: $selectedTab,
                    title: \.title
                )

                switch selectedTab {
                case .preAuth:
                    iOSPreAuthSections
                case .apiKeys:
                    iOSAPIKeysSections
                case .oauthClients:
                    iOSOAuthSections
                }
            }
            .padding(.horizontal, SlackSpacing.screenMargin)
            .padding(.top, 10)
            .padding(.bottom, 32)
        }
        .background(SlackWater.canvas.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await store.refreshAll(silent: true)
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    AppleHaptics.light()
                    store.presentAuthRegistrationSheet = true
                } label: {
                    Label("keys.hub.device_approval", systemImage: "person.badge.key")
                }

                Button {
                    AppleHaptics.light()
                    triggerPrimaryCreate()
                } label: {
                    Label("common.new", systemImage: "plus")
                }
                .disabled(!canCreateInActiveTab)
            }
        }
        .confirmationDialog(
            String(localized: "keys.preauth.revoke_confirm.title", defaultValue: "Revoke Pre-Auth Key #\(revokingPreAuthKey?.id ?? "")?"),
            isPresented: Binding(get: { revokingPreAuthKey != nil }, set: { if !$0 { revokingPreAuthKey = nil } }),
            titleVisibility: .visible
        ) {
            Button("common.confirm_revoke", role: .destructive) {
                if let key = revokingPreAuthKey {
                    AppleHaptics.warning()
                    Task { await store.expirePreAuthKey(key) }
                }
            }
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("keys.preauth.revoke_confirm.message")
        }
        .confirmationDialog(
            String(localized: "keys.apikey.expire_confirm.title", defaultValue: "Expire API Key #\(expiringAPIKey?.id ?? "") immediately?"),
            isPresented: Binding(get: { expiringAPIKey != nil }, set: { if !$0 { expiringAPIKey = nil } }),
            titleVisibility: .visible
        ) {
            Button("common.confirm_expire", role: .destructive) {
                if let key = expiringAPIKey {
                    AppleHaptics.warning()
                    Task { await store.expireAPIKey(key) }
                }
            }
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("keys.apikey.expire_confirm.message")
        }
        .confirmationDialog(
            String(localized: "keys.apikey.delete_confirm.title", defaultValue: "Permanently delete API Key #\(deletingAPIKey?.id ?? "")?"),
            isPresented: Binding(get: { deletingAPIKey != nil }, set: { if !$0 { deletingAPIKey = nil } }),
            titleVisibility: .visible
        ) {
            Button("common.confirm_delete", role: .destructive) {
                if let key = deletingAPIKey {
                    AppleHaptics.warning()
                    Task { await store.deleteAPIKey(key) }
                }
            }
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("keys.apikey.delete_confirm.message")
        }
        .confirmationDialog(
            String(localized: "keys.oauth.revoke_confirm.title", defaultValue: "Revoke OAuth Client “\(revokingOAuthClient?.description ?? revokingOAuthClient?.id ?? "")”?"),
            isPresented: Binding(get: { revokingOAuthClient != nil }, set: { if !$0 { revokingOAuthClient = nil } }),
            titleVisibility: .visible
        ) {
            Button("common.confirm_revoke", role: .destructive) {
                if let client = revokingOAuthClient {
                    AppleHaptics.warning()
                    Task { await store.deleteOAuthClient(client) }
                }
            }
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("keys.oauth.revoke_confirm.message")
        }
    }

    private var canCreateInActiveTab: Bool {
        switch selectedTab {
        case .preAuth: return !store.users.isEmpty
        case .apiKeys: return true
        case .oauthClients: return store.capabilities.supportsOAuthClients
        }
    }

    private func triggerPrimaryCreate() {
        switch selectedTab {
        case .preAuth:
            store.presentCreateKeySheet = true
        case .apiKeys:
            showCreateAPIKey = true
        case .oauthClients:
            showCreateOAuthClient = true
        }
    }

    @ViewBuilder
    private var iOSPreAuthSections: some View {
        let all = store.preAuthKeys.count
        let active = store.preAuthKeys.filter { $0.status() == .active }.count
        let used = store.preAuthKeys.filter { $0.status() == .used }.count
        let expired = store.preAuthKeys.filter { $0.status() == .expired }.count
        let filtered = store.preAuthKeys
            .filter { key in
                switch preAuthFilter {
                case .all: return true
                case .active: return key.status() == .active
                case .used: return key.status() == .used
                case .expired: return key.status() == .expired
                }
            }
            .sorted { (Int($0.id) ?? 0) > (Int($1.id) ?? 0) }

        SlackFilterRail(spacing: 6) {
            SlackFilterChip(title: KeyFilter.all.title, count: all, isSelected: preAuthFilter == .all) {
                preAuthFilter = .all
            }
            SlackFilterChip(title: KeyFilter.active.title, count: active, dotColor: SlackWater.healthyGreen, isSelected: preAuthFilter == .active) {
                preAuthFilter = (preAuthFilter == .active) ? .all : .active
            }
            SlackFilterChip(title: KeyFilter.used.title, count: used, dotColor: SlackWater.tertiary, isSelected: preAuthFilter == .used) {
                preAuthFilter = (preAuthFilter == .used) ? .all : .used
            }
            SlackFilterChip(title: KeyFilter.expired.title, count: expired, dotColor: SlackWater.nowRed, isSelected: preAuthFilter == .expired) {
                preAuthFilter = (preAuthFilter == .expired) ? .all : .expired
            }
        }

        HStack {
            Text(String(localized: "common.section_count", defaultValue: "\(preAuthFilter.title) (\(filtered.count))"))
                .font(.system(size: 14.5, weight: .semibold))
                .foregroundStyle(SlackWater.text)
            Spacer()
        }
        .padding(.horizontal, 2)

        if filtered.isEmpty {
            ContentUnavailableView {
                Label(
                    store.preAuthKeys.isEmpty
                        ? String(localized: "keys.preauth.empty_title", defaultValue: "No Pre-Auth Keys")
                        : String(localized: "keys.preauth.empty_filtered_title", defaultValue: "No Keys Match Filter"),
                    systemImage: "key"
                )
            } description: {
                Text(
                    store.preAuthKeys.isEmpty
                        ? String(localized: "keys.preauth.empty_ios_desc", defaultValue: "Create a Pre-Auth Key for a ready-to-run join command and QR code.")
                        : String(localized: "keys.preauth.empty_filtered_desc", defaultValue: "Switch filters to view keys in other states.")
                )
            } actions: {
                if store.preAuthKeys.isEmpty && !store.users.isEmpty {
                    Button("keys.create.title") {
                        store.presentCreateKeySheet = true
                    }
                    .buttonStyle(SlackPrimaryButtonStyle(compact: true))
                }
            }
            .padding(.vertical, 28)
            .frame(maxWidth: .infinity)
            .slackCard()
        } else {
            LazyVStack(spacing: 0) {
                ForEach(Array(filtered.enumerated()), id: \.element.id) { idx, key in
                    let hasSaved = store.savedSecret(for: key) != nil
                    let isInactive = key.status() != .active
                    if idx > 0 { SlackHairline(leadingInset: 36) }
                    Button {
                        AppleHaptics.light()
                        inspectingCredential = .preAuth(key)
                    } label: {
                        HStack(spacing: 12) {
                            keyStatusIndicator(key.status())

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(key.user?.primaryLabel ?? "—")
                                        .font(.system(size: 15.5, weight: isInactive ? .regular : .semibold))
                                        .foregroundStyle(isInactive ? SlackWater.secondary : SlackWater.ink)
                                    Text("#\(key.id)")
                                        .font(SlackType.monoMicro)
                                        .foregroundStyle(SlackWater.tertiary)
                                    Spacer()
                                    if hasSaved {
                                        Image(systemName: "lock.fill")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(SlackWater.blue)
                                            .accessibilityLabel("keys.badge.viewable")
                                    }
                                    PreAuthStatusBadge(status: key.status())
                                }

                                Text(key.displayPrefix.isEmpty ? "—" : key.displayPrefix)
                                    .font(SlackType.monoCaption)
                                    .foregroundStyle(isInactive ? SlackWater.tertiary : SlackWater.secondary)
                                    .lineLimit(1)

                                Text(preAuthMetadataSummary(for: key))
                                    .font(.system(size: 12))
                                    .foregroundStyle(SlackWater.tertiary)
                                    .lineLimit(1)
                            }

                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(SlackWater.tertiary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(SlackQuietButtonStyle())
                    .contextMenu {
                        Button {
                            inspectingCredential = .preAuth(key)
                        } label: {
                            Label("keys.action.view", systemImage: "eye")
                        }
                        if key.status() == .active {
                            Button(role: .destructive) {
                                revokingPreAuthKey = key
                            } label: {
                                Label("common.revoke", systemImage: "xmark.shield")
                            }
                        }
                    }
                }
            }
            .slackCard()
        }
    }

    @ViewBuilder
    private func keyStatusIndicator(_ status: HSKeyStatus) -> some View {
        switch status {
        case .active:
            SlackTriangleMarker(direction: .up, color: SlackWater.highBlue, size: 8.5)
                .frame(width: 14)
        case .used:
            Circle()
                .fill(SlackWater.tertiary)
                .frame(width: 6.5, height: 6.5)
                .frame(width: 14)
        case .expired:
            SlackTriangleMarker(direction: .down, color: SlackWater.lowRed, size: 8.5)
                .frame(width: 14)
        }
    }

    private func preAuthMetadataSummary(for key: HSPreAuthKey) -> String {
        var parts: [String] = [
            key.reusable
                ? String(localized: "keys.flag.reusable", defaultValue: "Reusable")
                : String(localized: "keys.flag.one_off", defaultValue: "One-off")
        ]
        if key.ephemeral {
            parts.append(String(localized: "keys.flag.ephemeral", defaultValue: "Ephemeral"))
        }
        if let tag = key.aclTags.first {
            parts.append(tag)
        }
        if key.expiration != nil {
            parts.append(TimeDisplay.absolute(key.expiration))
        }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var iOSAPIKeysSections: some View {
        let sortedKeys = store.apiKeys.sorted { (Int($0.id) ?? 0) > (Int($1.id) ?? 0) }

        Text(String(localized: "keys.apikey.section_header", defaultValue: "Control Plane API Keys (\(sortedKeys.count))"))
            .font(.system(size: 14.5, weight: .semibold))
            .foregroundStyle(SlackWater.text)
            .padding(.horizontal, 2)

        if sortedKeys.isEmpty {
            ContentUnavailableView {
                Label("keys.apikey.empty_title", systemImage: "key.horizontal")
            } description: {
                Text("keys.apikey.empty_desc")
            } actions: {
                Button("keys.apikey.new_button") { showCreateAPIKey = true }
                    .buttonStyle(SlackPrimaryButtonStyle(compact: true))
            }
            .padding(.vertical, 28)
            .frame(maxWidth: .infinity)
            .slackCard()
        } else {
            LazyVStack(spacing: 0) {
                ForEach(Array(sortedKeys.enumerated()), id: \.element.id) { idx, key in
                    let hasSaved = store.savedSecret(for: key) != nil
                    let expired = key.isExpired()
                    if idx > 0 { SlackHairline(leadingInset: 36) }
                    Button {
                        AppleHaptics.light()
                        inspectingCredential = .apiKey(key)
                    } label: {
                        HStack(spacing: 12) {
                            SlackTriangleMarker(
                                direction: expired ? .down : .up,
                                color: expired ? SlackWater.lowRed : SlackWater.highBlue,
                                size: 8.5
                            )
                            .frame(width: 14)

                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(key.prefix)
                                        .font(SlackType.monoRow)
                                        .foregroundStyle(expired ? SlackWater.secondary : SlackWater.ink)
                                        .lineLimit(1)
                                    Spacer()
                                    if hasSaved {
                                        Image(systemName: "lock.fill")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(SlackWater.blue)
                                            .accessibilityLabel("keys.badge.viewable")
                                    }
                                    BadgePill(
                                        text: expired
                                            ? String(localized: "common.expired", defaultValue: "Expired")
                                            : String(localized: "common.active", defaultValue: "Active"),
                                        tone: expired ? .danger : .success
                                    )
                                }
                                HStack {
                                    Text(String(localized: "keys.apikey.created_row", defaultValue: "#\(key.id) · Created \(TimeDisplay.absolute(key.createdAt))"))
                                    Spacer()
                                    Text(
                                        key.expiration == nil
                                            ? String(localized: "common.permanent", defaultValue: "Never")
                                            : TimeDisplay.absolute(key.expiration)
                                    )
                                }
                                .font(.system(size: 12))
                                .foregroundStyle(SlackWater.secondary)
                            }

                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(SlackWater.tertiary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(SlackQuietButtonStyle())
                    .contextMenu {
                        Button { inspectingCredential = .apiKey(key) } label: {
                            Label("keys.action.view", systemImage: "eye")
                        }
                        if !expired {
                            Button { expiringAPIKey = key } label: {
                                Label("common.expire", systemImage: "clock.badge.xmark")
                            }
                        }
                        Button(role: .destructive) { deletingAPIKey = key } label: {
                            Label("common.delete", systemImage: "trash")
                        }
                    }
                }
            }
            .slackCard()
        }
    }

    @ViewBuilder
    private var iOSOAuthSections: some View {
        Text(String(localized: "keys.oauth.section_header", defaultValue: "OAuth 2.0 Clients (\(store.oauthClients.count))"))
            .font(.system(size: 14.5, weight: .semibold))
            .foregroundStyle(SlackWater.text)
            .padding(.horizontal, 2)

        if !store.capabilities.supportsOAuthClients {
            ContentUnavailableView(
                "keys.oauth.unsupported_title",
                systemImage: "lock.slash",
                description: Text("keys.oauth.unsupported_desc")
            )
            .padding(.vertical, 28)
            .frame(maxWidth: .infinity)
            .slackCard()
        } else if store.oauthClients.isEmpty {
            ContentUnavailableView {
                Label("keys.oauth.empty_title", systemImage: "person.badge.shield.checkmark")
            } description: {
                Text("keys.oauth.empty_ios_desc")
            } actions: {
                Button("keys.oauth.new_button") { showCreateOAuthClient = true }
                    .buttonStyle(SlackPrimaryButtonStyle(compact: true))
            }
            .padding(.vertical, 28)
            .frame(maxWidth: .infinity)
            .slackCard()
        } else {
            LazyVStack(spacing: 0) {
                ForEach(Array(store.oauthClients.enumerated()), id: \.element.id) { idx, client in
                    let hasSaved = store.savedSecret(for: client) != nil
                    let active = client.isActive()
                    if idx > 0 { SlackHairline(leadingInset: 36) }
                    Button {
                        AppleHaptics.light()
                        inspectingCredential = .oauth(client)
                    } label: {
                        HStack(spacing: 12) {
                            SlackTriangleMarker(
                                direction: active ? .up : .down,
                                color: active ? SlackWater.highBlue : SlackWater.lowRed,
                                size: 8.5
                            )
                            .frame(width: 14)

                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 6) {
                                    Text(client.description ?? client.id)
                                        .font(.system(size: 15.5, weight: active ? .semibold : .regular))
                                        .foregroundStyle(active ? SlackWater.ink : SlackWater.secondary)
                                        .lineLimit(1)
                                    Spacer()
                                    if hasSaved {
                                        Image(systemName: "lock.fill")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(SlackWater.blue)
                                            .accessibilityLabel("keys.badge.viewable")
                                    }
                                    BadgePill(
                                        text: active
                                            ? String(localized: "common.active", defaultValue: "Active")
                                            : String(localized: "common.invalid", defaultValue: "Inactive"),
                                        tone: active ? .success : .danger
                                    )
                                }
                                Text(client.id)
                                    .font(SlackType.monoMicro)
                                    .foregroundStyle(SlackWater.secondary)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 4) {
                                        ForEach(client.scopes, id: \.self) { scope in
                                            BadgePill(text: scope, tone: .accent, monospaced: true)
                                        }
                                        ForEach(client.tags, id: \.self) { tag in
                                            BadgePill(text: tag, tone: .neutral, monospaced: true)
                                        }
                                    }
                                }
                            }

                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(SlackWater.tertiary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(SlackQuietButtonStyle())
                    .contextMenu {
                        Button { inspectingCredential = .oauth(client) } label: {
                            Label("keys.action.view", systemImage: "eye")
                        }
                        if active {
                            Button(role: .destructive) { revokingOAuthClient = client } label: {
                                Label("common.revoke", systemImage: "xmark.shield")
                            }
                        }
                    }
                }
            }
            .slackCard()
        }
    }
    #endif

    // MARK: - macOS Split Hub

    #if os(macOS)
    private var macOSContent: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                SlackSegmentedControl(
                    items: TabKind.allCases,
                    selection: $selectedTab,
                    title: \.title
                )
                .frame(maxWidth: 340)

                Spacer()

                Button {
                    store.presentAuthRegistrationSheet = true
                } label: {
                    Label("keys.hub.device_approval", systemImage: "person.badge.key")
                }
                .buttonStyle(SlackSecondaryButtonStyle(compact: true))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(SlackWater.canvas)

            SlackHairline()

            switch selectedTab {
            case .preAuth:
                PreAuthKeysView()
            case .apiKeys:
                APIKeysSectionView(showCreateSheet: $showCreateAPIKey, inspecting: $inspectingCredential)
            case .oauthClients:
                OAuthClientsSectionView(showCreateSheet: $showCreateOAuthClient, inspecting: $inspectingCredential)
            }
        }
        .background(SlackWater.canvas)
    }
    #endif
}

// MARK: - Shared Status Pill

struct PreAuthStatusBadge: View {
    let status: HSKeyStatus

    var body: some View {
        switch status {
        case .active: BadgePill(text: String(localized: "common.active", defaultValue: "Active"), tone: .success)
        case .used: BadgePill(text: String(localized: "common.used", defaultValue: "Used"), tone: .neutral)
        case .expired: BadgePill(text: String(localized: "common.expired", defaultValue: "Expired"), tone: .danger)
        }
    }
}

// MARK: - macOS API Keys & OAuth Tables

#if os(macOS)
private struct APIKeysSectionView: View {
    @Environment(AppStore.self) private var store
    @Binding var showCreateSheet: Bool
    @Binding var inspecting: InspectableCredential?

    @State private var expiringKey: HSAPIKey?
    @State private var deletingKey: HSAPIKey?

    private var sortedKeys: [HSAPIKey] {
        store.apiKeys.sorted { (Int($0.id) ?? 0) > (Int($1.id) ?? 0) }
    }

    var body: some View {
        VStack(spacing: 0) {
            if sortedKeys.isEmpty {
                ContentUnavailableView(
                    "keys.apikey.empty_title",
                    systemImage: "key.horizontal",
                    description: Text("keys.apikey.empty_mac_desc")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(SlackWater.canvas)
            } else {
                Table(sortedKeys) {
                    TableColumn("ID") { key in
                        Text("#\(key.id)")
                            .font(SlackType.monoMicro)
                            .foregroundStyle(SlackWater.secondary)
                    }
                    .width(min: 48, ideal: 60)

                    TableColumn("keys.col.api_prefix") { key in
                        Text(key.prefix)
                            .font(SlackType.monoCaption)
                            .foregroundStyle(SlackWater.ink)
                            .textSelection(.enabled)
                    }
                    .width(min: 170, ideal: 240)

                    TableColumn("nodes.col.status") { key in
                        BadgePill(
                            text: key.isExpired()
                                ? String(localized: "common.expired", defaultValue: "Expired")
                                : String(localized: "common.active", defaultValue: "Active"),
                            tone: key.isExpired() ? .danger : .success
                        )
                    }
                    .width(min: 66, ideal: 80)

                    TableColumn("keys.field.created_at") { key in
                        Text(TimeDisplay.absolute(key.createdAt))
                            .font(.caption)
                            .foregroundStyle(SlackWater.secondary)
                    }
                    .width(min: 130, ideal: 155)

                    TableColumn("keys.field.expires_at") { key in
                        Text(
                            key.expiration == nil
                                ? String(localized: "common.permanent", defaultValue: "Never")
                                : TimeDisplay.absolute(key.expiration)
                        )
                            .font(.caption)
                            .foregroundStyle(key.isExpired() ? SlackWater.nowRed : SlackWater.secondary)
                    }
                    .width(min: 130, ideal: 155)

                    TableColumn("nodes.col.actions") { key in
                        HStack(spacing: 6) {
                            Button(
                                store.savedSecret(for: key) != nil
                                    ? String(localized: "keys.action.view", defaultValue: "View")
                                    : String(localized: "keys.action.backfill", defaultValue: "Backfill")
                            ) {
                                inspecting = .apiKey(key)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            if !key.isExpired() {
                                Button("common.expire") { expiringKey = key }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                            }
                            Button("common.delete", role: .destructive) { deletingKey = key }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                        }
                    }
                    .width(min: 164, ideal: 184)
                }
            }

            SlackHairline()

            HStack {
                Text(String(localized: "keys.apikey.footer_count", defaultValue: "\(sortedKeys.count) API keys"))
                Spacer()
                Text("keys.apikey.footer_warning")
            }
            .font(.caption)
            .foregroundStyle(SlackWater.secondary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(SlackWater.tabBar)
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    Task { await store.refreshAll(silent: false) }
                } label: {
                    Label("common.refresh", systemImage: "arrow.clockwise")
                }
                .disabled(store.isLoading)

                Button {
                    showCreateSheet = true
                } label: {
                    Label("keys.apikey.new_button", systemImage: "plus")
                }
            }
        }
        .confirmationDialog(
            String(localized: "keys.apikey.expire_confirm.title", defaultValue: "Expire API Key #\(expiringKey?.id ?? "") immediately?"),
            isPresented: Binding(get: { expiringKey != nil }, set: { if !$0 { expiringKey = nil } }),
            titleVisibility: .visible
        ) {
            Button("common.confirm_expire", role: .destructive) {
                if let key = expiringKey { Task { await store.expireAPIKey(key) } }
            }
            Button("common.cancel", role: .cancel) {}
        }
        .confirmationDialog(
            String(localized: "keys.apikey.delete_confirm.title", defaultValue: "Permanently delete API Key #\(deletingKey?.id ?? "")?"),
            isPresented: Binding(get: { deletingKey != nil }, set: { if !$0 { deletingKey = nil } }),
            titleVisibility: .visible
        ) {
            Button("common.confirm_delete", role: .destructive) {
                if let key = deletingKey { Task { await store.deleteAPIKey(key) } }
            }
            Button("common.cancel", role: .cancel) {}
        }
    }
}

private struct OAuthClientsSectionView: View {
    @Environment(AppStore.self) private var store
    @Binding var showCreateSheet: Bool
    @Binding var inspecting: InspectableCredential?

    @State private var revokingClient: HSOAuthClient?

    var body: some View {
        VStack(spacing: 0) {
            if !store.capabilities.supportsOAuthClients {
                ContentUnavailableView(
                    "keys.oauth.unsupported_title",
                    systemImage: "lock.slash",
                    description: Text("keys.oauth.unsupported_desc")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(SlackWater.canvas)
            } else if store.oauthClients.isEmpty {
                ContentUnavailableView(
                    "keys.oauth.empty_title",
                    systemImage: "person.badge.shield.checkmark",
                    description: Text("keys.oauth.empty_mac_desc")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(SlackWater.canvas)
            } else {
                Table(store.oauthClients) {
                    TableColumn("Client ID") { client in
                        Text(client.id)
                            .font(SlackType.monoCaption)
                            .textSelection(.enabled)
                    }
                    .width(min: 110, ideal: 150)

                    TableColumn("keys.col.description") { client in
                        Text(client.description ?? "—")
                            .font(.callout)
                    }
                    .width(min: 100, ideal: 160)

                    TableColumn("Scopes") { client in
                        HStack(spacing: 4) {
                            ForEach(client.scopes.prefix(2), id: \.self) { scope in
                                BadgePill(text: scope, tone: .accent, monospaced: true)
                            }
                            if client.scopes.count > 2 {
                                BadgePill(text: "+\(client.scopes.count - 2)", tone: .neutral)
                            }
                        }
                    }
                    .width(min: 140, ideal: 210)

                    TableColumn("Tags") { client in
                        if client.tags.isEmpty {
                            Text("—").foregroundStyle(SlackWater.tertiary)
                        } else {
                            HStack(spacing: 4) {
                                ForEach(client.tags.prefix(2), id: \.self) { tag in
                                    BadgePill(text: tag, tone: .neutral, monospaced: true)
                                }
                            }
                        }
                    }
                    .width(min: 110, ideal: 150)

                    TableColumn("nodes.col.status") { client in
                        BadgePill(
                            text: client.isActive()
                                ? String(localized: "common.active", defaultValue: "Active")
                                : String(localized: "common.invalid", defaultValue: "Inactive"),
                            tone: client.isActive() ? .success : .danger
                        )
                    }
                    .width(min: 66, ideal: 76)

                    TableColumn("nodes.col.actions") { client in
                        HStack(spacing: 6) {
                            Button(
                                store.savedSecret(for: client) != nil
                                    ? String(localized: "keys.action.view", defaultValue: "View")
                                    : String(localized: "keys.action.backfill", defaultValue: "Backfill")
                            ) {
                                inspecting = .oauth(client)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            if client.isActive() {
                                Button("common.revoke", role: .destructive) { revokingClient = client }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                            }
                        }
                    }
                    .width(min: 120, ideal: 136)
                }
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    Task { await store.refreshAll(silent: false) }
                } label: {
                    Label("common.refresh", systemImage: "arrow.clockwise")
                }
                .disabled(store.isLoading)

                if store.capabilities.supportsOAuthClients {
                    Button {
                        showCreateSheet = true
                    } label: {
                        Label("keys.oauth.new_button", systemImage: "plus")
                    }
                }
            }
        }
        .confirmationDialog(
            String(localized: "keys.oauth.revoke_confirm.title", defaultValue: "Revoke OAuth Client “\(revokingClient?.description ?? revokingClient?.id ?? "")”?"),
            isPresented: Binding(get: { revokingClient != nil }, set: { if !$0 { revokingClient = nil } }),
            titleVisibility: .visible
        ) {
            Button("common.confirm_revoke", role: .destructive) {
                if let client = revokingClient { Task { await store.deleteOAuthClient(client) } }
            }
            Button("common.cancel", role: .cancel) {}
        }
    }
}
#endif

// MARK: - Create API Key Sheet

private struct CreateAPIKeySheet: View {
    enum TTLOption: Int, CaseIterable, Identifiable {
        case days30 = 30
        case days90 = 90
        case days180 = 180
        case days365 = 365

        var id: Int { rawValue }
        var label: String { String(localized: "common.days_count", defaultValue: "\(rawValue) days") }
    }

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var ttl: TTLOption = .days90
    @State private var isCreating = false
    @State private var createdSecret: String?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("keys.apikey.create.section_expiry") {
                    Picker("nodes.field.expiry", selection: $ttl) {
                        ForEach(TTLOption.allCases) { opt in
                            Text(opt.label).tag(opt)
                        }
                    }
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(SlackWater.nowRed)
                    }
                }

                if let secret = createdSecret {
                    Section("keys.apikey.create.result_header") {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.seal.fill")
                                    .foregroundStyle(SlackWater.healthyGreen)
                                    .symbolEffect(.bounce, value: secret)
                                Text("keys.apikey.create.generated_title")
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                AnimatedCopyButton(title: String(localized: "common.copy", defaultValue: "Copy"), prominent: true) {
                                    store.copyToClipboard(secret, label: "API Key")
                                }
                            }

                            CodeSurfaceCard(content: secret)
                        }
                        .padding(.vertical, 2)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .background(SlackWater.canvas.ignoresSafeArea())
            .animation(AppleMotion.smooth, value: createdSecret != nil)
            .navigationTitle("keys.apikey.new_button")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.close") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(
                        isCreating
                            ? String(localized: "common.generating", defaultValue: "Generating…")
                            : String(localized: "common.generate", defaultValue: "Generate")
                    ) {
                        Task { await create() }
                    }
                    .disabled(isCreating)
                }
            }
        }
        .tint(SlackWater.blue)
        #if os(iOS)
        .presentationDragIndicator(.visible)
        #elseif os(macOS)
        .frame(minWidth: 460, minHeight: 300)
        #endif
    }

    private func create() async {
        errorMessage = nil
        isCreating = true
        defer { isCreating = false }
        let exp = Calendar.current.date(byAdding: .day, value: ttl.rawValue, to: Date())
        do {
            createdSecret = try await store.createAPIKey(expiration: exp)
            AppleHaptics.success()
        } catch {
            AppleHaptics.error()
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Create OAuth Client Sheet

private struct CreateOAuthClientSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var descriptionText = ""
    @State private var selectedScopes: Set<String> = ["auth_keys"]
    @State private var rawTags = ""
    @State private var isCreating = false
    @State private var createdClient: HSOAuthClient?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("keys.oauth.create.section_basic") {
                    TextField("keys.oauth.create.desc_placeholder", text: $descriptionText)
                    TextField("keys.oauth.create.tags_placeholder", text: $rawTags)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                }

                Section {
                    ForEach(OAuthScopeInfo.catalog) { scope in
                        Toggle(isOn: Binding(
                            get: { selectedScopes.contains(scope.id) },
                            set: { enabled in
                                AppleHaptics.selection()
                                if enabled { selectedScopes.insert(scope.id) }
                                else { selectedScopes.remove(scope.id) }
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(scope.id)
                                        .font(.callout.monospaced().weight(.semibold))
                                    if scope.requiresTags {
                                        BadgePill(text: String(localized: "keys.oauth.requires_tag", defaultValue: "Tag Required"), tone: .warning)
                                    }
                                }
                                Text(scope.summary)
                                    .font(.caption)
                                    .foregroundStyle(SlackWater.secondary)
                            }
                        }
                        .tint(SlackWater.blue)
                    }
                } header: {
                    Text("keys.oauth.create.section_scopes")
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(SlackWater.nowRed)
                    }
                }

                if let created = createdClient, let secret = created.secret {
                    let tsAuthKey = created.tailscaleClientAuthKey(serverURL: store.effectiveServerURL) ?? secret
                    Section("keys.oauth.create.result_header") {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Client Secret")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(SlackWater.sunAmber)
                                Spacer()
                                AnimatedCopyButton(title: String(localized: "keys.action.copy_secret", defaultValue: "Copy Secret")) {
                                    store.copyToClipboard(secret, label: "OAuth Client Secret")
                                }
                            }
                            CodeSurfaceCard(content: secret)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("keys.oauth.create.ts_authkey_header")
                                    .font(.caption.weight(.semibold))
                                Spacer()
                                AnimatedCopyButton(title: String(localized: "keys.action.copy_authkey", defaultValue: "Copy AuthKey"), prominent: true) {
                                    store.copyToClipboard(tsAuthKey, label: "tskey-client AuthKey")
                                }
                            }
                            CodeSurfaceCard(content: tsAuthKey)
                        }
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .background(SlackWater.canvas.ignoresSafeArea())
            .animation(AppleMotion.smooth, value: createdClient != nil)
            .navigationTitle("keys.oauth.new_button")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.close") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(
                        isCreating
                            ? String(localized: "common.creating", defaultValue: "Creating…")
                            : String(localized: "common.create", defaultValue: "Create")
                    ) {
                        Task { await create() }
                    }
                    .disabled(isCreating || selectedScopes.isEmpty)
                }
            }
        }
        .tint(SlackWater.blue)
        #if os(iOS)
        .presentationDragIndicator(.visible)
        #elseif os(macOS)
        .frame(minWidth: 540, minHeight: 500)
        #endif
    }

    private func create() async {
        errorMessage = nil
        isCreating = true
        defer { isCreating = false }

        do {
            let tags = try HeadscaleValidation.normalizeAndValidateTags(rawTags)
            let input = CreateOAuthClientInput(
                description: descriptionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : descriptionText,
                scopes: Array(selectedScopes).sorted(),
                tags: tags
            )
            createdClient = try await store.createOAuthClient(input)
            AppleHaptics.success()
        } catch {
            AppleHaptics.error()
            errorMessage = error.localizedDescription
        }
    }
}
