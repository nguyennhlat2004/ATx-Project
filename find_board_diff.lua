--[[
    RoChess - FIND BOARD DIFF (bat object doi mau khi di co)
    ---------------------------------------------------------------
    Ban nay khong doan mau nua: no chup snapshot toan bo thuoc tinh
    (BackgroundColor3 / ImageColor3 / Image / Transparency / Visible)
    cua moi object trong ChessUI, roi lien tuc doi chieu. Ban di 1
    nuoc co -> object nao doi mau se in ra [DOI] kem path + mau truoc/sau.

    Cach dung: chay KHI DANG O TRONG VAN (ban co hien), di thu 1-2
    nuoc, roi bam PUSH GIT (hoac COPY LOG dan vao chat).
    Can dat token truoc: getgenv().GH_TOKEN = "github_pat_..."
]]

local Players   = game:GetService("Players")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local chessUI   = playerGui:WaitForChild("ChessUI", 15)

if not chessUI then
    warn("[FindDiff] Khong thay PlayerGui.ChessUI - hay vao game RoChess truoc.")
    return
end

local TARGET = Color3.fromRGB(197, 194, 241)

local function rgbStr(c)
    if typeof(c) ~= "Color3" then return tostring(c) end
    return string.format("RGB(%d,%d,%d)",
        math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
end

---------------------------------------------------------------
-- LOG BUFFER + COPY LOG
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
-- BASE64 + PUSH LOG LEN GITHUB (token tu getgenv().GH_TOKEN)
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


---------------------------------------------------------------
-- TIM BOARD + IN CAU TRUC
---------------------------------------------------------------
local board = nil
do
    local root = chessUI:FindFirstChild("Root")
    if root then board = root:FindFirstChild("Board") end
    if not board then
        for _, inst in ipairs(chessUI:GetDescendants()) do
            if inst.Name == "Board" and inst:IsA("GuiObject") then
                board = inst
                break
            end
        end
    end
end

if board then
    blog("[FindDiff] Board path: " .. board:GetFullName())
    local cnt = 0
    local function rec(inst, depth)
        if depth > 3 or cnt > 250 then return end
        cnt += 1
        blog(string.rep("  ", depth) .. inst.Name .. " [" .. inst.ClassName .. "]")
        for _, ch in ipairs(inst:GetChildren()) do
            rec(ch, depth + 1)
        end
    end
    rec(board, 0)
else
    blog("[FindDiff] KHONG thay Board! Cau truc ChessUI cap 2:")
    for _, ch in ipairs(chessUI:GetChildren()) do
        blog("  " .. ch.Name .. " [" .. ch.ClassName .. "]")
        for _, ch2 in ipairs(ch:GetChildren()) do
            blog("    " .. ch2.Name .. " [" .. ch2.ClassName .. "]")
        end
    end
end

---------------------------------------------------------------
-- SNAPSHOT + DIFF LIEN TUC
---------------------------------------------------------------
local function propsString(inst)
    local parts = {}
    if inst:IsA("GuiObject") then
        local ok, bg = pcall(function() return inst.BackgroundColor3 end)
        if ok then parts[#parts + 1] = "bg=" .. rgbStr(bg) end
        parts[#parts + 1] = "tr=" .. string.format("%.2f", inst.BackgroundTransparency)
        parts[#parts + 1] = "vis=" .. tostring(inst.Visible)
    end
    if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
        local ok, ic = pcall(function() return inst.ImageColor3 end)
        if ok then parts[#parts + 1] = "img=" .. rgbStr(ic) end
        parts[#parts + 1] = "asset=" .. tostring(inst.Image)
    end
    if inst:IsA("UIStroke") then
        parts[#parts + 1] = "stroke=" .. rgbStr(inst.Color)
    end
    return table.concat(parts, " ")
end

local function snapshot()
    local map, n = {}, 0
    for _, inst in ipairs(chessUI:GetDescendants()) do
        if inst:IsA("GuiObject") or inst:IsA("UIStroke") then
            map[inst:GetFullName()] = propsString(inst)
            n += 1
        end
    end
    return map, n
end

local function diffSnap(old, new)
    local lines = 0
    local function tag(val)
        if string.find(val, "197,194,241", 1, true) then
            return "  <<<<< MAU DICH (197,194,241)"
        end
        return ""
    end
    for path, val in pairs(new) do
        local o = old[path]
        if o == nil then
            if lines < 80 then blog("[MOI] " .. path .. " | " .. val .. tag(val)) end
            lines += 1
        elseif o ~= val then
            if lines < 80 then
                blog("[DOI] " .. path .. tag(val))
                blog("   truoc: " .. o)
                blog("   sau : " .. val)
            end
            lines += 1
        end
    end
    for path in pairs(old) do
        if new[path] == nil then
            if lines < 80 then blog("[XOA] " .. path) end
            lines += 1
        end
    end
    if lines > 80 then
        blog(string.format("... (con %d thay doi khong in)", lines - 80))
    end
    return lines
end

local prev, snapCount = snapshot()
blog(string.format("[FindDiff] Da chup snapshot dau: %d object. HAY DI 1 NUOC CO trong van ngay bay gio...", snapCount))
copyLog(true)

local totalChanges = 0
while true do
    task.wait(0.5)
    local cur = snapshot()
    local n = diffSnap(prev, cur)
    if n > 0 then
        totalChanges += n
        blog(string.format("[FindDiff] Phat hien %d thay doi. Cu di tiep, toi van dang canh...", n))
    end
    prev = cur
    if totalChanges > 600 then
        blog("[FindDiff] Da du du lieu (600+ thay doi). Bam PUSH GIT de gui log.")
        break
    end
end


---------------------------------------------------------------
-- NUT COPY LOG + PUSH GIT tren man hinh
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

    blog("[FindDiff] Nut COPY LOG + PUSH GIT o goc phai tren man hinh. Di nuoc co xong bam PUSH GIT de day log len GitHub.")
end)
