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

## 2. Tài khoản thử cho hội đồng

**Chỉ bật khi cô hướng dẫn đã đồng ý** cho hội đồng đăng nhập bằng tài khoản sinh viên thật, **chỉ chạy trên máy của nhóm**,
và **xong buổi thì chạy `-Revoke`**.

```powershell
.\tools\Demo-Accounts.ps1 -Check                 # chỉ in số tổng, không in mật khẩu hay mã băm
$env:DEMO_MODE = 'on'                            # mặc định tắt; khi tắt, -Init từ chối chạy
.\tools\Demo-Accounts.ps1 -Init                  # gõ một mật khẩu chung ở ô ẩn (8–128 ký tự)
.\tools\Stop-Demo.ps1; .\tools\Start-Demo.ps1 -PhysicalDevice
# … sau buổi bảo vệ:
.\tools\Demo-Accounts.ps1 -Revoke                # khôi phục đăng nhập như trước buổi
Remove-Item Env:DEMO_MODE
.\tools\Stop-Demo.ps1; .\tools\Start-Demo.ps1 -PhysicalDevice
```

- Đây chỉ là tài khoản đăng nhập **của ứng dụng**. Mã băm BCrypt nằm trong `.local\backend.json`, tệp đã bị git bỏ qua.
  Script không đụng mật khẩu Moodle, Portal hay PostgreSQL.
- Mặc định mở `2212472` (sinh viên) và `ngaptt` (giảng viên). Muốn khác thì dùng `-Logins`. Chỉ nhận tài khoản của nhóm.
- Không có log nào ghi mật khẩu. Mật khẩu chỉ nằm trong tiến trình và trong một tệp tạm ngoài repo. Tệp tạm bị xóa ngay sau khi băm.

## 3. Bảo vệ dữ liệu khi trình chiếu

- Mặc định, giảng viên chỉ thấy **MSSV** của sinh viên trong khóa mình dạy. Họ tên, email và tên đăng nhập bị máy chủ lọc bỏ.
  Sinh viên không có MSSV hợp lệ thì hiện "Thiếu MSSV".
- Muốn che MSSV, giảng viên mở **Tài khoản › Chế độ trình chiếu**. Khi bật, máy chủ trả "SV 01", "SV 02"… và tìm theo MSSV bị tắt.
- Chưa có sự đồng ý của cô hướng dẫn thì khởi động bằng `-ForceAnonymize`. Khi đó máy chủ luôn ẩn danh, ứng dụng không tắt được.
- Không bấm **Gửi** trong hộp Nhắc riêng hay Nhắc cả nhóm khi demo: chỉ mở hộp soạn để xem nội dung rồi bấm Hủy.
- Xuất CSV vẫn bị khóa trên dữ liệu thật như trước.
- Ảnh chụp màn hình chỉ lưu trong `D:\DLU-LMS\RealData\screens\`, không đưa vào repo hay slide khi còn MSSV.

## 4. Thu hồi

1. `.\tools\Demo-Accounts.ps1 -Revoke`, rồi `-Check` để xem "Tài khoản thử: không mở".
2. `.\tools\Stop-Demo.ps1`.
3. Gỡ ứng dụng khỏi máy của người khác nếu đã cài.
