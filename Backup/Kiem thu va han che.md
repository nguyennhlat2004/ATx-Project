# Kiểm thử và giới hạn

## Farm tana — cập nhật tiếp theo

- Một nguyên nhân khả dĩ của bỏ sót là cache `farmMapZeni`/`farmDrawerZeni` không đầy đủ khi item được stream/reparent hoặc event bị bỏ lỡ; không khẳng định đây là nguyên nhân duy nhất trong game.
- Đã thêm quét/reconcile Zeni trực tiếp trong từng `tana`, kể cả khi chưa có cache; sau mở, hàng đợi xét từng Zeni, loại trùng và bỏ qua Chabudai. Không bỏ vĩnh viễn item có prompt đang tắt. Quét fallback mỗi ngăn tối đa một lần/0,25 giây; không làm chậm fire bằng delay cố định.
- Mock mới `test_tana_multi_zeni_builder.py`: cache trống/thiếu owner, hai Zeni trùng tên, mở ngăn, nhặt một còn một, item xuất hiện muộn, prompt disable rồi enable, loại Chabudai, không nhân đôi job.
- Không có Roblox nên chưa xác minh trong game hoặc chứng minh server đã cộng Zeni.

## Lỗi được sửa trong lần cập nhật này

- Bản Demo được cập nhật từ bên ngoài trên GitHub có thể compile với Luau 0.748 `-O1` nhưng lỗi **“Out of local registers … exceeded limit 200” ở `-O0`**. Đã tách các khối Safe, Farm, config, logo và helper Enemy vào scope/hàm riêng mà vẫn giữ các tính năng trong bản mới. Sau khi sửa, compile `-O0` và `-O1` thành công, kể cả Luau 0.700 `-O0`.
- `safeInputVisual` bỏ qua mọi `GuiButton`, kể cả `ImageButton`/`TextButton` làm mặt vòng, và chưa theo dõi màu/độ trong/visible. Nó có thể hiểu nhầm nhấn thất bại và thử thêm phương pháp khác. Đã quan sát cả loại mặt này và thuộc tính liên quan, loại subtree Left/Right; hoạt ảnh khác vẫn có thể gây sai.
- Bản cập nhật ngoài đặt `FARM_EVADE_DISTANCE = 120` trái với yêu cầu né 30 studs; đã trả về 30, có kiểm tra hằng số và logic API Enemy. Chưa kiểm thử né trong game.
- Farm worker và mở tủ trước đó xóa job đang chờ ngay cả khi hàm xác nhận trả về false hoặc lỗi; đã sửa để chỉ xóa sau khi được xác nhận, giữ pending khi chưa xác nhận/lỗi (thay map vẫn đặt lại). Đã bổ sung mock kiểm tra trường hợp false, lỗi và thành công.
- Bản cập nhật ngoài có dùng VirtualInputManager, trái yêu cầu gần nhất “trừ VIM”; đã loại riêng fallback VIM, giữ các cách bấm UI còn lại.

Các lỗi trên được xác định từ code và compile/mock. Không có ảnh hay log lỗi hiện tại của user, nên không khẳng định mọi lỗi thực tế đã được sửa.

## Kiểm thử hiện tại

- Luau 0.748 compile Demo `-O0`, `-O1` và Luau 0.700 `-O0`.
- Mock khởi tạo toàn Demo và các toggle hiện có; mock Safe hiện tại (nút hiển thị ImageButton, thay màu, loại animation nút, fallback không VIM); mock Enemy API với khoảng cách/tốc độ; mock Farm pending khi chưa xác nhận, lỗi và thành công.
- Các bộ mock cũ được chạy trên phiên bản trước cập nhật ngoài, **không áp dụng như bằng chứng cho bản mới**. Phạm vi suite bản mới còn hạn chế; chưa xác nhận toàn bộ Farm, Level 8/9, Safe thực tế trong Roblox.
- Không có Roblox/executor/server trong môi trường này. Khi còn lỗi game, cần ảnh/console/log để phân biệt.

## Chạy lại suite

Cần Python 3 và Luau CLI. Từ thư mục gốc repo:

```sh
LUAU_BIN=/path/to/luau LUAU_COMPILE=/path/to/luau-compile python3 Backup/Tests/run_tests.py
```

`LUAU_COMPILE` là tùy chọn; nếu có, suite còn compile `-O0`/`-O1`. Nếu đã có `luau` trong PATH, có thể bỏ `LUAU_BIN`. Bộ dựng lấy mã từ file Demo hiện tại và ghi file sinh tạm vào một thư mục hệ thống, không upload output của máy.
