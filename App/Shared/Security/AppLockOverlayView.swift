import SwiftUI

struct AppLockOverlayView: View {
    @Environment(BiometricLockManager.self) private var lockManager

    @State private var shakeTrigger: CGFloat = 0

    var body: some View {
        ZStack {
            SlackWater.canvas
                .ignoresSafeArea()

            VStack(spacing: 20) {
                SlackStatusCircle(
                    systemImage: lockManager.biometrySymbol,
                    iconColor: SlackWater.blue,
                    fillColor: SlackWater.blueTint,
                    size: 62
                )
                .symbolEffect(.pulse, isActive: lockManager.isAuthenticating)

                VStack(spacing: 6) {
                    Text("security.locked.title")
                        .font(SlackType.section)
                        .foregroundStyle(SlackWater.ink)
                    Text(
                        String(
                            localized: "security.locked.subtitle",
                            defaultValue: "Unlock with \(lockManager.biometryLabel) to manage your Tailnet and keys"
                        )
                    )
                    .font(SlackType.meta)
                    .foregroundStyle(SlackWater.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                }

                Button {
                    AppleHaptics.light()
                    Task { await lockManager.unlock() }
                } label: {
                    HStack(spacing: 8) {
                        if lockManager.isAuthenticating {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                        } else {
                            Image(systemName: lockManager.biometrySymbol)
                        }
                        Text(
                            lockManager.isAuthenticating
                                ? String(localized: "security.authenticating", defaultValue: "Authenticating…")
                                : String(localized: "security.unlock_with", defaultValue: "Unlock with \(lockManager.biometryLabel)")
                        )
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(SlackPrimaryButtonStyle())
                .disabled(lockManager.isAuthenticating)

                if let error = lockManager.lastAuthError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(SlackWater.nowRed)
                        .multilineTextAlignment(.center)
                        .transition(.opacity)
                }
            }
            .padding(24)
            .frame(maxWidth: 348)
            .slackCard(cornerRadius: SlackRadius.card)
            .modifier(ShakeEffect(animatableData: shakeTrigger))
            .padding(24)
        }
        .onChange(of: lockManager.lastAuthError) { _, newVal in
            if newVal != nil {
                AppleHaptics.error()
                withAnimation(.default) { shakeTrigger += 1 }
            }
        }
        .task {
            await lockManager.unlock()
        }
    }
}

struct PrivacyShieldView: View {
    var body: some View {
        ZStack {
            SlackWater.canvas
                .ignoresSafeArea()
            VStack(spacing: 14) {
                Image("AppLogo")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: 68, height: 68)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(SlackWater.hairline, lineWidth: 0.5)
                    }
                    .shadow(color: .black.opacity(0.10), radius: 10, y: 4)

                Text("TailMesh")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(SlackWater.secondary)
            }
        }
    }
}
