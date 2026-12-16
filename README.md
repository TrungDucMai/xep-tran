# Xếp Trận Thông Minh

Chia trận công bằng theo thời gian thực cho pickleball, cầu lông, tennis, bóng bàn, bóng chuyền, bóng đá mini…

| Thư mục | Nội dung |
|---|---|
| `docs/` | Bản web HTML đang dùng — GitHub Pages phục vụ thư mục này |
| `lib/`, `test/` | Bản Flutter (Android + Web), đang hoàn thiện |
| `supabase/setup.sql` | Cài bảng và hàm cho phòng chung trên Supabase |

## Bản Flutter (Android + Web)

Chia trận công bằng theo thời gian thực cho pickleball, cầu lông, tennis, bóng bàn, bóng chuyền, bóng đá mini…
Dùng chung dữ liệu và phòng Supabase với bản web HTML, nên hai bản vào chung một phòng được.

## Chạy lần đầu

Cần cài sẵn Flutter và chạy `flutter doctor` thấy dấu ✓ ở Flutter, Android toolchain và Chrome.

```bash
cd xep_tran

# 1. Tạo các thư mục android/ và web/ (không ghi đè code trong lib/ và test/)
flutter create . --org com.trung --project-name xep_tran --platforms android,web

# 2. Tải thư viện
flutter pub get

# 3. Chạy test thuật toán — phải báo "All tests passed!"
flutter test

# 4. Chạy thử
flutter run -d chrome        # trên trình duyệt
flutter run                  # trên điện thoại Android đang cắm cáp (hoặc máy ảo)
```

Nếu bước 3 hoặc 4 báo lỗi, chép nguyên văn lỗi gửi lại để sửa.

## Bật phòng chung (Supabase)

Dùng **cùng project Supabase với bản web**. Mở `lib/config.dart`, điền:

```dart
const String supabaseUrl = 'https://xxxx.supabase.co';
const String supabaseAnonKey = 'eyJ...';
```

Nếu chưa chạy `supabase/setup.sql` thì chạy trong SQL Editor của Supabase (chạy lại nhiều lần vẫn an toàn).

## Cho app Android vào mạng ở bản release

Bản `flutter run` (debug) tự có quyền Internet, nhưng **bản APK release thì không**. Mở
`android/app/src/main/AndroidManifest.xml`, thêm dòng sau ngay trên thẻ `<application`:

```xml
<uses-permission android:name="android.permission.INTERNET"/>
```

Đổi tên hiện dưới icon: trong cùng file, sửa `android:label="xep_tran"` thành `android:label="Xếp Trận"`.

## Icon app

```bash
dart run flutter_launcher_icons
```

Lấy hình từ `assets/icon.png` để tạo icon cho Android và web.

## Build để phát cho bạn bè

**Android (APK):**

```bash
flutter build apk --release
```

File nằm ở `build/app/outputs/flutter-apk/app-release.apk`. Gửi qua Zalo/Drive; người nhận cần cho phép
"Cài ứng dụng không rõ nguồn gốc" khi cài lần đầu.

**Web (GitHub Pages):**

```bash
flutter build web --release --base-href /ten-repo/
```

Đưa toàn bộ nội dung thư mục `build/web` lên repo GitHub, bật Settings → Pages.
`ten-repo` là tên repo của bạn; nếu dùng tên miền riêng thì bỏ `--base-href`.

## Cấu trúc code

```
lib/
  engine.dart        Dữ liệu + thuật toán chia trận (không phụ thuộc Flutter, test được)
  store.dart         Lưu trên máy (shared_preferences) + phòng chung Supabase, quyền, realtime
  config.dart        Khóa Supabase
  main.dart          Khởi động app, theme theo màu môn
  ui/
    home_page.dart   Khung app: thanh trên, 4 tab dưới
    courts_tab.dart  Tab Sân: các sân, nút thêm sân, hàng chờ
    players_tab.dart Tab Người chơi
    stats_tab.dart   Tab Thống kê: bảng xếp hạng, lịch sử, hoàn tác
    settings_tab.dart Tab Điều kiện: phòng, môn, luân phiên, thể thức, ghép đội
    score_sheet.dart Bảng nhập điểm
    court_view.dart  Vẽ mặt sân
    common.dart      Hộp thoại, ô nhập tên, tiện ích chung
test/
  engine_test.dart   Test thuật toán + đọc dữ liệu thật từ bản web
supabase/setup.sql   Cài bảng và hàm trên Supabase
docs/                Bản web HTML (GitHub Pages)
```

## Thuật toán chọn trận (theo thứ tự ưu tiên)

1. Không vi phạm điều kiện bắt buộc, không xếp một người vào hai sân.
2. Luân phiên: nghỉ tối đa 3 trận liên tiếp, đánh tối đa 2 trận liên tiếp (chỉnh được, 0 = tắt).
   Số trận tối đa mỗi người: mức chung cho cả buổi, hoặc đặt riêng từng người; ai đủ trận thì không được xếp thêm.
3. Cân bằng số trận so với mục tiêu tính theo thời gian có mặt (người đến muộn không bị thiệt).
4. Ai chờ lâu hơn được ưu tiên.
5. Hạn chế lặp đồng đội, rồi lặp đối thủ.
6. Thể thức và giới tính theo thiết lập.

Đội 1–2 người: duyệt hết mọi tổ hợp. Đội từ 3 người: chọn người ưu tiên nhất, thử mọi cách chia đội,
rồi đổi dần với hàng chờ cho tới khi không tìm được phương án tốt hơn.
