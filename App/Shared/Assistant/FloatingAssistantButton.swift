import AssistantKit
import SwiftUI

// MARK: - Native OS 26 Toolbar AI Button & Active Tab Bottom Accessory

/// Clean native Liquid Glass toolbar button for launching the AI Assistant.
/// Replaces the legacy draggable overlay and per-frame scroll-offset store mutations.
struct AssistantToolbarButton: View {
    let assistant: AssistantManager
    let action: () -> Void

    private var isStreaming: Bool {
        assistant.activeSession.isStreaming
    }

    private var hasBackgroundActivity: Bool {
        assistant.backgroundActivityCount > 0
    }

    var body: some View {
        Button {
            AppleHaptics.light()
            action()
        } label: {
            Image(systemName: isStreaming ? "sparkles" : "sparkles")
                .symbolEffect(.pulse.byLayer, isActive: isStreaming)
                .foregroundStyle(isStreaming || hasBackgroundActivity ? Color.accentColor : .primary)
                .overlay(alignment: .topTrailing) {
                    if isStreaming || hasBackgroundActivity {
                        Circle()
                            .fill(isStreaming ? Color.accentColor : Color.orange)
                            .frame(width: 6, height: 6)
                            .offset(x: 3, y: -2)
                    }
                }
        }
        .accessibilityLabel("assistant.fab.accessibility_label")
        .accessibilityHint("assistant.fab.accessibility_hint")
        #if os(macOS)
        .help("assistant.fab.help")
        #endif
    }
}

/// Compact native iOS 26 `tabViewBottomAccessory` strip displayed only while AI is actively streaming
/// or completing background tasks, mirroring Apple Music's iOS 26 bottom accessory ergonomics.
struct AssistantTabAccessoryView: View {
    let assistant: AssistantManager
    let onTap: () -> Void

    private var isStreaming: Bool {
        assistant.activeSession.isStreaming
    }

    var body: some View {
        Button {
            AppleHaptics.light()
            onTap()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .symbolEffect(.pulse.byLayer, isActive: isStreaming)

                VStack(alignment: .leading, spacing: 1) {
                    Text("menu.ai_assistant")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(
                        isStreaming
                            ? String(localized: "assistant.accessory.responding", defaultValue: "Responding…")
                            : String(localized: "assistant.accessory.background_tasks", defaultValue: "\(assistant.backgroundActivityCount) active tasks")
                    )
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }

                Spacer(minLength: 6)

                if isStreaming {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "chevron.up")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
