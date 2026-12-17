import LocalAuthentication
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var appLock: AppLock
    @State private var lockError: String?
    @State private var confirmDeleteAll = false

    var body: some View {
        Form {
            Section {
                Toggle(isOn: Binding(
                    get: { appLock.isEnabled },
                    set: { newValue in Task { await toggleLock(newValue) } }
                )) {
                    Label("Khóa bằng \(appLock.biometryName)", systemImage: "lock")
                }
            } header: {
                Text("Bảo mật")
            } footer: {
                Text("Khi bật, ứng dụng yêu cầu \(appLock.biometryName) mỗi lần mở lại. Nội dung sách luôn được che khi ở màn hình đa nhiệm và được mã hóa trên thiết bị.")
            }

            Section {
                NavigationLink(value: Route.privacyPolicy) {
                    Label("Chính sách quyền riêng tư", systemImage: "hand.raised")
                }
                if let url = AppConfig.privacyPolicyURL {
                    Link(destination: url) {
                        Label("Xem bản trực tuyến", systemImage: "safari")
                    }
                }
            } header: {
                Text("Quyền riêng tư")
            } footer: {
                Text("Tủ Sách không thu thập, không theo dõi và không gửi dữ liệu của bạn đi đâu. Không quảng cáo, không cần tài khoản.")
            }

            Section("Dữ liệu") {
                LabeledContent("Số sách", value: "\(library.books.count)")
                Button("Xóa toàn bộ tủ sách", role: .destructive) {
                    confirmDeleteAll = true
                }
                .disabled(library.books.isEmpty)
            }

            Section("Thông tin") {
                LabeledContent("Phiên bản", value: AppConfig.versionString)
                if let mail = AppConfig.supportEmailURL {
                    Link(destination: mail) {
                        LabeledContent {
                            Text(AppConfig.supportEmail)
                        } label: {
                            Label("Email hỗ trợ", systemImage: "envelope")
                        }
                    }
                }
                if let url = AppConfig.supportURL {
                    Link(destination: url) {
                        Label("Trang hỗ trợ", systemImage: "questionmark.circle")
                    }
                }
            }
        }
        .navigationTitle("Cài đặt")
        .alert("Không thay đổi được khóa", isPresented: Binding(
            get: { lockError != nil },
            set: { if !$0 { lockError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(lockError ?? "")
        }
        .confirmationDialog("Xóa toàn bộ tủ sách?", isPresented: $confirmDeleteAll, titleVisibility: .visible) {
            Button("Xóa tất cả", role: .destructive) {
                library.deleteAll()
            }
            Button("Hủy", role: .cancel) {}
        } message: {
            Text("Mọi sách và tiến độ đọc sẽ bị xóa khỏi thiết bị. Thao tác này không thể hoàn tác.")
        }
    }

    private func toggleLock(_ enabled: Bool) async {
        do {
            try await appLock.setEnabled(enabled)
        } catch let error as LAError where [.userCancel, .systemCancel, .appCancel].contains(error.code) {
            // Người dùng tự hủy: không cần báo lỗi.
        } catch {
            lockError = error.localizedDescription
        }
    }
}
