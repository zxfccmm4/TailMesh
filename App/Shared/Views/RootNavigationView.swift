import SwiftUI
import HeadscaleKit

struct RootNavigationView: View {
    @Environment(AppStore.self) private var store
    @Environment(BiometricLockManager.self) private var lockManager
    @Environment(TailMeshAssistantController.self) private var assistantController
    @Environment(\.scenePhase) private var scenePhase
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    private var hasActiveAssistantWork: Bool {
        assistantController.manager.activeSession.isStreaming
            || assistantController.manager.backgroundActivityCount > 0
    }

    var body: some View {
        @Bindable var bindableStore = store

        ZStack {
            Group {
                if store.profiles.isEmpty {
                    WelcomeOnboardingView()
                } else {
                    #if os(macOS)
                    splitWorkspace
                    #else
                    if horizontalSizeClass == .regular {
                        splitWorkspace
                    } else {
                        compactTabWorkspace
                    }
                    #endif
                }
            }
            .overlay(alignment: .bottom) {
                if let toast = store.toast, !lockManager.isLocked {
                    ToastBannerView(toast: toast)
                        .padding(.bottom, 18)
                        .transition(.move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.96)))
                }
            }
            .animation(AppleMotion.bouncy, value: store.toast?.id)

            if lockManager.isLockEnabled && lockManager.privacyBlurEnabled && scenePhase != .active && !lockManager.isLocked {
                PrivacyShieldView()
                    .transition(.opacity)
            }

            if lockManager.isLocked {
                AppLockOverlayView()
                    .transition(.opacity)
            }
        }
        .animation(AppleMotion.smooth, value: lockManager.isLocked)
        .sheet(isPresented: $bindableStore.presentAddServerSheet) {
            ServerEditorSheet(editingProfile: nil)
                .environment(store)
        }
        .sheet(isPresented: $bindableStore.presentServerManagerSheet) {
            ServerListSheet()
                .environment(store)
        }
        .sheet(isPresented: $bindableStore.presentCreateKeySheet) {
            CreatePreAuthKeySheet()
                .environment(store)
        }
        .sheet(isPresented: $bindableStore.presentAuthRegistrationSheet) {
            AuthRegistrationSheet()
                .environment(store)
        }
        .sheet(isPresented: $bindableStore.presentIconPackManagerSheet) {
            IconPackManagerSheet()
                .environment(store)
        }
        .sheet(isPresented: $bindableStore.presentAssistantSheet) {
            TailMeshAssistantWorkspaceView(showCloseButton: true) {
                store.presentAssistantSheet = false
            }
            .environment(store)
            .environment(assistantController)
            #if os(iOS)
            .presentationDragIndicator(.visible)
            #endif
        }
        .onOpenURL { url in
            store.handleDeepLink(url)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSUbiquitousKeyValueStore.didChangeExternallyNotification)) { _ in
            store.syncProfilesFromICloud(silent: true)
        }
        .task {
            await store.bootstrap()
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--open-assistant") {
                store.presentAssistantSheet = true
            }
            #endif
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                lockManager.handleDidBecomeActive()
                if store.selectedProfile != nil {
                    store.startAutoRefresh()
                    Task { await store.refreshAll(silent: true) }
                }
            case .background:
                lockManager.handleDidEnterBackground()
                store.stopAutoRefresh()
            case .inactive:
                store.stopAutoRefresh()
            @unknown default:
                break
            }
        }
    }

    // MARK: - macOS 26 Tahoe & iPadOS 26 NavigationSplitView

    private var splitWorkspace: some View {
        NavigationSplitView {
            List(selection: Binding<AppSection?>(
                get: { store.activeSection },
                set: { if let newValue = $0 { store.activeSection = newValue } }
            )) {
                Section("nav.sidebar.server") {
                    serverSwitcherRow
                }

                Section("nav.sidebar.control_plane") {
                    ForEach(AppSection.allCases) { section in
                        Label(section.title, systemImage: section.systemImage)
                            .badge(badgeCount(for: section))
                            .tag(section)
                    }
                }

                if let ov = store.overview {
                    Section("nav.sidebar.current_instance") {
                        sidebarTelemetryCard(overview: ov)
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationTitle("TailMesh")
            #if os(macOS)
            .navigationSplitViewColumnWidth(min: 224, ideal: 248, max: 290)
            #endif
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        store.presentServerManagerSheet = true
                    } label: {
                        Label("nav.manage_servers", systemImage: "server.rack")
                    }
                }
            }
        } detail: {
            VStack(spacing: 0) {
                offlineOrErrorBanner
                sectionView(for: store.activeSection)
            }
        }
    }

    private func sidebarTelemetryCard(overview ov: HSServerOverview) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                ControlPlaneLiveDot(
                    color: ov.healthy ? .green : .red,
                    isActive: ov.healthy,
                    size: 7
                )
                Text(
                    ov.healthy
                        ? String(localized: "nav.status.healthy", defaultValue: "Control plane healthy")
                        : String(localized: "nav.status.unhealthy", defaultValue: "Connection issue")
                )
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                Spacer(minLength: 4)
                BadgePill(
                    text: ov.capabilities.generation.rawValue,
                    tone: .accent,
                    monospaced: true
                )
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(String(localized: "menubar.online_ratio", defaultValue: "\(store.onlineNodeCount)/\(store.nodes.count) online"))
                        .font(.caption2.monospacedDigit().weight(.medium))
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                    Spacer()
                    if let ver = ov.version?.displayVersion {
                        Text(ver)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                }
                MeshAvailabilityBar(
                    online: store.onlineNodeCount,
                    total: store.nodes.count,
                    healthy: ov.healthy,
                    height: 4.5
                )
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - iPhone Native iOS 26 Liquid Glass TabView

    #if os(iOS)
    private var compactTabWorkspace: some View {
        @Bindable var bindableStore = store

        return TabView(selection: $bindableStore.activeSection) {
            Tab(AppSection.nodes.shortTitle, systemImage: AppSection.nodes.systemImage, value: AppSection.nodes) {
                NavigationStack {
                    NodesView()
                        .safeAreaInset(edge: .top, spacing: 0) { offlineOrErrorBanner }
                        .toolbar { compactServerToolbar }
                }
            }

            Tab(AppSection.routes.shortTitle, systemImage: AppSection.routes.systemImage, value: AppSection.routes) {
                NavigationStack {
                    RoutesCenterView()
                        .safeAreaInset(edge: .top, spacing: 0) { offlineOrErrorBanner }
                        .toolbar { compactServerToolbar }
                }
            }
            .badge(store.pendingRouteCount)

            Tab(AppSection.keys.shortTitle, systemImage: AppSection.keys.systemImage, value: AppSection.keys) {
                NavigationStack {
                    CredentialsHubView()
                        .safeAreaInset(edge: .top, spacing: 0) { offlineOrErrorBanner }
                        .toolbar { compactServerToolbar }
                }
            }

            Tab(AppSection.policy.shortTitle, systemImage: AppSection.policy.systemImage, value: AppSection.policy) {
                NavigationStack {
                    PolicyEditorView()
                        .safeAreaInset(edge: .top, spacing: 0) { offlineOrErrorBanner }
                        .toolbar { compactServerToolbar }
                }
            }

            Tab(AppSection.system.shortTitle, systemImage: AppSection.system.systemImage, value: AppSection.system) {
                NavigationStack {
                    SystemAndUsersView()
                        .safeAreaInset(edge: .top, spacing: 0) { offlineOrErrorBanner }
                        .toolbar { compactServerToolbar }
                }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .assistantBottomAccessory(isEnabled: hasActiveAssistantWork && !lockManager.isLocked) {
            AssistantTabAccessoryView(assistant: assistantController.manager) {
                store.presentAssistantSheet = true
            }
        }
        .onChange(of: store.activeSection) { _, _ in
            AppleHaptics.selection()
        }
    }

    /// Clean circular server switcher button in `.topBarLeading` so Large & collapsed Inline titles always breathe.
    @ToolbarContentBuilder
    private var compactServerToolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Menu {
                Section(store.selectedProfile?.name ?? String(localized: "nav.sidebar.server", defaultValue: "Server")) {
                    ForEach(store.profiles) { profile in
                        Button {
                            AppleHaptics.selection()
                            Task { await store.selectServer(profile.id) }
                        } label: {
                            Label(profile.name, systemImage: profile.id == store.selectedServerID ? "checkmark.circle.fill" : "circle")
                        }
                    }
                }
                Divider()
                Button {
                    store.presentAddServerSheet = true
                } label: {
                    Label("nav.add_server", systemImage: "plus")
                }
                Button {
                    store.presentServerManagerSheet = true
                } label: {
                    Label("nav.manage_servers", systemImage: "slider.horizontal.3")
                }
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    Image(systemName: "server.rack")
                        .font(.body.weight(.medium))
                    Circle()
                        .fill((store.selectedProfile?.badgeColor ?? .blue).swiftUIColor)
                        .frame(width: 7, height: 7)
                        .offset(x: 2, y: 1)
                }
                .accessibilityLabel(store.selectedProfile?.name ?? String(localized: "nav.sidebar.server", defaultValue: "Server"))
            }
        }
    }
    #endif

    // MARK: - Helpers

    private var serverSwitcherRow: some View {
        let serverTint = (store.selectedProfile?.badgeColor ?? .blue).swiftUIColor
        return Menu {
            ForEach(store.profiles) { profile in
                Button {
                    Task { await store.selectServer(profile.id) }
                } label: {
                    HStack {
                        Text(profile.name)
                        if profile.id == store.selectedServerID {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
            Divider()
            Button {
                store.presentAddServerSheet = true
            } label: {
                Label("menu.add_server", systemImage: "plus")
            }
            Button {
                store.presentServerManagerSheet = true
            } label: {
                Label("nav.manage_servers_ellipsis", systemImage: "slider.horizontal.3")
            }
        } label: {
            HStack(spacing: 10) {
                AppleSymbolCircle(systemImage: "server.rack", tint: serverTint, size: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.selectedProfile?.name ?? String(localized: "nav.no_server_selected", defaultValue: "No Server Selected"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(store.selectedProfile?.hostDisplay ?? "")
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 3)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var offlineOrErrorBanner: some View {
        if store.isOfflineSnapshot {
            HStack(spacing: 10) {
                AppleSymbolCircle(systemImage: "wifi.slash", tint: .orange, size: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("nav.banner.offline_snapshot")
                        .font(.caption.weight(.semibold))
                    if let err = store.lastError {
                        Text(err)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Button("common.retry") {
                    Task { await store.refreshAll(silent: false) }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.orange.opacity(0.11), in: RoundedRectangle(cornerRadius: AppleRadius.tile, style: .continuous))
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 4)
            .transition(.move(edge: .top).combined(with: .opacity))
        } else if let err = store.lastError, store.nodes.isEmpty, !store.isLoading {
            HStack(spacing: 10) {
                AppleSymbolCircle(systemImage: "exclamationmark.triangle.fill", tint: .red, size: 28)
                Text(err)
                    .font(.caption)
                    .lineLimit(2)
                Spacer()
                Button("common.retry") {
                    Task { await store.refreshAll(silent: false) }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.red.opacity(0.11), in: RoundedRectangle(cornerRadius: AppleRadius.tile, style: .continuous))
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 4)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    @ViewBuilder
    private func sectionView(for section: AppSection) -> some View {
        switch section {
        case .nodes:
            NodesView()
        case .routes:
            RoutesCenterView()
        case .keys:
            CredentialsHubView()
        case .policy:
            PolicyEditorView()
        case .assistant:
            TailMeshAssistantWorkspaceView()
        case .system:
            SystemAndUsersView()
        }
    }

    private func badgeCount(for section: AppSection) -> Int {
        switch section {
        case .routes: return store.pendingRouteCount
        default: return 0
        }
    }
}

// MARK: - Iconic Apple Welcome Screen (Pure Plain Canvas + Frameless Feature Rows + Pinned Bottom CTA)

private struct WelcomeOnboardingView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(spacing: 36) {
                // Header
                VStack(spacing: 14) {
                    Image("AppLogo")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()
                        .frame(width: 82, height: 82)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .shadow(color: .black.opacity(0.14), radius: 14, y: 6)

                    VStack(spacing: 8) {
                        Text("onboarding.welcome.title")
                            .font(.largeTitle.bold())
                            .multilineTextAlignment(.center)
                        Text("onboarding.welcome.subtitle")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .lineSpacing(2)
                            .frame(maxWidth: 380)
                    }
                }
                .padding(.top, 44)

                // Frameless Apple Welcome Feature List
                VStack(alignment: .leading, spacing: 26) {
                    featureRow(
                        icon: "point.3.connected.trianglepath.dotted",
                        tint: .blue,
                        title: String(localized: "onboarding.feature.topology.title", defaultValue: "Live Route Topology & Concurrent Latency"),
                        detail: String(localized: "onboarding.feature.topology.detail", defaultValue: "Inspect mesh links and exit gateways interactively with one-tap route approval and latency probing")
                    )
                    featureRow(
                        icon: "shield.lefthalf.filled",
                        tint: .green,
                        title: String(localized: "onboarding.feature.policy.title", defaultValue: "ACL Policy & Credentials Hub"),
                        detail: String(localized: "onboarding.feature.policy.detail", defaultValue: "HuJSON validation with line-by-line diffs, Pre-Auth QR codes, and OAuth Clients management")
                    )
                    featureRow(
                        icon: "lock.shield.fill",
                        tint: .orange,
                        title: String(localized: "onboarding.feature.security.title", defaultValue: "Native Security & Apple Ecosystem"),
                        detail: String(localized: "onboarding.feature.security.detail", defaultValue: "Face ID App Lock, iCloud Keychain sync, Home & Lock Screen widgets, and Siri Shortcuts")
                    )
                }
                .frame(maxWidth: 440, alignment: .leading)
                .padding(.horizontal, 8)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity)
        }
        .background(AppleSurface.plainBackground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                Button {
                    AppleHaptics.medium()
                    store.presentAddServerSheet = true
                } label: {
                    Text("onboarding.welcome.add_server")
                        .font(.headline)
                        .frame(maxWidth: 360)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.roundedRectangle(radius: 16))
                .controlSize(.large)
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 20)
            .frame(maxWidth: .infinity)
            .background(.bar)
        }
    }

    private func featureRow(icon: String, tint: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 38, alignment: .center)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

#if os(iOS)
private extension View {
    @ViewBuilder
    func assistantBottomAccessory<Accessory: View>(
        isEnabled: Bool,
        @ViewBuilder content: () -> Accessory
    ) -> some View {
        if #available(iOS 26.1, *) {
            self.tabViewBottomAccessory(isEnabled: isEnabled, content: content)
        } else {
            self.overlay(alignment: .bottom) {
                if isEnabled {
                    content()
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 64)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
    }
}
#endif
