import Foundation
import LocalAuthentication

enum AppLockError: LocalizedError {
    case unavailable

    var errorDescription: String? {
        switch self {
        case .unavailable:
            return "Thiết bị chưa đặt mật mã. Hãy bật mật mã trong Cài đặt của iPhone để dùng tính năng khóa."
        }
    }
}

/// Khóa ứng dụng bằng Face ID / Touch ID / mật mã thiết bị (qua LocalAuthentication).
/// Ứng dụng không bao giờ nhận hay lưu dữ liệu sinh trắc học.
@MainActor
final class AppLock: ObservableObject {
    private static let enabledKey = "security.appLockEnabled"

    @Published private(set) var isEnabled: Bool
    @Published private(set) var isLocked: Bool
    @Published private(set) var message: String?

    /// "Face ID", "Touch ID" hoặc "mật mã".
    let biometryName: String

    private var isAuthenticating = false
    /// Chỉ tự hiện hộp xác thực khi mở app / quay lại từ nền, tránh lặp vô hạn khi người dùng bấm Hủy.
    private var autoPromptPending: Bool

    init() {
        let enabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
        isEnabled = enabled
        isLocked = enabled
        autoPromptPending = enabled

        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: biometryName = "Face ID"
        case .touchID: biometryName = "Touch ID"
        default: biometryName = "mật mã"
        }
    }

    func lockIfNeeded() {
        guard isEnabled else { return }
        isLocked = true
        autoPromptPending = true
    }

    func authenticateIfNeeded() {
        guard isLocked, autoPromptPending else { return }
        autoPromptPending = false
        authenticate()
    }

    func authenticate() {
        guard isLocked, !isAuthenticating else { return }

        let context = LAContext()
        context.localizedCancelTitle = "Hủy"
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            if let error, error.code == LAError.passcodeNotSet.rawValue {
                // Thiết bị không còn mật mã => không thể bảo vệ; tắt khóa để người dùng không bị khóa vĩnh viễn.
                setEnabledFlag(false)
                isLocked = false
                message = nil
            } else {
                message = error?.localizedDescription
            }
            return
        }

        isAuthenticating = true
        context.evaluatePolicy(.deviceOwnerAuthentication,
                               localizedReason: "Mở khóa để xem tủ sách của bạn") { success, error in
            Task { @MainActor in
                self.isAuthenticating = false
                if success {
                    self.isLocked = false
                    self.message = nil
                } else if let laError = error as? LAError,
                          [.userCancel, .systemCancel, .appCancel].contains(laError.code) {
                    self.message = nil
                } else {
                    self.message = error?.localizedDescription
                }
            }
        }
    }

    /// Bật/tắt khóa. Luôn yêu cầu xác thực trước khi thay đổi.
    func setEnabled(_ enabled: Bool) async throws {
        guard enabled != isEnabled else { return }
        let context = LAContext()
        context.localizedCancelTitle = "Hủy"
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            throw AppLockError.unavailable
        }
        let reason = enabled ? "Xác thực để bật khóa ứng dụng" : "Xác thực để tắt khóa ứng dụng"
        _ = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        setEnabledFlag(enabled)
    }

    private func setEnabledFlag(_ enabled: Bool) {
        isEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: Self.enabledKey)
    }
}
