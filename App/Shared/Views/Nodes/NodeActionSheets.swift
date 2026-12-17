import SwiftUI
import HeadscaleKit

// MARK: - Rename Node

struct RenameNodeSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let node: HSNode
    @State private var newName: String = ""
    @State private var errorMessage: String?
    @State private var shakeTrigger: CGFloat = 0

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("nodes.rename.placeholder", text: $newName)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                } header: {
                    Text("nodes.rename.header")
                } footer: {
                    Text("nodes.rename.footer")
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                    .modifier(ShakeEffect(animatableData: shakeTrigger))
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .background(SlackWater.canvas.ignoresSafeArea())
            .navigationTitle(String(localized: "nodes.rename.title", defaultValue: "Rename · \(node.displayName)"))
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
            .onAppear { newName = node.displayName }
        }
        #if os(iOS)
        .presentationDragIndicator(.visible)
        .presentationDetents([.medium])
        #elseif os(macOS)
        .frame(minWidth: 400, minHeight: 200)
        #endif
    }

    private func submit() {
        do {
            let valid = try HeadscaleValidation.validateNodeName(newName)
            guard valid != node.displayName else {
                dismiss()
                return
            }
            AppleHaptics.success()
            dismiss()
            Task { await store.renameNode(node, to: valid) }
        } catch {
            AppleHaptics.error()
            errorMessage = error.localizedDescription
            withAnimation(.default) { shakeTrigger += 1 }
        }
    }
}

// MARK: - Approve Routes

struct ApproveRoutesSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let node: HSNode
    @State private var selectedRoutes: Set<String> = []

    private var allRoutes: [String] { node.allKnownRoutes }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if allRoutes.isEmpty {
                        ContentUnavailableView("nodes.routes.empty", systemImage: "point.3.connected.trianglepath.dotted")
                    } else {
                        ForEach(allRoutes, id: \.self) { route in
                            let isExit = route == "0.0.0.0/0" || route == "::/0"
                            let enabled = selectedRoutes.contains(route)
                            Toggle(isOn: Binding(
                                get: { enabled },
                                set: { checked in
                                    AppleHaptics.selection()
                                    withAnimation(AppleMotion.snappy) {
                                        if checked { selectedRoutes.insert(route) }
                                        else { selectedRoutes.remove(route) }
                                    }
                                }
                            )) {
                                HStack(spacing: 10) {
                                    SlackRowGlyph(
                                        systemImage: isExit ? "globe" : "point.3.connected.trianglepath.dotted",
                                        color: enabled ? SlackWater.blue : SlackWater.tertiary,
                                        size: 16,
                                        frameWidth: 22
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(route)
                                            .font(SlackType.monoRow)
                                            .foregroundStyle(SlackWater.ink)
                                        Text(
                                            isExit
                                                ? String(localized: "nodes.routes.exit_desc", defaultValue: "Internet exit node route")
                                                : String(localized: "nodes.routes.subnet_desc", defaultValue: "Subnet forwarding route")
                                        )
                                            .font(.caption2)
                                            .foregroundStyle(SlackWater.secondary)
                                    }
                                }
                            }
                            .tint(SlackWater.blue)
                        }
                    }
                } header: {
                    Text(String(localized: "nodes.routes.header", defaultValue: "Routes allowed for \(node.displayName)"))
                } footer: {
                    Text("nodes.routes.footer")
                }

                if !allRoutes.isEmpty {
                    Section {
                        HStack(spacing: 10) {
                            Button {
                                AppleHaptics.light()
                                withAnimation(AppleMotion.snappy) {
                                    selectedRoutes = Set(allRoutes)
                                }
                            } label: {
                                Label("nodes.routes.select_all", systemImage: "checkmark.circle")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)

                            Button {
                                AppleHaptics.light()
                                withAnimation(AppleMotion.snappy) {
                                    selectedRoutes.removeAll()
                                }
                            } label: {
                                Label("nodes.routes.deselect_all", systemImage: "xmark.circle")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    }
                }
            }
            #if os(iOS)
            .listStyle(.insetGrouped)
            #endif
            .scrollContentBackground(.hidden)
            .background(SlackWater.canvas.ignoresSafeArea())
            .navigationTitle("nodes.action.routes")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("nodes.routes.save") {
                        AppleHaptics.success()
                        let routes = Array(selectedRoutes).sorted()
                        dismiss()
                        Task { await store.approveRoutes(for: node, routes: routes) }
                    }
                }
            }
            .onAppear {
                selectedRoutes = Set(node.approvedRoutes)
            }
        }
        #if os(iOS)
        .presentationDragIndicator(.visible)
        #elseif os(macOS)
        .frame(minWidth: 440, minHeight: 340)
        #endif
    }
}

// MARK: - Edit ACL Tags

struct EditTagsSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let node: HSNode
    @State private var rawInput = ""
    @State private var errorMessage: String?
    @State private var shakeTrigger: CGFloat = 0

    private var previewTags: [String] {
        (try? HeadscaleValidation.normalizeAndValidateTags(rawInput)) ?? []
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("nodes.tags.placeholder", text: $rawInput)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                } header: {
                    Text("nodes.field.acl_tags")
                } footer: {
                    Text("nodes.tags.footer")
                }

                if !previewTags.isEmpty {
                    Section(String(localized: "nodes.tags.preview_header", defaultValue: "Tag Preview (\(previewTags.count))")) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(previewTags, id: \.self) { tag in
                                    BadgePill(text: tag, tone: .accent, icon: "tag.fill", monospaced: true)
                                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                                }
                            }
                            .padding(.vertical, 2)
                        }
                        .animation(AppleMotion.snappy, value: previewTags)
                    }
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                    .modifier(ShakeEffect(animatableData: shakeTrigger))
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .background(SlackWater.canvas.ignoresSafeArea())
            .navigationTitle(String(localized: "nodes.tags.title", defaultValue: "Edit Tags · \(node.displayName)"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("nodes.tags.save") { submit() }
                }
            }
            .onAppear {
                rawInput = node.tags.joined(separator: ", ")
            }
        }
        #if os(iOS)
        .presentationDragIndicator(.visible)
        .presentationDetents([.medium])
        #elseif os(macOS)
        .frame(minWidth: 440, minHeight: 260)
        #endif
    }

    private func submit() {
        do {
            let normalized = try HeadscaleValidation.normalizeAndValidateTags(rawInput)
            AppleHaptics.success()
            dismiss()
            Task { await store.setTags(for: node, tags: normalized) }
        } catch {
            AppleHaptics.error()
            errorMessage = error.localizedDescription
            withAnimation(.default) { shakeTrigger += 1 }
        }
    }
}

// MARK: - Manage Node Expiry

struct NodeExpirySheet: View {
    enum Mode: String, CaseIterable, Identifiable {
        case disable
        case extend
        case expireNow

        var id: String { rawValue }
        var title: String {
            switch self {
            case .disable:
                return String(localized: "nodes.expiry.mode.disable", defaultValue: "Set to Never Expire")
            case .extend:
                return String(localized: "nodes.expiry.mode.extend", defaultValue: "Set Expiration Date")
            case .expireNow:
                return String(localized: "nodes.expiry.mode.expire_now", defaultValue: "Expire Immediately")
            }
        }
    }

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let node: HSNode
    @State private var mode: Mode = .disable
    @State private var targetDate: Date = Calendar.current.date(byAdding: .day, value: 90, to: Date()) ?? Date()

    var body: some View {
        NavigationStack {
            Form {
                Section("nodes.expiry.section.current") {
                    LabeledContent("nodes.col.node") { Text(node.displayName) }
                    LabeledContent("nodes.expiry.current_value") {
                        Text(
                            node.expiry == nil
                                ? String(localized: "nodes.detail.never_expires", defaultValue: "Never (Disabled)")
                                : TimeDisplay.absolute(node.expiry)
                        )
                    }
                }

                Section("nodes.expiry.section.action") {
                    Picker("auth.operation_type", selection: $mode) {
                        ForEach(Mode.allCases) { m in
                            Text(m.title).tag(m)
                        }
                    }
                    .pickerStyle(.inline)

                    if mode == .extend {
                        DatePicker("nodes.expiry.new_date", selection: $targetDate, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                        HStack(spacing: 8) {
                            quickDaysButton(String(localized: "common.days_count", defaultValue: "\(30) days"), days: 30)
                            quickDaysButton(String(localized: "common.days_count", defaultValue: "\(90) days"), days: 90)
                            quickDaysButton(String(localized: "common.days_count", defaultValue: "\(180) days"), days: 180)
                        }
                    } else if mode == .expireNow {
                        Label("nodes.expiry.expire_now_warning", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .background(SlackWater.canvas.ignoresSafeArea())
            .animation(AppleMotion.snappy, value: mode)
            .navigationTitle("nodes.action.manage_expiry")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(
                        mode == .expireNow
                            ? String(localized: "common.confirm_expire", defaultValue: "Expire Now")
                            : String(localized: "common.apply", defaultValue: "Apply")
                    ) {
                        let action: NodeExpiryAction
                        switch mode {
                        case .disable: action = .disableExpiry
                        case .extend: action = .setDate(targetDate)
                        case .expireNow: action = .expireNow
                        }
                        if mode == .expireNow { AppleHaptics.warning() } else { AppleHaptics.success() }
                        dismiss()
                        Task { await store.updateExpiry(for: node, action: action) }
                    }
                    .tint(mode == .expireNow ? .red : .accentColor)
                }
            }
        }
        #if os(iOS)
        .presentationDragIndicator(.visible)
        #elseif os(macOS)
        .frame(minWidth: 440, minHeight: 340)
        #endif
    }

    private func quickDaysButton(_ title: String, days: Int) -> some View {
        Button(title) {
            AppleHaptics.selection()
            if let next = Calendar.current.date(byAdding: .day, value: days, to: Date()) {
                withAnimation(AppleMotion.snappy) { targetDate = next }
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }
}
