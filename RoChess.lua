local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local ASSET = {
    [133288029788689] = { "R", true }, [111025513068016] = { "N", true },
    [85269847273836]  = { "B", true }, [128494764910602] = { "Q", true },
    [108253639129512] = { "K", true }, [130108347060797] = { "P", true },
    [92908975354335]  = { "R", false }, [104573159846789] = { "N", false },
    [72796651173850]  = { "B", false }, [87797543393819] = { "Q", false },
    [99364349373891]  = { "K", false }, [71167246324478]  = { "P", false },
}

local FLIP = false
local CELL = 44
local lastSig, lastFen = "", ""
local chosenRemote, chosenArgs, swapIdx = nil, nil, nil
local logData, logDirty, logPool = {}, false, {}
local spam = {}

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function assetOf(s) return tonumber(string.match(s or "", "rbxassetid://(%d+)")) end
local function clip(s)
    for _, fn in ipairs({ setclipboard, (getgenv and getgenv().setclipboard) }) do
        if typeof(fn) == "function" then
            local ok = pcall(fn, s)
            if ok then return true end
        end
    end
    return false
end
local function sqStr(s) return type(s) == "string" and string.match(s, "^[a-h][1-8]$") end
local function uciStr(s) return type(s) == "string" and string.match(s, "^[a-h][1-8][a-h][1-8]$") end

local function findBoardPieces()
    local ok, pieces = pcall(function() return PG.ChessUI.Root.Board.Pieces end)
    if ok and pieces and pieces.Parent and pieces.Parent.AbsoluteSize.X > 50 then
        return pieces.Parent, pieces
    end
    for _, d in ipairs(PG:GetDescendants()) do
        if d.Name == "Pieces" and d.Parent and d.Parent.Name == "Board" and d.Parent.AbsoluteSize.X > 50 then
            return d.Parent, d
        end
    end
    return nil, nil
end

local function readGrid()
    local board, pieces = findBoardPieces()
    if not board then return nil, nil end
    local bAbs, bSize = board.AbsolutePosition, board.AbsoluteSize
    local cw, ch = bSize.X / 8, bSize.Y / 8
    local grid = {}
    local names = { "P", "Shades" }
    for i = 1, 2 do
        local side = pieces:FindFirstChild(names[i])
        if not side and names[i] == "P" then
            for _, d in ipairs(pieces:GetChildren()) do
                if d.Name ~= "Shades" then side = d break end
            end
        end
        if side then
            for _, img in ipairs(side:GetDescendants()) do
                if img:IsA("ImageLabel") or img:IsA("ImageButton") then
                    local e = ASSET[assetOf(img.Image)]
                    if e then
                        local c = img.AbsolutePosition + img.AbsoluteSize / 2
                        local col = clamp(math.floor((c.X - bAbs.X) / cw) + 1, 1, 8)
                        local rT = clamp(math.floor((c.Y - bAbs.Y) / ch) + 1, 1, 8)
                        if FLIP then col, rT = 9 - col, 9 - rT end
                        local sq = string.sub("abcdefgh", col, col) .. (9 - rT)
                        if names[i] == "P" or not grid[sq] then
                            grid[sq] = { fen = e[2] and e[1] or string.lower(e[1]), img = img }
                        end
                    end
                end
            end
        end
    end
    return grid, board
end

local function toFen(grid)
    local rows = {}
    for rank = 8, 1, -1 do
        local row, empty = "", 0
        for col = 1, 8 do
            local sq = string.sub("abcdefgh", col, col) .. rank
            local cell = grid[sq]
            if cell then
                if empty > 0 then row = row .. empty empty = 0 end
                row = row .. cell.fen
            else
                empty = empty + 1
            end
        end
        if empty > 0 then row = row .. empty end
        table.insert(rows, row)
    end
    local cast = ""
    local function at(sq) return grid[sq] and grid[sq].fen end
    if at("e1") == "K" then
        if at("h1") == "R" then cast = cast .. "K" end
        if at("a1") == "R" then cast = cast .. "Q" end
    end
    if at("e8") == "k" then
        if at("h8") == "r" then cast = cast .. "k" end
        if at("a8") == "r" then cast = cast .. "q" end
    end
    if cast == "" then cast = "-" end
    return table.concat(rows, "/") .. " w " .. cast .. " - 0 1"
end

local function tableSize(t)
    local n = 0
    for _ in pairs(t) do
        n = n + 1
        if n > 12 then break end
    end
    return n
end

local function argText(v)
    if typeof(v) == "Instance" then return "I:" .. v.Name end
    if type(v) == "table" then
        if tableSize(v) <= 12 then
            local ok, js = pcall(function() return HttpService:JSONEncode(v) end)
            if ok then return "T:" .. string.sub(js, 1, 56) end
        end
        return "T:?"
    end
    return string.sub(tostring(v), 1, 50)
end

if typeof(hookmetamethod) == "function" then
    pcall(function()
        local old
        old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
            local m = getnamecallmethod()
            if m == "FireServer" or m == "InvokeServer" then
                if self:IsA("RemoteEvent") or self:IsA("RemoteFunction") then
                    local now = os.clock()
                    local s = spam[self]
                    if not s then s = { n = 0, t = now } spam[self] = s end
                    if now - s.t > 1 then s.t = now s.n = 0 end
                    s.n = s.n + 1
                    if s.n <= 4 then
                        local args = { ... }
                        local parts = {}
                        for i = 1, math.min(#args, 6) do table.insert(parts, argText(args[i])) end
                        table.insert(logData, { t = os.date("%H:%M:%S"), remote = self, method = m, args = table.concat(parts, " | "), raw = args })
                        if #logData > 36 then table.remove(logData, 1) end
                        logDirty = true
                    end
                end
            end
            return old(self, ...)
        end))
    end)
end

local function analyzeArgs(args)
    local sqIdx, uciIdx = {}, nil
    for i, v in ipairs(args) do
        if sqStr(v) then table.insert(sqIdx, i) end
        if uciStr(v) then uciIdx = i end
    end
    return sqIdx, uciIdx
end

local gui = Instance.new("ScreenGui")
gui.Name = "RoChess"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = PG

local root = Instance.new("Frame")
root.Size = UDim2.fromOffset(CELL * 8 + 236, CELL * 8 + 92)
root.Position = UDim2.new(0.5, -(CELL * 8 + 236) / 2, 0.5, -(CELL * 8 + 46))
root.BackgroundColor3 = Color3.fromRGB(26, 23, 19)
root.BorderSizePixel = 0
root.Active = true
pcall(function() root.Draggable = true end)
root.Parent = gui

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 24)
title.BackgroundTransparency = 1
title.Text = "RoChess"
title.TextColor3 = Color3.fromRGB(240, 197, 90)
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = root

local boardFrame = Instance.new("Frame")
boardFrame.Size = UDim2.fromOffset(CELL * 8, CELL * 8)
boardFrame.Position = UDim2.fromOffset(8, 28)
boardFrame.BackgroundColor3 = Color3.fromRGB(60, 50, 40)
boardFrame.BorderSizePixel = 0
boardFrame.Parent = root

local cells = {}
for row = 1, 8 do
    for col = 1, 8 do
        local cell = Instance.new("Frame")
        cell.Size = UDim2.fromOffset(CELL, CELL)
        cell.Position = UDim2.fromOffset((col - 1) * CELL, (row - 1) * CELL)
        cell.BackgroundColor3 = (row + col) % 2 == 0 and Color3.fromRGB(238, 232, 218) or Color3.fromRGB(120, 95, 70)
        cell.BorderSizePixel = 0
        cell.Parent = boardFrame
        local tag = Instance.new("TextLabel")
        tag.Size = UDim2.new(1, 0, 0, 10)
        tag.Position = UDim2.new(0, 0, 1, -10)
        tag.BackgroundTransparency = 1
        tag.Text = string.sub("abcdefgh", col, col) .. (9 - row)
        tag.TextSize = 8
        tag.TextColor3 = (row + col) % 2 == 0 and Color3.fromRGB(120, 95, 70) or Color3.fromRGB(238, 232, 218)
        tag.Font = Enum.Font.Gotham
        tag.Parent = cell
        cells[string.sub("abcdefgh", col, col) .. (9 - row)] = cell
    end
end

local fenLbl = Instance.new("TextLabel")
fenLbl.Size = UDim2.new(0, 222, 0, 50)
fenLbl.Position = UDim2.new(0, CELL * 8 + 16, 0, 28)
fenLbl.BackgroundColor3 = Color3.fromRGB(20, 18, 16)
fenLbl.TextColor3 = Color3.fromRGB(140, 220, 160)
fenLbl.Font = Enum.Font.Code
fenLbl.TextSize = 10
fenLbl.TextXAlignment = Enum.TextXAlignment.Left
fenLbl.TextYAlignment = Enum.TextYAlignment.Top
fenLbl.TextWrapped = true
fenLbl.Text = "FEN: chờ bàn cờ"
fenLbl.Parent = root

local statLbl = Instance.new("TextLabel")
statLbl.Size = UDim2.new(0, 222, 0, 44)
statLbl.Position = UDim2.new(0, CELL * 8 + 16, 0, 82)
statLbl.BackgroundTransparency = 1
statLbl.TextColor3 = Color3.fromRGB(215, 200, 170)
statLbl.Font = Enum.Font.Gotham
statLbl.TextSize = 11
statLbl.TextXAlignment = Enum.TextXAlignment.Left
statLbl.TextYAlignment = Enum.TextYAlignment.Top
statLbl.TextWrapped = true
statLbl.Text = "đi tay 1 nước rồi bấm dòng remote"
statLbl.Parent = root

local fromBox = Instance.new("TextBox")
fromBox.Size = UDim2.new(0, 50, 0, 26)
fromBox.Position = UDim2.new(0, CELL * 8 + 16, 0, 130)
fromBox.Text = "e2"
fromBox.BackgroundColor3 = Color3.fromRGB(20, 18, 16)
fromBox.TextColor3 = Color3.fromRGB(240, 197, 90)
fromBox.Font = Enum.Font.Code
fromBox.TextSize = 13
fromBox.BorderSizePixel = 0
fromBox.Parent = root

local toBox = Instance.new("TextBox")
toBox.Size = UDim2.new(0, 50, 0, 26)
toBox.Position = UDim2.new(0, CELL * 8 + 70, 0, 130)
toBox.Text = "e4"
toBox.BackgroundColor3 = Color3.fromRGB(20, 18, 16)
toBox.TextColor3 = Color3.fromRGB(240, 197, 90)
toBox.Font = Enum.Font.Code
toBox.TextSize = 13
toBox.BorderSizePixel = 0
toBox.Parent = root

local function mkBtn(text, x, y, w, cb)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, w, 0, 24)
    b.Position = UDim2.new(0, x, 0, y)
    b.BackgroundColor3 = Color3.fromRGB(226, 177, 60)
    b.TextColor3 = Color3.fromRGB(34, 26, 6)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 10
    b.Text = text
    b.BorderSizePixel = 0
    b.Parent = root
    b.MouseButton1Click:Connect(cb)
    return b
end

local logFrame = Instance.new("ScrollingFrame")
logFrame.Size = UDim2.new(0, 222, 0, 196)
logFrame.Position = UDim2.new(0, CELL * 8 + 16, 0, 160)
logFrame.BackgroundColor3 = Color3.fromRGB(20, 18, 16)
logFrame.BorderSizePixel = 0
logFrame.ScrollBarThickness = 4
logFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
logFrame.Parent = root

local logListLayout = Instance.new("UIListLayout")
logListLayout.SortOrder = Enum.SortOrder.LayoutOrder
logListLayout.Padding = UDim.new(0, 2)
logListLayout.Parent = logFrame

for i = 1, 20 do
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -6, 0, 30)
    b.BackgroundColor3 = Color3.fromRGB(30, 27, 23)
    b.TextColor3 = Color3.fromRGB(200, 190, 170)
    b.Font = Enum.Font.Code
    b.TextSize = 9
    b.TextXAlignment = Enum.TextXAlignment.Left
    b.TextWrapped = true
    b.BorderSizePixel = 0
    b.Visible = false
    b.LayoutOrder = i
    b.Parent = logFrame
    logPool[i] = b
end

local function pickRow(entry)
    chosenRemote = entry.remote
    chosenArgs = entry.raw
    local sqIdx, uciIdx = analyzeArgs(entry.raw)
    swapIdx = { sq = sqIdx, uci = uciIdx }
    statLbl.Text = "đã chốt: " .. entry.remote.Name .. " · FIRE để đi"
end

local poolData = {}
local function refreshLog()
    if not logDirty then return end
    logDirty = false
    local n = #logData
    for i = 1, 20 do
        local entry = logData[n - 20 + i]
        local b = logPool[i]
        if entry then
            local sqIdx, uciIdx = analyzeArgs(entry.raw)
            local star = (#sqIdx >= 2 or uciIdx) and " *" or ""
            b.Text = string.format("%s %s.%s%s\n  %s", entry.t, entry.remote.Name, entry.method, star, entry.args)
            b.Visible = true
            poolData[i] = entry
        else
            b.Visible = false
            poolData[i] = nil
        end
    end
end

for i, b in ipairs(logPool) do
    b.MouseButton1Click:Connect(function()
        if poolData[i] then pickRow(poolData[i]) end
    end)
end

local function clearBoard()
    for _, cell in pairs(cells) do
        for _, c in ipairs(cell:GetChildren()) do
            if c:IsA("ImageLabel") then c:Destroy() end
        end
    end
end

local function render()
    local grid, board = readGrid()
    if not grid or not next(grid) then
        fenLbl.Text = "FEN:\n" .. (lastFen ~= "" and lastFen or "(chờ bàn)") .. "\n(bàn ẩn — giữ thế cũ)"
        return
    end
    local sig = {}
    for sq, g in pairs(grid) do table.insert(sig, sq .. g.fen) end
    table.sort(sig)
    sig = table.concat(sig, ",")
    if sig == lastSig then return end
    lastSig = sig
    clearBoard()
    for sq, g in pairs(grid) do
        local cell = cells[sq]
        if cell then
            local img = Instance.new("ImageLabel")
            img.Size = UDim2.fromScale(.88, .88)
            img.Position = UDim2.new(.06, 0, .06, 0)
            img.BackgroundTransparency = 1
            img.Image = g.img.Image
            img.Parent = cell
        end
    end
    lastFen = toFen(grid)
    fenLbl.Text = "FEN:\n" .. lastFen
    local nw, nb = 0, 0
    for _, g in pairs(grid) do
        if g.fen == string.lower(g.fen) then nb = nb + 1 else nw = nw + 1 end
    end
    statLbl.Text = string.format("%d trắng · %d đen", nw, nb)
end

local function fireChosen()
    if not chosenRemote then
        statLbl.Text = "chưa chốt remote"
        return
    end
    local f, t = fromBox.Text, toBox.Text
    local args = {}
    for i, v in ipairs(chosenArgs) do
        if type(v) == "string" then
            if swapIdx.uci == i then
                args[i] = f .. t
            elseif swapIdx.sq[1] == i then
                args[i] = f
            elseif swapIdx.sq[2] == i then
                args[i] = t
            else
                args[i] = v
            end
        elseif type(v) == "table" then
            local nt = {}
            for k, vv in pairs(v) do
                if type(vv) == "string" and uciStr(vv) then nt[k] = f .. t
                elseif type(vv) == "string" and sqStr(vv) and swapIdx.sq[1] then nt[k] = f
                elseif type(vv) == "string" and sqStr(vv) then nt[k] = t
                else nt[k] = vv end
            end
            args[i] = nt
        else
            args[i] = v
        end
    end
    pcall(function()
        if chosenRemote:IsA("RemoteFunction") then
            chosenRemote:InvokeServer(unpack(args))
        else
            chosenRemote:FireServer(unpack(args))
        end
    end)
    statLbl.Text = "đã fire " .. f .. "→" .. t .. " qua " .. chosenRemote.Name
end

local function trySignal()
    local grid, board = readGrid()
    if not board then statLbl.Text = "không thấy bàn" return end
    local f, t = fromBox.Text, toBox.Text
    local src = grid[f]
    if not src or not src.img then statLbl.Text = "không thấy quân ở " .. f return end
    local function mkInput(pt, st)
        local o = Instance.new("InputObject")
        o.InputType = Enum.UserInputType.MouseButton1
        o.UserInputState = st
        o.Position = Vector3.new(pt.X, pt.Y, 0)
        o.Delta = Vector3.new()
        return o
    end
    local function fireAt(el, pt)
        if typeof(firesignal) ~= "function" then return end
        pcall(function() firesignal(el.InputBegan, mkInput(pt, Enum.UserInputState.Begin)) end)
        pcall(function() firesignal(el.InputEnded, mkInput(pt, Enum.UserInputState.End)) end)
        pcall(function() firesignal(el.MouseButton1Click) end)
        pcall(function() firesignal(el.Activated) end)
    end
    local c = src.img.AbsolutePosition + src.img.AbsoluteSize / 2
    fireAt(src.img, Vector2.new(c.X, c.Y))
    task.wait(0.2)
    local col = string.find("abcdefgh", string.sub(t, 1, 1))
    local rank = tonumber(string.sub(t, 2))
    local bAbs, bSize = board.AbsolutePosition, board.AbsoluteSize
    local dst = Vector2.new(bAbs.X + (col - 0.5) * bSize.X / 8, bAbs.Y + (9 - rank - 0.5) * bSize.Y / 8)
    fireAt(board, dst)
    statLbl.Text = "đã kích signal " .. f .. " → " .. t
end

mkBtn("FIRE", CELL * 8 + 126, 130, 50, fireChosen)
mkBtn("SIGNAL", CELL * 8 + 180, 130, 54, trySignal)
mkBtn("Copy FEN", 8, root.Size.Y.Offset - 30, 66, function()
    statLbl.Text = clip(lastFen) and "đã copy FEN" or "FEN: " .. lastFen
end)
mkBtn("Copy log", 78, root.Size.Y.Offset - 30, 66, function()
    local lines = {}
    for _, e in ipairs(logData) do
        table.insert(lines, string.format("%s %s.%s → %s", e.t, e.remote:GetFullName(), e.method, e.args))
    end
    statLbl.Text = clip(table.concat(lines, "\n")) and "đã copy log" or "xem Output"
end)
mkBtn("Lật", 148, root.Size.Y.Offset - 30, 40, function()
    FLIP = not FLIP
    lastSig = ""
    statLbl.Text = FLIP and "đã lật (đen dưới)" or "chuẩn (trắng dưới)"
end)
mkBtn("Rescan", 192, root.Size.Y.Offset - 30, 52, function()
    lastSig = ""
end)

task.spawn(function()
    while true do
        task.wait(1.5)
        pcall(render)
        pcall(refreshLog)
    end
end)
