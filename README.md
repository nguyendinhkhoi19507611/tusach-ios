# Tủ Sách – App đọc ebook cho iOS

App đọc sách **EPUB, PDF, TXT** viết bằng SwiftUI. Bạn **không cần máy Mac**: GitHub Actions dùng máy macOS có Xcode để build, ký và tải app lên App Store Connect (TestFlight).

## Tính năng

- Tủ sách dạng lưới, có ảnh bìa, tìm kiếm và thanh tiến độ đọc.
- Thêm sách từ ứng dụng Tệp (chọn được nhiều tệp) hoặc qua “Mở bằng Tủ Sách” từ Mail, Safari...
- Đọc EPUB/TXT: đổi cỡ chữ, nền Sáng / Giấy / Tối, chọn phông có chân hoặc không chân, chuyển nhanh giữa các phần.
- Đọc PDF bằng PDFKit, hiện số trang.
- Tự lưu vị trí đang đọc.
- Có sẵn sách mẫu “Hướng dẫn sử dụng”, để người duyệt của Apple mở app ra là thấy ngay nội dung.

## Bảo mật & quyền riêng tư (để Apple duyệt)

| Hạng mục | Cách làm trong app |
|---|---|
| Thu thập dữ liệu | **Không thu thập gì**: không tài khoản, không quảng cáo, không analytics, không SDK bên thứ ba có theo dõi |
| Privacy Manifest | `Ebook/PrivacyInfo.xcprivacy` khai báo không theo dõi, không thu thập dữ liệu, và lý do dùng UserDefaults/thuộc tính tệp |
| Mã hóa dữ liệu | Tệp sách dùng `FileProtectionType.complete` (chỉ đọc được khi máy đã mở khóa) |
| Khóa ứng dụng | Tùy chọn khóa bằng Face ID / Touch ID / mật mã máy (LocalAuthentication); phải xác thực mới được bật hoặc tắt |
| Màn hình đa nhiệm | Nội dung sách được che khi app chạy nền |
| Hiển thị sách an toàn | Tắt JavaScript của sách, chặn mọi tài nguyên từ Internet, chỉ cho đọc tệp trong thư mục của cuốn sách đó, không lưu cookie |
| Giải nén EPUB | Chặn “zip slip” (đường dẫn thoát khỏi thư mục), bỏ qua symlink, giới hạn dung lượng để chống “zip bomb” |
| Đọc XML | Tắt thực thể ngoài (chống XXE) |
| Export Compliance | `ITSAppUsesNonExemptEncryption = NO`, nên không phải khai thêm về mã hóa |
| Chính sách quyền riêng tư | Có trong app (Cài đặt → Chính sách quyền riêng tư) và trên web (`docs/privacy-policy.html`, đăng bằng GitHub Pages) |

---

## Các bước đưa app lên App Store

### 0. Chuẩn bị
- Tài khoản **Apple Developer Program** (99 USD/năm): https://developer.apple.com/programs/
- Tài khoản GitHub.

### 1. Đổi Bundle ID và thông tin liên hệ
1. Bundle ID đã đặt là `com.truongle.tusach` (`PRODUCT_BUNDLE_IDENTIFIER` trong `project.yml`). Bundle ID phải trùng hệt với ID đăng ký ở bước 2.
2. Email hỗ trợ đã đặt là `letruong150598@gmail.com` (trong `docs/*.html` và `Ebook/App/AppConfig.swift` → `supportEmail`). Muốn đổi thì sửa cả hai chỗ.
3. (Tùy chọn) Muốn đổi tên hiển thị trên màn hình chính thì sửa `CFBundleDisplayName` trong `Ebook/Info.plist`.

### 2. Đăng ký Bundle ID
Vào https://developer.apple.com/account/resources/identifiers → **+** → **App IDs** → **App**. Điền Bundle ID giống hệt bước 1. App này **không cần bật thêm Capability nào**.

### 3. Tạo app trên App Store Connect
Vào https://appstoreconnect.apple.com → **Apps** → **+** → **New App**:
- Platform: iOS
- Name: tên trên App Store (không được trùng với app khác)
- Primary language: Vietnamese
- Bundle ID: chọn ID vừa đăng ký
- SKU: chuỗi bất kỳ, ví dụ `tusach001`

### 4. Tạo khóa API App Store Connect
App Store Connect → **Users and Access** → **Integrations** → **App Store Connect API** → **Team Keys** → **+**:
- Access: **Admin**. Bắt buộc phải là Admin để Xcode tự tạo chứng chỉ phân phối và provisioning profile trên đám mây.
- Tải file `AuthKey_XXXXXX.p8` về. **File này chỉ tải được một lần**, hãy cất giữ cẩn thận.
- Ghi lại **Key ID** và **Issuer ID** hiển thị trên trang.

Team ID xem ở https://developer.apple.com/account → **Membership details** (10 ký tự).

### 5. Đưa code lên GitHub
```powershell
git remote add origin https://github.com/nguyendinhkhoi19507611/tusach-ios.git
```
```powershell
git push -u origin main
```

### 6. Thêm Secrets
GitHub repo → **Settings** → **Secrets and variables** → **Actions** → **New repository secret**:

| Tên secret | Giá trị |
|---|---|
| `ASC_KEY_ID` | Key ID ở bước 4 |
| `ASC_ISSUER_ID` | Issuer ID ở bước 4 |
| `ASC_PRIVATE_KEY` | Toàn bộ nội dung file `.p8`, mở bằng Notepad rồi copy cả dòng `-----BEGIN PRIVATE KEY-----` và `-----END PRIVATE KEY-----` |
| `APPLE_TEAM_ID` | Team ID |

> Tuyệt đối không commit file `.p8` vào repo. `.gitignore` đã chặn sẵn.

### 7. Bật GitHub Pages để có link chính sách quyền riêng tư
Repo → **Settings** → **Pages** → Source: **Deploy from a branch** → Branch `main`, thư mục `/docs` → **Save**.

Sau vài phút, các link sau sẽ hoạt động:
- Hỗ trợ: `https://nguyendinhkhoi19507611.github.io/tusach-ios/`
- Chính sách: `https://nguyendinhkhoi19507611.github.io/tusach-ios/privacy-policy.html`

Workflow tự điền các link này vào app. Nếu repo là private (GitHub Pages miễn phí chỉ dùng được với repo public) hoặc bạn đặt trang ở nơi khác, hãy tạo **Variable** (không phải Secret) tên `PAGES_BASE_URL`, ví dụ `https://tusach.example.com`.

### 8. Build và tải lên (chỉ khi bạn tự bấm)
Repo → **Actions** → **iOS** → **Run workflow** (để tích “Tải bản build lên App Store Connect”).
Push code lên `main` chỉ chạy job “Build kiểm tra”, **không bao giờ tự tải lên Apple**.

Chạy xong, đợi khoảng 5–30 phút để Apple xử lý. Bản build sẽ hiện trong tab **TestFlight** của App Store Connect.

### 9. TestFlight công khai (Public Link)
App Store Connect → app của bạn → **TestFlight**:

1. **Test Information** (cột trái):
   - Beta App Description: mô tả ngắn, ví dụ “Ứng dụng đọc sách EPUB, PDF, TXT ngoại tuyến.”
   - Feedback Email: `letruong150598@gmail.com`
   - **Beta App Review Information**: họ tên, số điện thoại, email liên hệ. **Bỏ tích “Sign-in required”** (app không có đăng nhập).
   - Review Notes: dán đoạn ghi chú ở bước 10.
2. **Export Compliance**: workflow đã khai sẵn `ITSAppUsesNonExemptEncryption = NO`, nên Apple không hỏi.
3. Cột trái **External Testing** → **+** → tạo nhóm, ví dụ `Cong khai`.
4. Vào nhóm → **Builds** → **+** → chọn bản build → **Submit for Review**. Bản build đầu tiên cho tester bên ngoài phải qua Beta App Review, thường mất vài giờ đến 1 ngày.
5. Duyệt xong: trong nhóm → **Enable Public Link** → copy link (dạng `https://testflight.apple.com/join/XXXXXX`). Ai có link đều cài thử được qua app TestFlight (tối đa 10.000 người).

> Mỗi bản build TestFlight hết hạn sau **90 ngày**. Muốn gia hạn thì bạn tự chạy lại workflow ở bước 8 rồi thêm bản build mới vào nhóm. Không có gì tự động.

### 10. Điền thông tin và gửi duyệt App Store
Trong App Store Connect, mở app của bạn:

1. **App Privacy** → Privacy Policy URL: link chính sách ở bước 7 → **Get Started** → chọn **“No, we do not collect data from this app”** → Publish.
2. **App Information** → Category: **Books**. Content Rights: chọn “does not contain, show, or access third-party content”.
3. **Age Rating**: trả lời “None/No” cho mọi câu, sẽ ra mức **4+**.
4. **Pricing and Availability**: chọn Free hoặc đặt giá.
5. Trang phiên bản **1.0**:
   - **Screenshots iPhone 6.9"** (1320×2868 hoặc 1290×2796): cài app qua TestFlight trên iPhone đời Pro Max rồi chụp màn hình. Cần 3–5 ảnh: tủ sách, màn hình đọc nền sáng, nền tối, cài đặt.
   - Description, Keywords (ví dụ: `ebook,epub,pdf,đọc sách,sách`), Support URL (link hỗ trợ ở bước 7).
   - **Build**: chọn bản build vừa tải lên.
   - **App Review Information**: **bỏ tích “Sign-in required”**, vì app không có tài khoản nên không có username/mật khẩu demo. Contact email: `letruong150598@gmail.com`. Notes:
     > The app is an offline reader for the user's own EPUB, PDF and TXT files. There is no account, no sign-in and no server, so no demo credentials are needed. A sample book (“Hướng dẫn sử dụng Tủ Sách”) is included on first launch. Tap + to import files from the Files app. The optional Face ID / passcode lock (Settings → gear icon) is OFF by default and uses the device's own passcode. The app collects no data and makes no network requests.
   - **Version Release**: chọn **“Manually release this version”**. Khi Apple duyệt xong, app chỉ lên App Store khi bạn tự bấm **Release This Version**.
6. Bấm **Add for Review** → **Submit**.

### Phát hành phiên bản sau
Tăng `MARKETING_VERSION` trong `project.yml` (ví dụ `1.0.1`), commit, rồi chạy lại workflow. Số build sẽ tự tăng.

---

## Nếu bạn có máy Mac
```bash
brew install xcodegen
xcodegen generate
open Ebook.xcodeproj
```
Chọn Team trong **Signing & Capabilities**, sau đó chạy app trên simulator hoặc iPhone.

## Xử lý lỗi thường gặp

| Lỗi | Cách xử lý |
|---|---|
| `Thiếu secret ...` | Kiểm tra lại bước 6 |
| `Hãy đổi PRODUCT_BUNDLE_IDENTIFIER` | Làm bước 1 |
| `No profiles for '...' were found` / `Cloud signing permission error` | Khóa API phải có quyền **Admin**; Bundle ID phải trùng với ID đã đăng ký ở bước 2 |
| `No suitable application records were found` | Chưa tạo app trên App Store Connect (bước 3) hoặc Bundle ID không khớp |
| `The bundle version must be higher than the previously uploaded version` | Chạy lại workflow (số build tự tăng theo số lần chạy) |
| Job “Build kiểm tra” báo lỗi biên dịch | Mở log ở bước “Build (không ký)” để xem dòng `error:` |

## Cấu trúc thư mục
```
project.yml                 Cấu hình XcodeGen (sinh Ebook.xcodeproj)
Ebook/
  App/                      Điểm khởi chạy, màn hình gốc, cấu hình
  Models/Book.swift         Mô hình sách và tiến độ đọc
  Services/                 Thư viện, nhập sách, giải nén & đọc EPUB, khóa Face ID
  Views/                    Giao diện: tủ sách, trình đọc, cài đặt, chính sách
  Resources/                Sách mẫu
  Assets.xcassets           Icon app
  Info.plist                Thông tin app, quyền Face ID, loại tệp hỗ trợ
  PrivacyInfo.xcprivacy     Privacy Manifest
docs/                       Trang hỗ trợ + chính sách quyền riêng tư (GitHub Pages)
.github/workflows/ios.yml   Build, ký và tải lên App Store Connect
tools/make_icon.py          Script tạo lại icon
```
