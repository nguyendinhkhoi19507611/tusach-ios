import SwiftUI

/// Chính sách quyền riêng tư hiển thị ngay trong ứng dụng (không cần mạng).
/// Nội dung trùng với trang docs/privacy-policy.html.
struct PrivacyPolicyView: View {
    private struct PolicySection: Identifiable {
        let id = UUID()
        let title: String
        let body: String
    }

    private let effectiveDate = "17/12/2026"

    private let sections: [PolicySection] = [
        PolicySection(title: "Tóm tắt",
                body: "Tủ Sách không thu thập bất kỳ dữ liệu cá nhân nào. Ứng dụng không có tài khoản, không quảng cáo, không theo dõi, không phân tích hành vi và không gửi dữ liệu của bạn tới máy chủ nào."),
        PolicySection(title: "Dữ liệu lưu trên thiết bị",
                body: "Sách bạn thêm, tiến độ đọc và tùy chọn hiển thị chỉ được lưu trong vùng lưu trữ riêng của ứng dụng trên thiết bị của bạn và được mã hóa bằng tính năng Bảo vệ dữ liệu (Data Protection) của iOS. Dữ liệu này có thể được đưa vào bản sao lưu iCloud hoặc máy tính của bạn theo cài đặt sao lưu của thiết bị — do Apple quản lý, nhà phát triển không truy cập được."),
        PolicySection(title: "Kết nối mạng",
                body: "Ứng dụng không cần Internet để hoạt động. Khi hiển thị sách, JavaScript trong sách bị tắt và mọi tài nguyên từ Internet (ảnh, phông chữ, mã theo dõi) đều bị chặn. Liên kết ra ngoài chỉ được mở bằng Safari khi bạn chủ động chạm vào."),
        PolicySection(title: "Quyền truy cập tệp",
                body: "Ứng dụng chỉ đọc những tệp bạn tự chọn trong ứng dụng Tệp hoặc chia sẻ vào bằng “Mở bằng Tủ Sách”. Tệp được sao chép vào ứng dụng; ứng dụng không duyệt các tệp khác trên thiết bị."),
        PolicySection(title: "Face ID / Touch ID",
                body: "Nếu bạn bật khóa ứng dụng, việc xác thực do hệ thống iOS thực hiện. Ứng dụng chỉ nhận kết quả thành công hay không, không bao giờ truy cập hoặc lưu dữ liệu sinh trắc học của bạn."),
        PolicySection(title: "Trẻ em",
                body: "Ứng dụng không thu thập dữ liệu của bất kỳ ai, kể cả trẻ em."),
        PolicySection(title: "Xóa dữ liệu",
                body: "Bạn có thể xóa từng cuốn sách (nhấn giữ bìa sách), xóa toàn bộ trong Cài đặt, hoặc gỡ ứng dụng để xóa mọi dữ liệu."),
        PolicySection(title: "Thay đổi chính sách",
                body: "Nếu chính sách thay đổi, phiên bản mới sẽ được cập nhật trong ứng dụng và trên trang chính sách trực tuyến kèm ngày hiệu lực.")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Hiệu lực từ \(effectiveDate)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                ForEach(sections) { section in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(section.title)
                            .font(.headline)
                        Text(section.body)
                            .font(.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Liên hệ")
                        .font(.headline)
                    if let mail = AppConfig.supportEmailURL {
                        Link(AppConfig.supportEmail, destination: mail)
                    }
                    if let url = AppConfig.supportURL {
                        Link("Trang hỗ trợ", destination: url)
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("Quyền riêng tư")
        .navigationBarTitleDisplayMode(.inline)
    }
}
