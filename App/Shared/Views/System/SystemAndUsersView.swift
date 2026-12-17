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
            VStack(alignment: .leading, spacing: 20) {
                // 1. Clean Apple Settings-Style Control Plane Identity Card
                controlPlaneIdentityCard

                // 2. AI Network Assistant Card
                aiAssistantCard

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
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 40)
            .frame(maxWidth: 780)
            .frame(maxWidth: .infinity)
        }
        .background(AppleSurface.groupedBackground.ignoresSafeArea())
        .navigationTitle("nav.tab.system")
        .navigationSubtitle(navigationSubtitleText)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.large)
        .refreshable {
            await store.refreshAll(silent: true)
        }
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

    // MARK: - 1. Clean Apple Settings-Style Control Plane Card

    private var controlPlaneIdentityCard: some View {
        let ov = store.overview
        let healthy = ov?.healthy ?? false
        let serverURL = store.effectiveServerURL
        let unconfiguredText = String(localized: "common.unconfigured", defaultValue: "Not configured")
        let domain = store.effectiveMagicDNSDomain ?? unconfiguredText

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        ControlPlaneLiveDot(
                            color: ov == nil ? .secondary : (healthy ? .green : .red),
                            isActive: healthy,
                            size: 7.5
                        )
                        Text(
                            ov == nil
                                ? String(localized: "system.overview.waiting", defaultValue: "Awaiting health check")
                                : (healthy
                                    ? String(localized: "nodes.status.control_plane_healthy", defaultValue: "Control plane running normally")
                                    : String(localized: "nodes.status.control_plane_unhealthy", defaultValue: "Control plane connection issue"))
                        )
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(ov == nil ? Color.secondary : (healthy ? Color.green : Color.red))
                        .lineLimit(1)
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(store.onlineNodeCount)")
                            .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.primary)
                            .contentTransition(.numericText())
                        Text("/ \(store.nodes.count)")
                            .font(.system(size: 18, weight: .medium, design: .rounded).monospacedDigit())
                            .foregroundStyle(.secondary)
                        Text(String(localized: "common.online", defaultValue: "Online"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.leading, 4)
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 4) {
                    if let ver = ov?.version?.displayVersion {
                        BadgePill(text: ver, tone: .accent, monospaced: true)
                    }
                    if let ver = ov?.version {
                        let runtime = [ver.goVersion, ver.arch].compactMap { $0 }.joined(separator: " · ")
                        if !runtime.isEmpty {
                            Text(runtime)
                                .font(.caption2.monospaced())
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                    }
                }
            }

            MeshAvailabilityBar(
                online: store.onlineNodeCount,
                total: store.nodes.count,
                healthy: ov == nil ? true : healthy,
                height: 5
            )

            if store.isLoading {
                InlineActivityBar()
            }

            AppleDivider(leadingInset: 0)

            VStack(spacing: 12) {
                endpointCopyRow(
                    title: String(localized: "system.overview.public_url", defaultValue: "Server URL"),
                    icon: "link",
                    value: serverURL.isEmpty ? unconfiguredText : serverURL,
                    copyPayload: serverURL.isEmpty ? nil : serverURL,
                    copyLabel: String(localized: "system.overview.copy_server_url", defaultValue: "Control Plane URL")
                )

                endpointCopyRow(
                    title: "MagicDNS",
                    icon: "globe",
                    value: domain,
                    copyPayload: store.effectiveMagicDNSDomain,
                    copyLabel: String(localized: "system.overview.copy_magicdns", defaultValue: "MagicDNS Domain")
                )
            }
        }
        .padding(16)
        .appleCard()
    }

    private func endpointCopyRow(
        title: String,
        icon: String,
        value: String,
        copyPayload: String?,
        copyLabel: String
    ) -> some View {
        let isCopied = copiedKey == title
        return HStack(spacing: 10) {
            AppleRowSymbol(systemImage: icon, tint: .accentColor, size: 15, width: 22)

            VStack(alignment: .leading, spacing: 1.5) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.footnote.monospaced())
                    .foregroundStyle(.primary)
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
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(isCopied ? .green : .secondary)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 30, height: 30)
                        .background(
                            isCopied ? Color.green.opacity(0.14) : AppleSurface.subtleFill,
                            in: Circle()
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 2. AI Network Assistant Card

    private var aiAssistantCard: some View {
        Button {
            AppleHaptics.light()
            #if os(iOS)
            store.presentAssistantSheet = true
            #else
            store.activeSection = .assistant
            #endif
        } label: {
            HStack(spacing: 12) {
                AppleSymbolCircle(systemImage: "sparkles", tint: .indigo, size: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text("menu.ai_assistant")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("system.ai.subtitle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .contentShape(Rectangle())
            .appleCard()
        }
        .buttonStyle(AppleCardButtonStyle(pressedScale: 0.99))
    }

    // MARK: - 3. Protocol & Capabilities Card

    private var capabilitiesSectionCard: some View {
        let caps = store.capabilities
        let policyMode = store.overview?.config?.policyMode

        return sectionCard(title: String(localized: "system.section.capabilities", defaultValue: "Protocol & Capabilities")) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    AppleRowSymbol(systemImage: "antenna.radiowaves.left.and.right", tint: .accentColor)
                    Text("system.capabilities.api_protocol")
                        .font(.body)
                    Spacer()
                    HStack(spacing: 4) {
                        BadgePill(text: caps.preferredPrimaryAPI, tone: .accent, monospaced: true)
                        if caps.supportsV2 { BadgePill(text: "v2", tone: .success, monospaced: true) }
                        if caps.supportsV0 { BadgePill(text: "v0", tone: .accent, monospaced: true) }
                    }
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 46)

                if let policyMode, !policyMode.isEmpty {
                    AppleDivider(leadingInset: 52)
                    HStack(spacing: 12) {
                        AppleRowSymbol(systemImage: "shield.lefthalf.filled", tint: .secondary)
                        Text("system.capabilities.acl_mode")
                            .font(.body)
                        Spacer()
                        BadgePill(
                            text: policyMode,
                            tone: policyMode == "database" ? .success : .warning,
                            monospaced: true
                        )
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 46)
                }

                AppleDivider(leadingInset: 16)
                capabilityRow(String(localized: "system.capabilities.remote_update", defaultValue: "Remote Client Update"), enabled: caps.supportsRemoteClientUpdate)
                AppleDivider(leadingInset: 16)
                capabilityRow(String(localized: "system.capabilities.device_approval", defaultValue: "Device Authorization"), enabled: caps.supportsDeviceApproval)
                AppleDivider(leadingInset: 16)
                capabilityRow(String(localized: "system.capabilities.runtime_config", defaultValue: "Runtime Config Read"), enabled: caps.supportsConfigEndpoint)
            }
        }
    }

    private func capabilityRow(_ title: String, enabled: Bool) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
            Spacer()
            HStack(spacing: 5) {
                Image(systemName: enabled ? "checkmark.circle.fill" : "minus.circle")
                    .font(.footnote)
                    .foregroundStyle(enabled ? AnyShapeStyle(Color.green) : AnyShapeStyle(.tertiary))
                Text(
                    enabled
                        ? String(localized: "system.capabilities.supported", defaultValue: "Supported")
                        : String(localized: "system.capabilities.not_enabled", defaultValue: "Not Enabled")
                )
                .font(.footnote.weight(.medium))
                .foregroundStyle(enabled ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 44)
    }

    // MARK: - 4. Security Card

    private var securitySectionCard: some View {
        sectionCard(title: String(localized: "system.section.security", defaultValue: "Security")) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    AppleRowSymbol(systemImage: lockManager.biometrySymbol, tint: .accentColor)
                    Text(String(localized: "system.security.app_lock", defaultValue: "App Lock (\(lockManager.biometryLabel))"))
                        .font(.body)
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
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 48)

                if lockManager.isLockEnabled {
                    AppleDivider(leadingInset: 52)
                    HStack(spacing: 12) {
                        AppleRowSymbol(systemImage: "timer", tint: .secondary)
                        Text("system.security.relock_delay")
                            .font(.body)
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
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)

                    AppleDivider(leadingInset: 52)
                    HStack(spacing: 12) {
                        AppleRowSymbol(systemImage: "eye.slash", tint: .secondary)
                        Text("system.security.privacy_blur")
                            .font(.body)
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { lockManager.privacyBlurEnabled },
                            set: {
                                AppleHaptics.selection()
                                lockManager.setPrivacyBlurEnabled($0)
                            }
                        ))
                        .labelsHidden()
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)

                    AppleDivider(leadingInset: 52)
                    Button {
                        AppleHaptics.medium()
                        lockManager.lockNow()
                    } label: {
                        HStack(spacing: 12) {
                            AppleRowSymbol(systemImage: "lock", tint: .red)
                            Text("menu.lock_now")
                                .font(.body)
                                .foregroundStyle(.red)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 5. Sync & Ecosystem Card

    private var syncSectionCard: some View {
        sectionCard(title: String(localized: "system.section.sync_integration", defaultValue: "Sync & Integration")) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    AppleRowSymbol(systemImage: "icloud.and.arrow.up", tint: .accentColor)
                    Text("system.sync.icloud_keychain")
                        .font(.body)
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { store.iCloudSyncEnabled },
                        set: {
                            AppleHaptics.selection()
                            store.setICloudSyncEnabled($0)
                        }
                    ))
                    .labelsHidden()
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 48)

                if store.iCloudSyncEnabled {
                    AppleDivider(leadingInset: 52)
                    Button {
                        AppleHaptics.light()
                        store.syncProfilesFromICloud(silent: false)
                    } label: {
                        HStack(spacing: 12) {
                            AppleRowSymbol(systemImage: "arrow.triangle.2.circlepath", tint: .secondary)
                            Text("system.sync.merge_cloud")
                                .font(.body)
                                .foregroundStyle(.primary)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                AppleDivider(leadingInset: 52)
                Button {
                    AppleHaptics.light()
                    store.presentIconPackManagerSheet = true
                } label: {
                    HStack(spacing: 12) {
                        AppleRowSymbol(systemImage: "photo.stack", tint: .secondary)
                        Text("system.sync.icon_packs")
                            .font(.body)
                            .foregroundStyle(.primary)
                        Spacer()
                        Text(
                            store.iconPacks.isEmpty
                                ? String(localized: "system.sync.import_json", defaultValue: "Import JSON")
                                : String(localized: "system.sync.icon_packs_count", defaultValue: "\(store.iconPacks.count) icon packs")
                        )
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                AppleDivider(leadingInset: 52)
                Button {
                    AppleHaptics.light()
                    store.reloadWidgetsNow()
                } label: {
                    HStack(spacing: 12) {
                        AppleRowSymbol(systemImage: "square.grid.2x2", tint: .secondary)
                        Text("system.sync.refresh_widgets")
                            .font(.body)
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("system.sync.shortcuts_count")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 6. Users Management Card

    private var usersSectionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(String(localized: "system.users.section_header", defaultValue: "Users (\(store.users.count))"))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    AppleHaptics.light()
                    showCreateUser = true
                } label: {
                    Label("common.new", systemImage: "plus")
                        .font(.footnote.weight(.semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
            }
            .padding(.horizontal, 6)

            if store.users.isEmpty {
                ContentUnavailableView {
                    Label("system.users.empty_title", systemImage: "person.2")
                } description: {
                    Text("system.users.empty_desc")
                } actions: {
                    Button("system.users.new_user") { showCreateUser = true }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                }
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
                .appleCard()
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(store.users.enumerated()), id: \.element.id) { idx, user in
                        let nc = nodeCountsByUserID[user.id] ?? 0
                        let kc = keyCountsByUserID[user.id] ?? 0
                        if idx > 0 { AppleDivider(leadingInset: 64) }

                        HStack(spacing: 12) {
                            UserMonogramAvatar(name: user.primaryLabel, size: 36)

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(user.name)
                                        .font(.body.weight(.semibold))
                                    Text("#\(user.id)")
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.tertiary)
                                }
                                Text(
                                    String(localized: "system.users.created_at", defaultValue: "Created \(TimeDisplay.absolute(user.createdAt))")
                                    + (user.email.map { " · \($0)" } ?? "")
                                )
                                .font(.caption)
                                .foregroundStyle(.secondary)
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
                        .padding(.horizontal, 16)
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
                .appleCard()
            }
        }
    }

    // MARK: - 7. About Card

    private var aboutSectionCard: some View {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.7.0"
        return NavigationLink {
            TailMeshAboutView()
        } label: {
            HStack(spacing: 12) {
                AppleRowSymbol(systemImage: "info.circle", tint: .accentColor)
                Text("about.title")
                    .font(.body)
                    .foregroundStyle(.primary)
                Spacer()
                Text("v\(version)")
                    .font(.footnote.monospaced())
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 50)
            .contentShape(Rectangle())
            .appleCard()
        }
        .buttonStyle(.plain)
    }

    // MARK: - Helper

    private func sectionCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)

            content()
                .appleCard()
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
                            .foregroundStyle(.red)
                    }
                }
            }
            .formStyle(.grouped)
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
                            .foregroundStyle(.red)
                    }
                }
            }
            .formStyle(.grouped)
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
