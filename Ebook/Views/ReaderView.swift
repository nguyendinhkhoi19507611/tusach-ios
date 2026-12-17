import SwiftUI

struct ReaderView: View {
    @EnvironmentObject private var library: LibraryStore
    let bookID: UUID

    var body: some View {
        Group {
            if let book = library.book(withID: bookID) {
                switch book.format {
                case .pdf:
                    PDFReaderScreen(book: book)
                case .epub, .txt:
                    WebReaderScreen(book: book)
                }
            } else {
                Text("Không tìm thấy sách.")
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear { library.markOpened(bookID) }
        .onDisappear { library.saveNow() }
    }
}
