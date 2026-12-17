import SwiftUI
import HeadscaleKit

struct SystemAndUsersView: View {
    @Environment(AppStore.self) private var store
    @Environment(BiometricLockManager.self) private var lockManager
    @Environment(TailMeshAssistantController.self) private var assistantController

    @State private var showCreateUser = false
    @State private var renamingUser: HSUser?
    @State private var deletingUser: HSUser?
    @State private var copiedKey: String?
    #if DEBUG
    @State private var debugPushAbout = false
    #endif

    private var nodeCountsByUserID: [String: Int] {
        var map: [String: Int] = [:]
        for node in store.nodes {
            if let uid = node.user?.id {
                map[uid, default: 0] += 1
            }
        }
        return map
    }

    private var keyCountsByUserID: [String: Int] {
        var map: [String: Int] = [:]
        for key in store.preAuthKeys {
            if let uid = key.user?.id {
                map[uid, default: 0] += 1
            }
        }
        return map
    }

    private var navigationSubtitleText: String {
        var parts: [String] = []
        if let name = store.selectedProfile?.name, !name.isEmpty {
            parts.append(name)
        }
        if let ver = store.overview?.version?.displayVersion, !ver.isEmpty {
            parts.append(ver)
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SlackSpacing.cardGap) {
                // 1. Signature Deep Navy Live-Conditions Slab (The ONE Dark Conditions Object in Slack Water)
                navyControlPlaneSlab

                // 2. AI Assistant Feature Banner (#EAF1F8)
                aiAssistantBanner

                // 3. Protocol & Capabilities Card
                capabilitiesSectionCard

                // 4. Security Card
                securitySectionCard

                // 5. Sync & Ecosystem Card
                syncSectionCard

                // 6. Users Management Card
                usersSectionCard

                // 7. About Card
                aboutSectionCard
            }
            .padding(.horizontal, SlackSpacing.screenMargin)
            .padding(.top, 10)
            .padding(.bottom, 40)
            .frame(maxWidth: 780)
            .frame(maxWidth: .infinity)
        }
        .background(SlackWater.canvas.ignoresSafeArea())
        .navigationTitle("nav.tab.system")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await store.refreshAll(silent: true)
        }
        #else
        .navigationSubtitle(navigationSubtitleText)
        #endif
        #if DEBUG
        .navigationDestination(isPresented: $debugPushAbout) {
            TailMeshAboutView()
        }
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("--open-about"), !debugPushAbout {
                debugPushAbout = true
            }
        }
        #endif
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
                    AppleHaptics.light()
                    showCreateUser = true
                } label: {
                    Label("system.users.new_user", systemImage: "person.badge.plus")
                }
            }
        }
        .sheet(isPresented: $showCreateUser) {
            CreateUserSheet()
                .environment(store)
        }
        .sheet(item: $renamingUser) { user in
            RenameUserSheet(user: user)
                .environment(store)
        }
        .confirmationDialog(
            String(localized: "system.users.delete_confirm.title", defaultValue: "Delete user “\(deletingUser?.name ?? "")”?"),
            isPresented: Binding(
                get: { deletingUser != nil },
                set: { if !$0 { deletingUser = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("common.confirm_delete", role: .destructive) {
                if let target = deletingUser {
                    AppleHaptics.warning()
                    Task { await store.deleteUser(target) }
                }
            }
            Button("common.cancel", role: .cancel) {}
        } message: {
            if let target = deletingUser {
                let count = nodeCountsByUserID[target.id] ?? 0
                if count > 0 {
                    Text(
                        String(
                            localized: "system.users.delete_confirm.non_empty",
                            defaultValue: "Note: This user still owns \(count) nodes. Headscale usually refuses to delete non-empty users; remove their nodes first."
                        )
                    )
                } else {
                    Text("system.users.delete_confirm.empty")
                }
            }
        }
    }

    // MARK: - 1. Signature Deep Navy Live-Conditions Slab (#0D3B63 -> #092C4C)

    private var navyControlPlaneSlab: some View {
        let ov = store.overview
        let healthy = ov?.healthy ?? false
        let serverURL = store.effectiveServerURL
        let unconfiguredText = String(localized: "common.unconfigured", defaultValue: "Not configured")
        let domain = store.effectiveMagicDNSDomain ?? unconfiguredText

        return VStack(alignment: .leading, spacing: 14) {
            // Top Live Telemetry Row
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        ControlPlaneLiveDot(
                            color: ov == nil ? SlackWater.navyGlyph : (healthy ? SlackWater.navyGlyph : SlackWater.nowRed),
                            isActive: healthy,
                            size: 7
                        )
                        Text(
                            ov == nil
                                ? String(localized: "system.overview.waiting", defaultValue: "Awaiting health check")
                                : (healthy
                                    ? String(localized: "nodes.status.control_plane_healthy", defaultValue: "Control plane running normally")
                                    : String(localized: "nodes.status.control_plane_unhealthy", defaultValue: "Control plane connection issue"))
                        )
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(SlackWater.navyGlyph)
                        .lineLimit(1)
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(store.onlineNodeCount)")
                            .font(SlackType.metric)
                            .foregroundStyle(.white)
                            .contentTransition(.numericText())
                        Text("/ \(store.nodes.count)")
                            .font(.system(size: 18, weight: .regular).monospacedDigit())
                            .foregroundStyle(SlackWater.navySubtext)
                        Text(String(localized: "common.online", defaultValue: "Online"))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(SlackWater.navySubtext)
                            .padding(.leading, 4)
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 5) {
                    if let ver = ov?.version?.displayVersion {
                        Text(ver)
                            .font(SlackType.monoCaption)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: SlackRadius.chip, style: .continuous))
                    }
                    if let ver = ov?.version {
                        let runtime = [ver.goVersion, ver.arch].compactMap { $0 }.joined(separator: " · ")
                        if !runtime.isEmpty {
                            Text(runtime)
                                .font(SlackType.monoMicro)
                                .foregroundStyle(SlackWater.navySubtext)
                                .lineLimit(1)
                        }
                    }
                }
            }

            MeshAvailabilityBar(
                online: store.onlineNodeCount,
                total: store.nodes.count,
                healthy: ov == nil ? true : healthy,
                height: 4.5,
                onDarkSurface: true
            )

            if store.isLoading {
                InlineActivityBar(tint: SlackWater.navyGlyph)
            }

            Rectangle()
                .fill(SlackWater.navyHairline)
                .frame(height: 0.5)

            // Navy Copyable Rows (Server URL + MagicDNS)
            VStack(spacing: 11) {
                navyCopyRow(
                    title: String(localized: "system.overview.public_url", defaultValue: "Server URL"),
                    icon: "link",
                    value: serverURL.isEmpty ? unconfiguredText : serverURL,
                    copyPayload: serverURL.isEmpty ? nil : serverURL,
                    copyLabel: String(localized: "system.overview.copy_server_url", defaultValue: "Control Plane URL")
                )

                navyCopyRow(
                    title: "MagicDNS",
                    icon: "globe",
                    value: domain,
                    copyPayload: store.effectiveMagicDNSDomain,
                    copyLabel: String(localized: "system.overview.copy_magicdns", defaultValue: "MagicDNS Domain")
                )
            }
        }
        .padding(16)
        .slackNavySlab()
    }

    private func navyCopyRow(
        title: String,
        icon: String,
        value: String,
        copyPayload: String?,
        copyLabel: String
    ) -> some View {
        let isCopied = copiedKey == title
        return HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(SlackWater.navyGlyph)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 1.5) {
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(SlackWater.navySubtext)
                Text(value)
                    .font(SlackType.monoCaption)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 8)

            if let copyPayload, !copyPayload.isEmpty {
                Button {
                    AppleHaptics.light()
                    store.copyToClipboard(copyPayload, label: copyLabel)
                    copiedKey = title
                    Task { @MainActor in
                        try? await Task.sleep(for: .seconds(1.4))
                        if copiedKey == title { copiedKey = nil }
                    }
                } label: {
                    Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(isCopied ? SlackWater.windChip : SlackWater.navyGlyph)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 30, height: 30)
                        .background(Color.white.opacity(0.11), in: RoundedRectangle(cornerRadius: SlackRadius.button, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 2. AI Assistant Feature Banner (#EAF1F8)

    private var aiAssistantBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(SlackWater.windViolet)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text("menu.ai_assistant")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(SlackWater.ink)
                Text("system.ai.subtitle")
                    .font(.system(size: 12.5))
                    .foregroundStyle(SlackWater.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button {
                AppleHaptics.light()
                #if os(iOS)
                store.presentAssistantSheet = true
                #else
                store.activeSection = .assistant
                #endif
            } label: {
                Text("common.open")
            }
            .buttonStyle(SlackPrimaryButtonStyle(compact: true))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .slackBanner()
    }

    // MARK: - 3. Protocol & Capabilities Card

    private var capabilitiesSectionCard: some View {
        let caps = store.capabilities
        let policyMode = store.overview?.config?.policyMode

        return sectionCard(title: String(localized: "system.section.capabilities", defaultValue: "Protocol & Capabilities")) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    SlackRowGlyph(systemImage: "antenna.radiowaves.left.and.right", color: SlackWater.secondary)
                    Text("system.capabilities.api_protocol")
                        .font(SlackType.row)
                        .foregroundStyle(SlackWater.ink)
                    Spacer()
                    HStack(spacing: 4) {
                        BadgePill(text: caps.preferredPrimaryAPI, tone: .accent, monospaced: true)
                        if caps.supportsV2 { BadgePill(text: "v2", tone: .success, monospaced: true) }
                        if caps.supportsV0 { BadgePill(text: "v0", tone: .accent, monospaced: true) }
                    }
                }
                .padding(.horizontal, 16)
                .frame(minHeight: SlackSpacing.rowHeight)

                if let policyMode, !policyMode.isEmpty {
                    SlackHairline(leadingInset: 52)
                    HStack(spacing: 12) {
                        SlackRowGlyph(systemImage: "shield.lefthalf.filled", color: SlackWater.secondary)
                        Text("system.capabilities.acl_mode")
                            .font(SlackType.row)
                            .foregroundStyle(SlackWater.ink)
                        Spacer()
                        BadgePill(
                            text: policyMode,
                            tone: policyMode == "database" ? .success : .warning,
                            monospaced: true
                        )
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: SlackSpacing.rowHeight)
                }

                SlackHairline(leadingInset: 16)
                capabilityRow(String(localized: "system.capabilities.remote_update", defaultValue: "Remote Client Update"), enabled: caps.supportsRemoteClientUpdate)
                SlackHairline(leadingInset: 16)
                capabilityRow(String(localized: "system.capabilities.device_approval", defaultValue: "Device Authorization"), enabled: caps.supportsDeviceApproval)
                SlackHairline(leadingInset: 16)
                capabilityRow(String(localized: "system.capabilities.runtime_config", defaultValue: "Runtime Config Read"), enabled: caps.supportsConfigEndpoint)
            }
        }
    }

    private func capabilityRow(_ title: String, enabled: Bool) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 15))
                .foregroundStyle(SlackWater.text)
            Spacer()
            HStack(spacing: 5) {
                Image(systemName: enabled ? "checkmark.circle.fill" : "minus.circle")
                    .font(.system(size: 13.5))
                    .foregroundStyle(enabled ? SlackWater.healthyGreen : SlackWater.tertiary)
                Text(
                    enabled
                        ? String(localized: "system.capabilities.supported", defaultValue: "Supported")
                        : String(localized: "system.capabilities.not_enabled", defaultValue: "Not Enabled")
                )
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(enabled ? SlackWater.ink : SlackWater.tertiary)
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: SlackSpacing.rowHeight)
    }

    // MARK: - 4. Security Card

    private var securitySectionCard: some View {
        sectionCard(title: String(localized: "system.section.security", defaultValue: "Security")) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    SlackRowGlyph(systemImage: lockManager.biometrySymbol, color: SlackWater.blue)
                    Text(String(localized: "system.security.app_lock", defaultValue: "App Lock (\(lockManager.biometryLabel))"))
                        .font(SlackType.row)
                        .foregroundStyle(SlackWater.ink)
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { lockManager.isLockEnabled },
                        set: { next in
                            AppleHaptics.selection()
                            Task {
                                let ok = await lockManager.setLockEnabled(next)
                                if ok {
                                    AppleHaptics.success()
                                    store.showToast(
                                        next
                                            ? String(localized: "system.security.toast.enabled", defaultValue: "App Lock enabled")
                                            : String(localized: "system.security.toast.disabled", defaultValue: "App Lock disabled"),
                                        kind: .success
                                    )
                                } else if let err = lockManager.lastAuthError {
                                    AppleHaptics.error()
                                    store.showToast(err, kind: .error)
                                }
                            }
                        }
                    ))
                    .labelsHidden()
                    .tint(SlackWater.blue)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: SlackSpacing.rowHeight + 4)

                if lockManager.isLockEnabled {
                    SlackHairline(leadingInset: 52)
                    HStack(spacing: 12) {
                        SlackRowGlyph(systemImage: "timer", color: SlackWater.secondary)
                        Text("system.security.relock_delay")
                            .font(SlackType.row)
                            .foregroundStyle(SlackWater.ink)
                        Spacer()
                        Picker("", selection: Binding(
                            get: { lockManager.gracePeriod },
                            set: {
                                AppleHaptics.selection()
                                lockManager.setGracePeriod($0)
                            }
                        )) {
                            ForEach(LockGracePeriod.allCases) { opt in
                                Text(opt.label).tag(opt)
                            }
                        }
                        .labelsHidden()
                        .tint(SlackWater.blue)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: SlackSpacing.rowHeight + 4)

                    SlackHairline(leadingInset: 52)
                    HStack(spacing: 12) {
                        SlackRowGlyph(systemImage: "eye.slash", color: SlackWater.secondary)
                        Text("system.security.privacy_blur")
                            .font(SlackType.row)
                            .foregroundStyle(SlackWater.ink)
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { lockManager.privacyBlurEnabled },
                            set: {
                                AppleHaptics.selection()
                                lockManager.setPrivacyBlurEnabled($0)
                            }
                        ))
                        .labelsHidden()
                        .tint(SlackWater.blue)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: SlackSpacing.rowHeight + 4)

                    SlackHairline(leadingInset: 52)
                    Button {
                        AppleHaptics.medium()
                        lockManager.lockNow()
                    } label: {
                        HStack(spacing: 12) {
                            SlackRowGlyph(systemImage: "lock", color: SlackWater.nowRed)
                            Text("menu.lock_now")
                                .font(SlackType.row)
                                .foregroundStyle(SlackWater.nowRed)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: SlackSpacing.rowHeight + 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(SlackQuietButtonStyle())
                }
            }
        }
    }

    // MARK: - 5. Sync & Ecosystem Card

    private var syncSectionCard: some View {
        sectionCard(title: String(localized: "system.section.sync_integration", defaultValue: "Sync & Integration")) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    SlackRowGlyph(systemImage: "icloud.and.arrow.up", color: SlackWater.blue)
                    Text("system.sync.icloud_keychain")
                        .font(SlackType.row)
                        .foregroundStyle(SlackWater.ink)
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { store.iCloudSyncEnabled },
                        set: {
                            AppleHaptics.selection()
                            store.setICloudSyncEnabled($0)
                        }
                    ))
                    .labelsHidden()
                    .tint(SlackWater.blue)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: SlackSpacing.rowHeight + 4)

                if store.iCloudSyncEnabled {
                    SlackHairline(leadingInset: 52)
                    Button {
                        AppleHaptics.light()
                        store.syncProfilesFromICloud(silent: false)
                    } label: {
                        HStack(spacing: 12) {
                            SlackRowGlyph(systemImage: "arrow.triangle.2.circlepath", color: SlackWater.secondary)
                            Text("system.sync.merge_cloud")
                                .font(SlackType.row)
                                .foregroundStyle(SlackWater.ink)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: SlackSpacing.rowHeight + 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(SlackQuietButtonStyle())
                }

                SlackHairline(leadingInset: 52)
                Button {
                    AppleHaptics.light()
                    store.presentIconPackManagerSheet = true
                } label: {
                    HStack(spacing: 12) {
                        SlackRowGlyph(systemImage: "photo.stack", color: SlackWater.secondary)
                        Text("system.sync.icon_packs")
                            .font(SlackType.row)
                            .foregroundStyle(SlackWater.ink)
                        Spacer()
                        Text(
                            store.iconPacks.isEmpty
                                ? String(localized: "system.sync.import_json", defaultValue: "Import JSON")
                                : String(localized: "system.sync.icon_packs_count", defaultValue: "\(store.iconPacks.count) icon packs")
                        )
                        .font(.system(size: 13))
                        .foregroundStyle(SlackWater.secondary)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(SlackWater.tertiary)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: SlackSpacing.rowHeight + 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(SlackQuietButtonStyle())

                SlackHairline(leadingInset: 52)
                Button {
                    AppleHaptics.light()
                    store.reloadWidgetsNow()
                } label: {
                    HStack(spacing: 12) {
                        SlackRowGlyph(systemImage: "square.grid.2x2", color: SlackWater.secondary)
                        Text("system.sync.refresh_widgets")
                            .font(SlackType.row)
                            .foregroundStyle(SlackWater.ink)
                        Spacer()
                        Text("system.sync.shortcuts_count")
                            .font(.system(size: 13))
                            .foregroundStyle(SlackWater.secondary)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: SlackSpacing.rowHeight + 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(SlackQuietButtonStyle())
            }
        }
    }

    // MARK: - 6. Users Management Card

    private var usersSectionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(String(localized: "system.users.section_header", defaultValue: "Users (\(store.users.count))"))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(SlackWater.secondary)
                Spacer()
                Button {
                    AppleHaptics.light()
                    showCreateUser = true
                } label: {
                    Label("common.new", systemImage: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(SlackWater.blue)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 4)

            if store.users.isEmpty {
                ContentUnavailableView {
                    Label("system.users.empty_title", systemImage: "person.2")
                } description: {
                    Text("system.users.empty_desc")
                } actions: {
                    Button("system.users.new_user") { showCreateUser = true }
                        .buttonStyle(SlackPrimaryButtonStyle(compact: true))
                }
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
                .slackCard()
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(store.users.enumerated()), id: \.element.id) { idx, user in
                        let nc = nodeCountsByUserID[user.id] ?? 0
                        let kc = keyCountsByUserID[user.id] ?? 0
                        if idx > 0 { SlackHairline(leadingInset: 62) }

                        HStack(spacing: 12) {
                            UserMonogramAvatar(name: user.primaryLabel, size: 34)

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(user.name)
                                        .font(.system(size: 15.5, weight: .semibold))
                                        .foregroundStyle(SlackWater.ink)
                                    Text("#\(user.id)")
                                        .font(SlackType.monoMicro)
                                        .foregroundStyle(SlackWater.tertiary)
                                }
                                Text(
                                    String(localized: "system.users.created_at", defaultValue: "Created \(TimeDisplay.absolute(user.createdAt))")
                                    + (user.email.map { " · \($0)" } ?? "")
                                )
                                .font(.system(size: 12.5))
                                .foregroundStyle(SlackWater.secondary)
                                .lineLimit(1)
                            }

                            Spacer()

                            HStack(spacing: 5) {
                                BadgePill(text: String(localized: "system.users.nodes_count", defaultValue: "\(nc) nodes"), tone: nc > 0 ? .accent : .neutral)
                                #if os(macOS)
                                BadgePill(text: String(localized: "system.users.keys_count", defaultValue: "\(kc) keys"), tone: .neutral)
                                if store.capabilities.supportsUserRename {
                                    Button {
                                        renamingUser = user
                                    } label: {
                                        Image(systemName: "pencil")
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                    .help("system.users.rename_user")
                                }
                                Button(role: .destructive) {
                                    deletingUser = user
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .help("system.users.delete_user")
                                #endif
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                        .contextMenu {
                            if store.capabilities.supportsUserRename {
                                Button { renamingUser = user } label: {
                                    Label("system.users.rename_user", systemImage: "pencil")
                                }
                            }
                            Button(role: .destructive) { deletingUser = user } label: {
                                Label("system.users.delete_user", systemImage: "trash")
                            }
                        }
                    }
                }
                .slackCard()
            }
        }
    }

    // MARK: - 7. About Card

    private var aboutSectionCard: some View {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.6.0"
        return NavigationLink {
            TailMeshAboutView()
        } label: {
            HStack(spacing: 12) {
                SlackRowGlyph(systemImage: "info.circle", color: SlackWater.blue)
                Text("about.title")
                    .font(SlackType.row)
                    .foregroundStyle(SlackWater.ink)
                Spacer()
                Text("v\(version)")
                    .font(SlackType.monoCaption)
                    .foregroundStyle(SlackWater.secondary)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(SlackWater.tertiary)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: SlackSpacing.rowHeight + 6)
            .slackCard()
        }
        .buttonStyle(SlackQuietButtonStyle())
    }

    // MARK: - Helper

    private func sectionCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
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

// MARK: - Create / Rename User Sheets

private struct CreateUserSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var displayName = ""
    @State private var email = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("system.users.create.name_placeholder", text: $name)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                    TextField("system.users.create.display_name_placeholder", text: $displayName)
                    TextField("system.users.create.email_placeholder", text: $email)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        #endif
                } footer: {
                    Text("system.users.username_rules_footer")
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(SlackWater.nowRed)
                    }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .background(SlackWater.canvas.ignoresSafeArea())
            .navigationTitle("system.users.new_user")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.create") { submit() }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .tint(SlackWater.blue)
        #if os(iOS)
        .presentationDragIndicator(.visible)
        .presentationDetents([.medium])
        #elseif os(macOS)
        .frame(minWidth: 420, minHeight: 260)
        #endif
    }

    private func submit() {
        do {
            let validName = try HeadscaleValidation.validateUsername(name)
            let input = CreateUserInput(
                name: validName,
                displayName: displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : displayName,
                email: email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : email
            )
            AppleHaptics.success()
            dismiss()
            Task { await store.createUser(input) }
        } catch {
            AppleHaptics.error()
            errorMessage = error.localizedDescription
        }
    }
}

private struct RenameUserSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let user: HSUser
    @State private var newName = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("system.users.rename.placeholder", text: $newName)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                } footer: {
                    Text("system.users.username_rules_footer")
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(SlackWater.nowRed)
                    }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .background(SlackWater.canvas.ignoresSafeArea())
            .navigationTitle(String(localized: "system.users.rename.title", defaultValue: "Rename User · \(user.name)"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.save") { submit() }
                        .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear { newName = user.name }
        }
        .tint(SlackWater.blue)
        #if os(iOS)
        .presentationDragIndicator(.visible)
        .presentationDetents([.medium])
        #elseif os(macOS)
        .frame(minWidth: 400, minHeight: 210)
        #endif
    }

    private func submit() {
        do {
            let valid = try HeadscaleValidation.validateUsername(newName)
            guard valid != user.name else {
                dismiss()
                return
            }
            AppleHaptics.success()
            dismiss()
            Task { await store.renameUser(user, newName: valid) }
        } catch {
            AppleHaptics.error()
            errorMessage = error.localizedDescription
        }
    }
}
