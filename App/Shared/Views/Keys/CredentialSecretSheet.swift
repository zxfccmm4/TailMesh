import SwiftUI
import HeadscaleKit

enum InspectableCredential: Identifiable, Hashable {
    case preAuth(HSPreAuthKey)
    case apiKey(HSAPIKey)
    case oauth(HSOAuthClient)

    var id: String {
        switch self {
        case .preAuth(let k): return "preauth-\(k.id)"
        case .apiKey(let k): return "apikey-\(k.id)"
        case .oauth(let c): return "oauth-\(c.id)"
        }
    }

    var savedKind: SavedSecretKind {
        switch self {
        case .preAuth: return .preAuthKey
        case .apiKey: return .apiKey
        case .oauth: return .oauthClient
        }
    }

    var keyID: String {
        switch self {
        case .preAuth(let k): return k.id
        case .apiKey(let k): return k.id
        case .oauth(let c): return c.id
        }
    }

    var serverPrefix: String {
        switch self {
        case .preAuth(let k): return k.key
        case .apiKey(let k): return k.prefix
        case .oauth(let c): return c.id
        }
    }

    var navigationTitle: String {
        switch self {
        case .preAuth(let k): return String(localized: "keys.secret.title.preauth", defaultValue: "Pre-Auth Key #\(k.id)")
        case .apiKey(let k): return String(localized: "keys.secret.title.apikey", defaultValue: "API Key #\(k.id)")
        case .oauth(let c): return c.description ?? c.id
        }
    }
}

struct CredentialSecretSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let target: InspectableCredential

    @State private var revealSecret = false
    @State private var backfillInput = ""
    @State private var backfillError: String?
    @State private var showRemoveConfirm = false

    private var savedPlaintext: String? {
        switch target {
        case .preAuth(let k): return store.savedSecret(for: k)
        case .apiKey(let k): return store.savedSecret(for: k)
        case .oauth(let c): return store.savedSecret(for: c)
        }
    }

    private var isStoredInVaultDirectly: Bool {
        KeySecretVault.find(
            in: store.savedKeySecrets,
            kind: target.savedKind,
            keyID: target.keyID,
            serverPrefix: target.serverPrefix
        ) != nil
    }

    private var preAuthJoinCommand: String? {
        guard case .preAuth(let k) = target, let secret = savedPlaintext else { return nil }
        return HeadscaleValidation.buildTailscaleUpCommand(
            serverURL: store.effectiveServerURL,
            authKey: secret,
            advertiseTags: k.aclTags
        )
    }

    private var oauthTailscaleAuthKey: String? {
        guard case .oauth(let client) = target, let secret = savedPlaintext else { return nil }
        let hydrated = HSOAuthClient(
            id: client.id,
            description: client.description,
            scopes: client.scopes,
            tags: client.tags,
            secret: secret,
            createdAt: client.createdAt,
            expiresAt: client.expiresAt,
            revokedAt: client.revokedAt
        )
        return hydrated.tailscaleClientAuthKey(serverURL: store.effectiveServerURL) ?? secret
    }

    var body: some View {
        NavigationStack {
            Form {
                headerSummarySection

                if let secret = savedPlaintext {
                    secretDisplaySection(secret)

                    if let command = preAuthJoinCommand {
                        joinCommandAndQRSection(command)
                    }

                    if let tsAuthKey = oauthTailscaleAuthKey {
                        oauthAuthKeySection(tsAuthKey)
                    }

                    vaultManagementSection
                } else {
                    manualBackfillSection
                }

                metadataSection
            }
            .formStyle(.grouped)
            .animation(AppleMotion.smooth, value: savedPlaintext != nil)
            .animation(AppleMotion.snappy, value: revealSecret)
            .navigationTitle(target.navigationTitle)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.done") { dismiss() }
                }
            }
            .confirmationDialog(
                "keys.secret.remove_confirm.title",
                isPresented: $showRemoveConfirm,
                titleVisibility: .visible
            ) {
                Button("keys.secret.remove_confirm.action", role: .destructive) {
                    AppleHaptics.warning()
                    store.removeSavedSecret(
                        kind: target.savedKind,
                        keyID: target.keyID,
                        serverPrefix: target.serverPrefix
                    )
                    revealSecret = false
                }
                Button("common.cancel", role: .cancel) {}
            } message: {
                Text("keys.secret.remove_confirm.message")
            }
        }
        #if os(iOS)
        .presentationDragIndicator(.visible)
        #elseif os(macOS)
        .frame(minWidth: 500, idealWidth: 540, minHeight: 460)
        #endif
    }

    // MARK: - 1. Header Summary

    private var headerSummarySection: some View {
        Section {
            HStack(spacing: 12) {
                headerIconBadge
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(headerTitle)
                            .font(.headline)
                        headerStatusPill
                    }
                    Text(headerSubtitle)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                BadgePill(
                    text: savedPlaintext != nil
                        ? String(localized: "keys.secret.badge.saved", defaultValue: "In Keychain")
                        : String(localized: "keys.secret.badge.unsaved", defaultValue: "Not Saved"),
                    tone: savedPlaintext != nil ? .success : .neutral,
                    icon: savedPlaintext != nil ? "lock.fill" : "lock.slash"
                )
            }
            .padding(.vertical, 2)
        }
    }

    @ViewBuilder
    private var headerIconBadge: some View {
        switch target {
        case .preAuth(let k):
            SettingsIconBadge(
                systemImage: "key.fill",
                tint: k.status() == .active ? .green : (k.status() == .expired ? .red : .gray),
                size: 36
            )
        case .apiKey(let k):
            SettingsIconBadge(
                systemImage: "key.horizontal.fill",
                tint: k.isExpired() ? .red : .blue,
                size: 36
            )
        case .oauth(let c):
            SettingsIconBadge(
                systemImage: "person.badge.shield.checkmark.fill",
                tint: c.isActive() ? .indigo : .gray,
                size: 36
            )
        }
    }

    private var headerTitle: String {
        switch target {
        case .preAuth(let k): return k.user?.primaryLabel ?? "Pre-Auth Key"
        case .apiKey(let k): return "API Key #\(k.id)"
        case .oauth(let c): return c.description ?? "OAuth Client"
        }
    }

    private var headerSubtitle: String {
        switch target {
        case .preAuth(let k): return k.displayPrefix
        case .apiKey(let k): return k.prefix
        case .oauth(let c): return c.id
        }
    }

    @ViewBuilder
    private var headerStatusPill: some View {
        switch target {
        case .preAuth(let k):
            PreAuthStatusBadge(status: k.status())
        case .apiKey(let k):
            BadgePill(
                text: k.isExpired()
                    ? String(localized: "common.expired", defaultValue: "Expired")
                    : String(localized: "common.active", defaultValue: "Active"),
                tone: k.isExpired() ? .danger : .success
            )
        case .oauth(let c):
            BadgePill(
                text: c.isActive()
                    ? String(localized: "common.active", defaultValue: "Active")
                    : String(localized: "common.invalid", defaultValue: "Inactive"),
                tone: c.isActive() ? .success : .danger
            )
        }
    }

    // MARK: - 2. Secret Plaintext Viewer

    private func secretDisplaySection(_ secret: String) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(
                        target.savedKind == .oauthClient
                            ? String(localized: "keys.secret.client_secret_plaintext", defaultValue: "Client Secret Plaintext")
                            : String(localized: "keys.secret.full_key_plaintext", defaultValue: "Full Key Plaintext")
                    )
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()

                    Button {
                        AppleHaptics.light()
                        revealSecret.toggle()
                    } label: {
                        Label(
                            revealSecret
                                ? String(localized: "common.hide", defaultValue: "Hide")
                                : String(localized: "common.show", defaultValue: "Show"),
                            systemImage: revealSecret ? "eye.slash" : "eye"
                        )
                            .font(.caption.weight(.medium))
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    AnimatedCopyButton(title: String(localized: "common.copy", defaultValue: "Copy"), prominent: true) {
                        store.copyToClipboard(secret, label: String(localized: "keys.secret.plaintext_label", defaultValue: "Secret Plaintext"))
                    }
                }

                Group {
                    if revealSecret {
                        Text(secret)
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                    } else {
                        Text(maskedPreview(for: secret))
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppleSurface.subtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .padding(.vertical, 2)
        } header: {
            Text("keys.secret.section.keychain_plaintext")
        } footer: {
            Text(
                store.iCloudSyncEnabled
                    ? String(localized: "keys.secret.footer.icloud", defaultValue: "Encrypted in Apple Keychain and synced across devices signed into your Apple Account.")
                    : String(localized: "keys.secret.footer.local", defaultValue: "Encrypted in this device's Apple Keychain for viewing or copying anytime.")
            )
        }
    }

    private func joinCommandAndQRSection(_ command: String) -> some View {
        Section("keys.secret.section.command_qr") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("keys.secret.tailscale_up_cmd")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    AnimatedCopyButton(title: String(localized: "keys.action.copy_command", defaultValue: "Copy Command"), prominent: true) {
                        store.copyToClipboard(command, label: String(localized: "keys.label.join_command", defaultValue: "Join Command"))
                    }
                }

                Text(revealSecret ? command : redactedCommand(command))
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppleSurface.subtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            HStack {
                Spacer()
                VStack(spacing: 8) {
                    QRCodeView(payload: command, size: 172)
                    Text("keys.secret.qr_hint")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 6)
        }
    }

    private func oauthAuthKeySection(_ tsAuthKey: String) -> some View {
        Section("keys.secret.section.oauth_authkey") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("keys.secret.with_baseurl")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    AnimatedCopyButton(title: String(localized: "keys.action.copy_authkey", defaultValue: "Copy AuthKey"), prominent: true) {
                        store.copyToClipboard(tsAuthKey, label: "tskey-client AuthKey")
                    }
                }

                Text(revealSecret ? tsAuthKey : maskedPreview(for: tsAuthKey))
                    .font(.caption2.monospaced())
                    .textSelection(.enabled)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppleSurface.subtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
    }

    private var vaultManagementSection: some View {
        Section {
            if isStoredInVaultDirectly {
                Button(role: .destructive) {
                    showRemoveConfirm = true
                } label: {
                    Label("keys.secret.remove_button", systemImage: "trash")
                }
            } else if case .apiKey = target {
                Label("keys.secret.linked_server_apikey", systemImage: "checkmark.shield.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - 3. Manual Backfill for Pre-Existing Keys Created Outside TailMesh

    private var manualBackfillSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Label("keys.secret.server_no_plaintext_title", systemImage: "info.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.orange)
                Text("keys.secret.server_no_plaintext_desc")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)

            HStack(spacing: 8) {
                TextField("keys.secret.backfill_placeholder", text: $backfillInput)
                    .font(.caption.monospaced())
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif

                Button {
                    AppleHaptics.light()
                    if let clip = ClipboardHelper.readText(), !clip.isEmpty {
                        backfillInput = clip.trimmingCharacters(in: .whitespacesAndNewlines)
                    } else {
                        store.showToast(String(localized: "common.clipboard_empty", defaultValue: "Clipboard is empty"), kind: .info)
                    }
                } label: {
                    Image(systemName: "doc.on.clipboard")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if let backfillError {
                Label(backfillError, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Button {
                saveManualBackfill()
            } label: {
                HStack {
                    Spacer()
                    Label("keys.secret.save_to_keychain", systemImage: "lock.badge.clock")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(backfillInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
        } header: {
            Text("keys.secret.section.backfill")
        } footer: {
            Text("keys.secret.section.backfill_footer")
        }
    }

    // MARK: - 4. Metadata

    private var metadataSection: some View {
        Section("keys.secret.section.metadata") {
            switch target {
            case .preAuth(let k):
                LabeledContent("keys.field.key_id", value: "#\(k.id)")
                LabeledContent("nodes.field.owner_user", value: k.user?.primaryLabel ?? "—")
                LabeledContent(
                    "keys.field.reuse_mode",
                    value: k.reusable
                        ? String(localized: "keys.reuse.reusable_desc", defaultValue: "Reusable (multiple devices)")
                        : String(localized: "keys.flag.one_off", defaultValue: "One-off")
                )
                LabeledContent(
                    "keys.field.node_type",
                    value: k.ephemeral
                        ? String(localized: "keys.ephemeral.ephemeral_desc", defaultValue: "Ephemeral (auto-removed offline)")
                        : String(localized: "keys.ephemeral.standard", defaultValue: "Standard node")
                )
                if !k.aclTags.isEmpty {
                    LabeledContent("nodes.field.acl_tags", value: k.aclTags.joined(separator: ", "))
                }
                LabeledContent("keys.field.created_at", value: TimeDisplay.absolute(k.createdAt))
                LabeledContent("keys.field.expires_at", value: TimeDisplay.absolute(k.expiration))

            case .apiKey(let k):
                LabeledContent("keys.field.key_id", value: "#\(k.id)")
                LabeledContent("keys.field.server_prefix", value: k.prefix)
                LabeledContent("keys.field.created_at", value: TimeDisplay.absolute(k.createdAt))
                LabeledContent(
                    "keys.field.expires_at",
                    value: k.expiration == nil
                        ? String(localized: "common.permanent", defaultValue: "Never")
                        : TimeDisplay.absolute(k.expiration)
                )

            case .oauth(let c):
                LabeledContent("Client ID", value: c.id)
                LabeledContent("Scopes", value: c.scopes.joined(separator: ", "))
                if !c.tags.isEmpty {
                    LabeledContent("nodes.field.acl_tags", value: c.tags.joined(separator: ", "))
                }
                LabeledContent("keys.field.created_at", value: TimeDisplay.absolute(c.createdAt))
                if let exp = c.expiresAt {
                    LabeledContent("keys.field.expires_at", value: TimeDisplay.absolute(exp))
                }
            }
        }
    }

    // MARK: - Helpers

    private func maskedPreview(for secret: String) -> String {
        let prefix = String(secret.prefix(min(14, max(4, secret.count / 3))))
        return "\(prefix)••••••••••••••••••••"
    }

    private func redactedCommand(_ command: String) -> String {
        guard let secret = savedPlaintext, !secret.isEmpty else { return command }
        return command.replacingOccurrences(of: secret, with: maskedPreview(for: secret))
    }

    private func saveManualBackfill() {
        backfillError = nil
        let candidate = backfillInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !candidate.isEmpty else { return }

        if candidate.contains("***") || candidate.hasSuffix("…") {
            backfillError = String(localized: "keys.secret.error.masked", defaultValue: "Please enter the full plaintext key without masked asterisks (***).")
            AppleHaptics.error()
            return
        }

        // Validate prefix match for Pre-Auth and API keys when prefix is available
        if target.savedKind != .oauthClient,
           !SavedKeySecret.plaintext(candidate, matchesPrefix: target.serverPrefix) {
            backfillError = String(
                localized: "keys.secret.error.prefix_mismatch",
                defaultValue: "The entered key does not match server prefix “\(target.serverPrefix)”. Please verify and try again."
            )
            AppleHaptics.error()
            return
        }

        do {
            try store.saveManualSecret(
                kind: target.savedKind,
                keyID: target.keyID,
                serverPrefix: target.serverPrefix,
                plaintext: candidate
            )
            backfillInput = ""
            revealSecret = true
            AppleHaptics.success()
        } catch {
            backfillError = error.localizedDescription
            AppleHaptics.error()
        }
    }
}
