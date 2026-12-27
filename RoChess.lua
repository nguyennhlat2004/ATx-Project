local Players = game:GetService("Players")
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

local CELL = 46
local FLIP = false
local turn = "w"
local turnOverride = nil
local prevGrid = nil
local lastMove = nil
local lastSig = ""
local apiCache = {}
local apiBusy = false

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
    if not board then return nil end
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
    return grid
end

local function detectMove(grid)
    if not prevGrid then return end
    local arrivalSq, moverColor, fromSq = nil, nil, nil
    for sq, g in pairs(grid) do
        local p = prevGrid[sq]
        if not p or p.fen ~= g.fen then
            local isWhite = g.fen ~= string.lower(g.fen)
            if not moverColor then
                moverColor = isWhite and "w" or "b"
                arrivalSq = sq
            end
        end
    end
    if not moverColor then return end
    for sq, g in pairs(prevGrid) do
        local cur = grid[sq]
        local wasMover = (g.fen ~= string.lower(g.fen)) == (moverColor == "w")
        if wasMover and (not cur or cur.fen ~= g.fen) and sq ~= arrivalSq then
            fromSq = sq
            if string.upper(g.fen) == "K" then break end
        end
    end
    lastMove = { from = fromSq, to = arrivalSq }
    turn = moverColor == "w" and "b" or "w"
    turnOverride = nil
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
    return table.concat(rows, "/") .. " " .. (turnOverride or turn) .. " " .. cast .. " - 0 1"
end

local function winFrac(cp)
    return 1 / (1 + 10 ^ (-cp / 400))
end

local function fenEncode(fen)
    return (string.gsub(fen, " ", "%%20"))
end

local gui = Instance.new("ScreenGui")
gui.Name = "RoChess"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = PG

local W = CELL * 8 + 16 + 210 + 24
local H = 30 + CELL * 8 + 96
local root = Instance.new("Frame")
root.Size = UDim2.fromOffset(W, H)
root.Position = UDim2.new(0.5, -W / 2, 0.5, -H / 2)
root.BackgroundColor3 = Color3.fromRGB(24, 21, 17)
root.BorderSizePixel = 0
root.Active = true
pcall(function() root.Draggable = true end)
root.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 14)
corner.Parent = root

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(90, 74, 38)
stroke.Thickness = 1.4
stroke.Transparency = 0.35
stroke.Parent = root

local title = Instance.new("TextLabel")
title.Size = UDim2.new(0, 200, 0, 28)
title.Position = UDim2.new(0, 16, 0, 4)
title.BackgroundTransparency = 1
title.Text = "♞  RoChess"
title.TextColor3 = Color3.fromRGB(240, 197, 90)
title.Font = Enum.Font.GothamBold
title.TextSize = 16
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = root

local turnBtn = Instance.new("TextButton")
turnBtn.Size = UDim2.new(0, 110, 0, 24)
turnBtn.Position = UDim2.new(1, -126, 0, 6)
turnBtn.BackgroundColor3 = Color3.fromRGB(36, 32, 26)
turnBtn.TextColor3 = Color3.fromRGB(235, 228, 214)
turnBtn.Font = Enum.Font.GothamBold
turnBtn.TextSize = 11
turnBtn.Text = "Lượt: Trắng"
turnBtn.BorderSizePixel = 0
turnBtn.Parent = root

local turnCorner = Instance.new("UICorner")
turnCorner.CornerRadius = UDim.new(0, 8)
turnCorner.Parent = turnBtn

local barTrack = Instance.new("Frame")
barTrack.Size = UDim2.fromOffset(12, CELL * 8)
barTrack.Position = UDim2.fromOffset(12, 34)
barTrack.BackgroundColor3 = Color3.fromRGB(17, 15, 13)
barTrack.BorderSizePixel = 0
barTrack.Parent = root

local barCorner = Instance.new("UICorner")
barCorner.CornerRadius = UDim.new(0, 6)
barCorner.Parent = barTrack

local barWhite = Instance.new("Frame")
barWhite.Size = UDim2.new(1, 0, 0.5, 0)
barWhite.Position = UDim2.new(0, 0, 1, 0)
barWhite.AnchorPoint = Vector2.new(0, 1)
barWhite.BackgroundColor3 = Color3.fromRGB(235, 232, 225)
barWhite.BorderSizePixel = 0
barWhite.Parent = barTrack

local barWhiteCorner = Instance.new("UICorner")
barWhiteCorner.CornerRadius = UDim.new(0, 6)
barWhiteCorner.Parent = barWhite

local boardFrame = Instance.new("Frame")
boardFrame.Size = UDim2.fromOffset(CELL * 8, CELL * 8)
boardFrame.Position = UDim2.fromOffset(34, 34)
boardFrame.BackgroundColor3 = Color3.fromRGB(70, 58, 46)
boardFrame.BorderSizePixel = 0
boardFrame.Parent = root

local boardCorner = Instance.new("UICorner")
boardCorner.CornerRadius = UDim.new(0, 8)
boardCorner.Parent = boardFrame

local boardStroke = Instance.new("UIStroke")
boardStroke.Color = Color3.fromRGB(60, 50, 38)
boardStroke.Thickness = 2
boardStroke.Parent = boardFrame

local cells = {}
for row = 1, 8 do
    for col = 1, 8 do
        local cell = Instance.new("Frame")
        cell.Size = UDim2.fromOffset(CELL, CELL)
        cell.Position = UDim2.fromOffset((col - 1) * CELL, (row - 1) * CELL)
        cell.BackgroundColor3 = (row + col) % 2 == 0 and Color3.fromRGB(236, 220, 190) or Color3.fromRGB(150, 111, 78)
        cell.BorderSizePixel = 0
        cell.Parent = boardFrame
        local tag = Instance.new("TextLabel")
        tag.Size = UDim2.new(1, 0, 0, 10)
        tag.Position = UDim2.new(0, 0, 1, -10)
        tag.BackgroundTransparency = 1
        tag.Text = string.sub("abcdefgh", col, col) .. (9 - row)
        tag.TextSize = 8
        tag.TextColor3 = (row + col) % 2 == 0 and Color3.fromRGB(150, 111, 78) or Color3.fromRGB(236, 220, 190)
        tag.Font = Enum.Font.Gotham
        tag.Parent = cell
        cells[string.sub("abcdefgh", col, col) .. (9 - row)] = cell
    end
end

local RX = 34 + CELL * 8 + 14
local engLbl = Instance.new("TextLabel")
engLbl.Size = UDim2.new(0, 200, 0, 14)
engLbl.Position = UDim2.fromOffset(RX, 36)
engLbl.BackgroundTransparency = 1
engLbl.Text = "ENGINE"
engLbl.TextColor3 = Color3.fromRGB(130, 120, 105)
engLbl.Font = Enum.Font.GothamBold
engLbl.TextSize = 10
engLbl.TextXAlignment = Enum.TextXAlignment.Left
engLbl.Parent = root

local evalLbl = Instance.new("TextLabel")
evalLbl.Size = UDim2.new(0, 200, 0, 30)
evalLbl.Position = UDim2.fromOffset(RX, 50)
evalLbl.BackgroundTransparency = 1
evalLbl.Text = "—"
evalLbl.TextColor3 = Color3.fromRGB(240, 197, 90)
evalLbl.Font = Enum.Font.GothamBold
evalLbl.TextSize = 24
evalLbl.TextXAlignment = Enum.TextXAlignment.Left
evalLbl.Parent = root

local bestLbl = Instance.new("TextLabel")
bestLbl.Size = UDim2.new(0, 200, 0, 14)
bestLbl.Position = UDim2.fromOffset(RX, 88)
bestLbl.BackgroundTransparency = 1
bestLbl.Text = "NƯỚC TỐT NHẤT"
bestLbl.TextColor3 = Color3.fromRGB(130, 120, 105)
bestLbl.Font = Enum.Font.GothamBold
bestLbl.TextSize = 10
bestLbl.TextXAlignment = Enum.TextXAlignment.Left
bestLbl.Parent = root

local moveLbl = Instance.new("TextLabel")
moveLbl.Size = UDim2.new(0, 200, 0, 34)
moveLbl.Position = UDim2.fromOffset(RX, 102)
moveLbl.BackgroundTransparency = 1
moveLbl.Text = "…"
moveLbl.TextColor3 = Color3.fromRGB(96, 190, 120)
moveLbl.Font = Enum.Font.GothamBold
moveLbl.TextSize = 26
moveLbl.TextXAlignment = Enum.TextXAlignment.Left
moveLbl.Parent = root

local contLbl = Instance.new("TextLabel")
contLbl.Size = UDim2.new(0, 200, 0, 26)
contLbl.Position = UDim2.fromOffset(RX, 138)
contLbl.BackgroundTransparency = 1
contLbl.Text = ""
contLbl.TextColor3 = Color3.fromRGB(150, 140, 125)
contLbl.Font = Enum.Font.Code
contLbl.TextSize = 10
contLbl.TextXAlignment = Enum.TextXAlignment.Left
contLbl.TextWrapped = true
contLbl.Parent = root

local fenLbl = Instance.new("TextLabel")
fenLbl.Size = UDim2.new(0, 200, 0, 66)
fenLbl.Position = UDim2.fromOffset(RX, 168)
fenLbl.BackgroundColor3 = Color3.fromRGB(19, 17, 15)
fenLbl.TextColor3 = Color3.fromRGB(140, 150, 135)
fenLbl.Font = Enum.Font.Code
fenLbl.TextSize = 9
fenLbl.TextXAlignment = Enum.TextXAlignment.Left
fenLbl.TextYAlignment = Enum.TextYAlignment.Top
fenLbl.TextWrapped = true
fenLbl.Text = ""
fenLbl.Parent = root

local fenCorner = Instance.new("UICorner")
fenCorner.CornerRadius = UDim.new(0, 8)
fenCorner.Parent = fenLbl

local statLbl = Instance.new("TextLabel")
statLbl.Size = UDim2.new(0, CELL * 8, 0, 16)
statLbl.Position = UDim2.fromOffset(34, 34 + CELL * 8 + 8)
statLbl.BackgroundTransparency = 1
statLbl.Text = "chờ bàn cờ…"
statLbl.TextColor3 = Color3.fromRGB(130, 120, 105)
statLbl.Font = Enum.Font.Gotham
statLbl.TextSize = 11
statLbl.TextXAlignment = Enum.TextXAlignment.Left
statLbl.Parent = root

local function mkBtn(text, x, y, w, parent)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, w, 0, 26)
    b.Position = UDim2.new(0, x, 0, y)
    b.BackgroundColor3 = Color3.fromRGB(226, 177, 60)
    b.TextColor3 = Color3.fromRGB(34, 26, 6)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 10
    b.Text = text
    b.BorderSizePixel = 0
    b.Parent = parent
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 8)
    c.Parent = b
    return b
end

local function clearCellArt(cell)
    for _, c in ipairs(cell:GetChildren()) do
        if not c:IsA("TextLabel") then c:Destroy() end
    end
end

local function clearBoardArt()
    for _, cell in pairs(cells) do clearCellArt(cell) end
    for _, c in ipairs(boardFrame:GetChildren()) do
        if c.Name == "glArrow" or c.Name == "glDot" then c:Destroy() end
    end
end

local function overlay(cell, color, z)
    local f = Instance.new("Frame")
    f.Name = "ov"
    f.Size = UDim2.fromScale(1, 1)
    f.BackgroundColor3 = color
    f.BackgroundTransparency = 0.55
    f.BorderSizePixel = 0
    f.ZIndex = z or 3
    f.Parent = cell
    return f
end

local function centerOf(sq)
    local col = string.find("abcdefgh", string.sub(sq, 1, 1))
    local rank = tonumber(string.sub(sq, 2))
    return (col - 0.5) * CELL, (9 - rank - 0.5) * CELL
end

local function drawArrow(fromSq, toSq)
    local x1, y1 = centerOf(fromSq)
    local x2, y2 = centerOf(toSq)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 20 then return end
    local ang = math.deg(math.atan2(dy, dx))
    local line = Instance.new("Frame")
    line.Name = "glArrow"
    line.AnchorPoint = Vector2.new(0.5, 0.5)
    line.Position = UDim2.fromOffset(x1 + dx / 2, y1 + dy / 2)
    line.Size = UDim2.fromOffset(len - 16, 5)
    line.BackgroundColor3 = Color3.fromRGB(60, 170, 90)
    line.BackgroundTransparency = 0.15
    line.BorderSizePixel = 0
    line.Rotation = ang
    line.ZIndex = 6
    line.Parent = boardFrame
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 3)
    c.Parent = line
    local head = Instance.new("Frame")
    head.Name = "glDot"
    head.AnchorPoint = Vector2.new(0.5, 0.5)
    head.Position = UDim2.fromOffset(x2, y2)
    head.Size = UDim2.fromOffset(13, 13)
    head.BackgroundColor3 = Color3.fromRGB(60, 170, 90)
    head.BackgroundTransparency = 0.1
    head.BorderSizePixel = 0
    head.ZIndex = 6
    head.Rotation = 45
    head.Parent = boardFrame
    local hc = Instance.new("UICorner")
    hc.CornerRadius = UDim.new(0, 3)
    hc.Parent = head
end

local function askApi(fen)
    if apiBusy or apiCache[fen] then
        local c = apiCache[fen]
        if c then
            evalLbl.Text = c.txt
            moveLbl.Text = c.mv
            contLbl.Text = c.cont
            if c.cp then barWhite.Size = UDim2.new(1, 0, winFrac(c.cp), 0) end
            if c.from and c.to then
                clearBoardArt()
                overlay(cells[c.from], Color3.fromRGB(60, 170, 90), 4)
                overlay(cells[c.to], Color3.fromRGB(60, 170, 90), 4)
                drawArrow(c.from, c.to)
            end
        end
        return
    end
    apiBusy = true
    task.spawn(function()
        local url = "https://stockfish.online/api/s/v2.php?action=eval&depth=13&fen=" .. fenEncode(fen)
        local ok, body = pcall(function() return game:HttpGet(url) end)
        local data = nil
        if ok and type(body) == "string" then
            local ok2, dec = pcall(function() return HttpService:JSONDecode(body) end)
            if ok2 then data = dec end
        end
        if not (data and data.success and data.bestmove) then
            local url2 = "https://lichess.org/api/cloud-eval?fen=" .. fenEncode(fen) .. "&multiPv=1"
            local ok3, body2 = pcall(function() return game:HttpGet(url2) end)
            if ok3 and type(body2) == "string" then
                local ok4, dec2 = pcall(function() return HttpService:JSONDecode(body2) end)
                if ok4 and dec2 and dec2.pvs and dec2.pvs[1] and dec2.pvs[1].moves then
                    data = { success = true, bestmove = dec2.pvs[1].moves, continuation = string.sub(dec2.pvs[1].moves, 6, 40), evaluation = ((dec2.pvs[1].cp or 0) / 100) }
                end
            end
        end
        if data and data.success and data.bestmove then
            local cp = nil
            local txt
            if data.mate then
                cp = data.mate > 0 and 2000 or -2000
                txt = (data.mate > 0 and "TRẮNG #" or "ĐEN #") .. math.abs(data.mate)
            else
                cp = math.clamp((data.evaluation or 0) * 100, -2000, 2000)
                local v = data.evaluation or 0
                txt = v > 0 and ("+" .. string.format("%.2f", v)) or string.format("%.2f", v)
            end
            local mv = string.match(tostring(data.bestmove), "[a-h][1-8][a-h][1-8]%w?") or tostring(data.bestmove)
            local pretty = string.sub(mv, 1, 2) .. " → " .. string.sub(mv, 3, 4)
            local fromSq, toSq = string.sub(mv, 1, 2), string.sub(mv, 3, 4)
            apiCache[fen] = { txt = txt, mv = pretty, cont = data.continuation or "", cp = cp, from = fromSq, to = toSq }
            evalLbl.Text = txt
            moveLbl.Text = pretty
            contLbl.Text = data.continuation or ""
            barWhite.Size = UDim2.new(1, 0, winFrac(cp), 0)
            clearBoardArt()
            if cells[fromSq] and cells[toSq] then
                overlay(cells[fromSq], Color3.fromRGB(60, 170, 90), 4)
                overlay(cells[toSq], Color3.fromRGB(60, 170, 90), 4)
                drawArrow(fromSq, toSq)
            end
            statLbl.Text = "engine đã trả lời"
        else
            statLbl.Text = "API chưa trả lời (thử bấm Tính lại)"
        end
        apiBusy = false
    end)
end

local function render()
    local grid = readGrid()
    if not grid or not next(grid) then
        if lastSig ~= "" then statLbl.Text = "bàn game đang ẩn — giữ thế cũ" end
        return
    end
    local sig = {}
    for sq, g in pairs(grid) do table.insert(sig, sq .. g.fen) end
    table.sort(sig)
    sig = table.concat(sig, ",")
    if sig == lastSig then return end
    local fresh = lastSig ~= ""
    lastSig = sig
    detectMove(grid)
    prevGrid = grid
    clearBoardArt()
    for sq, cell in pairs(cells) do clearCellArt(cell) end
    for sq, g in pairs(grid) do
        local cell = cells[sq]
        if cell then
            local img = Instance.new("ImageLabel")
            img.Name = "pc"
            img.Size = UDim2.fromScale(.9, .9)
            img.Position = UDim2.new(.05, 0, .05, 0)
            img.BackgroundTransparency = 1
            img.Image = g.img.Image
            img.ZIndex = 2
            img.Parent = cell
        end
    end
    if lastMove and cells[lastMove.from] and cells[lastMove.to] then
        overlay(cells[lastMove.from], Color3.fromRGB(230, 190, 70), 3)
        overlay(cells[lastMove.to], Color3.fromRGB(230, 190, 70), 3)
    end
    local fen = toFen(grid)
    fenLbl.Text = fen
    local nw, nb = 0, 0
    for _, g in pairs(grid) do
        if g.fen == string.lower(g.fen) then nb = nb + 1 else nw = nw + 1 end
    end
    local turnTxt = (turnOverride or turn) == "w" and "Trắng" or "Đen"
    turnBtn.Text = "Lượt: " .. turnTxt
    statLbl.Text = string.format("%d trắng · %d đen", nw, nb)
    if fresh then askApi(fen) end
end

turnBtn.MouseButton1Click:Connect(function()
    turnOverride = (turnOverride or turn) == "w" and "b" or "w"
    local grid = readGrid()
    if grid then
        local fen = toFen(grid)
        fenLbl.Text = fen
        turnBtn.Text = "Lượt: " .. (turnOverride == "w" and "Trắng" or "Đen")
        askApi(fen)
    end
end)

mkBtn("Tính nước", 34, H - 36, 78, root).MouseButton1Click:Connect(function()
    local grid = readGrid()
    if grid then askApi(toFen(grid)) end
end)

mkBtn("Copy FEN", 118, H - 36, 74, root).MouseButton1Click:Connect(function()
    local grid = readGrid()
    if grid then statLbl.Text = clip(toFen(grid)) and "đã copy FEN" or "không có clipboard" end
end)

mkBtn("Lật", 198, H - 36, 44, root).MouseButton1Click:Connect(function()
    FLIP = not FLIP
    lastSig = ""
    statLbl.Text = FLIP and "đã lật hướng đọc (đen dưới)" or "hướng chuẩn (trắng dưới)"
end)

mkBtn("Rescan", 248, H - 36, 56, root).MouseButton1Click:Connect(function()
    lastSig = ""
    prevGrid = nil
    lastMove = nil
end)

task.spawn(function()
    while true do
        task.wait(1.5)
        pcall(render)
    end
end)
