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
        Group {
            #if os(iOS)
            List {
                serviceOverviewSection
                aiAssistantSection
                apiCapabilitiesSection
                securityAndSyncSection
                usersSection
                aboutSection
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(.compact)
            .scrollEdgeEffectStyle(.soft, for: .all)
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                await store.refreshAll(silent: true)
            }
            #else
            Form {
                serviceOverviewSection
                aiAssistantSection
                apiCapabilitiesSection
                securityAndSyncSection
                usersSection
                aboutSection
            }
            .formStyle(.grouped)
            .scrollEdgeEffectStyle(.soft, for: .all)
            #endif
        }
        .navigationTitle("nav.tab.system")
        .navigationSubtitle(navigationSubtitleText)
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
                #if os(iOS)
                AssistantToolbarButton(assistant: assistantController.manager) {
                    store.presentAssistantSheet = true
                }
                #endif

                Button {
                    Task { await store.refreshAll(silent: false) }
                } label: {
                    Label("common.refresh", systemImage: "arrow.clockwise")
                        .symbolEffect(.rotate, value: store.isLoading)
                }
                .disabled(store.isLoading)
            }

            ToolbarSpacer(.fixed, placement: .primaryAction)

            ToolbarItem(placement: .primaryAction) {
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

    // MARK: - 1. Service Overview (Apple Settings Hero)

    @ViewBuilder
    private var serviceOverviewSection: some View {
        let ov = store.overview
        let healthy = ov?.healthy ?? false
        let serverURL = store.effectiveServerURL
        let unconfiguredText = String(localized: "common.unconfigured", defaultValue: "Not configured")
        let domain = store.effectiveMagicDNSDomain ?? unconfiguredText

        Section("system.section.control_plane") {
            VStack(spacing: 10) {
                HStack(spacing: 13) {
                    MeshAvailabilityRing(
                        online: store.onlineNodeCount,
                        total: store.nodes.count,
                        healthy: ov == nil ? true : healthy,
                        size: 46,
                        lineWidth: 4.8
                    )

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            ControlPlaneLiveDot(
                                color: ov == nil ? .secondary : (healthy ? .green : .red),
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
                            .font(.headline)
                            .lineLimit(1)
                        }

                        Text(
                            ov?.databaseConnected == true
                                ? String(localized: "system.overview.db_ok_online", defaultValue: "Database OK · \(store.onlineNodeCount)/\(store.nodes.count) online")
                                : String(localized: "system.overview.checking_health", defaultValue: "Checking service health")
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    if let ver = ov?.version?.displayVersion {
                        BadgePill(text: ver, tone: .neutral, monospaced: true)
                    }
                }

                if store.isLoading {
                    InlineActivityBar()
                        .transition(.opacity)
                }
            }
            .padding(.vertical, 4)

            if let ver = ov?.version {
                let runtime = [ver.goVersion, ver.arch].compactMap { $0 }.joined(separator: " · ")
                if !runtime.isEmpty {
                    LabeledContent {
                        Text(runtime)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    } label: {
                        settingsLabel(String(localized: "system.overview.runtime", defaultValue: "Runtime"), icon: "cpu", tint: .indigo)
                    }
                }
            }

            copyableSettingsRow(
                title: String(localized: "system.overview.public_url", defaultValue: "Server URL"),
                icon: "link",
                tint: .blue,
                value: serverURL.isEmpty ? unconfiguredText : serverURL,
                copyPayload: serverURL.isEmpty ? nil : serverURL,
                copyLabel: String(localized: "system.overview.copy_server_url", defaultValue: "Control Plane URL")
            )

            copyableSettingsRow(
                title: "MagicDNS",
                icon: "globe",
                tint: .teal,
                value: domain,
                copyPayload: store.effectiveMagicDNSDomain,
                copyLabel: String(localized: "system.overview.copy_magicdns", defaultValue: "MagicDNS Domain")
            )
        }
    }

    private var aiAssistantSection: some View {
        Section {
            Button {
                AppleHaptics.light()
                #if os(iOS)
                store.presentAssistantSheet = true
                #else
                store.activeSection = .assistant
                #endif
            } label: {
                HStack(spacing: 12) {
                    AIIconBadge(size: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("menu.ai_assistant")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.primary)
                        Text("system.ai.subtitle")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 6)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.vertical, 2)
            }
            .tint(.primary)
        } header: {
            Text("system.section.ai")
        }
    }

    private var aboutSection: some View {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.3.0"
        return Section("system.section.about") {
            NavigationLink {
                TailMeshAboutView()
            } label: {
                HStack(spacing: 12) {
                    SettingsIconBadge(systemImage: "info.circle.fill", tint: .blue, size: 29)
                    Text("about.title")
                        .foregroundStyle(.primary)
                    Spacer()
                    Text("v\(version)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - 2. Protocol & Capabilities

    @ViewBuilder
    private var apiCapabilitiesSection: some View {
        let caps = store.capabilities
        let policyMode = store.overview?.config?.policyMode

        Section("system.section.capabilities") {
            LabeledContent {
                HStack(spacing: 5) {
                    BadgePill(text: caps.preferredPrimaryAPI, tone: .accent, monospaced: true)
                    if caps.supportsV2 { BadgePill(text: "v2", tone: .success, monospaced: true) }
                    if caps.supportsV0 { BadgePill(text: "v0", tone: .accent, monospaced: true) }
                }
            } label: {
                settingsLabel(String(localized: "system.capabilities.api_protocol", defaultValue: "API Protocol"), icon: "antenna.radiowaves.left.and.right", tint: .blue)
            }

            if let policyMode, !policyMode.isEmpty {
                LabeledContent {
                    BadgePill(
                        text: policyMode,
                        tone: policyMode == "database" ? .success : .warning,
                        monospaced: true
                    )
                } label: {
                    settingsLabel(String(localized: "system.capabilities.acl_mode", defaultValue: "ACL Policy Mode"), icon: "shield.lefthalf.filled", tint: .green)
                }
            }

            capabilityRow(String(localized: "system.capabilities.remote_update", defaultValue: "Remote Client Update"), enabled: caps.supportsRemoteClientUpdate)
            capabilityRow(String(localized: "system.capabilities.device_approval", defaultValue: "Device Authorization"), enabled: caps.supportsDeviceApproval)
            capabilityRow(String(localized: "system.capabilities.runtime_config", defaultValue: "Runtime Config Read"), enabled: caps.supportsConfigEndpoint)
        }
    }

    private func capabilityRow(_ title: String, enabled: Bool) -> some View {
        LabeledContent(title) {
            HStack(spacing: 4) {
                Image(systemName: enabled ? "checkmark.circle.fill" : "minus.circle")
                    .foregroundStyle(enabled ? .green : .secondary)
                Text(
                    enabled
                        ? String(localized: "system.capabilities.supported", defaultValue: "Supported")
                        : String(localized: "system.capabilities.not_enabled", defaultValue: "Not Enabled")
                )
                    .font(.caption)
                    .foregroundStyle(enabled ? .primary : .secondary)
            }
        }
    }

    // MARK: - 3. Security, Sync & OS Integration (Authentic Apple Settings Rows)

    @ViewBuilder
    private var securityAndSyncSection: some View {
        Section {
            Toggle(isOn: Binding(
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
            )) {
                settingsLabel(
                    String(localized: "system.security.app_lock", defaultValue: "App Lock (\(lockManager.biometryLabel))"),
                    icon: lockManager.biometrySymbol,
                    tint: .blue
                )
            }

            if lockManager.isLockEnabled {
                Picker(selection: Binding(
                    get: { lockManager.gracePeriod },
                    set: {
                        AppleHaptics.selection()
                        lockManager.setGracePeriod($0)
                    }
                )) {
                    ForEach(LockGracePeriod.allCases) { opt in
                        Text(opt.label).tag(opt)
                    }
                } label: {
                    settingsLabel(String(localized: "system.security.relock_delay", defaultValue: "Re-lock Delay"), icon: "timer", tint: .orange)
                }

                Toggle(isOn: Binding(
                    get: { lockManager.privacyBlurEnabled },
                    set: {
                        AppleHaptics.selection()
                        lockManager.setPrivacyBlurEnabled($0)
                    }
                )) {
                    settingsLabel(String(localized: "system.security.privacy_blur", defaultValue: "Background Privacy Blur"), icon: "eye.slash.fill", tint: .indigo)
                }

                Button {
                    AppleHaptics.medium()
                    lockManager.lockNow()
                } label: {
                    HStack {
                        settingsLabel(String(localized: "menu.lock_now", defaultValue: "Lock TailMesh Now"), icon: "lock.fill", tint: .red)
                        Spacer()
                    }
                }
            }
        } header: {
            Text("system.section.security")
        } footer: {
            Text(
                String(
                    localized: "system.security.footer",
                    defaultValue: "When enabled, \(lockManager.biometryLabel) is required on launch or when returning from background after the selected delay."
                )
            )
        }

        Section {
            Toggle(isOn: Binding(
                get: { store.iCloudSyncEnabled },
                set: {
                    AppleHaptics.selection()
                    store.setICloudSyncEnabled($0)
                }
            )) {
                settingsLabel(String(localized: "system.sync.icloud_keychain", defaultValue: "iCloud Keychain Sync"), icon: "icloud.and.arrow.up.fill", tint: .teal)
            }

            if store.iCloudSyncEnabled {
                Button {
                    AppleHaptics.light()
                    store.syncProfilesFromICloud(silent: false)
                } label: {
                    HStack {
                        settingsLabel(String(localized: "system.sync.merge_cloud", defaultValue: "Merge Cloud Profiles Now"), icon: "arrow.triangle.2.circlepath", tint: .blue)
                        Spacer()
                    }
                }
            }

            Button {
                AppleHaptics.light()
                store.presentIconPackManagerSheet = true
            } label: {
                HStack {
                    settingsLabel(String(localized: "system.sync.icon_packs", defaultValue: "Node Icon Packs"), icon: "photo.stack.fill", tint: .pink)
                    Spacer()
                    Text(
                        store.iconPacks.isEmpty
                            ? String(localized: "system.sync.import_json", defaultValue: "Import JSON")
                            : String(localized: "system.sync.icon_packs_count", defaultValue: "\(store.iconPacks.count) icon packs")
                    )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }

            Button {
                AppleHaptics.light()
                store.reloadWidgetsNow()
            } label: {
                HStack {
                    settingsLabel(String(localized: "system.sync.refresh_widgets", defaultValue: "Refresh Widgets"), icon: "square.grid.2x2.fill", tint: .purple)
                    Spacer()
                    Text("system.sync.shortcuts_count")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("system.section.sync_integration")
        } footer: {
            Text("system.sync.footer")
        }
    }

    // MARK: - 4. Users Management

    @ViewBuilder
    private var usersSection: some View {
        Section {
            if store.users.isEmpty {
                ContentUnavailableView {
                    Label("system.users.empty_title", systemImage: "person.2")
                } description: {
                    Text("system.users.empty_desc")
                } actions: {
                    Button("system.users.new_user") { showCreateUser = true }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                ForEach(store.users) { user in
                    let nc = nodeCountsByUserID[user.id] ?? 0
                    let kc = keyCountsByUserID[user.id] ?? 0

                    HStack(spacing: 12) {
                        UserMonogramAvatar(name: user.primaryLabel, size: 36)

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(user.name)
                                    .font(.body.weight(.semibold))
                                Text("#\(user.id)")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.secondary)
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
                    .padding(.vertical, 2)
                    #if os(iOS)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            deletingUser = user
                        } label: {
                            Label("common.delete", systemImage: "trash")
                        }
                        if store.capabilities.supportsUserRename {
                            Button {
                                renamingUser = user
                            } label: {
                                Label("common.rename", systemImage: "pencil")
                            }
                            .tint(.blue)
                        }
                    }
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
                    #endif
                }
            }
        } header: {
            HStack {
                Text(String(localized: "system.users.section_header", defaultValue: "Users (\(store.users.count))"))
                Spacer()
                Button {
                    AppleHaptics.light()
                    showCreateUser = true
                } label: {
                    Label("common.new", systemImage: "plus")
                        .font(.caption.weight(.medium))
                        .textCase(nil)
                }
            }
        } footer: {
            #if os(iOS)
            if !store.users.isEmpty {
                Text("system.users.ios_footer")
            }
            #endif
        }
    }

    // MARK: - Helpers

    private func settingsLabel(_ title: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 11) {
            SettingsIconBadge(systemImage: icon, tint: tint)
            Text(title)
                .foregroundStyle(.primary)
        }
    }

    private func copyableSettingsRow(
        title: String,
        icon: String,
        tint: Color,
        value: String,
        copyPayload: String?,
        copyLabel: String
    ) -> some View {
        let isCopied = copiedKey == title
        return HStack(spacing: 11) {
            SettingsIconBadge(systemImage: icon, tint: tint)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                    .foregroundStyle(.primary)
                Text(value)
                    .font(.caption.monospaced())
                    .foregroundStyle(isCopied ? .green : .secondary)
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
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(isCopied ? .green : .secondary)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 30, height: 30)
                        .background(isCopied ? Color.green.opacity(0.12) : AppleSurface.subtleFill, in: Circle())
                }
                .buttonStyle(.plain)
                .animation(AppleMotion.snappy, value: isCopied)
            }
        }
        .padding(.vertical, 2)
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
            .scrollEdgeEffectStyle(.soft, for: .all)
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
            .scrollEdgeEffectStyle(.soft, for: .all)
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
