# Backup — Nexus Stella PETAPETA

Tài liệu công khai về project PETAPETA theo yêu cầu người dùng. **Repository GitHub là công khai:** nội dung trong thư mục này có thể được người khác đọc, sao chép và lưu lại trong lịch sử Git.

- [`Prompt History.md`](Prompt%20History.md): các yêu cầu đã khôi phục và các tin nhắn còn thấy. Phần đã mất nguyên văn được đánh dấu, không khẳng định là bản ghi đầy đủ.
- [`Logic va tinh nang.md`](Logic%20va%20tinh%20nang.md): logic, yêu cầu đang có hiệu lực và giới hạn đã biết.
- [`Kiem thu va han che.md`](Kiem%20thu%20va%20han%20che.md): kiểm thử, tình trạng, lỗi đã tìm và cách tái chạy test mô phỏng.
- [`Tests/`](Tests/): các bộ dựng mock test có thể chạy độc lập với Luau và Python; không thay thế thử trong Roblox.
- Mã nguồn chính nằm tại `../Petapeta.lua`; mã Demo nằm tại `../PetapetaDemo.lua`. Lịch sử phiên bản do Git quản lý.

**Quy tắc duy trì:** sau mỗi lần hoàn thành thay đổi project, cập nhật các tài liệu Backup và kiểm thử liên quan trước khi push. Không đưa token, mật khẩu, cookie, cấu hình Git chứa thông tin đăng nhập hoặc log thô có thể chứa thông tin nhạy cảm vào repo. Không đưa suy luận nội bộ của trợ lý; “logic của user” ở đây là yêu cầu, quy tắc và quyết định người dùng đã cung cấp. Không cam kết khôi phục những prompt đã mất.
