# Kiểm thử và giới hạn

## Safe trong TP và chẩn đoán Doll — cập nhật mới nhất

- SafeLock đã chuyển vào cả TP Level 2/3, bỏ section riêng; mock nhấn hai nút kiểm tra vẫn gửi `{7,7,4}` và Safe đúng hai arg, không phá logic cũ. Vẫn không xác nhận server mở chỉ từ FireServer.
- Doll Level 4: user đưa mô tả cơ chế giả định, chưa có tên remote, arg, trạng thái UI và hint đã được xác minh. Do đó chưa làm Auto Move và không coi thứ tự ví dụ là đáp án cố định. Đã thêm nút snapshot trước/sau để tìm cách sắp xếp; không hook remote, không đổi Doll, không đưa log tự động ra ngoài.
- `test_doll_snapshots_builder.py` mô phỏng thay đổi CFrame, Position, attributes trước/sau, clipboard, fallback console, nhánh Safe/Chat bị loại, không gọi prompt/remote. Chưa thử Roblox; snapshot có thể không cho biết RemoteEvent hoặc UI ẩn.

## DialShelf, clipboard và xóa Safe Spy — cập nhật mới nhất

- Người dùng cho `Stage7EtoDialEvent` hai đối số: bảng 3 số và `Rooms.KinkoRoom.DialShelf`, cùng thứ tự 1–12 từ Chuột đến Lợn. Thêm nhập mã thủ công và nút gửi một lần; kiểm tra từng số 1–12, đúng remote, target duy nhất, lỗi fire. Không tự gửi mã dự đoán. Chưa kiểm tra server/game.
- `test_level7_dial_clipboard_builder.py` mô phỏng đúng 2 arg, 1 fire/click, số 10–12, dữ liệu sai, target trùng, thiếu remote, lỗi fire; xác nhận clipboard JSON có Notify, hints, asset, MeshId và attributes, xử lý thiếu/lỗi clipboard. `test_safe_current_builder.py` tiếp tục kiểm tra SafeLock sau khi xóa Spy.
- Asset `71788217602282` chỉ xác nhận chữ số 2; không suy ra con vật. Chưa thể coi lỗi Eto2 đã được sửa, cần log mới từ đúng lượt game để xác định cách game biểu diễn con vật.

## Farm quét Search và mở mọi tana — cập nhật mới nhất

- Người dùng yêu cầu quét prompt `Search` trong Room và mở mọi tana kể cả trống, sau đó yêu cầu loại Chabudai (cái bàn) vì không có Zeni. Bỏ qua bàn và mọi thứ bên trong bàn, kể cả khi có prompt Search hoặc được ghi là đã mở. Danh sách prompt được cập nhật định kỳ khoảng 0,25 giây, còn `ActionText` được đọc trực tiếp mỗi lượt lập kế hoạch. Nếu Search xuất hiện lại thì xem lại là chưa mở.
- Sau khi đến nơi mới fire; không còn yêu cầu tana chứa Zeni. Prompt chung được xếp sau Zeni/tana/Zabuton; tránh xếp trùng prompt và không chọn đồ trong ngăn/container bao ngoài còn đóng. Chờ `ActionText` đổi, prompt tắt hoặc mất sau khi fire; retry khoảng 0,2 giây nếu vẫn Search. Không thể đảm bảo tín hiệu client nghĩa là server đã mở.
- Test `test_farm_search_all_builder.py`: Search đa dạng trong Room, ngăn trống, ngăn mở/đóng lại, prompt mới, prompt tắt, bỏ qua prompt/Zeni/tana nằm trong Chabudai kể cả khi bàn được đánh dấu đã mở, không chọn qua ngăn đóng. `test_farm_search_fire_builder.py`: đến tâm ngăn trống rồi fire, xác nhận chỉ sau khi bắt đầu fire, retry. Các bài là mock, chưa chạy trong game.
- Kiểm tra mã: chỉ còn một nút `Open Safe (Hint Paper)`, không còn AutoSafe UI/VIM. Sau yêu cầu mới, Safe Spy và hook log remote cũng đã bị xóa.

## SafeLock theo Hint Paper — cập nhật mới nhất

- Đã thay Auto Safe xoay UI cũ bằng nút gửi một lần `RoomHandler.SafeLock` với hai tham số: bảng 3 số và instance `Room.Props.Safe`. User xác nhận `GGD` ứng với `{7,7,4}`. Bản mới không còn UI xoay vòng, AutoSafe toggle hay VIM.
- Mock `test_safe_current_builder.py`: `GGD` ra `{7,7,4}`, đúng đối tượng Safe, đúng hai tham số và một fire/click; nhiều giấy giống nhau, giấy khác mã (không fire), ba số 10–12, Hint không hợp lệ/Katakana (không đoán), sai/thiếu remote/Safe, Safe gần nhất và lỗi FireServer.
- Test chỉ mô phỏng. Chưa kiểm tra game/server thực và không xác nhận mở thành công. Chữ Nhật trong log cũ chưa có mapping được xác minh; khi gặp sẽ không gửi. Các mục kiểm thử Safe UI cũ bên dưới chỉ mang tính lịch sử, không còn áp dụng cho Auto Safe hiện tại.

## Level 7 Zodiac và Level 8 Kid — cập nhật tiếp theo

- Ảnh user cho thấy `Onsen Mirror2 ... 71788217602282`. Đã tra thumbnail công khai từ Roblox Thumbnails API và xem trực tiếp: asset là chữ số 2 trong vòng tròn. Điều này chỉ xác định số, **không xác định con vật**. Code xử lý tài nguyên nguyên ảnh đã biết và Eto cùng đường dẫn; chưa có asset mapping đủ cho mọi trường hợp. Nút mới copy các Notify gần nhất và cây Onsen/Mirror kèm thuộc tính liên quan vào clipboard, đồng thời in console; không tự upload log. Eto2 vẫn chưa đọc được con vật nếu thiếu thông tin tương ứng trong tree, cần người dùng gửi log.
- Level 8 nhớ dự đoán theo từng Kid ngay sau khi model biến mất; không để một Kid khác xóa dữ liệu của Kid đã mất. Có nút xóa dự đoán cũ, reset khi map đổi/box biến mất. ESP và Auto dùng chung danh sách; cập nhật mẫu 0,1 giây khi bật tính năng, có thể bỏ lỡ Kid tồn tại ngắn hơn khoảng lấy mẫu hoặc khi tính năng tắt.
- Mock mới `test_level7_onsen_builder.py`: asset số 2, không tự bịa tên con, Eto lồng/Value/Text, tương ứng server/client, ảnh crop, ID mâu thuẫn và client-only. `test_level8_kid_memory_builder.py`: nhiều Kid, biến mất, Kid khác còn, Kid di chuyển/trở lại, box mất, map đổi, nút reset và Auto dùng box đã lưu.
- Mới compile/mock, chưa test Roblox; giá trị số và con hiển thị vẫn cần đối chiếu trong game. Tên con mã hóa trong texture không có tham chiếu vẫn chưa giải được.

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
- Mock khởi tạo toàn Demo và các toggle hiện có; mock SafeLock đọc Hint Paper và gửi đúng tham số; mock Enemy API với khoảng cách/tốc độ; mock Farm pending khi chưa xác nhận, lỗi và thành công.
- Các bộ mock cũ được chạy trên phiên bản trước cập nhật ngoài, **không áp dụng như bằng chứng cho bản mới**. Phạm vi suite bản mới còn hạn chế; chưa xác nhận toàn bộ Farm, Level 8/9, Safe thực tế trong Roblox.
- Không có Roblox/executor/server trong môi trường này. Khi còn lỗi game, cần ảnh/console/log để phân biệt.

## Chạy lại suite

Cần Python 3 và Luau CLI. Từ thư mục gốc repo:

```sh
LUAU_BIN=/path/to/luau LUAU_COMPILE=/path/to/luau-compile python3 Backup/Tests/run_tests.py
```

`LUAU_COMPILE` là tùy chọn; nếu có, suite còn compile `-O0`/`-O1`. Nếu đã có `luau` trong PATH, có thể bỏ `LUAU_BIN`. Bộ dựng lấy mã từ file Demo hiện tại và ghi file sinh tạm vào một thư mục hệ thống, không upload output của máy.
