# Hướng dẫn demo an toàn

## 1. Khởi động (máy của nhóm)

```powershell
cd D:\DLU-LMS-Group
.\tools\Use-LocalPostgres.ps1 -Action Status      # cụm 127.0.0.1:55432 phải đang chạy
.\tools\Start-Demo.ps1 -PhysicalDevice            # điện thoại cắm USB; bỏ -PhysicalDevice để dùng máy ảo
.\tools\Start-Demo.ps1 -PhysicalDevice -ForceAnonymize   # trình chiếu khi CHƯA có sự đồng ý của cô hướng dẫn
.\tools\Stop-Demo.ps1                             # khi xong
```

- APK bản gọn: `D:\DLU-LMS\Artifacts\real\dlu-lms-group-real-debug.apk`, SHA-256 ghi trong `SHA256.txt` cùng thư mục.
- Build lại bản gọn (mặc định):
  `flutter build apk --debug --dart-define=LOCAL_DEVELOPMENT=true --dart-define=API_BASE_URL=http://127.0.0.1:8081/api/v1`.
  Bản đầy đủ: thêm `--dart-define=APP_MODE=day_du`.
- Người demo tự gõ mật khẩu trên điện thoại. Không đọc mật khẩu lên, không để mật khẩu trong tệp trình chiếu.

## 1b. Máy ảo và tài khoản đang dùng (14/11, đã kiểm chứng)

```powershell
cd D:\DLU-LMS-Group
.\tools\Start-Demo.ps1 -Database real          # PostgreSQL + máy chủ + máy ảo DLU_LMS_Pixel + cài APK nếu khác SHA-256
$env:DLU_TEST_PASSWORD = Read-Host 'Mật khẩu thử'   # chỉ trong cửa sổ này; không ghi vào tệp
.\tools\Run-E2E.ps1 -RunLabel kiem-tra          # tùy chọn: 7 tình huống qua giao diện thật (≈3 phút), bằng chứng ở RealData\e2e
.\tools\Stop-Demo.ps1 -KeepPostgres             # khi xong (giữ PostgreSQL)
```

- Đăng nhập hiện dùng khối `AUTH_REAL` trong `.local\backend.json` (BCrypt, git bỏ qua): 4 tài khoản của kịch bản (3 sinh viên
  bằng MSSV, 1 giảng viên bằng tên đăng nhập LMS), đã xác minh có trong `lms_mobile_group_real`, không bị xóa hay khóa, đúng vai trò.
  Mật khẩu thử do owner chỉ định; đặt lại bằng `tools\Set-DemoPasswords.ps1 -Database real -Logins ... -PasswordFile <tệp tạm ngoài repo>`.
- Màn giảng viên: bật **Tài khoản › Chế độ trình chiếu** trước khi chiếu hoặc chụp ảnh.
- Nếu ảnh chụp màn hình giống hệt nhau (màn máy ảo không vẽ lại, gặp 14/11): `Stop-Demo.ps1 -KeepPostgres` rồi chạy lại Start-Demo.
  Không dùng `-gpu swiftshader_indirect` (Flutter không vẽ được).
- Phương án dự phòng: `-Database real` là mặc định. `-Database real_v2` chỉ dùng sau khi owner tạo v2 trên cụm chính và
  `.\tools\Test-RealV2.ps1` báo 19/19 học kỳ khớp.
- Các script quản trị (`Apply-UserAccounts`, `Import-RealDataV2`, `Apply-RealViews`) đọc PGPASSFILE, `%APPDATA%\postgresql\pgpass.conf`
  hoặc PGPASSWORD có sẵn; không có thì hỏi ở ô ẩn (cửa sổ thường) hoặc báo `PG_ADMIN_CREDENTIAL_MISSING` (chạy tự động).

## 2. Tài khoản thử cho hội đồng (cập nhật 14/11)

**Chỉ bật khi cô hướng dẫn đã đồng ý** cho hội đồng đăng nhập bằng tài khoản thật trong dữ liệu, **chỉ trên máy của nhóm**,
và **xong buổi thì chạy `-Revoke`**.

- Sinh viên đăng nhập bằng **MSSV** (`lms."user".idnumber`), giảng viên bằng **tên đăng nhập LMS**. Một mật khẩu chung do owner đặt.
- Chỉ người dùng có trong dữ liệu, **không bị xóa, không bị khóa**; máy chủ kiểm lại điều này ở mỗi lần đăng nhập.
  Trên bản sao dữ liệu (14/11) có 2.930 người dùng hợp lệ: 2.906 sinh viên, 24 giảng viên. Muốn ít hơn thì dùng `-Logins`.
- Bảng `app.user_accounts` (vùng `app`, không phải `lms`): `user_id`, `login`, `password_hash` (BCrypt), `role`.
- Máy chủ chỉ đọc bảng này khi `DEMO_MODE` bật. Tắt thì đăng nhập như cũ (`.local\backend.json`).
- Khi bật, màn đăng nhập ghi **"Chế độ thử nghiệm cho hội đồng"**.
- Bảo vệ giữ nguyên: khóa tạm 15 phút sau 5 lần sai; JSON Web Token 1 giờ; 403 khi xem dữ liệu người khác;
  giảng viên chỉ thấy lớp mình dạy; không ghi mật khẩu hay mã đăng nhập ra log.

### Bật (owner, khi cô hướng dẫn đồng ý)

```powershell
cd D:\DLU-LMS-Group
.\tools\Apply-UserAccounts.ps1                       # MỘT lần: tạo bảng app.user_accounts (gõ mật khẩu postgres ở ô ẩn)
.\tools\Test-Backend.ps1 -Package                     # JAR backend mới (có DemoAccountsCli)
$env:DEMO_MODE = 'on'                                 # mặc định tắt; khi tắt, -Init từ chối chạy
$env:DLU_TEST_PASSWORD = Read-Host 'Mật khẩu thử'     # 8–128 ký tự, có chữ và số; không dùng mật khẩu thật
.\tools\Demo-Accounts.ps1 -Init                       # khoảng 2–3 phút (BCrypt từng dòng); chỉ in số tổng
.\tools\Demo-Accounts.ps1 -Check                      # "Tài khoản thử trong app.user_accounts: N (…); còn đăng nhập được: N."
.\tools\Stop-Demo.ps1; .\tools\Start-Demo.ps1 -PhysicalDevice   # chạy trong CÙNG cửa sổ có DEMO_MODE=on
```

Chỉ mở cho vài tài khoản: `.\tools\Demo-Accounts.ps1 -Init -Logins 2212472,ngaptt`.

### Thu hồi (ngay sau buổi)

```powershell
.\tools\Demo-Accounts.ps1 -Revoke                     # xóa toàn bộ dòng trong app.user_accounts
.\tools\Demo-Accounts.ps1 -Check                      # phải là 0
Remove-Item Env:DEMO_MODE, Env:DLU_TEST_PASSWORD
.\tools\Stop-Demo.ps1; .\tools\Start-Demo.ps1 -PhysicalDevice   # màn đăng nhập không còn dòng "Chế độ thử nghiệm…"
```

## 3. Bảo vệ dữ liệu khi trình chiếu

- Mặc định, giảng viên chỉ thấy **MSSV** của sinh viên trong khóa mình dạy. Họ tên, email và tên đăng nhập bị máy chủ lọc bỏ.
  Sinh viên không có MSSV hợp lệ thì hiện "Thiếu MSSV".
- Muốn che MSSV, giảng viên mở **Tài khoản › Chế độ trình chiếu**. Khi bật, máy chủ trả "SV 01", "SV 02"… và tìm theo MSSV bị tắt.
- Chưa có sự đồng ý của cô hướng dẫn thì khởi động bằng `-ForceAnonymize`. Khi đó máy chủ luôn ẩn danh, ứng dụng không tắt được.
- Không bấm **Gửi** trong hộp Nhắc riêng hay Nhắc cả nhóm khi demo: chỉ mở hộp soạn để xem nội dung rồi bấm Hủy.
- Xuất CSV vẫn bị khóa trên dữ liệu thật như trước.
- Ảnh chụp màn hình chỉ lưu trong `D:\DLU-LMS\RealData\screens\`, không đưa vào repo hay slide khi còn MSSV.

## 4. Thu hồi

1. `.\tools\Demo-Accounts.ps1 -Revoke`, rồi `-Check` để thấy 0 tài khoản thử; `Remove-Item Env:DEMO_MODE, Env:DLU_TEST_PASSWORD`.
2. `.\tools\Stop-Demo.ps1`.
3. Gỡ ứng dụng khỏi máy của người khác nếu đã cài.
