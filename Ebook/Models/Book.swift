import Foundation

enum BookFormat: String, Codable, Sendable {
    case epub, pdf, txt

    init?(fileExtension: String) {
        switch fileExtension.lowercased() {
        case "epub": self = .epub
        case "pdf": self = .pdf
        case "txt", "text": self = .txt
        default: return nil
        }
    }

    var label: String { rawValue.uppercased() }
}

struct Book: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    var title: String
    var author: String
    let format: BookFormat
    /// Tệp chính, đường dẫn tương đối trong thư mục của sách (PDF: "book.pdf").
    var mainFile: String
    /// Các chương (EPUB/TXT), đường dẫn tương đối trong thư mục của sách.
    var chapters: [String]
    /// Ảnh bìa thu nhỏ, đường dẫn tương đối.
    var coverFile: String?
    let addedAt: Date
    var lastOpenedAt: Date?

    // Tiến độ đọc
    var chapterIndex: Int
    var scrollRatio: Double
    var pdfPageIndex: Int
    var pdfPageCount: Int

    init(id: UUID,
         title: String,
         author: String,
         format: BookFormat,
         mainFile: String,
         chapters: [String] = [],
         coverFile: String? = nil,
         pdfPageCount: Int = 0) {
        self.id = id
        self.title = title
        self.author = author
        self.format = format
        self.mainFile = mainFile
        self.chapters = chapters
        self.coverFile = coverFile
        self.addedAt = Date()
        self.lastOpenedAt = nil
        self.chapterIndex = 0
        self.scrollRatio = 0
        self.pdfPageIndex = 0
        self.pdfPageCount = pdfPageCount
    }

    /// Tiến độ đọc từ 0 đến 1.
    var progress: Double {
        switch format {
        case .pdf:
            guard pdfPageCount > 0 else { return 0 }
            return min(1, Double(pdfPageIndex + 1) / Double(pdfPageCount))
        case .epub, .txt:
            guard !chapters.isEmpty else { return 0 }
            return min(1, max(0, (Double(chapterIndex) + scrollRatio) / Double(chapters.count)))
        }
    }
}
