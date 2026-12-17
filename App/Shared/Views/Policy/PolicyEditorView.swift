import SwiftUI
import HeadscaleKit

struct PolicyEditorView: View {
    enum EditorTab: String, CaseIterable, Identifiable {
        case edit
        case diff

        var id: String { rawValue }

        var title: String {
            switch self {
            case .edit: return String(localized: "common.edit", defaultValue: "Edit")
            case .diff: return String(localized: "policy.tab.diff", defaultValue: "Diff")
            }
        }
    }

    @Environment(AppStore.self) private var store
    @Environment(TailMeshAssistantController.self) private var assistantController

    @State private var draftPolicy = ""
    @State private var editorTab: EditorTab = .edit
    @State private var isChecking = false
    @State private var isPublishing = false
    @State private var checkStatus: CheckStatus?
    @State private var showPublishConfirmSheet = false
    @State private var showHistorySheet = false

    private enum CheckStatus: Equatable {
        case passed
        case failed(String)
    }

    private var serverPolicyText: String {
        store.currentPolicy?.policy ?? ""
    }

    private var isFilePolicyMode: Bool {
        store.overview?.config?.policyMode?.lowercased() == "file"
    }

    private var diffResult: PolicyDiffResult {
        PolicyDiffEngine.diff(old: serverPolicyText, new: draftPolicy)
    }

    private var hasUnsavedChanges: Bool {
        draftPolicy != serverPolicyText
    }

    private var lineCount: Int {
        draftPolicy.isEmpty ? 0 : draftPolicy.components(separatedBy: .newlines).count
    }

    private var navigationSubtitleText: String {
        let serverName = store.selectedProfile?.name ?? "Headscale"
        if hasUnsavedChanges {
            return "\(serverName) · +\(diffResult.addedCount) / -\(diffResult.removedCount)"
        }
        return "\(serverName) · \(String(localized: "policy.badge.synced", defaultValue: "Synced"))"
    }

    var body: some View {
        VStack(spacing: 0) {
            #if os(iOS)
            iOSContent
            #else
            macOSContent
            #endif
        }
        .navigationTitle("nav.tab.policy")
        #if os(macOS)
        .navigationSubtitle(navigationSubtitleText)
        #endif
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    AppleHaptics.light()
                    showHistorySheet = true
                } label: {
                    Label("policy.toolbar.history", systemImage: "clock.arrow.circlepath")
                }

                if store.capabilities.supportsPolicyReload && isFilePolicyMode {
                    Button {
                        Task {
                            await store.reloadPolicyFromFile()
                            syncDraftFromServer()
                        }
                    } label: {
                        Label("policy.toolbar.reload_file", systemImage: "arrow.trianglehead.2.clockwise")
                    }
                }

                #if os(macOS)
                Button {
                    Task {
                        await store.loadPolicy(silent: false)
                        syncDraftFromServer()
                    }
                } label: {
                    Label("common.refresh", systemImage: "arrow.clockwise")
                        .symbolEffect(.rotate, value: store.isLoadingPolicy)
                }
                .disabled(store.isLoadingPolicy)
                #endif

                if !isFilePolicyMode {
                    Button {
                        Task { await runCheck() }
                    } label: {
                        Label("policy.toolbar.validate", systemImage: "checkmark.shield")
                    }
                    .disabled(isChecking || draftPolicy.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Button {
                        Task { await preparePublish() }
                    } label: {
                        Label("policy.toolbar.publish", systemImage: "paperplane.fill")
                    }
                    .disabled(isPublishing || !hasUnsavedChanges)
                }
            }
        }
        .sheet(isPresented: $showPublishConfirmSheet) {
            PublishPolicyConfirmSheet(
                diff: diffResult,
                isPublishing: isPublishing
            ) {
                Task { await publishDraft() }
            }
        }
        .sheet(isPresented: $showHistorySheet) {
            PolicyHistorySheet(
                revisions: store.policyRevisions,
                currentDraft: draftPolicy
            ) { restoredPolicy in
                withAnimation(AppleMotion.snappy) {
                    draftPolicy = restoredPolicy
                    checkStatus = nil
                }
                showHistorySheet = false
                AppleHaptics.success()
                store.showToast(String(localized: "policy.toast.loaded_revision", defaultValue: "Loaded historical policy into editor; validate before publishing"), kind: .info)
            }
        }
        .task(id: store.selectedServerID) {
            if store.currentPolicy == nil {
                await store.loadPolicy(silent: true)
            }
            syncDraftFromServer()
        }
        .onChange(of: store.currentPolicy?.policy) { _, newValue in
            if draftPolicy.isEmpty, let newValue {
                draftPolicy = newValue
            }
        }
    }

    // MARK: - iOS Slack Water Policy Editor

    #if os(iOS)
    private var iOSContent: some View {
        VStack(spacing: 12) {
            // Compact Status & View Switcher Strip
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    let mode = store.overview?.config?.policyMode ?? "database"
                    BadgePill(
                        text: mode == "database"
                            ? String(localized: "policy.mode.database", defaultValue: "Database Mode")
                            : String(localized: "policy.mode.readonly_file", defaultValue: "Read-Only File"),
                        tone: mode == "database" ? .success : .warning,
                        icon: mode == "database" ? "cylinder.split.1x2" : "doc.text"
                    )

                    Text(String(localized: "policy.line_count", defaultValue: "\(lineCount) lines"))
                        .font(.system(size: 12.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(SlackWater.secondary)
                        .contentTransition(.numericText())

                    Spacer()

                    if hasUnsavedChanges {
                        HStack(spacing: 5) {
                            if diffResult.addedCount > 0 {
                                BadgePill(text: "+\(diffResult.addedCount)", tone: .success, monospaced: true)
                            }
                            if diffResult.removedCount > 0 {
                                BadgePill(text: "-\(diffResult.removedCount)", tone: .danger, monospaced: true)
                            }
                        }
                    } else {
                        BadgePill(text: String(localized: "policy.badge.synced", defaultValue: "Synced"), tone: .neutral, icon: "checkmark")
                    }
                }

                HStack(spacing: 8) {
                    SlackSegmentedControl(
                        items: EditorTab.allCases,
                        selection: $editorTab,
                        title: \.title
                    )

                    Menu {
                        Button {
                            store.copyToClipboard(draftPolicy, label: String(localized: "nav.section.policy", defaultValue: "ACL Policy"))
                        } label: {
                            Label("policy.action.copy_hujson", systemImage: "doc.on.doc")
                        }
                        if hasUnsavedChanges {
                            Button(role: .destructive) {
                                AppleHaptics.light()
                                withAnimation(AppleMotion.snappy) {
                                    draftPolicy = serverPolicyText
                                    checkStatus = nil
                                }
                            } label: {
                                Label("policy.action.revert_server", systemImage: "arrow.uturn.backward")
                            }
                        }
                        if !isFilePolicyMode && draftPolicy.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Button {
                                insertStarterTemplateIfEmpty()
                            } label: {
                                Label("policy.action.insert_starter", systemImage: "doc.badge.plus")
                            }
                        }
                        Divider()
                        Button {
                            Task {
                                await store.loadPolicy(silent: false)
                                syncDraftFromServer()
                            }
                        } label: {
                            Label("policy.action.refetch", systemImage: "arrow.clockwise")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 20, weight: .regular))
                            .foregroundStyle(SlackWater.blue)
                            .frame(width: 36, height: 36)
                    }
                }

                if isChecking || isPublishing || store.isLoadingPolicy {
                    InlineActivityBar()
                        .transition(.opacity)
                }
            }
            .padding(14)
            .slackCard()
            .padding(.horizontal, SlackSpacing.screenMargin)
            .padding(.top, 10)

            // Validation Banner
            if let checkStatus {
                validationBanner(checkStatus)
                    .padding(.horizontal, SlackSpacing.screenMargin)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            // Crisp White 18pt HuJSON Code / Diff Surface Card
            Group {
                if store.isLoadingPolicy && draftPolicy.isEmpty {
                    ProgressView("policy.loading")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if editorTab == .edit {
                    ZStack(alignment: .topLeading) {
                        TextEditor(text: $draftPolicy)
                            .font(.system(size: 13.5, weight: .regular, design: .monospaced))
                            .foregroundStyle(SlackWater.ink)
                            .scrollContentBackground(.hidden)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .disabled(isFilePolicyMode)
                            .padding(14)
                            .onChange(of: draftPolicy) { _, _ in
                                if checkStatus != nil { checkStatus = nil }
                            }

                        if draftPolicy.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "shield.lefthalf.filled")
                                    .font(.system(size: 30, weight: .regular))
                                    .foregroundStyle(SlackWater.tertiary)
                                Text("policy.empty.title")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(SlackWater.text)
                                Text("policy.empty.desc")
                                    .font(SlackType.meta)
                                    .foregroundStyle(SlackWater.secondary)
                                    .multilineTextAlignment(.center)
                                    .frame(maxWidth: 260)
                                if !isFilePolicyMode {
                                    Button("policy.action.insert_standard_template") {
                                        insertStarterTemplateIfEmpty()
                                    }
                                    .buttonStyle(SlackPrimaryButtonStyle(compact: true))
                                }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                } else {
                    PolicyDiffScrollView(diff: diffResult)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .slackCard()
            .padding(.horizontal, SlackSpacing.screenMargin)
            .padding(.bottom, 12)
        }
        .background(SlackWater.canvas.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .animation(AppleMotion.snappy, value: editorTab)
        .animation(AppleMotion.smooth, value: checkStatus)
        .animation(AppleMotion.smooth, value: isChecking || isPublishing)
    }
    #endif

    // MARK: - macOS Slack Water Policy Editor

    #if os(macOS)
    private var macOSContent: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    let mode = store.overview?.config?.policyMode ?? "database"
                    BadgePill(
                        text: String(localized: "policy.mode_badge", defaultValue: "Mode: \(mode)"),
                        tone: mode == "database" ? .success : .warning,
                        icon: mode == "database" ? "cylinder.split.1x2" : "doc.text",
                        monospaced: true
                    )

                    if let updated = store.currentPolicy?.updatedAt {
                        Text(String(localized: "policy.server_updated_at", defaultValue: "Server updated \(TimeDisplay.absolute(updated))"))
                            .font(.caption)
                            .foregroundStyle(SlackWater.secondary)
                    }

                    Text("· \(String(localized: "policy.line_count", defaultValue: "\(lineCount) lines"))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(SlackWater.secondary)

                    Spacer()

                    if hasUnsavedChanges {
                        HStack(spacing: 6) {
                            if diffResult.addedCount > 0 {
                                BadgePill(text: "+\(diffResult.addedCount)", tone: .success, monospaced: true)
                            }
                            if diffResult.removedCount > 0 {
                                BadgePill(text: "-\(diffResult.removedCount)", tone: .danger, monospaced: true)
                            }
                            Button("policy.action.revert") {
                                draftPolicy = serverPolicyText
                                checkStatus = nil
                            }
                            .buttonStyle(SlackSecondaryButtonStyle(compact: true))
                        }
                    } else {
                        BadgePill(text: String(localized: "policy.badge.synced_with_server", defaultValue: "Synced with server"), tone: .neutral, icon: "checkmark")
                    }
                }

                HStack(spacing: 12) {
                    SlackSegmentedControl(
                        items: EditorTab.allCases,
                        selection: $editorTab,
                        title: \.title
                    )
                    .frame(maxWidth: 210)

                    if isFilePolicyMode {
                        Label("policy.file_mode_readonly_hint", systemImage: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(SlackWater.sunAmber)
                    } else {
                        AnimatedCopyButton(title: String(localized: "policy.action.copy_hujson", defaultValue: "Copy HuJSON")) {
                            store.copyToClipboard(draftPolicy, label: String(localized: "nav.section.policy", defaultValue: "ACL Policy"))
                        }

                        Button("policy.action.insert_template") {
                            insertStarterTemplateIfEmpty()
                        }
                        .buttonStyle(SlackSecondaryButtonStyle(compact: true))
                        .disabled(!draftPolicy.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    Spacer()
                }

                if isChecking || isPublishing || store.isLoadingPolicy {
                    InlineActivityBar()
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(SlackWater.canvas)

            SlackHairline()

            if store.isLoadingPolicy && draftPolicy.isEmpty {
                ProgressView("policy.loading")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(SlackWater.surface)
            } else if editorTab == .edit {
                TextEditor(text: $draftPolicy)
                    .font(.system(.callout, design: .monospaced))
                    .foregroundStyle(SlackWater.ink)
                    .scrollContentBackground(.hidden)
                    .autocorrectionDisabled()
                    .disabled(isFilePolicyMode)
                    .padding(14)
                    .background(SlackWater.surface)
                    .onChange(of: draftPolicy) { _, _ in
                        if checkStatus != nil { checkStatus = nil }
                    }
            } else {
                PolicyDiffScrollView(diff: diffResult)
                    .background(SlackWater.surface)
            }

            if let checkStatus {
                validationBanner(checkStatus)
                    .padding(12)
                    .background(SlackWater.canvas)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .background(SlackWater.canvas)
        .animation(AppleMotion.smooth, value: checkStatus)
    }
    #endif

    // MARK: - Validation Banner

    @ViewBuilder
    private func validationBanner(_ status: CheckStatus) -> some View {
        HStack(spacing: 10) {
            switch status {
            case .passed:
                Image(systemName: "checkmark.shield.fill")
                    .foregroundStyle(SlackWater.healthyGreen)
                    .symbolEffect(.bounce, value: status)
                Text("policy.validation.passed_banner")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(SlackWater.ink)
            case .failed(let message):
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(SlackWater.nowRed)
                    .symbolEffect(.bounce, value: status)
                Text(message)
                    .font(SlackType.monoCaption)
                    .foregroundStyle(SlackWater.ink)
                    .textSelection(.enabled)
            }
            Spacer()
            Button {
                withAnimation(AppleMotion.snappy) { checkStatus = nil }
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(SlackWater.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .slackBanner(fill: {
            switch status {
            case .passed: return SlackWater.windChip.opacity(0.35)
            case .failed: return SlackWater.lowRed.opacity(0.14)
            }
        }())
    }

    // MARK: - Actions

    private func syncDraftFromServer() {
        draftPolicy = store.currentPolicy?.policy ?? ""
        checkStatus = nil
    }

    private func runCheck() async {
        isChecking = true
        defer { isChecking = false }
        do {
            try await store.checkPolicy(draftPolicy)
            checkStatus = .passed
            AppleHaptics.success()
            store.showToast(String(localized: "policy.toast.validation_passed", defaultValue: "Policy validation passed"), kind: .success)
        } catch {
            AppleHaptics.error()
            checkStatus = .failed(error.localizedDescription)
        }
    }

    private func preparePublish() async {
        isChecking = true
        defer { isChecking = false }
        do {
            try await store.checkPolicy(draftPolicy)
            checkStatus = .passed
            AppleHaptics.success()
            showPublishConfirmSheet = true
        } catch {
            AppleHaptics.error()
            checkStatus = .failed(error.localizedDescription)
            store.showToast(String(localized: "policy.toast.validation_blocked", defaultValue: "Policy validation failed; publishing blocked"), kind: .error)
        }
    }

    private func publishDraft() async {
        isPublishing = true
        defer { isPublishing = false }
        do {
            try await store.savePolicy(draftPolicy, note: String(localized: "policy.revision.tailmesh_publish", defaultValue: "Published from TailMesh"))
            AppleHaptics.success()
            showPublishConfirmSheet = false
            syncDraftFromServer()
        } catch {
            AppleHaptics.error()
            showPublishConfirmSheet = false
            checkStatus = .failed(error.localizedDescription)
            store.showToast(String(localized: "policy.toast.publish_failed", defaultValue: "Publish failed: \(error.localizedDescription)"), kind: .error)
        }
    }

    private func insertStarterTemplateIfEmpty() {
        AppleHaptics.light()
        draftPolicy = """
        // Headscale HuJSON ACL Policy
        {
          "tagOwners": {
            // "tag:router": ["your-user"],
          },
          "acls": [
            {
              "action": "accept",
              "src": ["*"],
              "dst": ["*:*"]
            }
          ]
        }
        """
    }
}

// MARK: - Diff Viewer

struct PolicyDiffScrollView: View {
    let diff: PolicyDiffResult

    var body: some View {
        if !diff.hasChanges {
            ContentUnavailableView(
                "policy.diff.no_changes_title",
                systemImage: "equal.circle",
                description: Text("policy.diff.no_changes_desc")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView([.vertical, .horizontal]) {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(diff.lines) { line in
                        HStack(spacing: 8) {
                            Text(line.oldLineNumber.map(String.init) ?? "")
                                .frame(width: 30, alignment: .trailing)
                                .foregroundStyle(SlackWater.tertiary)
                            Text(line.newLineNumber.map(String.init) ?? "")
                                .frame(width: 30, alignment: .trailing)
                                .foregroundStyle(SlackWater.tertiary)
                            Rectangle()
                                .fill(SlackWater.hairline)
                                .frame(width: 0.5)
                                .padding(.vertical, -2)
                            Text(prefixSymbol(for: line.kind))
                                .frame(width: 14, alignment: .center)
                                .foregroundStyle(accentColor(for: line.kind))
                            Text(line.text.isEmpty ? " " : line.text)
                                .foregroundStyle(SlackWater.ink)
                                .textSelection(.enabled)
                        }
                        .font(.system(.caption, design: .monospaced))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 2.5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(backgroundColor(for: line.kind))
                    }
                }
                .padding(.vertical, 8)
            }
        }
    }

    private func prefixSymbol(for kind: PolicyDiffLine.Kind) -> String {
        switch kind {
        case .context: return " "
        case .added: return "+"
        case .removed: return "-"
        }
    }

    private func accentColor(for kind: PolicyDiffLine.Kind) -> Color {
        switch kind {
        case .context: return SlackWater.secondary
        case .added: return SlackWater.healthyGreen
        case .removed: return SlackWater.nowRed
        }
    }

    private func backgroundColor(for kind: PolicyDiffLine.Kind) -> Color {
        switch kind {
        case .context: return .clear
        case .added: return SlackWater.windChip.opacity(0.28)
        case .removed: return SlackWater.lowRed.opacity(0.14)
        }
    }
}

// MARK: - Publish Confirm Sheet

private struct PublishPolicyConfirmSheet: View {
    @Environment(\.dismiss) private var dismiss

    let diff: PolicyDiffResult
    let isPublishing: Bool
    let onConfirm: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.title3)
                        .foregroundStyle(SlackWater.healthyGreen)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("policy.publish_confirm.dry_run_passed")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(SlackWater.ink)
                        Text(
                            String(
                                localized: "policy.publish_confirm.summary",
                                defaultValue: "Confirming will apply these changes to all online nodes (+\(diff.addedCount) / -\(diff.removedCount) lines)."
                            )
                        )
                            .font(.caption)
                            .foregroundStyle(SlackWater.secondary)
                    }
                    Spacer()
                }
                .padding(14)
                .background(SlackWater.windChip.opacity(0.32))

                if isPublishing {
                    InlineActivityBar()
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                }

                SlackHairline()
                PolicyDiffScrollView(diff: diff)
                    .background(SlackWater.surface)
            }
            .navigationTitle("policy.publish_confirm.title")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(
                        isPublishing
                            ? String(localized: "policy.publish_confirm.publishing", defaultValue: "Publishing…")
                            : String(localized: "policy.publish_confirm.confirm", defaultValue: "Confirm Publish")
                    ) {
                        onConfirm()
                    }
                    .disabled(isPublishing)
                }
            }
        }
        .tint(SlackWater.blue)
        #if os(iOS)
        .presentationDragIndicator(.visible)
        #elseif os(macOS)
        .frame(minWidth: 640, idealWidth: 720, minHeight: 460)
        #endif
    }
}

// MARK: - Local Policy Revision History Sheet

private struct PolicyHistorySheet: View {
    @Environment(\.dismiss) private var dismiss

    let revisions: [HSPolicyRevision]
    let currentDraft: String
    let onRestore: (String) -> Void

    @State private var selectedID: UUID?

    private var selectedRevision: HSPolicyRevision? {
        guard let selectedID else { return revisions.first }
        return revisions.first { $0.id == selectedID }
    }

    var body: some View {
        NavigationStack {
            Group {
                if revisions.isEmpty {
                    ContentUnavailableView(
                        "policy.history.empty_title",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("policy.history.empty_desc")
                    )
                    .background(SlackWater.canvas)
                } else {
                    #if os(macOS)
                    HSplitView {
                        revisionList
                            .frame(minWidth: 220, idealWidth: 250)
                        revisionPreview
                            .frame(minWidth: 380)
                    }
                    #else
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(revisions.enumerated()), id: \.element.id) { idx, rev in
                                if idx > 0 { SlackHairline(leadingInset: 16) }
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text(rev.note)
                                            .font(SlackType.primaryRow)
                                            .foregroundStyle(SlackWater.ink)
                                        Spacer()
                                        Text(TimeDisplay.absolute(rev.savedAt))
                                            .font(.caption)
                                            .foregroundStyle(SlackWater.secondary)
                                    }
                                    HStack {
                                        let count = rev.policy.components(separatedBy: .newlines).count
                                        Label(String(localized: "policy.line_count", defaultValue: "\(count) lines"), systemImage: "doc.text")
                                            .font(.caption)
                                            .foregroundStyle(SlackWater.secondary)
                                        Spacer()
                                        Button("policy.history.load_into_editor") {
                                            onRestore(rev.policy)
                                        }
                                        .buttonStyle(SlackSecondaryButtonStyle(compact: true))
                                    }
                                }
                                .padding(14)
                            }
                        }
                        .slackCard()
                        .padding(16)
                    }
                    .background(SlackWater.canvas.ignoresSafeArea())
                    #endif
                }
            }
            .navigationTitle("policy.history.title")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.close") { dismiss() }
                }
                #if os(macOS)
                if let rev = selectedRevision {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("policy.history.load_selected") {
                            onRestore(rev.policy)
                        }
                        .buttonStyle(SlackPrimaryButtonStyle(compact: true))
                    }
                }
                #endif
            }
            .onAppear {
                selectedID = revisions.first?.id
            }
        }
        .tint(SlackWater.blue)
        #if os(iOS)
        .presentationDragIndicator(.visible)
        #elseif os(macOS)
        .frame(minWidth: 680, minHeight: 460)
        #endif
    }

    private var revisionList: some View {
        List(revisions, selection: $selectedID) { rev in
            VStack(alignment: .leading, spacing: 3) {
                Text(rev.note)
                    .font(.subheadline.weight(.medium))
                Text(TimeDisplay.absolute(rev.savedAt))
                    .font(.caption2)
                    .foregroundStyle(SlackWater.secondary)
            }
            .padding(.vertical, 2)
            .tag(rev.id)
        }
    }

    @ViewBuilder
    private var revisionPreview: some View {
        if let rev = selectedRevision {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("policy.history.diff_hint")
                        .font(.caption)
                        .foregroundStyle(SlackWater.secondary)
                    Spacer()
                }
                .padding(10)
                .background(SlackWater.canvas)
                SlackHairline()
                PolicyDiffScrollView(diff: PolicyDiffEngine.diff(old: currentDraft, new: rev.policy))
                    .background(SlackWater.surface)
            }
        } else {
            ContentUnavailableView("policy.history.select_snapshot", systemImage: "doc.text.magnifyingglass")
        }
    }
}
