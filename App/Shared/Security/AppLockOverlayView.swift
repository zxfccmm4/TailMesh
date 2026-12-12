import SwiftUI

struct AppLockOverlayView: View {
    @Environment(BiometricLockManager.self) private var lockManager
    @Environment(\.colorScheme) private var colorScheme

    @State private var shakeTrigger: CGFloat = 0

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            RadialGradient(
                colors: [
                    Color.accentColor.opacity(colorScheme == .dark ? 0.20 : 0.10),
                    Color.clear
                ],
                center: .center,
                startRadius: 20,
                endRadius: 320
            )
            .ignoresSafeArea()

            VStack(spacing: 22) {
                ZStack {
                    Circle()
                        .fill(Color.accentColor.opacity(0.14))
                        .frame(width: 84, height: 84)
                        .overlay {
                            Circle()
                                .strokeBorder(Color.accentColor.opacity(0.28), lineWidth: 0.75)
                        }
                    Image(systemName: lockManager.biometrySymbol)
                        .font(.system(size: 38, weight: .medium))
                        .foregroundStyle(.tint)
                        .symbolEffect(.pulse, isActive: lockManager.isAuthenticating)
                }

                VStack(spacing: 6) {
                    Text("security.locked.title")
                        .font(.system(.title2, design: .rounded, weight: .bold))
                    Text(
                        String(
                            localized: "security.locked.subtitle",
                            defaultValue: "Unlock with \(lockManager.biometryLabel) to manage your Tailnet and keys"
                        )
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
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
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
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
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.45 : 0.14), radius: 26, y: 12)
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
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.regularMaterial)
                .ignoresSafeArea()
            VStack(spacing: 14) {
                Image("AppLogo")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(.white.opacity(colorScheme == .dark ? 0.22 : 0.14), lineWidth: 0.75)
                    }
                    .shadow(color: .black.opacity(0.22), radius: 14, y: 6)

                Text("TailMesh")
                    .font(.system(.headline, design: .rounded, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }
}
