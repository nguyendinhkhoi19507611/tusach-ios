import Foundation
import ZIPFoundation

/// Giải nén EPUB an toàn: chặn đường dẫn thoát ra ngoài thư mục ("zip slip"),
/// bỏ qua symlink, giới hạn số tệp và tổng dung lượng ("zip bomb").
enum EPUBArchive {
    static func extract(_ zipURL: URL, to destination: URL) throws {
        let fileManager = FileManager.default
        let archive: Archive
        do {
            archive = try Archive(url: zipURL, accessMode: .read, pathEncoding: nil)
        } catch {
            throw ImportError.invalidEPUB("không giải nén được tệp.")
        }

        try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
        let rootPath = destination.standardizedFileURL.path

        var totalBytes: Int64 = 0
        var entryCount = 0

        for entry in archive {
            entryCount += 1
            guard entryCount <= AppConfig.maxZipEntries else { throw ImportError.tooLarge }

            totalBytes += Int64(entry.uncompressedSize)
            guard totalBytes <= AppConfig.maxUnzippedBytes else { throw ImportError.tooLarge }

            let target = destination.appendingPathComponent(entry.path).standardizedFileURL
            guard target.path.hasPrefix(rootPath + "/") else {
                throw ImportError.invalidEPUB("chứa đường dẫn không an toàn.")
            }

            if entry.type == .directory {
                try fileManager.createDirectory(at: target, withIntermediateDirectories: true)
            } else if entry.type == .file {
                try fileManager.createDirectory(at: target.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
                if fileManager.fileExists(atPath: target.path) { continue }
                _ = try archive.extract(entry, to: target)
            }
            // Symlink: bỏ qua để an toàn.
        }
    }
}
