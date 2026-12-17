import Foundation

enum AppConfig {
    /// Giới hạn kích thước tệp nhập vào (chống tệp bất thường làm đầy bộ nhớ).
    static let maxImportBytes: Int64 = 300 * 1024 * 1024
    /// Giới hạn tổng dung lượng sau khi giải nén EPUB (chống "zip bomb").
    static let maxUnzippedBytes: Int64 = 800 * 1024 * 1024
    /// Giới hạn số tệp trong một EPUB.
    static let maxZipEntries = 20_000

    static let sampleSeededKey = "library.sampleSeeded"

    /// Email hỗ trợ / liên hệ về quyền riêng tư.
    static let supportEmail = "letruong150598@gmail.com"
    static var supportEmailURL: URL? { URL(string: "mailto:\(supportEmail)") }

    /// URL chính sách quyền riêng tư (lấy từ Info.plist, do workflow GitHub điền).
    static var privacyPolicyURL: URL? { httpsURL(forInfoKey: "PrivacyPolicyURL") }
    /// URL trang hỗ trợ.
    static var supportURL: URL? { httpsURL(forInfoKey: "SupportURL") }

    static var versionString: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    private static func httpsURL(forInfoKey key: String) -> URL? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String,
              value.hasPrefix("https://"),
              let url = URL(string: value),
              url.host != nil else { return nil }
        return url
    }
}
