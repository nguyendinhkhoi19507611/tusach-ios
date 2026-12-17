import SwiftUI
import UIKit

struct BookCoverView: View {
    let title: String
    let format: BookFormat
    let coverURL: URL?

    var body: some View {
        Color.clear
            .aspectRatio(2.0 / 3.0, contentMode: .fit)
            .overlay {
                if let image = CoverCache.shared.image(at: coverURL) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    placeholder
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(alignment: .topTrailing) {
                Text(format.label)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Color.black.opacity(0.55), in: Capsule())
                    .padding(6)
            }
            .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
            .accessibilityHidden(true)
    }

    /// Bìa tự tạo cho sách không có ảnh bìa: màu cố định theo tên sách.
    private var placeholder: some View {
        let hue = Double(title.unicodeScalars.reduce(0) { ($0 + Int($1.value)) % 360 }) / 360
        return ZStack {
            LinearGradient(colors: [Color(hue: hue, saturation: 0.55, brightness: 0.78),
                                    Color(hue: hue, saturation: 0.65, brightness: 0.45)],
                           startPoint: .topLeading,
                           endPoint: .bottomTrailing)
            Text(title)
                .font(.system(.footnote, design: .serif).weight(.semibold))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .lineLimit(5)
                .minimumScaleFactor(0.7)
                .padding(10)
        }
    }
}

/// Bộ nhớ đệm ảnh bìa để cuộn tủ sách mượt.
final class CoverCache {
    static let shared = CoverCache()
    private let cache = NSCache<NSURL, UIImage>()

    func image(at url: URL?) -> UIImage? {
        guard let url else { return nil }
        if let cached = cache.object(forKey: url as NSURL) { return cached }
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: url as NSURL)
        return image
    }
}
