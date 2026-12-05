# Bã Mía Hub v2 — API Auto Hit (Enemy / Player / Both)

Refactor từ script đơn file sang kiến trúc **API-driven**:
- **UI** chỉ gửi request `StartHit` (kèm đối tượng `Enemy` / `Player` / `Both`) và `StopHit`.
- **API** điều phối, kiểm tra tham số, trả kết quả và phát sự kiện trạng thái.
- **AttackEngine** chạy vòng lặp đánh.
- **TargetService** quét `workspace.Enemies` và `workspace.Characters` (tự loại trừ `LocalPlayer`, ví dụ `workspace.Characters.TkGqyO16752`).
- **TokenService** bắt/làm mới token 8 ký tự hex, tự gỡ hook khi tắt Hub.

## Loadstring chính (có UI sẵn)

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/BaiMiaHub.lua"))()
```

## Chỉ dùng API (tự làm UI riêng)

```lua
getgenv().BaiMiaConfig = {
    AutoShowUI = false,      -- tắt UI mặc định
    DefaultTarget = "Both",  -- "Enemy" | "Player" | "Both"
    Range = 25,              -- tầm Enemy
    PlayerRange = 30,        -- tầm Player
}

local API = loadstring(game:HttpGet("https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/BaiMiaHub.lua"))()

-- Bật đánh: Enemy / Player / Both
API:Request("StartHit", { Target = "Enemy" })
API:Request("StartHit", { Target = "Player" })
API:Request("StartHit", { Target = "Both" })

-- Tắt đánh
API:Request("StopHit")
```

Hoặc gọi nhanh bằng shortcut:

```lua
local API = getgenv().BaiMiaAPI

API:StartHit("Both")                       -- đánh cả Enemy lẫn Player (trừ bản thân)
API:StartHit("Player", { PlayerRange = 40, IgnoreSameTeam = true })
API:StopHit()
```

Hoặc gửi request bất đồng bộ qua `BindableEvent` (UI không cần giữ reference hàm):

```lua
local API = getgenv().BaiMiaAPI

API.ResponseEvent.Event:Connect(function(res)
    print(res.action, res.ok, res.message)
end)

API.StateChanged.Event:Connect(function(state)
    print("Running:", state.Running, "| Target:", state.Target, "| Token:", state.TokenReady)
end)

API.RequestEvent:Fire("StartHit", { Target = "Both" })
API.RequestEvent:Fire("StopHit")
```

File ví dụ UI riêng hoàn chỉnh: [`API_Example.lua`](./API_Example.lua)

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/BaiMiaHub/API_Example.lua"))()
```

## Danh sách Request

| Action | Payload | Mô tả |
| --- | --- | --- |
| `StartHit` | `"Enemy"` / `"Player"` / `"Both"` hoặc `{ Target = "Both", Range = 25, PlayerRange = 30 }` | Bật Auto Hit (có thể kèm override config) |
| `StopHit` | Không cần | Tắt Auto Hit, giữ nguyên Hub để bật lại |
| `SetTarget` | `"Enemy"` / `"Player"` / `"Both"` | Đổi đối tượng kể cả khi đang chạy |
| `GetStatus` | Không cần | Lấy trạng thái: `Running`, `Target`, `TokenReady`, `NearbyTargets`, `Stats` |
| `SetConfig` | `{ Range = 30, IgnoreSameTeam = true, ... }` | Cập nhật cấu hình có kiểm tra kiểu & giới hạn |
| `RefreshToken` | Không cần | Chủ động quét/làm mới token |
| `Destroy` | Không cần | Tắt vòng lặp, xóa UI, disconnect và khôi phục metatable |

Mọi `API:Request(...)` đều trả về:

```lua
{
    ok = true,             -- boolean
    action = "StartHit",   -- tên action đã chuẩn hóa
    message = "...",       -- thông báo
    state = { ... },       -- snapshot trạng thái hiện tại
}
```

## Cấu hình (`getgenv().BaiMiaConfig` hoặc `SetConfig`)

| Key | Mặc định | Mô tả |
| --- | --- | --- |
| `Range` | `25` | Tầm đánh Enemy (studs) |
| `PlayerRange` | `= Range` | Tầm đánh Player (studs) |
| `MaxTargetsPerSwing` | `8` | Số mục tiêu tối đa mỗi nhịp đánh (ưu tiên gần nhất) |
| `LoopInterval` | `0.06` | Chu kỳ vòng lặp (giây) |
| `AttackCooldown` | `0.5` | Tham số gửi vào `RegisterAttack:FireServer(...)` |
| `HitDelay` | `0.035` | Delay giữa `RegisterAttack` và `RegisterHit` |
| `IgnoreSameTeam` | `false` | `true` = không đánh player cùng team |
| `RespectForceField` | `true` | `true` = bỏ qua player đang có `ForceField` |
| `BatchHits` | `false` | `false` = gọi `RegisterHit(part, {}, nil, token)` từng mục tiêu (giống bản gốc); `true` = gộp hitList vào arg 2 |
| `TokenMaxAge` | `8` | Số giây trước khi token được làm mới ở nền |
| `HookIndexMetamethods` | `false` | Chỉ bật khi cần thiết vì hook `__index`/`__newindex` toàn cục gây lag |

## Các lỗi bản gốc đã sửa

1. **Kẹt token cũ:** bản gốc dùng `and not tokenFound` nên chỉ lưu token đầu tiên mãi mãi → giờ luôn cập nhật token mới và tự refresh khi hết hạn.
2. **`scanMemory()` lỗi toàn bộ:** bản gốc gọi `debug.getupvalues(Instance)` → luôn throw trong `pcall` trên hàng chục nghìn Instance → thay bằng quét `getsenv` và `getgc(true)` có giới hạn budget + chống vòng lặp tham chiếu.
3. **Lag do hook `__index` / `__newindex` toàn game:** mặc định tắt, chỉ dùng `__namecall` + `OnClientEvent` + scanner.
4. **Bỏ sót Player R6:** bản gốc bắt buộc `LeftHand` → giờ fallback `LeftHand` → `Left Arm` → `HumanoidRootPart` → `Head`.
5. **Chưa có `workspace.Characters` / `workspace.Enemies`:** dùng `FindFirstChild` an toàn và có fallback quét `Players:GetPlayers()`.
6. **Click ảo bấm nhầm nút UI:** tạm tắt `ScreenGui` của Hub trong lúc click ảo.
7. **Rò rỉ khi đóng / chạy lại:** ngắt toàn bộ connection, chỉ khôi phục metatable nếu hook vẫn thuộc Hub, tự hủy phiên cũ khi execute lại loadstring.
8. **`Frame.Draggable` lỗi trên mobile:** thay bằng kéo-thả qua `UserInputService` hỗ trợ cả chuột và cảm ứng.
