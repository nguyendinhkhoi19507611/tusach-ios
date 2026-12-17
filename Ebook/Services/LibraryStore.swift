import Foundation
import SwiftUI

/// Quản lý tủ sách: lưu danh sách sách và tiến độ đọc trong vùng chứa riêng của ứng dụng.
@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var books: [Book] = []

    private let fileManager = FileManager.default
    private let booksURL: URL
    private let indexURL: URL
    private var pendingSave: Task<Void, Never>?
    /// true khi tệp chỉ mục tồn tại nhưng chưa đọc được (vd. thiết bị chưa mở khóa):
    /// khi đó tuyệt đối không ghi đè để tránh mất dữ liệu.
    private var indexUnreadable = false

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    init() {
        let fm = FileManager.default
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let root = support.appendingPathComponent("Library", isDirectory: true)
        booksURL = root.appendingPathComponent("Books", isDirectory: true)
        indexURL = root.appendingPathComponent("library.json")
        try? fm.createDirectory(at: booksURL, withIntermediateDirectories: true)
        load()
        Task { await seedSampleIfNeeded() }
    }

    // MARK: - Truy vấn

    var sortedBooks: [Book] {
        books.sorted { ($0.lastOpenedAt ?? $0.addedAt) > ($1.lastOpenedAt ?? $1.addedAt) }
    }

    func book(withID id: UUID) -> Book? {
        books.first { $0.id == id }
    }

    func folder(for book: Book) -> URL {
        booksURL.appendingPathComponent(book.id.uuidString, isDirectory: true)
    }

    func fileURL(for book: Book, path: String) -> URL {
        folder(for: book).appendingPathComponent(path)
    }

    func coverURL(for book: Book) -> URL? {
        book.coverFile.map { fileURL(for: book, path: $0) }
    }

    // MARK: - Thay đổi

    @discardableResult
    func importBook(from url: URL, titleOverride: String? = nil) async throws -> Book {
        let id = UUID()
        let folder = booksURL.appendingPathComponent(id.uuidString, isDirectory: true)
        let book = try await Task.detached(priority: .userInitiated) {
            try BookImporter.importBook(from: url, id: id, into: folder, titleOverride: titleOverride)
        }.value
        books.append(book)
        saveNow()
        return book
    }

    func update(_ book: Book) {
        guard let index = books.firstIndex(where: { $0.id == book.id }) else { return }
        books[index] = book
        scheduleSave()
    }

    func markOpened(_ id: UUID) {
        guard var book = book(withID: id) else { return }
        book.lastOpenedAt = Date()
        update(book)
    }

    func delete(_ book: Book) {
        try? fileManager.removeItem(at: folder(for: book))
        books.removeAll { $0.id == book.id }
        saveNow()
    }

    func deleteAll() {
        try? fileManager.removeItem(at: booksURL)
        try? fileManager.createDirectory(at: booksURL, withIntermediateDirectories: true)
        books = []
        saveNow()
    }

    // MARK: - Lưu trữ

    func saveNow() {
        pendingSave?.cancel()
        pendingSave = nil
        guard !indexUnreadable else { return }
        do {
            let data = try Self.encoder.encode(books)
            // Mã hóa bởi Data Protection của iOS.
            try data.write(to: indexURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            #if DEBUG
            print("Không lưu được tủ sách: \(error)")
            #endif
        }
    }

    /// Thử đọc lại chỉ mục nếu lần trước chưa đọc được.
    func reloadIfNeeded() {
        guard indexUnreadable else { return }
        load()
    }

    private func scheduleSave() {
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    private func load() {
        guard fileManager.fileExists(atPath: indexURL.path) else {
            indexUnreadable = false
            return
        }
        guard let data = try? Data(contentsOf: indexURL) else {
            indexUnreadable = true
            return
        }
        indexUnreadable = false
        if let decoded = try? Self.decoder.decode([Book].self, from: data) {
            books = decoded
        } else {
            // Tệp hỏng: giữ lại bản sao để không mất hẳn, rồi bắt đầu lại.
            let backup = indexURL.deletingLastPathComponent().appendingPathComponent("library.corrupt.json")
            try? fileManager.removeItem(at: backup)
            try? fileManager.moveItem(at: indexURL, to: backup)
        }
    }

    private func seedSampleIfNeeded() async {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: AppConfig.sampleSeededKey),
              books.isEmpty,
              !indexUnreadable,
              let url = Bundle.main.url(forResource: "HuongDanSuDung", withExtension: "txt") else { return }
        if (try? await importBook(from: url, titleOverride: "Hướng dẫn sử dụng Tủ Sách")) != nil {
            defaults.set(true, forKey: AppConfig.sampleSeededKey)
        }
    }
}
