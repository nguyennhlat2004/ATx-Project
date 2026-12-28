--[[
    RoChess - DO MAU O DA MOVE (197,194,241) v2 - QUET TOAN BO PlayerGui
    ---------------------------------------------------------------
    Muc dich: tim moi object trong PlayerGui (khong chi ChessUI)
    dang dung mau tim nhat RGB(197,194,241) - mau danh dau o vua di.

    Cach dung: chay khi dang o trong game RoChess, mo console (F9
    hoac log cua executor). Script se:
      1) In cau truc top-level cua PlayerGui.
      2) Quet toan bo descendant: HIT = khop mau (sai lech <=12/kênh),
         NEAR = gan mau (<=40/kênh) de doi chieu.
      3) In bang mau BackgroundColor3 pho bien nhat (phong khi mau
         thuc te lech khoi anh chup).
      4) Canh lien tuc: di thu mot nuoc co trong game, object nao
         doi sang mau nay se in ra ngay.
]]

local Players   = game:GetService("Players")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

-- Mau dich tu anh chup: RGB(197, 194, 241) = #C5C2F1
local TARGET   = Color3.fromRGB(197, 194, 241)
local HIT_TOL  = 12  -- sai lech toi da moi kenh de tinh la TRUNG
local NEAR_TOL = 40  -- sai lech toi da de tinh la GAN (in ra de soi)

---------------------------------------------------------------
-- LOG BUFFER + COPY LOG (clipboard cua executor / file fallback)
---------------------------------------------------------------
local LOG = {}
local function rawJoin() return table.concat(LOG, "\n") end

local function getExecutorGlobal(name)
    local ok, v = pcall(function() return getgenv()[name] end)
    if ok and v ~= nil then return v end
    local ok2, v2 = pcall(function() return _G[name] end)
    if ok2 then return v2 end
    return nil
end

local function tryClipboard(text)
    for _, name in ipairs({ "setclipboard", "toclipboard", "set_clipboard" }) do
        local fn = getExecutorGlobal(name)
        if typeof(fn) == "function" then
            local ok = pcall(fn, text)
            if ok then return true, name end
        end
    end
    return false
end

local function tryWriteLogFile(text)
    local wf = getExecutorGlobal("writefile")
    if typeof(wf) == "function" then
        local ok = pcall(wf, "findcolor_log.txt", text)
        if ok then return true end
    end
    return false
end

local lastAutoCopy = 0
local function copyLog(announce)
    local text = rawJoin()
    local ok, how = tryClipboard(text)
    if ok then
        if announce then print(string.format("[FindColor] COPY OK -> clipboard qua %s (%d ky tu). Dan bang Ctrl+V.", how, #text)) end
        return true
    end
    if tryWriteLogFile(text) then
        if announce then print("[FindColor] Executor khong co clipboard API -> da ghi file findcolor_log.txt trong thu muc workspace cua executor.") end
        return true
    end
    if announce then print("[FindColor] Khong copy duoc (executor thieu clipboard/writefile). Log van o tren console - copy tay nhe.") end
    return false
end

local function blog(...)
    local parts = {}
    local cnt = select("#", ...)
    for i = 1, cnt do parts[i] = tostring(select(i, ...)) end
    local s = table.concat(parts, " ")
    LOG[#LOG + 1] = s
    print(s)
    local now = os.clock()
    if now - lastAutoCopy > 3 then
        lastAutoCopy = now
        copyLog(false)
    end
    return s
end


local function colorDist(c)
    if typeof(c) ~= "Color3" then return 999 end
    return math.max(
        math.abs(c.R - TARGET.R),
        math.abs(c.G - TARGET.G),
        math.abs(c.B - TARGET.B)) * 255
end

local function rgbStr(c)
    return string.format("RGB(%d,%d,%d)",
        math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
end

local function line(inst, prop, color, tag)
    local extra = ""
    if inst:IsA("GuiObject") then
        extra = string.format(" | AbsPos=(%d,%d) AbsSize=(%d,%d)",
            math.floor(inst.AbsolutePosition.X), math.floor(inst.AbsolutePosition.Y),
            math.floor(inst.AbsoluteSize.X),     math.floor(inst.AbsoluteSize.Y))
        local ok, tr = pcall(function() return inst.BackgroundTransparency end)
        if ok then extra ..= string.format(" BgTrans=%.2f", tr) end
    end
    blog(string.format("[%s] %s.%s = %s (lech %.0f) | Class=%s | Path=%s%s",
        tag, inst.Name, prop, rgbStr(color), colorDist(color),
        inst.ClassName, inst:GetFullName(), extra))
end

-- Tra ve danh sach {prop=..., val=..., near=bool} khop/ gần màu đích
local function probe(inst)
    local out = {}
    local function test(prop, val)
        local d = colorDist(val)
        if d <= HIT_TOL then
            out[#out + 1] = { prop = prop, val = val, near = false }
        elseif d <= NEAR_TOL then
            out[#out + 1] = { prop = prop, val = val, near = true }
        end
    end
    if inst:IsA("GuiObject") then
        local ok, bg = pcall(function() return inst.BackgroundColor3 end)
        if ok then test("BackgroundColor3", bg) end
    end
    if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
        local ok, ic = pcall(function() return inst.ImageColor3 end)
        if ok then test("ImageColor3", ic) end
    end
    if inst:IsA("UIStroke") then
        test("Color", inst.Color)
    end
    return out
end

---------------------------------------------------------------
-- 1) CẤU TRÚC TOP-LEVEL CỦA PlayerGui
---------------------------------------------------------------
blog("===== [FindColor v2] Cấu trúc PlayerGui =====")
local totalDesc = 0
for _, ch in ipairs(playerGui:GetChildren()) do
    local n = #ch:GetDescendants()
    totalDesc += n
    blog(string.format("  %-40s [%s] descendants=%d", ch.Name, ch.ClassName, n))
end
blog(string.format("  TONG descendant (khong tinh top-level): %d", totalDesc))

---------------------------------------------------------------
-- 2) QUÉT TOÀN BỘ + HISTOGRAM MÀU PHỔ BIẾN
---------------------------------------------------------------
blog("===== [FindColor v2] Quet toan bo PlayerGui... =====")
local histogram = {} -- "r,g,b" -> {n=count, ex=path}
local seenHit = {}
local hitCount, nearCount = 0, 0

local function scanOnce(quietNear)
    for _, inst in ipairs(playerGui:GetDescendants()) do
        if inst:IsA("GuiObject") then
            local ok, bg = pcall(function() return inst.BackgroundColor3 end)
            if ok and typeof(bg) == "Color3" then
                local key = string.format("%d,%d,%d",
                    math.round(bg.R * 255), math.round(bg.G * 255), math.round(bg.B * 255))
                local h = histogram[key]
                if not h then
                    h = { n = 0, ex = inst:GetFullName() }
                    histogram[key] = h
                end
                h.n += 1
            end
        end
        for _, m in ipairs(probe(inst)) do
            local key = inst:GetFullName() .. "|" .. m.prop
            if m.near then
                if not quietNear and nearCount < 40 then
                    nearCount += 1
                    line(inst, m.prop, m.val, "GAN MAU")
                end
            else
                if not seenHit[key] then
                    seenHit[key] = true
                    hitCount += 1
                    line(inst, m.prop, m.val, "TRUNG MAU")
                end
            end
        end
    end
end

scanOnce(false)

-- Bảng màu phổ biến nhất (để đối chiếu nếu màu thật khác ảnh chụp)
local histList = {}
for k, v in pairs(histogram) do
    histList[#histList + 1] = { key = k, n = v.n, ex = v.ex }
end
table.sort(histList, function(a, b) return a.n > b.n end)
blog("===== [FindColor v2] Top 15 mau BackgroundColor3 pho bien nhat =====")
for i = 1, math.min(15, #histList) do
    local h = histList[i]
    blog(string.format("  #%d RGB(%s) x%d | vd: %s", i, h.key, h.n, h.ex))
end
blog(string.format("Tong ket quet dau: HIT=%d NEAR=%d. Gio di thu 1 nuoc co de bat luc doi mau.", hitCount, nearCount))
copyLog(true)

---------------------------------------------------------------
-- 3) CANH LIEN TUC: property-changed + quet dinh ky + object moi
---------------------------------------------------------------
local watched = {}
local function watch(inst)
    if watched[inst] then return end
    watched[inst] = true
    local function hook(sigName, prop, getter)
        local ok, sig = pcall(function()
            return inst:GetPropertyChangedSignal(sigName)
        end)
        if ok and sig then
            sig:Connect(function()
                local ok2, v = pcall(getter)
                if ok2 and colorDist(v) <= HIT_TOL then
                    line(inst, prop .. "(doi)", v, "TRUNG MAU")
                end
            end)
        end
    end
    if inst:IsA("GuiObject") then
        hook("BackgroundColor3", "BackgroundColor3", function() return inst.BackgroundColor3 end)
    end
    if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
        hook("ImageColor3", "ImageColor3", function() return inst.ImageColor3 end)
    end
    if inst:IsA("UIStroke") then
        hook("Color", "Color", function() return inst.Color end)
    end
end

for _, inst in ipairs(playerGui:GetDescendants()) do
    watch(inst)
end

playerGui.DescendantAdded:Connect(function(inst)
    task.defer(function()
        watch(inst)
        for _, m in ipairs(probe(inst)) do
            if not m.near then
                line(inst, m.prop, m.val, "TRUNG MAU(moi)")
            end
        end
    end)
end)

task.spawn(function()
    while true do
        task.wait(1.5)
        scanOnce(true) -- rescan im lặng: chỉ in HIT mới
    end
end)

blog("[FindColor v2] Dang canh toan PlayerGui... hay di 1 nuoc co trong RoChess roi xem console.")


---------------------------------------------------------------
-- NUT COPY LOG tren man hinh (bam de copy lai toan bo log)
---------------------------------------------------------------
task.spawn(function()
    local parent = nil
    local ok, cg = pcall(function() return game:GetService("CoreGui") end)
    if ok and cg then parent = cg end
    if not parent then parent = playerGui end
    local old = parent:FindFirstChild("FindColorCopyGui")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "FindColorCopyGui"
    gui.ResetOnSpawn = false

    local btn = Instance.new("TextButton")
    btn.Name = "CopyLogBtn"
    btn.Size = UDim2.fromOffset(170, 36)
    btn.Position = UDim2.new(1, -182, 0, 12)
    btn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Text = "COPY LOG"
    btn.TextSize = 16
    btn.Font = Enum.Font.GothamBold
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = btn
    btn.MouseButton1Click:Connect(function() copyLog(true) end)
    btn.Parent = gui
    gui.Parent = parent

    blog("[FindColor] Da co nut COPY LOG goc phai tren man hinh. Log cung tu dong copy dinh ky - chi viec Ctrl+V vao chat.")
end)
