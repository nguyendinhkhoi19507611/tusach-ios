import SwiftUI

/// Màn hình khóa khi bật "Khóa bằng Face ID".
struct LockView: View {
    @EnvironmentObject private var appLock: AppLock

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            VStack(spacing: 20) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(.tint)
                Text("Tủ sách đã khóa")
                    .font(.title2.bold())
                Text("Xác thực bằng \(appLock.biometryName) để tiếp tục.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                if let message = appLock.message {
                    Text(message)
                        .font(.footnote)
                        .foregroundColor(.red)
                        .multilineTextAlignment(.center)
                }
                Button {
                    appLock.authenticate()
                } label: {
                    Label("Mở khóa", systemImage: "lock.open")
                        .padding(.horizontal, 12)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding(32)
        }
    }
}

/// Lớp che nội dung khi ứng dụng không ở trạng thái hoạt động (ảnh chụp trong App Switcher).
struct PrivacyCoverView: View {
    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            VStack(spacing: 12) {
                Image(systemName: "books.vertical.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(.tint)
                Text("Tủ Sách")
                    .font(.title3.bold())
            }
        }
        .accessibilityHidden(true)
    }
}
