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

## 1b. Máy ảo và tài khoản đang dùng (14/11 chiều, đã kiểm chứng)

```powershell
cd D:\DLU-LMS-Group
$env:DEMO_MODE = 'on'                          # tài khoản thử cho mọi người dùng hợp lệ (tệp local); tắt thì chỉ AUTH_REAL
.\tools\Start-Demo.ps1 -Database real          # PostgreSQL + máy chủ + máy ảo DLU_LMS_Pixel + cài APK nếu khác SHA-256
$env:DLU_TEST_PASSWORD = Read-Host 'Mật khẩu thử'   # chỉ trong cửa sổ này; không ghi vào tệp
.\tools\Run-E2E.ps1 -RunLabel kiem-tra -Screens # 7 tình huống qua giao diện thật (≈4 phút); bằng chứng ở RealData\e2e\kiem-tra
.\tools\Stop-Demo.ps1 -KeepPostgres             # khi xong (giữ PostgreSQL)
```

- **Hai nơi tài khoản**, cùng mật khẩu thử của owner, đều BCrypt, đều ngoài Git:
  - `AUTH_REAL` trong `.local\backend.json`: 4 tài khoản của kịch bản (SV-A, SV-B, SV-C bằng MSSV; GV-A bằng tên đăng nhập LMS),
    dùng được cả khi `DEMO_MODE` tắt.
  - `.local\demo-accounts-lms_mobile_group_real.json` (chỉ khi `DEMO_MODE` bật): **2.930 người dùng hợp lệ** của dữ liệu
    (2.906 sinh viên có MSSV 7 chữ số duy nhất và đang ghi danh; 24 giảng viên đang dạy). Mỗi lần đăng nhập máy chủ kiểm lại trong
    DB: còn tồn tại, không bị xóa/khóa, mã vẫn là MSSV/username của người đó, vẫn đúng vai trò. Không có trong tệp: 52 sinh viên
    không có MSSV hợp lệ, 14 người không có vai trò sinh viên/giảng viên.
- Kiểm tra / tạo bổ sung / thu hồi tệp: `.\tools\Demo-Accounts.ps1 -Check | -Init | -Revoke` (tự chọn tệp khi chưa có bảng
  `app.user_accounts`; `-Store File|Table` để chọn rõ). `-Init` cần `DEMO_MODE=on`, `DLU_TEST_PASSWORD` và
  `DEMO_PASSWORD_POLICY=local-test` cho mật khẩu chỉ có số; chạy lại chỉ thêm người thiếu, giữ hash đã đúng.
- Kiểm chứng đăng nhập mọi tài khoản qua API: `.\tools\Verify-DemoAccounts.ps1` (14/11: 2.930/2.930).
- Màn đăng nhập không ghi gì về chế độ thử (17/11, owner bỏ băng "Chế độ thử nghiệm cho hội đồng"), kể cả khi `DEMO_MODE` bật.
- Màn giảng viên: bật **Tài khoản › Chế độ trình chiếu** trước khi chiếu hoặc chụp ảnh.
- Nếu ảnh chụp giống hệt nhau hoặc trắng (màn máy ảo không vẽ, gặp 14/11; runner báo `SCREENSHOT_STALE`/`SCREENSHOT_BLANK`):
  `Stop-Demo.ps1 -KeepPostgres` rồi chạy lại Start-Demo. Không dùng `-gpu swiftshader_indirect` (Flutter không vẽ được).
- Phương án dự phòng: `-Database real` là mặc định. `-Database real_v2` chỉ sau khi v2 có trên cụm chính và `Test-RealV2.ps1` đạt.

### Gỡ blocker quyền quản trị PostgreSQL (v2 và bảng `app.user_accounts`)

BLOCKED: thiếu credential quản trị PostgreSQL cho thao tác tạo `lms_mobile_group_real_v2` và bảng `app.user_accounts` trên cụm
55432. Bước tối thiểu của owner, một lần, trong cửa sổ PowerShell thường (không gửi mật khẩu qua chat):

```powershell
.\tools\Set-PgAdminCredential.ps1                     # gõ mật khẩu postgres vào ô ẩn -> %APPDATA%\postgresql\pgpass.conf (chỉ user hiện tại)
```

Sau đó agent (hoặc owner) chạy `.\tools\Complete-AdminSteps.ps1 -NonInteractive`: tạo v2 nếu chưa có (không DROP/-Recreate),
`Test-RealV2.ps1` (19/19), migration `app.user_accounts`, `Demo-Accounts -Check -Store Table`. Gỡ credential: xóa dòng tương ứng
trong `%APPDATA%\postgresql\pgpass.conf`.

## 2. Thu hồi tài khoản thử (sau buổi bảo vệ)

```powershell
.\tools\Demo-Accounts.ps1 -Revoke                     # xóa tệp tài khoản thử (hoặc mọi dòng app.user_accounts với -Store Table)
.\tools\Demo-Accounts.ps1 -Check                      # phải là 0 đã cấu hình
Remove-Item Env:DEMO_MODE, Env:DLU_TEST_PASSWORD, Env:DEMO_PASSWORD_POLICY -ErrorAction SilentlyContinue
.\tools\Stop-Demo.ps1; .\tools\Start-Demo.ps1         # màn đăng nhập không còn dòng "Chế độ thử nghiệm…"
```

Bảo vệ giữ nguyên ở mọi chế độ: khóa tạm 15 phút sau 5 lần sai; JSON Web Token 1 giờ; 403 khi xem dữ liệu người khác; giảng viên
chỉ thấy lớp mình dạy; không ghi mật khẩu hay mã đăng nhập ra log.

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
