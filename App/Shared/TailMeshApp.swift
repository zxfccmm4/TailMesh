import SwiftUI
import HeadscaleKit

@main
struct TailMeshApp: App {
    @State private var store: AppStore
    @State private var lockManager = BiometricLockManager()
    @State private var assistantController: TailMeshAssistantController

    init() {
        let appStore = AppStore()
        _store = State(initialValue: appStore)
        _assistantController = State(initialValue: TailMeshAssistantController(store: appStore))
    }

    var body: some Scene {
        WindowGroup("TailMesh", id: "main") {
            RootNavigationView()
                .environment(store)
                .environment(lockManager)
                .environment(assistantController)
                #if os(macOS)
                .frame(minWidth: 980, minHeight: 640)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 1180, height: 760)
        .windowToolbarStyle(.unified(showsTitle: true))
        #endif
        .commands {
            CommandGroup(after: .newItem) {
                Button("menu.new_preauth_key") {
                    store.presentCreateKeySheet = true
                }
                .keyboardShortcut("n", modifiers: .command)
                .disabled(store.selectedProfile == nil || store.users.isEmpty || lockManager.isLocked)

                Button("menu.device_registration") {
                    store.presentAuthRegistrationSheet = true
                }
                .keyboardShortcut("a", modifiers: [.command, .shift])
                .disabled(store.selectedProfile == nil || lockManager.isLocked)

                Button("menu.add_server") {
                    store.presentAddServerSheet = true
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                .disabled(lockManager.isLocked)
            }
            CommandMenu("menu.network") {
                Button("menu.ai_assistant") {
                    store.activeSection = .assistant
                }
                .keyboardShortcut("k", modifiers: .command)
                .disabled(lockManager.isLocked)

                Divider()

                Button("menu.refresh_all") {
                    Task { await store.refreshAll(silent: false) }
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(store.selectedProfile == nil || lockManager.isLocked)

                Button("menu.probe_latency") {
                    Task { await store.probeLatencies() }
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])
                .disabled(store.nodes.isEmpty || lockManager.isLocked)

                if lockManager.isLockEnabled {
                    Divider()
                    Button("menu.lock_now") {
                        lockManager.lockNow()
                    }
                    .keyboardShortcut("l", modifiers: .command)
                    .disabled(lockManager.isLocked)
                }
            }
        }

        #if os(macOS)
        MenuBarExtra {
            MacMenuBarView()
                .environment(store)
                .environment(lockManager)
        } label: {
            Label {
                Text("TailMesh")
            } icon: {
                Image(systemName: store.pendingRouteCount > 0 ? "point.3.connected.trianglepath.dotted" : "network")
            }
        }
        .menuBarExtraStyle(.window)
        #endif
    }
}
