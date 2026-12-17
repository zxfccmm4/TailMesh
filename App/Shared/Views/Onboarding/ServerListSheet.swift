import SwiftUI
import HeadscaleKit

struct ServerListSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var editingProfile: ServerProfile?
    @State private var showAddNew = false
    @State private var deletingProfile: ServerProfile?

    var body: some View {
        NavigationStack {
            List {
                if store.profiles.isEmpty {
                    ContentUnavailableView {
                        Label("onboarding.servers.empty.title", systemImage: "server.rack")
                    } description: {
                        Text("onboarding.servers.empty.description")
                    } actions: {
                        Button("nav.add_server") { showAddNew = true }
                            .buttonStyle(.borderedProminent)
                    }
                    .listRowBackground(Color.clear)
                } else {
                    Section {
                        ForEach(store.profiles) { profile in
                            let isCurrent = profile.id == store.selectedServerID
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(profile.badgeColor.swiftUIColor)
                                    .frame(width: 10, height: 10)
                                    .padding(11)
                                    .background(SlackWater.blueTint, in: Circle())

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(profile.name)
                                            .font(.headline)
                                        if isCurrent {
                                            BadgePill(text: String(localized: "onboarding.servers.current_badge", defaultValue: "Active"), tone: .success)
                                        }
                                        if profile.allowInsecureTLS {
                                            BadgePill(text: String(localized: "onboarding.servers.self_signed_tls", defaultValue: "Self-Signed TLS"), tone: .warning)
                                        }
                                    }
                                    Text(profile.baseURLString)
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }

                                Spacer()

                                #if os(macOS)
                                if !isCurrent {
                                    Button("onboarding.servers.switch") {
                                        Task {
                                            await store.selectServer(profile.id)
                                            dismiss()
                                        }
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }

                                Button {
                                    editingProfile = profile
                                } label: {
                                    Image(systemName: "pencil")
                                }
                                .buttonStyle(.borderless)
                                .help("onboarding.server.edit_title")

                                Button(role: .destructive) {
                                    deletingProfile = profile
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.borderless)
                                .help("onboarding.servers.delete_help")
                                #else
                                if isCurrent {
                                    Image(systemName: "checkmark")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(Color.accentColor)
                                }
                                #endif
                            }
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                            #if os(iOS)
                            .onTapGesture {
                                if !isCurrent {
                                    AppleHaptics.selection()
                                    Task {
                                        await store.selectServer(profile.id)
                                        dismiss()
                                    }
                                }
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    deletingProfile = profile
                                } label: {
                                    Label("common.delete", systemImage: "trash")
                                }
                                Button {
                                    editingProfile = profile
                                } label: {
                                    Label("common.edit", systemImage: "pencil")
                                }
                                .tint(.blue)
                            }
                            #endif
                        }
                    } footer: {
                        #if os(iOS)
                        Text("onboarding.servers.footer_hint")
                        #endif
                    }
                }
            }
            #if os(iOS)
            .listStyle(.insetGrouped)
            #endif
            .scrollContentBackground(.hidden)
            .background(SlackWater.canvas.ignoresSafeArea())
            .navigationTitle("onboarding.servers.title")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        AppleHaptics.light()
                        showAddNew = true
                    } label: {
                        Label("nav.add_server", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddNew) {
                ServerEditorSheet(editingProfile: nil)
                    .environment(store)
            }
            .sheet(item: $editingProfile) { profile in
                ServerEditorSheet(editingProfile: profile)
                    .environment(store)
            }
            .confirmationDialog(
                String(localized: "onboarding.servers.delete_confirm_title", defaultValue: "Delete server “\(deletingProfile?.name ?? "")”?"),
                isPresented: Binding(
                    get: { deletingProfile != nil },
                    set: { if !$0 { deletingProfile = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("onboarding.servers.delete_confirm_action", role: .destructive) {
                    if let target = deletingProfile {
                        AppleHaptics.warning()
                        Task { await store.deleteServer(target) }
                    }
                }
                Button("common.cancel", role: .cancel) {}
            } message: {
                Text("onboarding.servers.delete_confirm_message")
            }
        }
        .tint(SlackWater.blue)
        #if os(iOS)
        .presentationDragIndicator(.visible)
        #elseif os(macOS)
        .frame(minWidth: 520, minHeight: 360)
        #endif
    }
}
