--[[
    RoChess - DO MÀU Ô ĐÃ MOVE (197,194,241)
    ---------------------------------------------------------------
    Mục đích: tìm mọi object trong PlayerGui.ChessUI đang dùng màu
    tím nhạt RGB(197,194,241) - màu đánh dấu ô vừa đi trong RoChess.

    Cách dùng: chạy script này khi đang ở trong game RoChess
    (bật console executor / phím F9 để xem output).

    Script gồm 2 phần:
      1) Quét ngay: liệt kê mọi object đang mang màu đích + path đầy đủ.
      2) Canh trực tiếp: bạn đi 1 nước cờ, object nào đổi sang màu này
         sẽ in ra ngay (kể cả khi lúc quét chưa có nước nào được tô).
]]

local Players   = game:GetService("Players")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local chessUI   = playerGui:WaitForChild("ChessUI", 15)

if not chessUI then
    warn("[FindColor] Không tìm thấy PlayerGui.ChessUI - bạn đang ở trong game RoChess chưa?")
    return
end

-- Màu đích lấy từ ảnh chụp: RGB(197, 194, 241) = #C5C2F1
local TARGET = Color3.fromRGB(197, 194, 241)
local TOL    = 12 -- dung sai mỗi kênh (0-255), phòng khi game dùng Tween/làm tròn

local function colorMatch(c)
    if typeof(c) ~= "Color3" then return false end
    return math.abs(c.R - TARGET.R) * 255 <= TOL
       and math.abs(c.G - TARGET.G) * 255 <= TOL
       and math.abs(c.B - TARGET.B) * 255 <= TOL
end

local function describe(inst, propName, color)
    local extra = ""
    if inst:IsA("GuiObject") then
        extra = string.format(" | AbsPos=(%d,%d) AbsSize=(%d,%d)",
            math.floor(inst.AbsolutePosition.X), math.floor(inst.AbsolutePosition.Y),
            math.floor(inst.AbsoluteSize.X),     math.floor(inst.AbsoluteSize.Y))
        local ok, tr = pcall(function() return inst.BackgroundTransparency end)
        if ok then extra ..= string.format(" BgTrans=%.2f", tr) end
    end
    print(string.format("[TRÚNG MÀU] %s.%s = RGB(%d,%d,%d) | Class=%s | Path=%s%s",
        inst.Name, propName,
        math.round(color.R * 255), math.round(color.G * 255), math.round(color.B * 255),
        inst.ClassName, inst:GetFullName(), extra))
end

-- Kiểm tra 1 object: BackgroundColor3 / ImageColor3 / UIStroke.Color
local function checkInstance(inst)
    if inst:IsA("GuiObject") then
        local ok, bg = pcall(function() return inst.BackgroundColor3 end)
        if ok and colorMatch(bg) then describe(inst, "BackgroundColor3", bg) end
    end
    if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
        local ok, ic = pcall(function() return inst.ImageColor3 end)
        if ok and colorMatch(ic) then describe(inst, "ImageColor3", ic) end
    end
    if inst:IsA("UIStroke") then
        if colorMatch(inst.Color) then describe(inst, "Color", inst.Color) end
    end
end

---------------------------------------------------------------
-- PHẦN 1: QUÉT NGAY
---------------------------------------------------------------
print("===== [FindColor] Bắt đầu quét ChessUI =====")
local found = 0
for _, inst in ipairs(chessUI:GetDescendants()) do
    checkInstance(inst)
    found += 1
end
print(string.format("===== [FindColor] Đã quét %d object. Giờ hãy ĐI 1 NƯỚC CỜ trong game để bắt quả tang =====", found))

---------------------------------------------------------------
-- PHẦN 2: CANH TRỰC TIẾP (bắt object đổi màu khi có nước đi)
---------------------------------------------------------------
local watched = {}

local function watch(inst)
    if watched[inst] then return end
    watched[inst] = true

    if inst:IsA("GuiObject") then
        inst:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
            if colorMatch(inst.BackgroundColor3) then
                describe(inst, "BackgroundColor3(đổi)", inst.BackgroundColor3)
            end
        end)
    end
    if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
        inst:GetPropertyChangedSignal("ImageColor3"):Connect(function()
            if colorMatch(inst.ImageColor3) then
                describe(inst, "ImageColor3(đổi)", inst.ImageColor3)
            end
        end)
    end
    if inst:IsA("UIStroke") then
        inst:GetPropertyChangedSignal("Color"):Connect(function()
            if colorMatch(inst.Color) then
                describe(inst, "Color(đổi)", inst.Color)
            end
        end)
    end
end

for _, inst in ipairs(chessUI:GetDescendants()) do
    watch(inst)
end

chessUI.DescendantAdded:Connect(function(inst)
    task.defer(watch, inst)
end)

print("[FindColor] Đang canh... đi thử 1 nước cờ trong RoChess rồi xem console.")
