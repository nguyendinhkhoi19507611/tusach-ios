import SwiftUI
import UniformTypeIdentifiers

enum Route: Hashable {
    case reader(UUID)
    case settings
    case privacyPolicy
}

struct LibraryView: View {
    @EnvironmentObject private var library: LibraryStore
    @State private var path = NavigationPath()
    @State private var showImporter = false
    @State private var importing = false
    @State private var errorMessage: String?
    @State private var searchText = ""
    @State private var pendingDelete: Book?

    private static let supportedTypes: [UTType] = [.epub, .pdf, .plainText]
    private let columns = [GridItem(.adaptive(minimum: 104, maximum: 160), spacing: 16, alignment: .top)]

    private var filteredBooks: [Book] {
        let all = library.sortedBooks
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return all }
        return all.filter {
            $0.title.localizedCaseInsensitiveContains(query) || $0.author.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if library.books.isEmpty {
                    emptyState
                } else {
                    grid
                }
            }
            .navigationTitle("Tủ sách")
            .searchable(text: $searchText, prompt: "Tìm theo tên sách, tác giả")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    NavigationLink(value: Route.settings) {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Cài đặt")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showImporter = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Thêm sách")
                    .disabled(importing)
                }
            }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .reader(let id): ReaderView(bookID: id)
                case .settings: SettingsView()
                case .privacyPolicy: PrivacyPolicyView()
                }
            }
            .fileImporter(isPresented: $showImporter,
                          allowedContentTypes: Self.supportedTypes,
                          allowsMultipleSelection: true) { result in
                handleImport(result)
            }
            .overlay {
                if importing { ImportingOverlay() }
            }
            .alert("Không thêm được sách", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .confirmationDialog("Xóa sách này?",
                                isPresented: Binding(
                                    get: { pendingDelete != nil },
                                    set: { if !$0 { pendingDelete = nil } }
                                ),
                                titleVisibility: .visible,
                                presenting: pendingDelete) { book in
                Button("Xóa “\(book.title)”", role: .destructive) {
                    library.delete(book)
                }
                Button("Hủy", role: .cancel) {}
            } message: { _ in
                Text("Tệp sách và tiến độ đọc sẽ bị xóa khỏi thiết bị.")
            }
        }
    }

    private var grid: some View {
        ScrollView {
            if filteredBooks.isEmpty {
                Text("Không tìm thấy sách phù hợp.")
                    .foregroundStyle(.secondary)
                    .padding(.top, 40)
            }
            LazyVGrid(columns: columns, spacing: 24) {
                ForEach(filteredBooks) { book in
                    NavigationLink(value: Route.reader(book.id)) {
                        BookCell(book: book, coverURL: library.coverURL(for: book))
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(role: .destructive) {
                            pendingDelete = book
                        } label: {
                            Label("Xóa khỏi tủ sách", systemImage: "trash")
                        }
                    }
                }
            }
            .padding()
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "books.vertical")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
            Text("Tủ sách đang trống")
                .font(.title3.bold())
            Text("Thêm sách EPUB, PDF hoặc TXT từ ứng dụng Tệp.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button {
                showImporter = true
            } label: {
                Label("Thêm sách", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            errorMessage = error.localizedDescription
        case .success(let urls):
            guard !urls.isEmpty else { return }
            importing = true
            Task {
                var failures: [String] = []
                for url in urls {
                    do {
                        try await library.importBook(from: url)
                    } catch {
                        failures.append("\(url.lastPathComponent): \(error.localizedDescription)")
                    }
                }
                importing = false
                if !failures.isEmpty {
                    errorMessage = failures.joined(separator: "\n")
                }
            }
        }
    }
}

private struct BookCell: View {
    let book: Book
    let coverURL: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            BookCoverView(title: book.title, format: book.format, coverURL: coverURL)
            Text(book.title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            if !book.author.isEmpty {
                Text(book.author)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            ProgressView(value: book.progress)
            Text(book.progress > 0 ? "Đã đọc \(Int((book.progress * 100).rounded()))%" : "Chưa đọc")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ImportingOverlay: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.25).ignoresSafeArea()
            VStack(spacing: 12) {
                ProgressView()
                Text("Đang thêm sách…")
                    .font(.subheadline)
            }
            .padding(24)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}
