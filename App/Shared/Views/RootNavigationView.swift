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
    @Namespace private var zoomNamespace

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
                        .transition(.move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.94)))
                }
            }
            .animation(AppleMotion.bouncy, value: store.toast?.id)

            if lockManager.isLockEnabled && lockManager.privacyBlurEnabled && scenePhase != .active && !lockManager.isLocked {
                PrivacyShieldView()
                    .transition(.opacity)
            }

            if lockManager.isLocked {
                AppLockOverlayView()
                    .transition(.opacity.combined(with: .scale(scale: 1.02)))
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
            .zoomNavigationTransition(sourceID: FloatingAssistantTransitionID.button, in: zoomNamespace)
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

    // MARK: - macOS & iPadOS NavigationSplitView

    private var splitWorkspace: some View {
        @Bindable var bindableStore = store

        return NavigationSplitView {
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
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                LivePulseDot(
                                    color: ov.healthy ? .green : .red,
                                    isActive: ov.healthy,
                                    size: 7
                                )
                                Text(
                                    ov.healthy
                                        ? String(localized: "nav.status.healthy", defaultValue: "Control plane healthy")
                                        : String(localized: "nav.status.unhealthy", defaultValue: "Connection issue")
                                )
                                    .font(.caption.weight(.medium))
                                Spacer()
                                BadgePill(text: ov.capabilities.generation.rawValue, tone: .accent, monospaced: true)
                            }
                            if let ver = ov.version?.displayVersion {
                                Text(ver)
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationTitle("TailMesh")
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
            .overlay {
                FloatingAssistantOverlay(
                    assistant: assistantController.manager,
                    isVisible: store.activeSection != .assistant && !lockManager.isLocked,
                    isScrollMinimized: false,
                    topClearance: 20,
                    bottomClearance: 22
                ) {
                    store.activeSection = .assistant
                }
            }
        }
    }

    // MARK: - iPhone OS 26 TabView (with Standalone Floating Liquid Glass AI Button)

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
        .overlay {
            FloatingAssistantOverlay(
                assistant: assistantController.manager,
                isVisible: !lockManager.isLocked,
                isScrollMinimized: store.isFloatingAICompact,
                topClearance: 68,
                bottomClearance: 76,
                zoomNamespace: zoomNamespace
            ) {
                store.presentAssistantSheet = true
            }
        }
        .onChange(of: store.activeSection) { _, _ in
            store.isFloatingAICompact = false
            AppleHaptics.selection()
        }
    }

    @ToolbarContentBuilder
    private var compactServerToolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Menu {
                ForEach(store.profiles) { profile in
                    Button {
                        AppleHaptics.selection()
                        Task { await store.selectServer(profile.id) }
                    } label: {
                        Label(profile.name, systemImage: profile.id == store.selectedServerID ? "checkmark.circle.fill" : "circle")
                    }
                }
                Divider()
                Button {
                    store.presentAssistantSheet = true
                } label: {
                    Label("menu.ai_assistant", systemImage: "sparkles")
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
                HStack(spacing: 6) {
                    Circle()
                        .fill((store.selectedProfile?.badgeColor ?? .blue).swiftUIColor)
                        .frame(width: 8, height: 8)
                    Text(store.selectedProfile?.name ?? String(localized: "nav.sidebar.server", defaultValue: "Server"))
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .frame(height: 22)
                .fixedSize()
            }
        }
    }
    #endif

    // MARK: - Helpers

    private var serverSwitcherRow: some View {
        Menu {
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
                LivePulseDot(
                    color: (store.selectedProfile?.badgeColor ?? .blue).swiftUIColor,
                    isActive: store.overview?.healthy == true,
                    size: 9
                )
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
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var offlineOrErrorBanner: some View {
        if store.isOfflineSnapshot {
            HStack(spacing: 10) {
                Image(systemName: "wifi.slash")
                    .foregroundStyle(.orange)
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
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.orange.opacity(0.12))
            .transition(.move(edge: .top).combined(with: .opacity))
        } else if let err = store.lastError, store.nodes.isEmpty, !store.isLoading {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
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
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.red.opacity(0.1))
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

// MARK: - Welcome Onboarding (Animated Apple Mesh Hero)

private struct WelcomeOnboardingView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer(minLength: 20)

                MeshConstellationHero()
                    .appleEntrance(delay: 0.04)

                VStack(spacing: 8) {
                    Text("onboarding.welcome.title")
                        .font(.largeTitle.weight(.bold))
                    Text("onboarding.welcome.subtitle")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 420)
                }
                .appleEntrance(delay: 0.12)

                VStack(alignment: .leading, spacing: 14) {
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
                .padding(20)
                .background(AppleSurface.cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
                )
                .frame(maxWidth: 480)
                .appleEntrance(delay: 0.20)

                Button {
                    AppleHaptics.medium()
                    store.presentAddServerSheet = true
                } label: {
                    Label("onboarding.welcome.add_server", systemImage: "plus.circle.fill")
                        .font(.headline)
                        .frame(maxWidth: 320)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .appleEntrance(delay: 0.28)

                Spacer(minLength: 20)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .background(AppleSurface.groupedBackground.ignoresSafeArea())
    }

    private func featureRow(icon: String, tint: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 13) {
            SettingsIconBadge(systemImage: icon, tint: tint, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
