# Cách build và cài

1. Giải nén. Tạo một repository mới trên GitHub.
2. Tải toàn bộ file lên repository, giữ nguyên thư mục.
   Nếu thư mục .github không lên: chọn Add file > Create new file,
   đặt tên .github/workflows/build.yml rồi dán nội dung vào.
3. Vào tab Actions, chờ "Build IPA" chạy xong (dấu xanh).
4. Mở lần chạy đó, tải VNKeyboard-ipa về và giải nén để lấy VNKeyboard.ipa.
5. Cài bằng Sideloadly (giữ nguyên app extension).
6. Trên iPhone: tin cậy tài khoản, bật Chế độ nhà phát triển,
   rồi thêm bàn phím "Việt cổ điển" trong Cài đặt.

Nếu Actions báo lỗi đỏ, mở bước bị lỗi, sao chép các dòng có chữ "error:".
