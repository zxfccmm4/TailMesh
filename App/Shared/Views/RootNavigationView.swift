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
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(AppleMotion.snappy, value: store.toast?.id)

            if lockManager.isLockEnabled && lockManager.privacyBlurEnabled && scenePhase != .active && !lockManager.isLocked {
                PrivacyShieldView()
                    .transition(.opacity)
            }

            if lockManager.isLocked {
                AppLockOverlayView()
                    .transition(.opacity)
            }
        }
        .tint(SlackWater.blue)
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

    // MARK: - macOS & iPadOS NavigationSplitView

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
                        sidebarTelemetrySlab(overview: ov)
                            .listRowInsets(EdgeInsets(top: 4, leading: 6, bottom: 4, trailing: 6))
                            .listRowBackground(Color.clear)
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
            .background(SlackWater.canvas.ignoresSafeArea())
        }
    }

    private func sidebarTelemetrySlab(overview ov: HSServerOverview) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                ControlPlaneLiveDot(
                    color: ov.healthy ? SlackWater.navyGlyph : SlackWater.nowRed,
                    isActive: ov.healthy,
                    size: 7
                )
                Text(
                    ov.healthy
                        ? String(localized: "nav.status.healthy", defaultValue: "Control plane healthy")
                        : String(localized: "nav.status.unhealthy", defaultValue: "Connection issue")
                )
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                Spacer(minLength: 4)
                Text(ov.capabilities.generation.rawValue)
                    .font(SlackType.monoMicro)
                    .foregroundStyle(SlackWater.navyGlyph)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: SlackRadius.chip, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(String(localized: "menubar.online_ratio", defaultValue: "\(store.onlineNodeCount)/\(store.nodes.count) online"))
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(SlackWater.navySubtext)
                        .contentTransition(.numericText())
                    Spacer()
                    if let ver = ov.version?.displayVersion {
                        Text(ver)
                            .font(SlackType.monoMicro)
                            .foregroundStyle(SlackWater.navyGlyph.opacity(0.85))
                            .lineLimit(1)
                    }
                }
                MeshAvailabilityBar(
                    online: store.onlineNodeCount,
                    total: store.nodes.count,
                    healthy: ov.healthy,
                    height: 4,
                    onDarkSurface: true
                )
            }
        }
        .padding(11)
        .slackNavySlab(cornerRadius: 14)
    }

    // MARK: - iPhone Native TabView (Slack Water Tinted Chrome)

    #if os(iOS)
    private var compactTabWorkspace: some View {
        @Bindable var bindableStore = store

        return TabView(selection: $bindableStore.activeSection) {
            Tab(AppSection.nodes.shortTitle, systemImage: AppSection.nodes.systemImage, value: AppSection.nodes) {
                NavigationStack {
                    NodesView()
                        .safeAreaInset(edge: .top, spacing: 0) { offlineOrErrorBanner }
                        .toolbar { compactServerToolbar }
                        .toolbarBackground(SlackWater.canvas, for: .navigationBar)
                }
            }

            Tab(AppSection.routes.shortTitle, systemImage: AppSection.routes.systemImage, value: AppSection.routes) {
                NavigationStack {
                    RoutesCenterView()
                        .safeAreaInset(edge: .top, spacing: 0) { offlineOrErrorBanner }
                        .toolbar { compactServerToolbar }
                        .toolbarBackground(SlackWater.canvas, for: .navigationBar)
                }
            }
            .badge(store.pendingRouteCount)

            Tab(AppSection.keys.shortTitle, systemImage: AppSection.keys.systemImage, value: AppSection.keys) {
                NavigationStack {
                    CredentialsHubView()
                        .safeAreaInset(edge: .top, spacing: 0) { offlineOrErrorBanner }
                        .toolbar { compactServerToolbar }
                        .toolbarBackground(SlackWater.canvas, for: .navigationBar)
                }
            }

            Tab(AppSection.policy.shortTitle, systemImage: AppSection.policy.systemImage, value: AppSection.policy) {
                NavigationStack {
                    PolicyEditorView()
                        .safeAreaInset(edge: .top, spacing: 0) { offlineOrErrorBanner }
                        .toolbar { compactServerToolbar }
                        .toolbarBackground(SlackWater.canvas, for: .navigationBar)
                }
            }

            Tab(AppSection.system.shortTitle, systemImage: AppSection.system.systemImage, value: AppSection.system) {
                NavigationStack {
                    SystemAndUsersView()
                        .safeAreaInset(edge: .top, spacing: 0) { offlineOrErrorBanner }
                        .toolbar { compactServerToolbar }
                        .toolbarBackground(SlackWater.canvas, for: .navigationBar)
                }
            }
        }
        .tint(SlackWater.blue)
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

    @ToolbarContentBuilder
    private var compactServerToolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            AssistantToolbarButton(assistant: assistantController.manager) {
                store.presentAssistantSheet = true
            }
        }

        ToolbarItem(placement: .principal) {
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
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(SlackWater.ink)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(SlackWater.tertiary)
                }
                .fixedSize()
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
                Circle()
                    .fill(serverTint)
                    .frame(width: 10, height: 10)
                    .padding(8)
                    .background(SlackWater.blueTint, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.selectedProfile?.name ?? String(localized: "nav.no_server_selected", defaultValue: "No Server Selected"))
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(SlackWater.ink)
                        .lineLimit(1)
                    Text(store.selectedProfile?.hostDisplay ?? "")
                        .font(SlackType.monoMicro)
                        .foregroundStyle(SlackWater.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(SlackWater.tertiary)
            }
            .padding(.vertical, 3)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var offlineOrErrorBanner: some View {
        if store.isOfflineSnapshot {
            HStack(spacing: 10) {
                Image(systemName: "wifi.slash")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(SlackWater.sunAmber)
                VStack(alignment: .leading, spacing: 2) {
                    Text("nav.banner.offline_snapshot")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(SlackWater.ink)
                    if let err = store.lastError {
                        Text(err)
                            .font(.system(size: 12))
                            .foregroundStyle(SlackWater.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Button("common.retry") {
                    Task { await store.refreshAll(silent: false) }
                }
                .buttonStyle(SlackPrimaryButtonStyle(compact: true))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .slackBanner(fill: SlackWater.bannerFill)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 4)
            .transition(.move(edge: .top).combined(with: .opacity))
        } else if let err = store.lastError, store.nodes.isEmpty, !store.isLoading {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(SlackWater.nowRed)
                Text(err)
                    .font(.system(size: 13))
                    .foregroundStyle(SlackWater.ink)
                    .lineLimit(2)
                Spacer()
                Button("common.retry") {
                    Task { await store.refreshAll(silent: false) }
                }
                .buttonStyle(SlackPrimaryButtonStyle(compact: true))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .slackBanner(fill: SlackWater.lowRed.opacity(0.12))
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

// MARK: - Welcome Onboarding (Slack Water Instrument Cover + Edge-to-Edge Wave + Overlapping Sheet)

private struct WelcomeOnboardingView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Upper Cover Region on Warm Paper Canvas
                VStack(spacing: 18) {
                    HStack(spacing: 12) {
                        Image("AppLogo")
                            .resizable()
                            .interpolation(.high)
                            .scaledToFill()
                            .frame(width: 48, height: 48)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(SlackWater.hairline, lineWidth: 0.5)
                            }

                        VStack(alignment: .leading, spacing: 2) {
                            Text("TailMesh")
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(SlackWater.ink)
                            Text("Headscale Control Plane")
                                .font(SlackType.meta)
                                .foregroundStyle(SlackWater.secondary)
                        }

                        Spacer()
                    }
                    .frame(maxWidth: 520)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("onboarding.welcome.title")
                            .font(.system(size: 32, weight: .semibold))
                            .tracking(-0.6)
                            .foregroundStyle(SlackWater.ink)
                            .fixedSize(horizontal: false, vertical: true)

                        Text("onboarding.welcome.subtitle")
                            .font(.system(size: 15.5, weight: .regular))
                            .foregroundStyle(SlackWater.secondary)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: 520, alignment: .leading)
                }
                .padding(.horizontal, 20)
                .padding(.top, 36)
                .padding(.bottom, 12)

                // Signature Edge-to-Edge Marine Wash Curve
                MeshTelemetryWaveView(
                    points: [],
                    onlineCount: 0,
                    totalCount: 0,
                    averageLatencyMs: nil,
                    healthy: true,
                    statusCaption: "v1 · v2 · v0",
                    height: 196,
                    axisLabels: ["Nodes", "Routes", "Keys", "ACL"]
                )

                // Overlapping #FAFAF8 Sheet (26pt Top Corners)
                VStack(spacing: 16) {
                    VStack(spacing: 0) {
                        featureRow(
                            icon: "point.3.connected.trianglepath.dotted",
                            title: String(localized: "onboarding.feature.topology.title", defaultValue: "Live Route Topology & Concurrent Latency"),
                            detail: String(localized: "onboarding.feature.topology.detail", defaultValue: "Inspect mesh links and exit gateways interactively with one-tap route approval and latency probing")
                        )
                        SlackHairline(leadingInset: 50)
                        featureRow(
                            icon: "shield.lefthalf.filled",
                            title: String(localized: "onboarding.feature.policy.title", defaultValue: "ACL Policy & Credentials Hub"),
                            detail: String(localized: "onboarding.feature.policy.detail", defaultValue: "HuJSON validation with line-by-line diffs, Pre-Auth QR codes, and OAuth Clients management")
                        )
                        SlackHairline(leadingInset: 50)
                        featureRow(
                            icon: "lock.shield",
                            title: String(localized: "onboarding.feature.security.title", defaultValue: "Native Security & Apple Ecosystem"),
                            detail: String(localized: "onboarding.feature.security.detail", defaultValue: "Face ID App Lock, iCloud Keychain sync, Home & Lock Screen widgets, and Siri Shortcuts")
                        )
                    }
                    .slackCard(cornerRadius: SlackRadius.card)
                    .frame(maxWidth: 520)

                    Button {
                        AppleHaptics.medium()
                        store.presentAddServerSheet = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus")
                                .font(.system(size: 14, weight: .bold))
                            Text("onboarding.welcome.add_server")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SlackPrimaryButtonStyle())
                    .frame(maxWidth: 520)
                }
                .padding(.horizontal, 16)
                .padding(.top, 20)
                .padding(.bottom, 36)
                .frame(maxWidth: .infinity, minHeight: 380, alignment: .top)
                .background(
                    SlackWater.sheet,
                    in: UnevenRoundedRectangle(
                        topLeadingRadius: SlackRadius.sheet,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: SlackRadius.sheet,
                        style: .continuous
                    )
                )
                .shadow(color: SlackWater.sheetUpwardShadow(for: colorScheme), radius: 14, y: -4)
                .padding(.top, -18)
            }
        }
        .background(SlackWater.canvas.ignoresSafeArea())
    }

    private func featureRow(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            SlackRowGlyph(systemImage: icon, color: SlackWater.blue, size: 19, frameWidth: 24)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundStyle(SlackWater.ink)
                Text(detail)
                    .font(SlackType.meta)
                    .foregroundStyle(SlackWater.secondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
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
                        .slackCard(cornerRadius: SlackRadius.banner)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 64)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
    }
}
#endif
