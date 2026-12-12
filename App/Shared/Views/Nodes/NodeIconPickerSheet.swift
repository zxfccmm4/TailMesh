import SwiftUI
import HeadscaleKit

struct NodeIconPickerSheet: View {
    enum SourceTab: String, CaseIterable, Identifiable {
        case presets
        case sfSymbols
        case iconPacks
        case directURL

        var id: String { rawValue }

        var title: String {
            switch self {
            case .presets: return String(localized: "nodes.icon_picker.tab.presets", defaultValue: "Devices")
            case .sfSymbols: return String(localized: "nodes.icon_picker.tab.sf_symbols", defaultValue: "SF Symbols")
            case .iconPacks: return String(localized: "nodes.icon_picker.tab.icon_packs", defaultValue: "Icon Packs")
            case .directURL: return String(localized: "nodes.icon_picker.tab.direct_url", defaultValue: "URL")
            }
        }
    }

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let node: HSNode

    @State private var sourceTab: SourceTab = .presets
    @State private var selectedPreset: BuiltInNodeIcon?
    @State private var presetSearch = ""

    @State private var selectedSymbol: String = ""
    @State private var customSymbolInput: String = ""
    @State private var selectedTint: NodeIconTint = .auto
    @State private var symbolSearch = ""

    @State private var selectedPackID: UUID?
    @State private var packSearch = ""
    @State private var selectedPackEntry: IconPackEntry?

    @State private var directURLInput = ""
    @State private var applyToSiblings = false
    @State private var showPackManager = false

    private var siblings: [HSNode] {
        store.siblingNodes(matchingPrefixOf: node)
    }

    private var siblingPrefixLabel: String? {
        guard siblings.count > 1 else { return nil }
        return SmartNodeIconResolver.siblingPrefix(for: node.displayName)
    }

    private var activePack: ImportedIconPack? {
        if let selectedPackID, let found = store.iconPacks.first(where: { $0.id == selectedPackID }) {
            return found
        }
        return store.iconPacks.first
    }

    private var draftAssignment: NodeIconAssignment? {
        switch sourceTab {
        case .presets:
            guard let selectedPreset else { return nil }
            return .preset(selectedPreset)
        case .sfSymbols:
            let typed = customSymbolInput.trimmingCharacters(in: .whitespacesAndNewlines)
            let name = !typed.isEmpty ? typed : selectedSymbol
            guard !name.isEmpty, SFSymbolValidator.isValid(name) else { return nil }
            return .sfSymbol(name: name, tint: selectedTint)
        case .iconPacks:
            guard let entry = selectedPackEntry else { return nil }
            return .remoteImage(url: entry.url, label: entry.name, packID: activePack?.id)
        case .directURL:
            let trimmed = directURLInput.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let url = IconPackParser.resolveURL(trimmed),
                  let scheme = url.scheme?.lowercased(),
                  scheme == "https" || scheme == "http" else { return nil }
            return .remoteImage(url: url.absoluteString, label: url.deletingPathExtension().lastPathComponent, packID: nil)
        }
    }

    private var previewAssignment: NodeIconAssignment? {
        draftAssignment ?? store.nodeIconAssignment(for: node)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                previewHeader
                Divider()

                ScrollView {
                    VStack(spacing: 16) {
                        Picker("nodes.icon_picker.source_label", selection: $sourceTab) {
                            ForEach(SourceTab.allCases) { tab in
                                Text(tab.title).tag(tab)
                            }
                        }
                        .pickerStyle(.segmented)

                        switch sourceTab {
                        case .presets:
                            presetsContent
                        case .sfSymbols:
                            sfSymbolsContent
                        case .iconPacks:
                            iconPacksContent
                        case .directURL:
                            directURLContent
                        }
                    }
                    .padding(16)
                }
                .background(AppleSurface.groupedBackground.ignoresSafeArea())
            }
            .animation(AppleMotion.snappy, value: sourceTab)
            .animation(AppleMotion.snappy, value: selectedTint)
            .navigationTitle("nodes.action.customize_icon")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
                ToolbarItemGroup(placement: .confirmationAction) {
                    if store.nodeIconAssignment(for: node) != nil {
                        Button("nodes.icon_picker.restore_default") {
                            AppleHaptics.light()
                            let targets = applyToSiblings ? siblings : [node]
                            store.setNodeIcon(nil, forNodes: targets)
                            dismiss()
                        }
                    }

                    Button("common.apply") {
                        applySelection()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(draftAssignment == nil)
                }
            }
            .sheet(isPresented: $showPackManager) {
                IconPackManagerSheet()
                    .environment(store)
            }
            .onAppear {
                hydrateInitialState()
            }
        }
        #if os(iOS)
        .presentationDragIndicator(.visible)
        #elseif os(macOS)
        .frame(minWidth: 540, idealWidth: 600, minHeight: 580, idealHeight: 660)
        #endif
    }

    // MARK: - Live Preview Header

    private var previewHeader: some View {
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                NodeIconAvatar(
                    node: node,
                    assignment: previewAssignment,
                    size: 58
                )
                .shadow(color: .black.opacity(0.06), radius: 8, y: 3)

                VStack(alignment: .leading, spacing: 3) {
                    Text(node.displayName)
                        .font(.headline)
                        .lineLimit(1)
                    if let ip = node.ipv4 {
                        Text(ip)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    Text(previewCaption)
                        .font(.caption2)
                        .foregroundStyle(Color.accentColor)
                }

                Spacer()
            }

            if let prefix = siblingPrefixLabel {
                Toggle(isOn: $applyToSiblings) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.stack.3d.up")
                            .font(.caption)
                            .foregroundStyle(Color.accentColor)
                        Text(
                            String(
                                localized: "nodes.icon_picker.apply_to_siblings",
                                defaultValue: "Apply to all “\(prefix)” nodes (\(siblings.count) devices)"
                            )
                        )
                            .font(.caption.weight(.medium))
                    }
                }
                .toggleStyle(.switch)
                .controlSize(.small)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(AppleSurface.cardBackground)
    }

    private var previewCaption: String {
        switch previewAssignment {
        case .preset(let preset):
            return String(localized: "nodes.icon_picker.preview.preset", defaultValue: "Built-in · \(preset.displayName)")
        case .sfSymbol(let name, _):
            return "SF Symbol · \(name)"
        case .remoteImage(_, let label, _):
            let resolvedLabel = label ?? String(localized: "nodes.icon_picker.remote_image_fallback", defaultValue: "Remote Image")
            return String(localized: "nodes.icon_picker.preview.custom", defaultValue: "Custom Icon · \(resolvedLabel)")
        case .none:
            let smart = SmartNodeIconResolver.defaultPreset(for: node)
            return String(localized: "nodes.icon_picker.preview.smart_default", defaultValue: "Smart Default · \(smart.displayName)")
        }
    }

    // MARK: - Tab 1: Built-in Device & OS Presets (Apple / Windows / Linux / Android / Network)

    private var presetsContent: some View {
        let q = presetSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filteredCategories: [(category: BuiltInIconCategory, items: [BuiltInNodeIcon])] = BuiltInIconCategory.allCases.compactMap { category in
            let items = q.isEmpty
                ? category.icons
                : category.icons.filter { $0.searchKeywords.contains(q) }
            return items.isEmpty ? nil : (category, items)
        }

        return VStack(alignment: .leading, spacing: 14) {
            // Search box
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("nodes.icon_picker.search_presets_placeholder", text: $presetSearch)
                    .font(.subheadline)
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                if !presetSearch.isEmpty {
                    Button { presetSearch = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            if filteredCategories.isEmpty {
                ContentUnavailableView(
                    "nodes.icon_picker.no_presets_title",
                    systemImage: "magnifyingglass",
                    description: Text("nodes.icon_picker.no_presets_desc")
                )
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity)
                .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else {
                ForEach(filteredCategories, id: \.category.id) { group in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(group.category.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("\(group.items.count)")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.tertiary)
                        }

                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 68, maximum: 84), spacing: 10)],
                            spacing: 12
                        ) {
                            ForEach(group.items) { icon in
                                let isSelected = selectedPreset == icon
                                Button {
                                    AppleHaptics.selection()
                                    withAnimation(AppleMotion.snappy) {
                                        selectedPreset = icon
                                    }
                                } label: {
                                    VStack(spacing: 5) {
                                        ZStack(alignment: .topTrailing) {
                                            BuiltInNodeIconBadge(icon: icon, size: 48)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                                                        .strokeBorder(
                                                            isSelected ? Color.accentColor : Color.primary.opacity(0.06),
                                                            lineWidth: isSelected ? 2 : 0.75
                                                        )
                                                )

                                            if isSelected {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.caption)
                                                    .foregroundStyle(.white, Color.accentColor)
                                                    .offset(x: 4, y: -4)
                                            }
                                        }
                                        .scaleEffect(isSelected ? 1.06 : 1.0)

                                        Text(icon.displayName)
                                            .font(.caption2)
                                            .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                                            .lineLimit(1)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(14)
                    .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
        }
    }

    // MARK: - Tab 2: SF Symbols

    private var sfSymbolsContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Color Swatches Card
            VStack(alignment: .leading, spacing: 10) {
                Text("nodes.icon_picker.tint_label")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(NodeIconTint.allCases) { tint in
                            let isSelected = selectedTint == tint
                            Button {
                                AppleHaptics.selection()
                                withAnimation(AppleMotion.snappy) { selectedTint = tint }
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(tint == .auto ? AppleSurface.subtleFill : tint.swiftUIColor)
                                        .frame(width: 28, height: 28)
                                        .overlay(
                                            Circle()
                                                .strokeBorder(
                                                    isSelected ? Color.primary.opacity(0.6) : Color.primary.opacity(0.08),
                                                    lineWidth: isSelected ? 2 : 0.75
                                                )
                                        )
                                    if tint == .auto {
                                        Image(systemName: "sparkles")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(.secondary)
                                    } else if isSelected {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(.white)
                                    }
                                }
                                .scaleEffect(isSelected ? 1.12 : 1.0)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(tint.displayName)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .padding(14)
            .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            // Custom SF Symbol Name Input + Search
            VStack(alignment: .leading, spacing: 10) {
                Text("nodes.icon_picker.custom_sf_title")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("nodes.icon_picker.custom_sf_placeholder", text: $customSymbolInput)
                        .font(.subheadline.monospaced())
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .onChange(of: customSymbolInput) { _, newValue in
                            symbolSearch = newValue
                        }
                    if !customSymbolInput.isEmpty {
                        Button {
                            customSymbolInput = ""
                            symbolSearch = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(AppleSurface.subtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                let trimmed = customSymbolInput.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    let valid = SFSymbolValidator.isValid(trimmed)
                    HStack(spacing: 6) {
                        Image(systemName: valid ? "checkmark.circle.fill" : "exclamationmark.circle")
                            .foregroundStyle(valid ? .green : .orange)
                        Text(
                            valid
                                ? String(localized: "nodes.icon_picker.sf_valid", defaultValue: "Recognized system SF Symbol “\(trimmed)”; tap Apply to use it")
                                : String(localized: "nodes.icon_picker.sf_invalid", defaultValue: "“\(trimmed)” not found in system symbols; pick a symbol below")
                        )
                            .font(.caption)
                            .foregroundStyle(valid ? .green : .secondary)
                    }
                }
            }
            .padding(14)
            .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            // Curated SF Symbol Categories
            let query = symbolSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            ForEach(SFSymbolCategory.catalog) { category in
                let symbols = query.isEmpty
                    ? category.symbols
                    : category.symbols.filter { $0.lowercased().contains(query) }
                if !symbols.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(category.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 48, maximum: 58), spacing: 10)],
                            spacing: 10
                        ) {
                            ForEach(symbols, id: \.self) { sym in
                                let activeName = customSymbolInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                    ? selectedSymbol
                                    : customSymbolInput.trimmingCharacters(in: .whitespacesAndNewlines)
                                let isSelected = activeName == sym
                                let displayTint = selectedTint == .auto
                                    ? SmartNodeIconResolver.defaultSymbol(for: node).tint
                                    : selectedTint

                                Button {
                                    AppleHaptics.selection()
                                    selectedSymbol = sym
                                    customSymbolInput = ""
                                } label: {
                                    Image(systemName: sym)
                                        .font(.title3)
                                        .symbolRenderingMode(.hierarchical)
                                        .foregroundStyle(isSelected ? .white : displayTint.swiftUIColor)
                                        .frame(width: 48, height: 48)
                                        .background(
                                            isSelected ? displayTint.swiftUIColor : AppleSurface.subtleFill,
                                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        )
                                        .scaleEffect(isSelected ? 1.06 : 1.0)
                                }
                                .buttonStyle(.plain)
                                .help(sym)
                            }
                        }
                    }
                    .padding(14)
                    .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
        }
    }

    // MARK: - Tab 3: Imported Icon Packs

    private var iconPacksContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            if store.iconPacks.isEmpty {
                VStack(spacing: 14) {
                    ContentUnavailableView {
                        Label("nodes.icon_picker.no_packs_title", systemImage: "photo.stack")
                    } description: {
                        Text("nodes.icon_picker.no_packs_desc")
                    } actions: {
                        Button {
                            AppleHaptics.light()
                            showPackManager = true
                        } label: {
                            Label("nodes.icon_picker.import_pack", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity)
                .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(store.iconPacks) { pack in
                            let isCurrent = activePack?.id == pack.id
                            Button {
                                AppleHaptics.selection()
                                withAnimation(AppleMotion.snappy) { selectedPackID = pack.id }
                            } label: {
                                HStack(spacing: 5) {
                                    Text(pack.name)
                                    Text("\(pack.icons.count)")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(isCurrent ? .white.opacity(0.85) : .secondary)
                                }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(isCurrent ? .white : .primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    isCurrent ? Color.accentColor : AppleSurface.cardBackground,
                                    in: Capsule()
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            AppleHaptics.light()
                            showPackManager = true
                        } label: {
                            Label("nodes.icon_picker.manage_import", systemImage: "plus.circle")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Color.accentColor)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Color.accentColor.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField(
                        String(localized: "nodes.icon_picker.search_in_pack", defaultValue: "Search icons in “\(activePack?.name ?? "")”…"),
                        text: $packSearch
                    )
                        .font(.subheadline)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                    if !packSearch.isEmpty {
                        Button { packSearch = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                if let pack = activePack {
                    let q = packSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    let entries = q.isEmpty
                        ? pack.icons
                        : pack.icons.filter { $0.name.lowercased().contains(q) }

                    if entries.isEmpty {
                        ContentUnavailableView(
                            "nodes.icon_picker.no_matching_icons_title",
                            systemImage: "magnifyingglass",
                            description: Text("nodes.icon_picker.no_matching_icons_desc")
                        )
                        .padding(.vertical, 24)
                        .frame(maxWidth: .infinity)
                        .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    } else {
                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 72, maximum: 92), spacing: 10)],
                            spacing: 12
                        ) {
                            ForEach(entries) { entry in
                                let isSelected = selectedPackEntry?.url == entry.url
                                Button {
                                    AppleHaptics.selection()
                                    withAnimation(AppleMotion.snappy) {
                                        selectedPackEntry = entry
                                    }
                                } label: {
                                    VStack(spacing: 6) {
                                        ZStack(alignment: .topTrailing) {
                                            CachedRemoteIconView(urlString: entry.url)
                                                .padding(6)
                                                .frame(width: 52, height: 52)
                                                .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                        .strokeBorder(
                                                            isSelected ? Color.accentColor : Color.primary.opacity(0.07),
                                                            lineWidth: isSelected ? 2 : 0.75
                                                        )
                                                )

                                            if isSelected {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.caption)
                                                    .foregroundStyle(.white, Color.accentColor)
                                                    .offset(x: 4, y: -4)
                                            }
                                        }
                                        .scaleEffect(isSelected ? 1.05 : 1.0)

                                        Text(entry.name)
                                            .font(.caption2)
                                            .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                                            .lineLimit(1)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(14)
                        .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }
            }
        }
    }

    // MARK: - Tab 4: Direct Image URL

    private var directURLContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("nodes.icon_picker.direct_url_title")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                TextField("https://example.com/icon.png", text: $directURLInput)
                    .font(.subheadline.monospaced())
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                    #endif

                Button {
                    AppleHaptics.light()
                    if let clip = ClipboardHelper.readText(), !clip.isEmpty {
                        directURLInput = clip.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                } label: {
                    Image(systemName: "doc.on.clipboard")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(AppleSurface.subtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            Text("nodes.icon_picker.direct_url_footer")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Actions & Initialization

    private func hydrateInitialState() {
        let smartPreset = SmartNodeIconResolver.defaultPreset(for: node)
        selectedPreset = smartPreset
        selectedSymbol = smartPreset.fallbackSFSymbol
        selectedTint = .auto
        selectedPackID = store.iconPacks.first?.id

        if let existing = store.nodeIconAssignment(for: node) {
            switch existing {
            case .preset(let preset):
                sourceTab = .presets
                selectedPreset = preset
            case .sfSymbol(let name, let tint):
                sourceTab = .sfSymbols
                selectedTint = tint
                if SFSymbolCategory.allSymbols.contains(name) {
                    selectedSymbol = name
                } else {
                    customSymbolInput = name
                }
            case .remoteImage(let url, let label, let packID):
                if let packID, let pack = store.iconPacks.first(where: { $0.id == packID }) {
                    sourceTab = .iconPacks
                    selectedPackID = pack.id
                    selectedPackEntry = pack.icons.first(where: { $0.url == url })
                        ?? IconPackEntry(name: label ?? String(localized: "nodes.icon_picker.icon_fallback", defaultValue: "Icon"), url: url)
                } else {
                    sourceTab = .directURL
                    directURLInput = url
                }
            }
        }
    }

    private func applySelection() {
        guard let assignment = draftAssignment else { return }
        AppleHaptics.success()
        let targets = applyToSiblings ? siblings : [node]
        store.setNodeIcon(assignment, forNodes: targets)
        dismiss()
    }
}
