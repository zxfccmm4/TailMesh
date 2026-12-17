import AssistantKit
import AssistantUI
import SwiftUI

struct TailMeshAssistantWorkspaceView: View {
    @Environment(AppStore.self) private var store
    @Environment(TailMeshAssistantController.self) private var assistantController
    var showCloseButton: Bool = false
    var onClose: (() -> Void)? = nil

    private var tailMeshTheme: AssistantTheme {
        AssistantTheme(
            accentColor: .accentColor,
            composerCornerRadius: 18,
            composerSurfaceStyle: .frosted
        )
    }

    var body: some View {
        Group {
            #if os(macOS)
            AssistantMacView(
                assistant: assistantController.manager,
                scopeToolbarContent: {
                    if let profile = store.selectedProfile {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(store.overview?.healthy == true ? Color.green : Color.orange)
                                .frame(width: 6.5, height: 6.5)
                            Text(
                                String(
                                    localized: "assistant.scope.online_status",
                                    defaultValue: "\(profile.name) · \(store.onlineNodeCount)/\(store.nodes.count) online"
                                )
                            )
                            .font(.caption.weight(.medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(AppleSurface.subtleFill, in: Capsule())
                    }
                },
                leadingComposerSettings: { EmptyView() },
                extraAttachActions: { EmptyView() },
                welcomeSubtitle: { welcomeContextSubtitle }
            )
            #else
            AssistantIOSView(
                assistant: assistantController.manager,
                leadingComposerSettings: { EmptyView() },
                extraAttachActions: { EmptyView() },
                welcomeSubtitle: { welcomeContextSubtitle }
            )
            .onDisappear {
                assistantController.manager.isComposerActive = false
            }
            #endif
        }
        .assistantTheme(tailMeshTheme)
    }

    @ViewBuilder
    private var welcomeContextSubtitle: some View {
        if let profile = store.selectedProfile {
            HStack(spacing: 6) {
                Circle()
                    .fill(store.overview?.healthy == true ? Color.green : Color.orange)
                    .frame(width: 6, height: 6)
                Text(
                    String(
                        localized: "assistant.welcome.connected",
                        defaultValue: "Connected to \(profile.name) · \(store.onlineNodeCount)/\(store.nodes.count) online · \(store.routeEntries.count) routes"
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(AppleSurface.subtleFill, in: Capsule())
        } else {
            Text("assistant.welcome.disconnected")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
