import SwiftUI

@main
struct EbookApp: App {
    @StateObject private var library = LibraryStore()
    @StateObject private var appLock = AppLock()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .environmentObject(appLock)
        }
    }
}
