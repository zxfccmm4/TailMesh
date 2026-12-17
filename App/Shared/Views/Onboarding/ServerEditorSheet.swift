import SwiftUI
import HeadscaleKit

struct ServerEditorSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let editingProfile: ServerProfile?

    @State private var name = ""
    @State private var baseURL = ""
    @State private var apiKey = ""
    @State private var revealAPIKey = false
    @State private var allowInsecureTLS = false
    @State private var badgeColor: ServerBadgeColor = .blue
    @State private var magicDNSOverride = ""

    @State private var isTesting = false
    @State private var isSaving = false
    @State private var testOverview: HSServerOverview?
    @State private var errorMessage: String?
    @State private var shakeTrigger: CGFloat = 0

    private var isEditing: Bool { editingProfile != nil }

    private var handshakePhase: HandshakeVisualPhase {
        if isTesting {
            return .probing
        }
        if let ov = testOverview {
            return .connected(generation: ov.capabilities.generation.rawValue, version: ov.version?.displayVersion)
        }
        if errorMessage != nil {
            return .failed
        }
        return .idle
    }

    private var hostPreview: String {
        let trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Headscale" }
        return ServerProfile(name: "", baseURLString: trimmed).baseURL?.host ?? trimmed
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("onboarding.server.section.basic") {
                    TextField("onboarding.server.name_placeholder", text: $name)
                    TextField("onboarding.server.url_placeholder", text: $baseURL)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        #endif

                    // Apple-style interactive color swatch selector
                    VStack(alignment: .leading, spacing: 8) {
                        Text("onboarding.server.badge_color")
                            .font(.subheadline)
                        HStack(spacing: 12) {
                            ForEach(ServerBadgeColor.allCases, id: \.self) { color in
                                let selected = badgeColor == color
                                Button {
                                    AppleHaptics.selection()
                                    withAnimation(AppleMotion.snappy) { badgeColor = color }
                                } label: {
                                    ZStack {
                                        Circle()
                                            .fill(color.swiftUIColor)
                                            .frame(width: 26, height: 26)
                                        if selected {
                                            Circle()
                                                .strokeBorder(.white, lineWidth: 2)
                                                .frame(width: 20, height: 20)
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 10, weight: .bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                                    .scaleEffect(selected ? 1.12 : 1.0)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(color.displayName)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }

                Section {
                    HStack(spacing: 8) {
                        Group {
                            let keyPlaceholder = isEditing
                                ? String(localized: "onboarding.server.apikey_keep_placeholder", defaultValue: "Leave blank to keep existing Keychain key")
                                : String(localized: "onboarding.server.apikey_placeholder", defaultValue: "Paste full API Key (hskey-api-…)")
                            if revealAPIKey {
                                TextField(keyPlaceholder, text: $apiKey)
                                    .font(.body.monospaced())
                            } else {
                                SecureField(keyPlaceholder, text: $apiKey)
                            }
                        }
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif

                        Button {
                            AppleHaptics.light()
                            revealAPIKey.toggle()
                        } label: {
                            Image(systemName: revealAPIKey ? "eye.slash" : "eye")
                                .foregroundStyle(.secondary)
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(
                            revealAPIKey
                                ? String(localized: "onboarding.server.hide_apikey", defaultValue: "Hide API Key")
                                : String(localized: "onboarding.server.show_apikey", defaultValue: "Show API Key")
                        )
                    }

                    if !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        if let hint = apiKeyWarningHint {
                            Label(hint, systemImage: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        } else {
                            let len = apiKey.trimmingCharacters(in: .whitespacesAndNewlines).count
                            Text(
                                String(
                                    localized: "onboarding.server.apikey_length_hint",
                                    defaultValue: "Entered \(len) characters (whitespace and Bearer prefix will be stripped on save)"
                                )
                            )
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("onboarding.server.section.credentials")
                } footer: {
                    Text("onboarding.server.credentials_footer")
                }

                Section("onboarding.server.section.advanced") {
                    Toggle("onboarding.server.allow_insecure_tls", isOn: $allowInsecureTLS)
                        .tint(SlackWater.blue)
                    TextField("onboarding.server.magicdns_override_placeholder", text: $magicDNSOverride)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                }

                Section("onboarding.server.section.connectivity") {
                    ConnectionHandshakeCard(hostLabel: hostPreview, phase: handshakePhase)
                        .modifier(ShakeEffect(animatableData: shakeTrigger))

                    Button {
                        AppleHaptics.light()
                        Task { await runConnectionTest() }
                    } label: {
                        HStack {
                            Label(
                                isTesting
                                    ? String(localized: "onboarding.server.probing", defaultValue: "Probing…")
                                    : String(localized: "onboarding.server.test_connection", defaultValue: "Test Connection & Probe API"),
                                systemImage: "antenna.radiowaves.left.and.right"
                            )
                                .symbolEffect(.variableColor.iterative, isActive: isTesting)
                            Spacer()
                            if isTesting {
                                ProgressView()
                                    .controlSize(.small)
                            }
                        }
                    }
                    .disabled(isTesting || baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if let ov = testOverview {
                        VStack(alignment: .leading, spacing: 8) {
                            if let domain = ov.config?.baseDomain, !domain.isEmpty {
                                LabeledContent("MagicDNS") {
                                    Text(domain)
                                        .font(.caption.monospaced())
                                }
                            }
                            if let mode = ov.config?.policyMode, !mode.isEmpty {
                                LabeledContent("onboarding.server.acl_mode") {
                                    Text(mode)
                                        .font(.caption.monospaced())
                                }
                            }
                            HStack(spacing: 6) {
                                if ov.capabilities.supportsV1 { BadgePill(text: "API v1", tone: .neutral, monospaced: true) }
                                if ov.capabilities.supportsV2 { BadgePill(text: "API v2", tone: .success, monospaced: true) }
                                if ov.capabilities.supportsV0 { BadgePill(text: "headscale/v0", tone: .accent, monospaced: true) }
                            }
                        }
                        .padding(.vertical, 2)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .background(SlackWater.canvas.ignoresSafeArea())
            .animation(AppleMotion.smooth, value: handshakePhase)
            .navigationTitle(
                isEditing
                    ? String(localized: "onboarding.server.edit_title", defaultValue: "Edit Server")
                    : String(localized: "nav.add_server", defaultValue: "Add Server")
            )
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(
                        isSaving
                            ? String(localized: "common.saving", defaultValue: "Saving…")
                            : String(localized: "common.save", defaultValue: "Save")
                    ) {
                        Task { await saveProfile() }
                    }
                    .disabled(isSaving || !canSave)
                }
            }
            .onAppear {
                if let editingProfile {
                    name = editingProfile.name
                    baseURL = editingProfile.baseURLString
                    allowInsecureTLS = editingProfile.allowInsecureTLS
                    badgeColor = editingProfile.badgeColor
                    magicDNSOverride = editingProfile.magicDNSDomainOverride ?? ""
                }
            }
        }
        .tint(SlackWater.blue)
        #if os(iOS)
        .presentationDragIndicator(.visible)
        #elseif os(macOS)
        .frame(minWidth: 480, idealWidth: 520, minHeight: 540)
        #endif
    }

    private var apiKeyWarningHint: String? {
        do {
            _ = try HeadscaleValidation.sanitizeAPIKey(apiKey)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    private var canSave: Bool {
        let trimmedURL = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedURL.isEmpty else { return false }
        if isEditing {
            return true
        }
        return !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func runConnectionTest() async {
        errorMessage = nil
        testOverview = nil
        isTesting = true
        defer { isTesting = false }

        do {
            let ov = try await store.testConnection(
                baseURLString: baseURL,
                apiKey: apiKey,
                allowInsecureTLS: allowInsecureTLS,
                existingServerID: editingProfile?.id
            )
            testOverview = ov
            AppleHaptics.success()
            if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               let host = ServerProfile(name: "", baseURLString: baseURL).baseURL?.host {
                name = host
            }
        } catch {
            AppleHaptics.error()
            errorMessage = error.localizedDescription
            withAnimation(.default) { shakeTrigger += 1 }
        }
    }

    private func saveProfile() async {
        errorMessage = nil
        isSaving = true
        defer { isSaving = false }

        let normalizedURL = ServerProfile.normalizeBaseURL(baseURL)
        let resolvedName: String = {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
            return URL(string: normalizedURL)?.host ?? "Headscale"
        }()

        let profile = ServerProfile(
            id: editingProfile?.id ?? UUID(),
            name: resolvedName,
            baseURLString: normalizedURL,
            allowInsecureTLS: allowInsecureTLS,
            badgeColor: badgeColor,
            magicDNSDomainOverride: magicDNSOverride.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? nil
                : magicDNSOverride.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: editingProfile?.createdAt ?? Date()
        )

        do {
            try await store.saveServer(profile: profile, apiKey: apiKey)
            AppleHaptics.success()
            dismiss()
        } catch {
            AppleHaptics.error()
            errorMessage = error.localizedDescription
            withAnimation(.default) { shakeTrigger += 1 }
        }
    }
}
