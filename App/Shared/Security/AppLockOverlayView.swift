import SwiftUI

struct AppLockOverlayView: View {
    @Environment(BiometricLockManager.self) private var lockManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var shakeTrigger: CGFloat = 0

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                ZStack {
                    if !reduceMotion {
                        LivePulseDot(
                            color: .accentColor,
                            isActive: true,
                            size: 64,
                            pulseScale: 1.55
                        )
                        .opacity(0.28)
                    }

                    Image(systemName: lockManager.biometrySymbol)
                        .font(.system(size: 42, weight: .medium))
                        .foregroundStyle(.tint)
                        .symbolEffect(.pulse, isActive: lockManager.isAuthenticating)
                        .frame(width: 84, height: 84)
                        .background(Color.accentColor.opacity(0.12), in: Circle())
                }

                VStack(spacing: 6) {
                    Text("security.locked.title")
                        .font(.title2.weight(.bold))
                    Text(
                        String(
                            localized: "security.locked.subtitle",
                            defaultValue: "Unlock with \(lockManager.biometryLabel) to manage your Tailnet and keys"
                        )
                    )
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                Button {
                    AppleHaptics.light()
                    Task { await lockManager.unlock() }
                } label: {
                    HStack(spacing: 8) {
                        if lockManager.isAuthenticating {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: lockManager.biometrySymbol)
                        }
                        Text(
                            lockManager.isAuthenticating
                                ? String(localized: "security.authenticating", defaultValue: "Authenticating…")
                                : String(localized: "security.unlock_with", defaultValue: "Unlock with \(lockManager.biometryLabel)")
                        )
                            .font(.headline)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(lockManager.isAuthenticating)

                if let error = lockManager.lastAuthError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .transition(.opacity)
                }
            }
            .padding(28)
            .frame(maxWidth: 360)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(0.12), radius: 22, y: 10)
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
            Rectangle()
                .fill(.regularMaterial)
                .ignoresSafeArea()
            VStack(spacing: 12) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(.tint)
                Text("TailMesh")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
