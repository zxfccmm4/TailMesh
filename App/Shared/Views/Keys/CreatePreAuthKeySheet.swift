import SwiftUI
import HeadscaleKit

struct CreatePreAuthKeySheet: View {
    enum TTLOption: Int, CaseIterable, Identifiable {
        case twoHours = 2
        case oneDay = 24
        case sevenDays = 168
        case thirtyDays = 720
        case ninetyDays = 2160

        var id: Int { rawValue }
        var label: String {
            switch self {
            case .twoHours: return String(localized: "common.hours_count", defaultValue: "\(2) hours")
            case .oneDay: return String(localized: "common.hours_count", defaultValue: "\(24) hours")
            case .sevenDays: return String(localized: "common.days_count", defaultValue: "\(7) days")
            case .thirtyDays: return String(localized: "common.days_count", defaultValue: "\(30) days")
            case .ninetyDays: return String(localized: "common.days_count", defaultValue: "\(90) days")
            }
        }
    }

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var selectedUserID: String = ""
    @State private var ttl: TTLOption = .oneDay
    @State private var reusable = false
    @State private var ephemeral = false
    @State private var rawTags = ""

    @State private var isGenerating = false
    @State private var errorMessage: String?
    @State private var generatedKey: HSPreAuthKey?
    @State private var generatedCommand: String?

    var body: some View {
        NavigationStack {
            Form {
                if store.users.isEmpty {
                    Section {
                        Label("auth.no_users_hint", systemImage: "person.badge.plus")
                            .foregroundStyle(.orange)
                    }
                } else {
                    Section("keys.create.section.params") {
                        Picker("nodes.field.owner_user", selection: $selectedUserID) {
                            ForEach(store.users) { user in
                                Text("\(user.name) (#\(user.id))").tag(user.id)
                            }
                        }

                        Picker("nodes.field.expiry", selection: $ttl) {
                            ForEach(TTLOption.allCases) { opt in
                                Text(opt.label).tag(opt)
                            }
                        }

                        Toggle("keys.create.reusable_toggle", isOn: $reusable)
                        Toggle("keys.create.ephemeral_toggle", isOn: $ephemeral)

                        TextField("keys.create.tags_placeholder", text: $rawTags)
                            .autocorrectionDisabled()
                            #if os(iOS)
                            .textInputAutocapitalization(.never)
                            #endif
                    }
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }

                if let created = generatedKey, let command = generatedCommand {
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label("keys.create.saved_hint", systemImage: "checkmark.seal.fill")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.green)
                                    .symbolEffect(.bounce, value: created.id)
                                Spacer()
                                AnimatedCopyButton(title: String(localized: "keys.action.copy_key", defaultValue: "Copy Key")) {
                                    store.copyToClipboard(created.key, label: String(localized: "keys.label.preauth_key", defaultValue: "Pre-Auth Key"))
                                }
                            }

                            Text(created.key)
                                .font(.caption.monospaced())
                                .textSelection(.enabled)
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(AppleSurface.subtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("keys.create.join_command")
                                    .font(.caption.weight(.semibold))
                                Spacer()
                                AnimatedCopyButton(title: String(localized: "keys.action.copy_command", defaultValue: "Copy Command"), prominent: true) {
                                    store.copyToClipboard(command, label: String(localized: "keys.label.join_command", defaultValue: "Join Command"))
                                }
                            }

                            Text(command)
                                .font(.caption.monospaced())
                                .textSelection(.enabled)
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(AppleSurface.subtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }

                        HStack {
                            Spacer()
                            VStack(spacing: 8) {
                                QRCodeView(payload: command, size: 168)
                                Text("keys.create.qr_hint")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 6)
                    } header: {
                        Text("keys.create.result_header")
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .formStyle(.grouped)
            .animation(AppleMotion.smooth, value: generatedKey?.id)
            .navigationTitle("keys.create.title")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.close") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(
                        isGenerating
                            ? String(localized: "common.generating", defaultValue: "Generating…")
                            : (generatedKey == nil
                                ? String(localized: "keys.create.generate_button", defaultValue: "Generate Key")
                                : String(localized: "keys.create.regenerate_button", defaultValue: "Regenerate"))
                    ) {
                        Task { await generate() }
                    }
                    .disabled(isGenerating || selectedUserID.isEmpty)
                }
            }
            .onAppear {
                if selectedUserID.isEmpty {
                    selectedUserID = store.users.first?.id ?? ""
                }
            }
        }
        #if os(iOS)
        .presentationDragIndicator(.visible)
        #elseif os(macOS)
        .frame(minWidth: 520, idealWidth: 560, minHeight: 460)
        #endif
    }

    private func generate() async {
        errorMessage = nil
        isGenerating = true
        defer { isGenerating = false }

        do {
            let normalizedTags = try HeadscaleValidation.normalizeAndValidateTags(rawTags)
            let expiry = Date().addingTimeInterval(TimeInterval(ttl.rawValue) * 3600)
            let selectedUser = store.users.first { $0.id == selectedUserID }
            let input = CreatePreAuthKeyInput(
                userID: selectedUserID,
                userName: selectedUser?.name,
                expiration: expiry,
                reusable: reusable,
                ephemeral: ephemeral,
                aclTags: normalizedTags
            )
            let created = try await store.createPreAuthKey(input)
            withAnimation(AppleMotion.smooth) {
                generatedKey = created
                generatedCommand = HeadscaleValidation.buildTailscaleUpCommand(
                    serverURL: store.effectiveServerURL,
                    authKey: created.key,
                    advertiseTags: normalizedTags
                )
            }
            AppleHaptics.success()
        } catch {
            AppleHaptics.error()
            errorMessage = error.localizedDescription
        }
    }
}
