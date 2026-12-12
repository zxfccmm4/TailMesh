import Foundation
import LocalAuthentication
import Observation

enum LockGracePeriod: Int, CaseIterable, Identifiable {
    case immediate = 0
    case oneMinute = 60
    case fiveMinutes = 300
    case fifteenMinutes = 900

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .immediate:
            return String(localized: "security.grace.immediate", defaultValue: "Immediately")
        case .oneMinute:
            return String(localized: "security.grace.one_minute", defaultValue: "After 1 minute")
        case .fiveMinutes:
            return String(localized: "security.grace.five_minutes", defaultValue: "After 5 minutes")
        case .fifteenMinutes:
            return String(localized: "security.grace.fifteen_minutes", defaultValue: "After 15 minutes")
        }
    }
}

@MainActor
@Observable
final class BiometricLockManager {
    private let defaults = UserDefaults.standard
    private let lockEnabledKey = "tailmesh.security.biometric_lock_enabled.v1"
    private let gracePeriodKey = "tailmesh.security.lock_grace_seconds.v1"
    private let privacyBlurKey = "tailmesh.security.privacy_blur_enabled.v1"

    var isLockEnabled: Bool
    var gracePeriod: LockGracePeriod
    var privacyBlurEnabled: Bool
    var isLocked: Bool
    var isAuthenticating = false
    var lastAuthError: String?

    private var backgroundedAt: Date?
    private var cachedBiometryType: LABiometryType = .none

    init() {
        let enabled = defaults.bool(forKey: lockEnabledKey)
        let savedGrace = LockGracePeriod(rawValue: defaults.integer(forKey: gracePeriodKey)) ?? .oneMinute
        let savedBlur = defaults.object(forKey: privacyBlurKey) == nil ? true : defaults.bool(forKey: privacyBlurKey)

        self.isLockEnabled = enabled
        self.gracePeriod = savedGrace
        self.privacyBlurEnabled = savedBlur
        self.isLocked = enabled
        refreshBiometryType()
    }

    func refreshBiometryType() {
        let context = LAContext()
        var err: NSError?
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err)
        cachedBiometryType = context.biometryType
    }

    var biometryLabel: String {
        switch cachedBiometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return String(localized: "security.system_passcode", defaultValue: "Passcode")
        }
    }

    var biometrySymbol: String {
        switch cachedBiometryType {
        case .faceID: return "faceid"
        case .touchID: return "touchid"
        case .opticID: return "opticid"
        default: return "lock.shield"
        }
    }

    func setGracePeriod(_ value: LockGracePeriod) {
        gracePeriod = value
        defaults.set(value.rawValue, forKey: gracePeriodKey)
    }

    func setPrivacyBlurEnabled(_ enabled: Bool) {
        privacyBlurEnabled = enabled
        defaults.set(enabled, forKey: privacyBlurKey)
    }

    func setLockEnabled(_ enabled: Bool) async -> Bool {
        lastAuthError = nil
        if enabled {
            let ok = await evaluateOwnerAuth(
                reason: String(localized: "security.reason.enable_lock", defaultValue: "Authenticate to enable TailMesh App Lock")
            )
            if ok {
                isLockEnabled = true
                defaults.set(true, forKey: lockEnabledKey)
                isLocked = false
            }
            return ok
        } else {
            let ok = await evaluateOwnerAuth(
                reason: String(localized: "security.reason.disable_lock", defaultValue: "Authenticate to disable TailMesh App Lock")
            )
            if ok {
                isLockEnabled = false
                defaults.set(false, forKey: lockEnabledKey)
                isLocked = false
            }
            return ok
        }
    }

    func lockNow() {
        guard isLockEnabled else { return }
        isLocked = true
        lastAuthError = nil
    }

    func handleDidEnterBackground() {
        guard isLockEnabled else { return }
        backgroundedAt = Date()
        if gracePeriod == .immediate {
            isLocked = true
        }
    }

    func handleDidBecomeActive() {
        refreshBiometryType()
        guard isLockEnabled else { return }
        if let backgroundedAt {
            let elapsed = Date().timeIntervalSince(backgroundedAt)
            if elapsed >= TimeInterval(gracePeriod.rawValue) {
                isLocked = true
            }
            self.backgroundedAt = nil
        }
    }

    func unlock() async {
        guard isLocked, !isAuthenticating else { return }
        isAuthenticating = true
        lastAuthError = nil
        defer { isAuthenticating = false }

        let ok = await evaluateOwnerAuth(
            reason: String(localized: "security.reason.unlock", defaultValue: "Unlock TailMesh to manage your Headscale control plane")
        )
        if ok {
            isLocked = false
            backgroundedAt = nil
        }
    }

    private func evaluateOwnerAuth(reason: String) async -> Bool {
        let context = LAContext()
        context.localizedCancelTitle = String(localized: "common.cancel", defaultValue: "Cancel")
        var canErr: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &canErr) else {
            lastAuthError = canErr?.localizedDescription
                ?? String(localized: "security.error.not_configured", defaultValue: "Biometrics or device passcode is not configured on this device")
            return false
        }
        do {
            let success = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
            if !success {
                lastAuthError = String(localized: "security.error.failed", defaultValue: "Authentication failed")
            }
            return success
        } catch let laError as LAError {
            switch laError.code {
            case .userCancel, .systemCancel, .appCancel:
                lastAuthError = nil
            default:
                lastAuthError = laError.localizedDescription
            }
            return false
        } catch {
            lastAuthError = error.localizedDescription
            return false
        }
    }
}
