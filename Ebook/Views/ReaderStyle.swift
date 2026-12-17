import SwiftUI

enum ReaderTheme: String, CaseIterable, Identifiable {
    case light, sepia, dark

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .light: return "Sáng"
        case .sepia: return "Giấy"
        case .dark: return "Tối"
        }
    }

    var backgroundHex: String {
        switch self {
        case .light: return "#FFFFFF"
        case .sepia: return "#F4ECD8"
        case .dark: return "#121212"
        }
    }

    var textHex: String {
        switch self {
        case .light: return "#1C1C1E"
        case .sepia: return "#4B3A26"
        case .dark: return "#E3E3E6"
        }
    }

    var linkHex: String {
        switch self {
        case .light: return "#0A63C9"
        case .sepia: return "#8A4B12"
        case .dark: return "#6CB4FF"
        }
    }

    var background: Color { Color(hex: backgroundHex) }
    var colorScheme: ColorScheme { self == .dark ? .dark : .light }
}

struct ReaderStyle: Equatable {
    var fontScale: Double
    var theme: ReaderTheme
    var serif: Bool

    /// CSS chèn vào trang sách để áp dụng cỡ chữ, phông và màu nền.
    var css: String {
        let size = Int((fontScale * 100).rounded())
        let family = serif
            ? "Georgia, 'Times New Roman', serif"
            : "-apple-system, 'Helvetica Neue', Helvetica, sans-serif"
        return """
        html, body { background: \(theme.backgroundHex) !important; color: \(theme.textHex) !important; }
        body { font-family: \(family) !important; font-size: \(size)% !important; line-height: 1.65 !important; \
        margin: 0 !important; padding: 20px 22px 64px !important; -webkit-text-size-adjust: none; \
        overflow-wrap: break-word; word-wrap: break-word; }
        body * { color: inherit !important; background-color: transparent !important; font-family: inherit !important; }
        a, a * { color: \(theme.linkHex) !important; }
        img, svg, video, table { max-width: 100% !important; height: auto !important; }
        p { margin: 0 0 0.9em 0; }
        pre { white-space: pre-wrap; }
        """
    }
}

extension Color {
    init(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespaces)
        if value.hasPrefix("#") { value.removeFirst() }
        let number = UInt64(value, radix: 16) ?? 0
        self.init(red: Double((number >> 16) & 0xFF) / 255,
                  green: Double((number >> 8) & 0xFF) / 255,
                  blue: Double(number & 0xFF) / 255)
    }
}

/// Bảng tùy chỉnh hiển thị trong màn hình đọc.
struct ReaderSettingsPanel: View {
    @Binding var fontScale: Double
    @Binding var themeRaw: String
    @Binding var serif: Bool
    var onClose: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Hiển thị")
                    .font(.headline)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("Đóng")
            }

            HStack(spacing: 12) {
                Button {
                    fontScale = max(0.7, ((fontScale - 0.1) * 100).rounded() / 100)
                } label: {
                    Image(systemName: "minus")
                        .frame(width: 44, height: 36)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Giảm cỡ chữ")
                .disabled(fontScale <= 0.7)

                Text("Cỡ chữ \(Int((fontScale * 100).rounded()))%")
                    .monospacedDigit()
                    .frame(maxWidth: .infinity)

                Button {
                    fontScale = min(2.5, ((fontScale + 0.1) * 100).rounded() / 100)
                } label: {
                    Image(systemName: "plus")
                        .frame(width: 44, height: 36)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Tăng cỡ chữ")
                .disabled(fontScale >= 2.5)
            }

            Picker("Nền", selection: $themeRaw) {
                ForEach(ReaderTheme.allCases) { theme in
                    Text(theme.displayName).tag(theme.rawValue)
                }
            }
            .pickerStyle(.segmented)

            Toggle("Phông chữ có chân (serif)", isOn: $serif)
        }
        .padding(20)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 12, y: 4)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }
}
