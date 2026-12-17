import Foundation
import PDFKit
import UIKit

enum ImportError: LocalizedError {
    case unsupportedFormat
    case tooLarge
    case unreadable
    case invalidEPUB(String)
    case lockedPDF

    var errorDescription: String? {
        switch self {
        case .unsupportedFormat:
            return "Định dạng chưa được hỗ trợ. Hãy chọn tệp EPUB, PDF hoặc TXT."
        case .tooLarge:
            return "Tệp quá lớn để nhập vào ứng dụng."
        case .unreadable:
            return "Không đọc được nội dung tệp."
        case .invalidEPUB(let reason):
            return "Tệp EPUB không hợp lệ: \(reason)"
        case .lockedPDF:
            return "PDF này được bảo vệ bằng mật khẩu nên chưa thể mở."
        }
    }
}

/// Nhập sách vào thư mục riêng của ứng dụng. Chạy ngoài luồng chính.
enum BookImporter {
    static func importBook(from source: URL, id: UUID, into folder: URL, titleOverride: String?) throws -> Book {
        guard let format = BookFormat(fileExtension: source.pathExtension) else {
            throw ImportError.unsupportedFormat
        }
        let fileManager = FileManager.default

        // Tệp chọn từ ứng dụng Tệp cần quyền truy cập tạm thời (security-scoped).
        let accessing = source.startAccessingSecurityScopedResource()
        defer { if accessing { source.stopAccessingSecurityScopedResource() } }

        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        do {
            let local = folder.appendingPathComponent("source.\(format.rawValue)")
            try coordinatedCopy(from: source, to: local)

            let size = (try? local.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            guard Int64(size) <= AppConfig.maxImportBytes else { throw ImportError.tooLarge }

            let fallbackTitle = titleOverride ?? source.deletingPathExtension().lastPathComponent
            var book: Book
            switch format {
            case .pdf:
                book = try makePDFBook(local: local, folder: folder, id: id, fallbackTitle: fallbackTitle)
            case .txt:
                book = try makeTextBook(local: local, folder: folder, id: id, title: fallbackTitle)
            case .epub:
                book = try makeEPUBBook(local: local, folder: folder, id: id, fallbackTitle: fallbackTitle)
            }
            if let titleOverride { book.title = titleOverride }
            FileProtection.protectTree(at: folder)
            return book
        } catch {
            try? fileManager.removeItem(at: folder)
            throw error
        }
    }

    // MARK: - Từng định dạng

    private static func makePDFBook(local: URL, folder: URL, id: UUID, fallbackTitle: String) throws -> Book {
        let target = folder.appendingPathComponent("book.pdf")
        try FileManager.default.moveItem(at: local, to: target)

        guard let document = PDFDocument(url: target) else { throw ImportError.unreadable }
        if document.isLocked { throw ImportError.lockedPDF }
        guard document.pageCount > 0 else { throw ImportError.unreadable }

        let attributes = document.documentAttributes ?? [:]
        let title = cleaned(attributes[PDFDocumentAttribute.titleAttribute] as? String) ?? fallbackTitle
        let author = cleaned(attributes[PDFDocumentAttribute.authorAttribute] as? String) ?? ""

        var coverFile: String?
        if let page = document.page(at: 0) {
            let thumbnail = page.thumbnail(of: CGSize(width: 360, height: 540), for: .cropBox)
            if let data = thumbnail.jpegData(compressionQuality: 0.8),
               (try? data.write(to: folder.appendingPathComponent("cover.jpg"))) != nil {
                coverFile = "cover.jpg"
            }
        }

        return Book(id: id, title: title, author: author, format: .pdf,
                    mainFile: "book.pdf", coverFile: coverFile, pdfPageCount: document.pageCount)
    }

    private static func makeTextBook(local: URL, folder: URL, id: UUID, title: String) throws -> Book {
        let data = try Data(contentsOf: local)
        try? FileManager.default.removeItem(at: local)

        guard let text = TextDecoding.decode(data),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ImportError.unreadable
        }

        // Chia văn bản dài thành nhiều phần để hiển thị mượt.
        var chapters: [String] = []
        for (index, body) in HTMLBuilder.paragraphChunks(from: text).enumerated() {
            let name = String(format: "part-%03d.html", index + 1)
            let html = HTMLBuilder.document(title: title, body: body)
            try Data(html.utf8).write(to: folder.appendingPathComponent(name), options: .atomic)
            chapters.append(name)
        }
        guard let first = chapters.first else { throw ImportError.unreadable }
        return Book(id: id, title: title, author: "", format: .txt, mainFile: first, chapters: chapters)
    }

    private static func makeEPUBBook(local: URL, folder: URL, id: UUID, fallbackTitle: String) throws -> Book {
        let extractDir = folder.appendingPathComponent("epub", isDirectory: true)
        try EPUBArchive.extract(local, to: extractDir)
        try? FileManager.default.removeItem(at: local)

        let package = try EPUBPackage.parse(root: extractDir)
        let chapters = package.spine.map { "epub/" + $0 }

        var coverFile: String?
        if let coverPath = package.coverPath {
            let target = folder.appendingPathComponent("cover.jpg")
            if writeThumbnail(from: extractDir.appendingPathComponent(coverPath), to: target) {
                coverFile = "cover.jpg"
            }
        }

        return Book(id: id,
                    title: package.title ?? fallbackTitle,
                    author: package.author ?? "",
                    format: .epub,
                    mainFile: chapters[0],
                    chapters: chapters,
                    coverFile: coverFile)
    }

    // MARK: - Tiện ích

    /// Sao chép có điều phối (hỗ trợ tệp trên iCloud Drive chưa tải về).
    private static func coordinatedCopy(from source: URL, to target: URL) throws {
        var coordinationError: NSError?
        var copyError: Error?
        NSFileCoordinator().coordinate(readingItemAt: source, options: [], error: &coordinationError) { readURL in
            do {
                try FileManager.default.copyItem(at: readURL, to: target)
            } catch {
                copyError = error
            }
        }
        if let error = coordinationError ?? copyError { throw error }
    }

    private static func writeThumbnail(from imageURL: URL, to target: URL) -> Bool {
        guard let image = UIImage(contentsOfFile: imageURL.path), image.size.width > 0, image.size.height > 0 else {
            return false
        }
        let scale = min(360 / image.size.width, 540 / image.size.height, 1)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let thumbnail = image.preparingThumbnail(of: size) ?? image
        guard let data = thumbnail.jpegData(compressionQuality: 0.8) else { return false }
        return (try? data.write(to: target)) != nil
    }

    private static func cleaned(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}

/// Tạo trang HTML từ văn bản thuần.
enum HTMLBuilder {
    static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    static func document(title: String, body: String) -> String {
        """
        <!DOCTYPE html>
        <html lang="vi">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>\(escape(title))</title>
        </head>
        <body>
        \(body)
        </body>
        </html>
        """
    }

    /// Chia văn bản thành các đoạn <p>, gom thành từng phần khoảng `maxCharacters` ký tự.
    static func paragraphChunks(from text: String, maxCharacters: Int = 120_000) -> [String] {
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        var chunks: [String] = []
        var current = ""
        var currentCount = 0

        for line in normalized.split(separator: "\n", omittingEmptySubsequences: true) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            current += "<p>\(escape(trimmed))</p>\n"
            currentCount += trimmed.count
            if currentCount >= maxCharacters {
                chunks.append(current)
                current = ""
                currentCount = 0
            }
        }
        if !current.isEmpty { chunks.append(current) }
        return chunks
    }
}

/// Nhận diện bảng mã của tệp TXT (UTF-8, UTF-16, Windows-1258 tiếng Việt...).
enum TextDecoding {
    static func decode(_ data: Data) -> String? {
        if data.starts(with: [0xEF, 0xBB, 0xBF]) {
            return String(data: data.dropFirst(3), encoding: .utf8)
        }
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) {
            return String(data: data, encoding: .utf16)
        }
        if let text = String(data: data, encoding: .utf8) {
            return text
        }
        let windowsVietnamese = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.windowsVietnamese.rawValue)))
        if let text = String(data: data, encoding: windowsVietnamese) {
            return text
        }
        return String(data: data, encoding: .isoLatin1)
    }
}

/// Bật mã hóa Data Protection mức cao nhất cho tệp sách: chỉ đọc được khi thiết bị đã mở khóa.
enum FileProtection {
    static func protectTree(at url: URL) {
        let fileManager = FileManager.default
        let attributes: [FileAttributeKey: Any] = [.protectionKey: FileProtectionType.complete]
        try? fileManager.setAttributes(attributes, ofItemAtPath: url.path)
        guard let enumerator = fileManager.enumerator(at: url, includingPropertiesForKeys: nil) else { return }
        for case let item as URL in enumerator {
            try? fileManager.setAttributes(attributes, ofItemAtPath: item.path)
        }
    }
}
