import Foundation

/// Đọc thông tin sách EPUB: tiêu đề, tác giả, thứ tự chương (spine) và ảnh bìa.
struct EPUBPackage {
    var title: String?
    var author: String?
    /// Đường dẫn chương, tương đối so với thư mục giải nén.
    var spine: [String]
    /// Đường dẫn ảnh bìa, tương đối so với thư mục giải nén.
    var coverPath: String?

    private struct ManifestItem {
        let href: String
        let mediaType: String
        let properties: String
    }

    static func parse(root: URL) throws -> EPUBPackage {
        let containerURL = root.appendingPathComponent("META-INF/container.xml")
        guard let containerData = try? Data(contentsOf: containerURL),
              let container = MiniXMLParser.parse(containerData),
              let fullPath = container.first("rootfile")?.attribute("full-path"),
              let opfURL = resolve(fullPath, baseDir: root, root: root) else {
            throw ImportError.invalidEPUB("thiếu tệp META-INF/container.xml.")
        }

        guard let opfData = try? Data(contentsOf: opfURL),
              let opf = MiniXMLParser.parse(opfData) else {
            throw ImportError.invalidEPUB("không đọc được tệp mô tả sách (OPF).")
        }
        let opfDir = opfURL.deletingLastPathComponent()

        // Metadata
        let metadata = opf.first("metadata")
        let title = cleaned(metadata?.first("title")?.text)
        let authors = (metadata?.all("creator") ?? []).compactMap { cleaned($0.text) }
        let author = authors.isEmpty ? nil : authors.joined(separator: ", ")

        // Manifest
        var manifest: [String: ManifestItem] = [:]
        for item in opf.first("manifest")?.all("item") ?? [] {
            guard let id = item.attribute("id"), let href = item.attribute("href") else { continue }
            manifest[id] = ManifestItem(href: href,
                                        mediaType: item.attribute("media-type") ?? "",
                                        properties: item.attribute("properties") ?? "")
        }

        // Spine
        var spine: [String] = []
        for ref in opf.first("spine")?.all("itemref") ?? [] {
            guard let idref = ref.attribute("idref"), let item = manifest[idref] else { continue }
            let lowerHref = item.href.lowercased()
            let isHTML = item.mediaType.contains("html") || lowerHref.hasSuffix(".html")
                || lowerHref.hasSuffix(".xhtml") || lowerHref.hasSuffix(".htm")
            guard isHTML,
                  let url = resolve(item.href, baseDir: opfDir, root: root),
                  FileManager.default.fileExists(atPath: url.path) else { continue }
            spine.append(relativePath(of: url, root: root))
        }
        guard !spine.isEmpty else {
            throw ImportError.invalidEPUB("không có chương nào để đọc.")
        }

        // Ảnh bìa: EPUB 3 (properties="cover-image") hoặc EPUB 2 (<meta name="cover">)
        var coverHref: String?
        if let item = manifest.values.first(where: { $0.properties.split(separator: " ").contains("cover-image") }) {
            coverHref = item.href
        } else if let coverID = metadata?.all("meta").first(where: { $0.attribute("name") == "cover" })?.attribute("content"),
                  let item = manifest[coverID] {
            coverHref = item.href
        }
        var coverPath: String?
        if let coverHref,
           let url = resolve(coverHref, baseDir: opfDir, root: root),
           FileManager.default.fileExists(atPath: url.path) {
            coverPath = relativePath(of: url, root: root)
        }

        return EPUBPackage(title: title, author: author, spine: spine, coverPath: coverPath)
    }

    /// Ghép đường dẫn và đảm bảo kết quả vẫn nằm trong thư mục sách.
    private static func resolve(_ href: String, baseDir: URL, root: URL) -> URL? {
        let withoutFragment = href.components(separatedBy: "#").first ?? href
        let decoded = withoutFragment.removingPercentEncoding ?? withoutFragment
        guard !decoded.isEmpty else { return nil }
        let url = baseDir.appendingPathComponent(decoded).standardizedFileURL
        let rootPath = root.standardizedFileURL.path
        guard url.path.hasPrefix(rootPath + "/") else { return nil }
        return url
    }

    private static func relativePath(of url: URL, root: URL) -> String {
        let rootPath = root.standardizedFileURL.path
        return String(url.standardizedFileURL.path.dropFirst(rootPath.count + 1))
    }

    private static func cleaned(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}
