# Logic người dùng và trạng thái PETAPETA

## Quy tắc dự án

- Roblox PETAPETA; UI/Notify `Nexus Stella ⭐️`; subtitle `By nhat0258 | v1.0.4`.
- `Petapeta.lua`: bản chính. `PetapetaDemo.lua`: bản thử nghiệm Chapter 2. Không ghi đè bản chính bằng Demo.
- Push repo `nguyennhlat2004/ATx-Project` nhánh `main`, commit message rỗng; loadstring dùng `main`, không dùng SHA. Không tự xóa file/historic commits theo phỏng đoán.
- Sau mỗi thay đổi, cập nhật `Backup/` với yêu cầu, lịch sử có thể khôi phục, logic, kiểm thử và hạn chế. Repo công khai; không đăng bí mật.
- Không báo thừa khi item vắng/chờ; lỗi kỹ thuật quan trọng cần báo. Không đổ lỗi Delta/executor nếu chưa có bằng chứng.

## Safe Level 2–3 — cơ chế mới nhất

- Người dùng yêu cầu xóa toàn bộ Auto Open Safe cũ: không còn UI xoay vòng, AutoSafe toggle, plan hay click log cũ. Theo yêu cầu mới, đã xóa Safe Spy và hook ghi remote.
- Nút `Open Safe (Hint Paper)` nằm trong cả `Teleport · Level 2` và `Teleport · Level 3`, không còn section `Open Safe` riêng. Hai nút dùng cùng cơ chế đọc các HintPaper dưới map. Mã `A`–`L` chuyển 1–12; người dùng đã xác nhận Hint `GGD` tương ứng `{7,7,4}`. Ngoài ra chấp nhận ba số 1–12 có phân cách hoặc ba chữ số 1–9.
- Mỗi lần nhấn gửi đúng một `ReplicatedStorage.RoomHandler.SafeLock:FireServer({v1,v2,v3}, safe)`, với Safe thuộc `Server.MapGenerated.Rooms.Room.Props.Safe`; nếu nhiều Safe phù hợp thì chọn Safe gần player nhất. Không yêu cầu mở UI, không gửi MemoTextColorUpdateEvent, không dùng VIM.
- Nếu không đọc được Hint Paper (bao gồm Katakana chưa có mapping được xác nhận), có nhiều Hint Paper cho kết quả khác nhau, không xác định được Safe hoặc thiếu RemoteEvent, không gửi và báo lý do. Không tự đoán ánh xạ Katakana.
- `FireServer` không lỗi chỉ chứng minh client đã gọi, **không chứng minh Safe đã mở trên server**. Người dùng kiểm tra trong game. Không còn Safe Spy; không suy đoán lỗi do Delta/executor.

## Farm Zeni — Demo

- Theo yêu cầu mới nhất, quét liên tục mọi `ProximityPrompt` trong `Rooms.Room`, `RoomA`, `Room1`... có `ActionText` là `Search`, ngoại trừ Chabudai (cái bàn) và mọi thứ bên trong bàn. Mở tất cả `tana1/2/3` đang `Search` kể cả trống. Không tự đổi tầng. Nhóm ưu tiên: Zeni → tana → Zabuton → các prompt Search khác; trong nhóm ưu tiên xa Enemy. Duy trì bay vào giữa tana và khôi phục collision Shelf.
- Trong Shelf `tana1/2/3`, dùng sự kiện/cache và quét lại descendants của từng ngăn để phát hiện Zeni bị sót khỏi index. Sau khi ngăn mở, đưa từng model Zeni (kể cả nhiều model cùng tên) thành job riêng, không nhân đôi job; luôn bỏ qua Chabudai và mọi nội dung của bàn, kể cả bàn từng được ghi là đã mở. Scan dự phòng cùng ngăn giới hạn tối đa khoảng 4 lần/giây; không thêm thời gian chờ cố định sau fire. Prompt tắt tạm thời không bị blacklist vĩnh viễn.
- Không tự chuyển job nếu chưa có tín hiệu xác nhận. Zeni trực tiếp `SpawnedItems`: chụp CFrame tất cả BasePart có tên `Meshes/coin`/`Meshes/coins` hoặc coin(s) dưới `Meshes` ngay trước fire đầu; chờ một coin đổi CFrame hoặc model biến mất. Không coi prompt disable là đủ, không blacklist model mãi mãi. CFrame đổi là tín hiệu client, không chứng minh server cộng tiền.
- Fire sau khi đến; chờ prompt đổi khỏi `Search`, tắt hoặc biến mất sau khi bắt đầu fire trước khi chuyển job. Nếu prompt bật và ActionText chưa đổi thì retry khoảng 0,2 giây. `Search` xuất hiện lại được coi là chưa mở, kể cả từng mở trước đó. Fire deferred và tối đa 16 lời gọi đồng thời cùng prompt để hạn chế task kẹt; giữ HoldDuration dùng chung đến khi các lời gọi kết thúc.
- Né Enemy ≤60 studs kể cả khi không có job, theo hướng X/Z lệch **30 studs**, chờ rồi quay lại; không bay Y +100. Bản cập nhật bên ngoài từng đặt nhầm khoảng né 120, đã đưa về 30 theo yêu cầu đã biết. Tiếp tục chờ đến khi mối đe dọa rời phạm vi an toàn; cơ chế chính xác “đi qua” chưa được user xác nhận rõ.

## Doll Level 4 — yêu cầu Auto Move mới

- Người dùng tự mở bảng, muốn bấm nút tự xếp 5 búp bê. Mô tả đưa ra các cơ chế *có thể* dùng (click/GUI, ClickDetector, RemoteEvent, hoán đổi/rotate, ví dụ thứ tự); đây chưa phải log chứng minh game thực dùng cơ chế hay thứ tự đó. Chưa tự động đổi Doll, không đoán remote hoặc click.
- Trong `Teleport · Level 4`, nút `Doll: lưu trạng thái trước khi đổi` chụp cây `DollHouseGimic` và `PlayerGui.GameUI` khi người dùng đã mở bảng. Người dùng tự đổi 2 Doll, rồi nhấn `Doll: sao chép log sau khi đổi`; log JSON chứa snapshot trước/sau, in console và copy clipboard nếu có. Không hook/capture remote, loại các nhánh tên Safe và Chat; log GameUI vẫn có thể chứa thông tin người chơi, nên người dùng kiểm tra trước khi chia sẻ. Không upload tự động.
- Cần log snapshot và, nếu chưa xác định được tín hiệu, log RemoteEvent chính xác hoặc cây UI/ảnh trước sau cùng thứ tự gợi ý thật. Sau khi có bằng chứng mới implement sắp xếp và xác nhận từng bước.

## Level 7–8 — Demo

- Level 7 Notify đọc Eto/EtoNum ở Server và Mirror Rooms. Onsen: `Server.MapGenerated.Rooms.Onsen.Mirrors.Mirror1.EtoNum.EtoNum.ImageLabel` và các Mirror số khác. Asset `71788217602282` đã xem thumbnail Roblox: hình số **2**, không phải hình con vật. Ghép con vật chỉ từ `Eto` cùng mirror (bao gồm đường dẫn tương ứng ở Mirror client), hỗ trợ tên/Text/Value; nếu không đọc được con thì báo chưa rõ, không tự đoán. Ảnh bị crop hoặc ID ánh xạ mâu thuẫn không tự kết luận. Các số/con báo kèm `?` vẫn là ứng viên; không tự nhập Zodiac. Nút `Sao chép log Notify + Zodiac` sao chép tối đa 100 Notify gần nhất cùng dữ liệu cây Onsen/Mirror ra clipboard, đồng thời in console; không tự upload. Eto2 chưa đọc được con vật nếu tên/Value/texture chưa có mapping; cần log thực tế để tiếp tục sửa.
- Theo thứ tự user cung cấp, mã con vật là 1 Chuột, 2 Bò, 3 Hổ, 4 Thỏ, 5 Rồng, 6 Rắn, 7 Ngựa, 8 Cừu, 9 Khỉ, 10 Gà, 11 Chó, 12 Lợn. `Mã DialShelf (3 số)` cho phép nhập tay, ví dụ `1,2,3` hoặc `10,11,12`; nút `Open DialShelf (mã nhập)` gửi một lần `Stage7EtoDialEvent:FireServer({n1,n2,n3}, KinkoRoom.DialShelf)` nếu mã và target hợp lệ. Không tự gửi từ các dự đoán chưa xác thực; FireServer thành công không chứng minh server mở hộp.
- Level 8 ESP hộp phân tán và hộp gần Kid nhất trong `TsuzuraRoom`, kể cả RoomA/B/...; khoảng cách chỉ là dự đoán. Khi bật ESP dự đoán hoặc Auto, lấy mẫu khoảng 0,1 giây và nhớ hộp gần nhất riêng cho từng Kid; model Kid biến mất không xóa kết quả, cả khi Kid khác vẫn còn. Nếu cùng Kid còn sống di chuyển thì cập nhật dự đoán riêng; model Box biến mất hoặc map đổi thì bỏ dữ liệu liên quan. Nút `Xóa hộp Kid đã lưu` xóa dự đoán cũ; nếu Kid đang hiện sẽ dự đoán lại. Có thể giữ dự đoán cũ sau khi Kid mới xuất hiện, nên xóa khi bắt đầu lượt mới nếu cần. Nếu Kid đã biến mất trước khi bật tính năng/quan sát được, không thể khôi phục.
- Auto Beta Level 8 sử dụng cả hộp đã lưu, chọn hộp có đúng một ProximityPrompt khả dụng thuộc hộp/Tsuzura, dừng khi Farm/Rope hoạt động, thử tối đa 3 lần mỗi prompt trong cùng đợt dự đoán; không tự đoán remote. Cần kiểm tra game thực tế. Không tự giải toàn bộ bát/mảnh/cơ quan Level 8.
- Cấu trúc đã cung cấp: `TsuzuraRoom.Kids`, `TsuzuraRoom.Tsuzura.Box`, `TsuzuraRoom.BoxUnit`, `TsuzuraRoomA.Tsuzura`, `TsuzuraRoomB.Tsuzura`.

## Level 9 có trong bản GitHub được cập nhật bên ngoài

- ESP/TP: `StepLadder`, `Zataku`, `Oke`, `Key_UnderFloor`, `Rope2`, `Shovel`, `Key_Shelf`, `Toolbox`.
- Auto Break Door gửi `PlayerStage9GimmickEvent` với `JailCellHit` và đối tượng `JailCell.Gaol.GaolDoor` mỗi 0,2 giây khi bật; có thể báo chờ khi thiếu đối tượng. Đây là mô tả code đang có, không chứng minh đã hoạt động trên server và không khẳng định đó là yêu cầu nguyên văn người dùng.
- Một số toggle bao gồm Level 8 Auto, Level 9 và Auto Safe được đưa vào config trong bản cập nhật ngoài. Các hành vi đó chưa kiểm thử game thực.

## Tính năng chung

- UI: `Chapter 1`, `Chapter 2`, Player ESP tím, Night Vision; ESP multi. Instant Interaction 100 studs; HoldDuration owner phối hợp giữa Aura/Farm/Instant.
- Auto Open Rope đọc TV N/W, lọc `123456`, đợi 2 giây/TV, thử mã cũ/mới, xác nhận cửa; không auto nhặt Rope, không phá cửa DialShelf. Có thể lọc nhầm mã thật `123456`.
- TP Doll thử tất cả Doll; ESP một nhóm Doll. Key trước Ofuda Box trong Collect Aura. Level 6 TP Stage2 Y+8. TP item X/Z Y38, Ritual Sheet Y42.5, Doll Room lệch Y−8; bay nhanh, đáp mượt, triệt vận tốc.
- TP Mop/Painting Hint Paper/DialShelf/Toilet, ESP/Notify ClientEnemy Stage6. Zodiac không tự đoán; DialShelf nhận mã nhập tay. Auto Paper chưa đáng tin, cần log trước/sau đổi vị trí hai Doll màu khác nhau.

## Các điểm chưa thể xác nhận

Không có Roblox trong môi trường kiểm thử. Compile và mock không chứng minh executor, tương tác UI, tốc độ Farm, mapping ảnh Onsen hay server trong game thực hoạt động. Không nhận token hay mật khẩu vào repo. Xem Prompt History để biết điều nào là yêu cầu gốc và điều nào là khôi phục theo tóm tắt.
