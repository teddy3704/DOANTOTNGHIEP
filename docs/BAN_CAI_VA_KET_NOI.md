# Bản cài, ký và đường kết nối (23/11/2026)

Phân biệt rõ: **đã nghiệm thu trong môi trường cục bộ** (máy phát triển + emulator, backend loopback, dữ liệu bản xuất
11/2026) ≠ **đủ điều kiện vận hành thực tế** (máy chủ HTTPS, đăng nhập chính thức, dữ liệu LMS cập nhật). Hiện tại chỉ
có điều thứ nhất.

## 1. Hiện trạng đã kiểm

| Mục | Trước 23/11 | Sau 23/11 | Ghi chú |
| --- | --- | --- | --- |
| Tên ngoài màn hình chính | `lms_mobile_app` | **DLU LMS** (`android:label`) | |
| Biểu tượng, màn chờ | biểu tượng Flutter mặc định, nền trắng | biểu tượng thích ứng tự vẽ (mũ tốt nghiệp + sách, màu chủ đạo của app), màn chờ cùng màu nền app | Repo **không có** logo DLU hợp lệ → không dùng logo trường |
| Phiên bản | 1.0.0+1 | **1.1.0+2** | versionCode tăng → cài đè là bản cập nhật |
| applicationId / namespace | `com.example.lms_mobile_app` | **giữ nguyên** | đổi = ứng dụng MỚI: mất đường cập nhật và dữ liệu trên máy |
| Ký bản release | luôn bằng khóa debug | đọc `key.properties` **ngoài Git** (đường dẫn qua `DLU_KEY_PROPERTIES` hoặc `android/key.properties`, đã nằm trong `.gitignore`); thiếu tệp → ký debug và Gradle cảnh báo | Chưa tạo khóa phát hành: việc của owner |
| Cấu hình môi trường | `--dart-define=API_BASE_URL` (+ `LOCAL_DEVELOPMENT=true` chỉ cho bản debug) | không đổi | Mã chặn HTTP trừ loopback ở bản debug; release bắt buộc HTTPS |
| APK nghiệm thu | debug, `http://127.0.0.1:8081/api/v1` qua `adb reverse` | không đổi | Bản debug cùng khóa debug với bản đang cài → cài đè, giữ dữ liệu |

## 2. Hai cấu hình

| | Phát triển / nghiệm thu cục bộ | Sử dụng thực tế (chưa có hạ tầng) |
| --- | --- | --- |
| Build | `flutter build apk --debug --dart-define=LOCAL_DEVELOPMENT=true --dart-define=API_BASE_URL=http://127.0.0.1:8081/api/v1` | `flutter build apk --release --dart-define=API_BASE_URL=https://<máy chủ>/api/v1` |
| Kết nối | backend chỉ nghe 127.0.0.1; emulator/điện thoại USB qua `adb reverse tcp:8081 tcp:8081` (`tools\Start-Demo.ps1 [-PhysicalDevice]`) | HTTPS công khai có chứng chỉ hợp lệ |
| Đăng nhập | tài khoản cục bộ (BCrypt trong `.local\backend.json`) + tài khoản thử của hội đồng (`DEMO_MODE=on`, mật khẩu thử chung) | đăng nhập chính thức qua LMS/SSO của trường (cần văn bản cho phép; `app.auth.moodle.enabled=false` hiện tại) |
| Dữ liệu | bản xuất CSV 11/2026 | đồng bộ LMS định kỳ có phê duyệt |

**Không mở backend phát triển ra Internet**: cấu hình hiện tại có xác thực phát triển (`local-development`,
`DEMO_AUTH_ENABLED`) và mật khẩu thử chung; `Start-LocalBackend.ps1` chỉ cho phép CSDL local và nghe 127.0.0.1.

## 3. Ký phát hành — việc owner làm (không đưa khóa/mật khẩu vào Git)

1. Tạo khóa ngoài repo, ví dụ `D:\DLU-LMS\Secrets\dlu-lms-release.jks` (`keytool -genkeypair -v -keystore … -keyalg RSA
   -keysize 4096 -validity 10000 -alias dlu-lms`). Sao lưu khóa và mật khẩu ở nơi an toàn: mất khóa = không phát hành
   cập nhật được.
2. Tạo `D:\DLU-LMS\Secrets\key.properties` (storeFile, storePassword, keyAlias, keyPassword) và đặt
   `$env:DLU_KEY_PROPERTIES` khi build release.
3. **Đổi khóa ký với app đã cài**: Android từ chối cập nhật khi chữ ký khác. Máy đang có bản debug phải gỡ một lần trước
   khi cài bản ký khóa phát hành (mất dữ liệu cục bộ: nhắc nhở, phiên học tập trung chưa lưu, cài đặt). Nên chuyển khóa
   **trước** khi phát cho người dùng thật, cùng lúc với việc chọn applicationId chính thức (ví dụ `vn.edu.dlu.lms`) — hai
   việc này cùng phá đường cập nhật nên làm một lần.

## 4. Điện thoại thật

`tools\Start-Demo.ps1 -Database real_v3 -AttendanceTestData -PhysicalDevice`: chờ máy USB, `adb reverse`, cài APK khi máy
chưa có hoặc SHA khác, ghi SHA đã cài vào `.local\device-apk-<serial>.txt`. Có tệp đánh dấu cho một máy thật trước đây
(`device-apk-R5CYA2GFBPA.txt`), nhưng **đợt 23/11 không có thiết bị thật kết nối → NOT_RUN** (ma trận J.10).
Wi-Fi/4G không dùng được với backend loopback; cần máy chủ HTTPS (mục 2).
