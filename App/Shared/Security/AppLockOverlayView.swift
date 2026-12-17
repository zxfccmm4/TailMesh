import SwiftUI

struct AppLockOverlayView: View {
    @Environment(BiometricLockManager.self) private var lockManager

    @State private var shakeTrigger: CGFloat = 0

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                AppleSymbolCircle(
                    systemImage: lockManager.biometrySymbol,
                    tint: .accentColor,
                    size: 64
                )
                .symbolEffect(.pulse, isActive: lockManager.isAuthenticating)

                VStack(spacing: 6) {
                    Text("security.locked.title")
                        .font(.title3.weight(.semibold))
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
                    .font(.body.weight(.semibold))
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
            .padding(26)
            .frame(maxWidth: 348)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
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
            VStack(spacing: 14) {
                Image("AppLogo")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                    .shadow(color: .black.opacity(0.14), radius: 14, y: 5)

                Text("TailMesh")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
