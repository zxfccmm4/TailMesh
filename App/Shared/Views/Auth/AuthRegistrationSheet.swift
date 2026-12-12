import SwiftUI
import HeadscaleKit

struct AuthRegistrationSheet: View {
    enum Mode: String, CaseIterable, Identifiable {
        case registerDevice
        case sshOrAuthCheck

        var id: String { rawValue }

        var title: String {
            switch self {
            case .registerDevice:
                return String(localized: "auth.mode.register", defaultValue: "Register Device")
            case .sshOrAuthCheck:
                return String(localized: "auth.mode.approve_reject", defaultValue: "Approve / Reject")
            }
        }
    }

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var mode: Mode = .registerDevice
    @State private var rawInput = ""
    @State private var authToken = ""
    @State private var isLegacyNodeKey = false
    @State private var selectedUserID = ""
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var registeredNode: HSNode?
    @State private var parseHint: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("auth.operation_type", selection: $mode) {
                        ForEach(Mode.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
                }

                Section {
                    HStack(spacing: 8) {
                        TextField("auth.input.placeholder", text: $rawInput)
                            .autocorrectionDisabled()
                            #if os(iOS)
                            .textInputAutocapitalization(.never)
                            #endif
                            .onChange(of: rawInput) { _, newValue in
                                applyParsedInput(newValue)
                            }

                        Button {
                            AppleHaptics.light()
                            if let clip = ClipboardHelper.readText(), !clip.isEmpty {
                                rawInput = clip
                                applyParsedInput(clip)
                            } else {
                                store.showToast(String(localized: "common.clipboard_empty", defaultValue: "Clipboard is empty"), kind: .info)
                            }
                        } label: {
                            Label("auth.paste_clipboard", systemImage: "doc.on.clipboard")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    if let parseHint {
                        Label(parseHint, systemImage: "sparkles")
                            .font(.caption)
                            .foregroundStyle(Color.accentColor)
                            .symbolEffect(.bounce, value: parseHint)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    TextField(isLegacyNodeKey ? "Node / Machine Key" : "Auth ID", text: $authToken)
                        .font(.body.monospaced())
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                } header: {
                    Text("auth.section.identifier")
                } footer: {
                    Text("auth.section.identifier_footer")
                }

                if mode == .registerDevice {
                    Section("auth.section.owner_user") {
                        if store.users.isEmpty {
                            Text("auth.no_users_hint")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        } else {
                            Picker("auth.bind_user", selection: $selectedUserID) {
                                ForEach(store.users) { user in
                                    Text("\(user.name) (#\(user.id))").tag(user.id)
                                }
                            }
                        }
                    }
                }

                if isSubmitting {
                    Section {
                        VStack(spacing: 8) {
                            InlineActivityBar()
                            Text("auth.submitting_handshake")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                    .transition(.opacity)
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }

                if let node = registeredNode {
                    Section("auth.section.success") {
                        HStack(spacing: 12) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.title2)
                                .foregroundStyle(.green)
                                .symbolEffect(.bounce, value: node.id)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(node.displayName)
                                    .font(.headline)
                                Text(
                                    String(
                                        localized: "auth.registered_node_detail",
                                        defaultValue: "Node #\(node.id) · \(node.ipv4 ?? String(localized: "auth.waiting_for_ip", defaultValue: "Pending IP"))"
                                    )
                                )
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let ip = node.ipv4 {
                                AnimatedCopyButton(title: String(localized: "common.copy_ip", defaultValue: "Copy IP")) {
                                    store.copyToClipboard(ip, label: ip)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .formStyle(.grouped)
            .scrollEdgeEffectStyle(.soft, for: .all)
            .animation(AppleMotion.smooth, value: mode)
            .animation(AppleMotion.smooth, value: isSubmitting)
            .animation(AppleMotion.smooth, value: registeredNode?.id)
            .navigationTitle("auth.title")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.close") { dismiss() }
                }
                ToolbarItemGroup(placement: .confirmationAction) {
                    if mode == .registerDevice {
                        Button(
                            isSubmitting
                                ? String(localized: "auth.registering", defaultValue: "Registering…")
                                : String(localized: "auth.confirm_register", defaultValue: "Register")
                        ) {
                            Task { await performRegister() }
                        }
                        .buttonStyle(.glassProminent)
                        .disabled(isSubmitting || authToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || selectedUserID.isEmpty)
                    } else {
                        Button("auth.reject", role: .destructive) {
                            Task { await performDecision(approve: false) }
                        }
                        .disabled(isSubmitting || authToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        Button("auth.approve") {
                            Task { await performDecision(approve: true) }
                        }
                        .buttonStyle(.glassProminent)
                        .disabled(isSubmitting || authToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
            .onAppear {
                if selectedUserID.isEmpty {
                    selectedUserID = store.users.first?.id ?? ""
                }
                if let clip = ClipboardHelper.readText(),
                   let parsed = AuthInputParser.parse(clip),
                   clip.contains("headscale") || clip.contains("/register/") || clip.contains("/auth/") || clip.hasPrefix("mkey:") || clip.hasPrefix("nodekey:") {
                    rawInput = clip
                    applyParsedInput(clip)
                    _ = parsed
                }
            }
        }
        #if os(iOS)
        .presentationDragIndicator(.visible)
        #elseif os(macOS)
        .frame(minWidth: 500, idealWidth: 540, minHeight: 380)
        #endif
    }

    private func applyParsedInput(_ text: String) {
        errorMessage = nil
        guard let parsed = AuthInputParser.parse(text) else {
            parseHint = nil
            isLegacyNodeKey = false
            return
        }

        switch parsed {
        case .registerAuthID(let id, let suggestedUser):
            mode = .registerDevice
            isLegacyNodeKey = false
            authToken = id
            parseHint = String(localized: "auth.parse_hint.register_id", defaultValue: "Detected registration Auth ID: \(id)")
            selectSuggestedUser(suggestedUser)
        case .approveOrRejectAuthID(let id):
            mode = .sshOrAuthCheck
            isLegacyNodeKey = false
            authToken = id
            parseHint = String(localized: "auth.parse_hint.approval_id", defaultValue: "Detected approval Auth ID: \(id)")
        case .legacyNodeKey(let key, let suggestedUser):
            mode = .registerDevice
            isLegacyNodeKey = true
            authToken = key
            parseHint = String(localized: "auth.parse_hint.legacy_key", defaultValue: "Detected legacy Node/Machine Key")
            selectSuggestedUser(suggestedUser)
        }
    }

    private func selectSuggestedUser(_ name: String?) {
        guard let name, !name.isEmpty else { return }
        if let match = store.users.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            selectedUserID = match.id
        }
    }

    private func performRegister() async {
        errorMessage = nil
        registeredNode = nil
        let token = authToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty,
              let user = store.users.first(where: { $0.id == selectedUserID }) else { return }

        isSubmitting = true
        defer { isSubmitting = false }

        do {
            if isLegacyNodeKey || token.hasPrefix("mkey:") || token.hasPrefix("nodekey:") {
                registeredNode = try await store.registerLegacyNodeKey(user: user.name, key: token)
            } else {
                let input = AuthRegistrationInput(authID: token, userID: user.id, userName: user.name)
                registeredNode = try await store.registerAuth(input)
            }
            AppleHaptics.success()
        } catch {
            AppleHaptics.error()
            errorMessage = error.localizedDescription
        }
    }

    private func performDecision(approve: Bool) async {
        errorMessage = nil
        let token = authToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return }

        isSubmitting = true
        defer { isSubmitting = false }

        do {
            if approve {
                try await store.approveAuth(authID: token)
            } else {
                try await store.rejectAuth(authID: token)
            }
            AppleHaptics.success()
            dismiss()
        } catch {
            AppleHaptics.error()
            errorMessage = error.localizedDescription
        }
    }
}
