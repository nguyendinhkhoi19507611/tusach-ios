import PDFKit
import SwiftUI

/// Màn hình đọc PDF.
struct PDFReaderScreen: View {
    @EnvironmentObject private var library: LibraryStore
    let book: Book
    @State private var pageIndex: Int
    @State private var pageCount: Int
    @State private var loadFailed = false

    init(book: Book) {
        self.book = book
        _pageIndex = State(initialValue: book.pdfPageIndex)
        _pageCount = State(initialValue: book.pdfPageCount)
    }

    var body: some View {
        PDFKitView(url: library.fileURL(for: book, path: book.mainFile),
                   initialPage: book.pdfPageIndex,
                   onPageChange: savePage,
                   onLoadFailed: { loadFailed = true })
            .ignoresSafeArea(edges: .bottom)
            .navigationTitle(book.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .bottomBar) {
                    if pageCount > 0 {
                        Text("Trang \(pageIndex + 1)/\(pageCount)")
                            .font(.footnote.monospacedDigit())
                    }
                }
            }
            .overlay {
                if loadFailed {
                    Text("Không mở được tệp PDF.")
                        .foregroundStyle(.secondary)
                }
            }
    }

    private func savePage(_ index: Int, _ count: Int) {
        pageIndex = index
        pageCount = count
        guard var current = library.book(withID: book.id) else { return }
        current.pdfPageIndex = index
        current.pdfPageCount = count
        library.update(current)
    }
}

private struct PDFKitView: UIViewRepresentable {
    let url: URL
    let initialPage: Int
    var onPageChange: (Int, Int) -> Void
    var onLoadFailed: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.pageShadowsEnabled = true
        view.backgroundColor = .secondarySystemBackground
        context.coordinator.observe(view)

        if let document = PDFDocument(url: url), !document.isLocked, document.pageCount > 0 {
            view.document = document
            let target = min(max(initialPage, 0), document.pageCount - 1)
            let coordinator = context.coordinator
            DispatchQueue.main.async {
                if let page = document.page(at: target) {
                    view.go(to: page)
                }
                coordinator.reportCurrentPage(of: view)
            }
        } else {
            let onLoadFailed = onLoadFailed
            DispatchQueue.main.async { onLoadFailed() }
        }
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject {
        var parent: PDFKitView

        init(parent: PDFKitView) {
            self.parent = parent
        }

        func observe(_ view: PDFView) {
            NotificationCenter.default.addObserver(self,
                                                   selector: #selector(pageChanged(_:)),
                                                   name: .PDFViewPageChanged,
                                                   object: view)
        }

        @objc private func pageChanged(_ notification: Notification) {
            guard let view = notification.object as? PDFView else { return }
            reportCurrentPage(of: view)
        }

        func reportCurrentPage(of view: PDFView) {
            guard let document = view.document, let page = view.currentPage else { return }
            parent.onPageChange(document.index(for: page), document.pageCount)
        }

        deinit {
            NotificationCenter.default.removeObserver(self)
        }
    }
}
