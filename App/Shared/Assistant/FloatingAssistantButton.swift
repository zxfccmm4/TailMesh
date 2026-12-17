import AssistantKit
import SwiftUI

// MARK: - Apple Native Toolbar AI Button & Active Tab Bottom Accessory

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
            Image(systemName: "sparkles")
                .symbolEffect(.pulse.byLayer, isActive: isStreaming)
                .foregroundStyle(isStreaming || hasBackgroundActivity ? Color.indigo : Color.primary)
                .overlay(alignment: .topTrailing) {
                    if isStreaming || hasBackgroundActivity {
                        Circle()
                            .fill(isStreaming ? Color.indigo : Color.orange)
                            .frame(width: 6.5, height: 6.5)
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
                AppleSymbolCircle(
                    systemImage: "sparkles",
                    tint: .indigo,
                    size: 28
                )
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
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
