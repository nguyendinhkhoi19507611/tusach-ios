import SwiftUI

/// Màn hình gốc: chứa tủ sách, màn hình khóa và lớp che nội dung khi app vào nền.
struct RootView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var appLock: AppLock
    @Environment(\.scenePhase) private var scenePhase
    @State private var openError: String?

    var body: some View {
        ZStack {
            LibraryView()
                .accessibilityHidden(appLock.isLocked)

            if appLock.isLocked {
                LockView()
                    .transition(.opacity)
                    .zIndex(2)
            } else if scenePhase != .active {
                // Che nội dung sách trong màn hình đa nhiệm (App Switcher).
                PrivacyCoverView()
                    .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: appLock.isLocked)
        .onAppear {
            appLock.authenticateIfNeeded()
        }
        .onChange(of: scenePhase) { phase in
            switch phase {
            case .background:
                library.saveNow()
                appLock.lockIfNeeded()
            case .active:
                library.reloadIfNeeded()
                appLock.authenticateIfNeeded()
            default:
                break
            }
        }
        .onOpenURL { url in
            Task { await openExternalFile(url) }
        }
        .alert("Không mở được tệp", isPresented: Binding(
            get: { openError != nil },
            set: { if !$0 { openError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(openError ?? "")
        }
    }

    /// Xử lý "Mở bằng Tủ Sách" từ ứng dụng khác.
    private func openExternalFile(_ url: URL) async {
        defer { InboxCleaner.removeIfInInbox(url) }
        do {
            try await library.importBook(from: url)
        } catch {
            openError = error.localizedDescription
        }
    }
}

/// iOS sao chép tệp được "Mở bằng..." vào Documents/Inbox. Sau khi nhập xong thì xóa bản sao đó.
enum InboxCleaner {
    static func removeIfInInbox(_ url: URL) {
        guard url.isFileURL, url.path.contains("/Documents/Inbox/") else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
