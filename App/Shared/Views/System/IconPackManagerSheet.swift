import SwiftUI
import UniformTypeIdentifiers
import HeadscaleKit

struct IconPackManagerSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Namespace private var zoomNamespace

    @State private var urlInput = ""
    @State private var isImporting = false
    @State private var refreshingPackID: UUID?
    @State private var errorMessage: String?
    @State private var showFileImporter = false
    @State private var showPasteJSONSheet = false
    @State private var deletingPack: ImportedIconPack?

    var body: some View {
        NavigationStack {
            List {
                // 1. Remote URL & Local File Import Section
                Section {
                    HStack(spacing: 8) {
                        TextField("system.icon_packs.url_placeholder", text: $urlInput)
                            .autocorrectionDisabled()
                            #if os(iOS)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.URL)
                            #endif

                        Button {
                            AppleHaptics.light()
                            if let clip = ClipboardHelper.readText(), !clip.isEmpty {
                                urlInput = clip.trimmingCharacters(in: .whitespacesAndNewlines)
                            } else {
                                store.showToast(String(localized: "common.clipboard_empty", defaultValue: "Clipboard is empty"), kind: .info)
                            }
                        } label: {
                            Image(systemName: "doc.on.clipboard")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help("system.icon_packs.paste_url_help")
                    }

                    if isImporting {
                        VStack(spacing: 6) {
                            InlineActivityBar()
                            Text("system.icon_packs.downloading")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }

                    Button {
                        Task { await importFromURL() }
                    } label: {
                        HStack {
                            Spacer()
                            Label(
                                isImporting
                                    ? String(localized: "system.icon_packs.importing", defaultValue: "Importing…")
                                    : String(localized: "system.icon_packs.import_from_url", defaultValue: "Import Icon Pack from URL"),
                                systemImage: "square.and.arrow.down"
                            )
                            Spacer()
                        }
                    }
                    .buttonStyle(SlackPrimaryButtonStyle())
                    .disabled(isImporting || urlInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))

                    HStack(spacing: 10) {
                        Button {
                            AppleHaptics.light()
                            showFileImporter = true
                        } label: {
                            Label("system.icon_packs.import_local_json", systemImage: "folder")
                                .font(.caption.weight(.medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)

                        Button {
                            AppleHaptics.light()
                            showPasteJSONSheet = true
                        } label: {
                            Label("system.icon_packs.paste_json_text", systemImage: "doc.plaintext")
                                .font(.caption.weight(.medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 6, trailing: 0))

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                } header: {
                    Text("system.icon_packs.import_section_title")
                } footer: {
                    Text("system.icon_packs.import_section_footer")
                }

                // 2. Installed Packs
                Section {
                    if store.iconPacks.isEmpty {
                        ContentUnavailableView(
                            "system.icon_packs.empty_title",
                            systemImage: "photo.stack",
                            description: Text("system.icon_packs.empty_desc")
                        )
                        .listRowBackground(Color.clear)
                    } else {
                        ForEach(store.iconPacks) { pack in
                            NavigationLink {
                                IconPackBrowserView(pack: pack)
                                    .zoomNavigationTransition(sourceID: pack.id, in: zoomNamespace)
                            } label: {
                                packRow(pack)
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    deletingPack = pack
                                } label: {
                                    Label("common.delete", systemImage: "trash")
                                }
                                if pack.sourceURL != nil {
                                    Button {
                                        Task { await refreshPack(pack) }
                                    } label: {
                                        Label("system.icon_packs.update", systemImage: "arrow.clockwise")
                                    }
                                    .tint(.blue)
                                }
                            }
                        }
                    }
                } header: {
                    Text(String(localized: "system.icon_packs.installed_header", defaultValue: "Imported Icon Packs (\(store.iconPacks.count))"))
                } footer: {
                    if !store.iconPacks.isEmpty {
                        Text("system.icon_packs.installed_footer")
                    }
                }
            }
            #if os(iOS)
            .listStyle(.insetGrouped)
            .listSectionSpacing(.compact)
            #endif
            .scrollContentBackground(.hidden)
            .background(SlackWater.canvas.ignoresSafeArea())
            .navigationTitle("system.icon_packs.title")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.done") { dismiss() }
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.json, .plainText],
                allowsMultipleSelection: false
            ) { result in
                handleFileImport(result)
            }
            .sheet(isPresented: $showPasteJSONSheet) {
                PasteIconPackJSONSheet()
                    .environment(store)
            }
            .confirmationDialog(
                String(localized: "system.icon_packs.delete_confirm_title", defaultValue: "Delete icon pack \"\(deletingPack?.name ?? "")\"?"),
                isPresented: Binding(get: { deletingPack != nil }, set: { if !$0 { deletingPack = nil } }),
                titleVisibility: .visible
            ) {
                Button("common.confirm_delete", role: .destructive) {
                    if let target = deletingPack {
                        AppleHaptics.warning()
                        store.deleteIconPack(target)
                    }
                }
                Button("common.cancel", role: .cancel) {}
            } message: {
                Text("system.icon_packs.delete_confirm_message")
            }
        }
        .tint(SlackWater.blue)
        #if os(iOS)
        .presentationDragIndicator(.visible)
        #elseif os(macOS)
        .frame(minWidth: 520, idealWidth: 560, minHeight: 500)
        #endif
    }

    private func packRow(_ pack: ImportedIconPack) -> some View {
        HStack(spacing: 12) {
            // Mini 2x2 mosaic preview of first 4 icons
            LazyVGrid(columns: [GridItem(.fixed(18), spacing: 2), GridItem(.fixed(18), spacing: 2)], spacing: 2) {
                ForEach(pack.icons.prefix(4)) { entry in
                    CachedRemoteIconView(urlString: entry.url, fallbackSymbol: "photo")
                        .frame(width: 18, height: 18)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
            }
            .padding(4)
            .frame(width: 44, height: 44)
            .background(AppleSurface.subtleFill, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .zoomTransitionSource(id: pack.id, in: zoomNamespace, cornerRadius: 11)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(pack.name)
                        .font(.headline)
                        .lineLimit(1)
                    BadgePill(text: String(localized: "system.icon_packs.icons_count", defaultValue: "\(pack.icons.count) icons"), tone: .accent)
                }

                if let desc = pack.description, !desc.isEmpty {
                    Text(desc)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                HStack(spacing: 6) {
                    if let host = pack.sourceURL.flatMap({ URL(string: $0)?.host }) {
                        Text(host)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.tertiary)
                    } else {
                        Text("system.icon_packs.local_import")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                    Text("· \(TimeDisplay.relative(pack.updatedAt))")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer(minLength: 4)

            #if os(macOS)
            if pack.sourceURL != nil {
                Button {
                    Task { await refreshPack(pack) }
                } label: {
                    if refreshingPackID == pack.id {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(refreshingPackID == pack.id)
                .help("system.icon_packs.refresh_remote_help")
            }

            Button(role: .destructive) {
                deletingPack = pack
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("system.icon_packs.remove_help")
            #else
            if refreshingPackID == pack.id {
                ProgressView().controlSize(.small)
            }
            #endif
        }
        .padding(.vertical, 3)
    }

    private func importFromURL() async {
        errorMessage = nil
        isImporting = true
        defer { isImporting = false }

        do {
            _ = try await store.importIconPack(fromURL: urlInput)
            AppleHaptics.success()
            urlInput = ""
        } catch {
            AppleHaptics.error()
            errorMessage = error.localizedDescription
        }
    }

    private func refreshPack(_ pack: ImportedIconPack) async {
        errorMessage = nil
        refreshingPackID = pack.id
        defer { refreshingPackID = nil }

        do {
            _ = try await store.refreshIconPack(pack)
            AppleHaptics.success()
        } catch {
            AppleHaptics.error()
            errorMessage = error.localizedDescription
        }
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        errorMessage = nil
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let fallback = url.deletingPathExtension().lastPathComponent
                let defaultFallback = String(localized: "system.icon_packs.local_fallback_name", defaultValue: "Local Icon Pack")
                _ = try store.importIconPack(fromJSONData: data, fallbackName: fallback.isEmpty ? defaultFallback : fallback)
                AppleHaptics.success()
            } catch {
                AppleHaptics.error()
                errorMessage = error.localizedDescription
            }
        case .failure(let error):
            AppleHaptics.error()
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Paste Raw JSON Sheet

private struct PasteIconPackJSONSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var rawJSON = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                }

                TextEditor(text: $rawJSON)
                    .font(.system(.caption, design: .monospaced))
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .scrollContentBackground(.hidden)
                    .textInputAutocapitalization(.never)
                    #endif
                    .padding(12)
                    .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(.horizontal, 16)

                HStack {
                    Button {
                        if let clip = ClipboardHelper.readText(), !clip.isEmpty {
                            rawJSON = clip
                        }
                    } label: {
                        Label("system.icon_packs.paste_clipboard", systemImage: "doc.on.clipboard")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Spacer()

                    Text("system.icon_packs.paste_json_hint")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
            .padding(.top, 10)
            .background(AppleSurface.groupedBackground.ignoresSafeArea())
            .navigationTitle("system.icon_packs.paste_json_title")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("system.icon_packs.import_action") {
                        do {
                            let fallbackName = String(localized: "system.icon_packs.pasted_fallback_name", defaultValue: "Pasted Icon Pack")
                            _ = try store.importIconPack(fromJSONData: Data(rawJSON.utf8), fallbackName: fallbackName)
                            AppleHaptics.success()
                            dismiss()
                        } catch {
                            AppleHaptics.error()
                            errorMessage = error.localizedDescription
                        }
                    }
                    .disabled(rawJSON.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .tint(SlackWater.blue)
        #if os(iOS)
        .presentationDragIndicator(.visible)
        #elseif os(macOS)
        .frame(minWidth: 500, minHeight: 420)
        #endif
    }
}

// MARK: - Full Pack Icon Browser

struct IconPackBrowserView: View {
    let pack: ImportedIconPack
    @State private var searchText = ""

    private var filteredIcons: [IconPackEntry] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return pack.icons }
        return pack.icons.filter { $0.name.lowercased().contains(q) }
    }

    var body: some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 74, maximum: 94), spacing: 12)],
                spacing: 12
            ) {
                ForEach(filteredIcons) { entry in
                    VStack(spacing: 6) {
                        CachedRemoteIconView(urlString: entry.url)
                            .padding(6)
                            .frame(width: 52, height: 52)
                            .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
                            )
                        Text(entry.name)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .padding(16)
        }
        .background(AppleSurface.groupedBackground.ignoresSafeArea())
        .navigationTitle(String(localized: "system.icon_packs.browser_title", defaultValue: "\(pack.name) (\(pack.icons.count))"))
        .searchable(text: $searchText, prompt: "system.icon_packs.search_prompt")
    }
}
