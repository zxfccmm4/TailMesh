import AssistantKit
import SwiftUI

// MARK: - Slack Water Toolbar AI Button & Active Tab Bottom Accessory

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
                .foregroundStyle(isStreaming || hasBackgroundActivity ? SlackWater.windViolet : SlackWater.blue)
                .overlay(alignment: .topTrailing) {
                    if isStreaming || hasBackgroundActivity {
                        Circle()
                            .fill(isStreaming ? SlackWater.nowRed : SlackWater.sunAmber)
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
                SlackStatusCircle(
                    systemImage: "sparkles",
                    iconColor: SlackWater.windViolet,
                    fillColor: SlackWater.blueTint,
                    size: 28
                )
                .symbolEffect(.pulse.byLayer, isActive: isStreaming)

                VStack(alignment: .leading, spacing: 1) {
                    Text("menu.ai_assistant")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(SlackWater.ink)
                        .lineLimit(1)
                    Text(
                        isStreaming
                            ? String(localized: "assistant.accessory.responding", defaultValue: "Responding…")
                            : String(localized: "assistant.accessory.background_tasks", defaultValue: "\(assistant.backgroundActivityCount) active tasks")
                    )
                    .font(.caption2)
                    .foregroundStyle(SlackWater.secondary)
                    .lineLimit(1)
                }

                Spacer(minLength: 6)

                if isStreaming {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "chevron.up")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(SlackWater.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
