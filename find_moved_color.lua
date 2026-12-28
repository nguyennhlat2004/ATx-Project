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


---------------------------------------------------------------
-- BASE64 ENCODE (thuan Luau) + DAY LOG LEN GITHUB
-- Token lay tu getgenv().GH_TOKEN (ban dat 1 lan trong executor):
--   getgenv().GH_TOKEN = "github_pat_..."  (PAT quyen Contents: Write, repo ATx-Project)
---------------------------------------------------------------
local B64CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function base64encode(data)
    local out, i, len = {}, 1, #data
    while i <= len do
        local a = string.byte(data, i)
        local b = (i + 1 <= len) and string.byte(data, i + 1) or 0
        local c = (i + 2 <= len) and string.byte(data, i + 2) or 0
        local triple = a * 65536 + b * 256 + c
        local rem = len - i + 1
        out[#out + 1] = string.sub(B64CHARS, math.floor(triple / 262144) % 64 + 1, math.floor(triple / 262144) % 64 + 1)
        out[#out + 1] = string.sub(B64CHARS, math.floor(triple / 4096) % 64 + 1, math.floor(triple / 4096) % 64 + 1)
        out[#out + 1] = (rem >= 2) and string.sub(B64CHARS, math.floor(triple / 64) % 64 + 1, math.floor(triple / 64) % 64 + 1) or "="
        out[#out + 1] = (rem >= 3) and string.sub(B64CHARS, triple % 64 + 1, triple % 64 + 1) or "="
        i += 3
    end
    return table.concat(out)
end

local HttpService = game:GetService("HttpService")

local function httpRequest(opts)
    local reqFn = getExecutorGlobal("request") or getExecutorGlobal("http_request")
    if typeof(reqFn) == "function" then
        local ok, res = pcall(reqFn, opts)
        if ok and res then return res end
    end
    local ok, res = pcall(function() return HttpService:RequestAsync(opts) end)
    if ok then return res end
    return nil
end

local function pushLogToGit()
    local token = nil
    local okk, v = pcall(function() return getgenv().GH_TOKEN end)
    if okk then token = v end
    if not token or token == "" then
        print("[FindColor] Chua co token GitHub. Trong console cua executor, chay truoc:")
        print('   getgenv().GH_TOKEN = "github_pat_..."   (PAT chi can quyen Contents: Write tren repo ATx-Project)')
        print("[FindColor] Roi bam lai nut PUSH GIT.")
        return
    end
    local stamp = "log"
    local okd, ds = pcall(function() return os.date("log_%Y%m%d_%H%M%S.txt") end)
    if okd and ds then stamp = ds end
    local path = "logs/findcolor_" .. stamp
    local body = HttpService:JSONEncode({
        message = "findcolor log " .. stamp,
        content = base64encode(rawJoin()),
        branch = "main",
    })
    local res = httpRequest({
        Url = "https://api.github.com/repos/nguyennhlat2004/ATx-Project/contents/" .. path,
        Method = "PUT",
        Headers = {
            ["Authorization"] = "Bearer " .. token,
            ["Accept"] = "application/vnd.github+json",
            ["Content-Type"] = "application/json",
        },
        Body = body,
    })
    local code = res and res.StatusCode or nil
    if code == 201 or code == 200 then
        print("[FindColor] PUSH GIT OK -> " .. path)
        print("   Xem tai: https://github.com/nguyennhlat2004/ATx-Project/blob/main/" .. path)
    else
        print("[FindColor] PUSH GIT THAT BAI. Status=" .. tostring(code) .. " Body=" .. tostring(res and res.Body or ""))
    end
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

    local btn2 = Instance.new("TextButton")
    btn2.Name = "PushGitBtn"
    btn2.Size = UDim2.fromOffset(118, 36)
    btn2.Position = UDim2.new(1, -308, 0, 12)
    btn2.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    btn2.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn2.Text = "PUSH GIT"
    btn2.TextSize = 16
    btn2.Font = Enum.Font.GothamBold
    local corner2 = Instance.new("UICorner")
    corner2.CornerRadius = UDim.new(0, 8)
    corner2.Parent = btn2
    btn2.MouseButton1Click:Connect(function() pushLogToGit() end)
    btn2.Parent = gui
    btn.Parent = gui
    gui.Parent = parent

    blog("[FindColor] Nut COPY LOG + PUSH GIT o goc phai tren man hinh. Bam PUSH GIT de day log len GitHub (can dat getgenv().GH_TOKEN truoc).")
end)
