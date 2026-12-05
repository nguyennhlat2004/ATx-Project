--[[
    UI.lua
    Giao diện thuần View: KHÔNG chứa logic đánh, KHÔNG hook, KHÔNG gọi Remote.
    Chỉ gửi request tới API:
        - StartHit  (kèm Target = "Enemy" | "Player" | "Both")
        - StopHit
        - SetTarget
        - GetStatus
        - Destroy
]]

local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local UI = {}
UI.__index = UI

local TARGET_ORDER = {
    { Key = "Enemy", Label = "Enemy" },
    { Key = "Player", Label = "Player" },
    { Key = "Both", Label = "Cả 2" },
}

local COLORS = {
    Bg = Color3.fromRGB(15, 17, 22),
    Header = Color3.fromRGB(20, 23, 30),
    Accent = Color3.fromRGB(0, 170, 255),
    Button = Color3.fromRGB(36, 40, 50),
    ButtonActive = Color3.fromRGB(0, 110, 190),
    Start = Color3.fromRGB(0, 150, 70),
    Stop = Color3.fromRGB(195, 55, 55),
    Text = Color3.fromRGB(240, 244, 255),
    SubText = Color3.fromRGB(155, 165, 185),
    Stroke = Color3.fromRGB(55, 62, 78),
}

local function corner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 8)
    c.Parent = parent
    return c
end

local function stroke(parent, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color or COLORS.Stroke
    s.Thickness = thickness or 1
    s.Transparency = transparency or 0
    s.Parent = parent
    return s
end

local function resolveGuiParent()
    if type(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then
            return hui
        end
    end

    local okCore = pcall(function()
        local test = Instance.new("Folder")
        test.Parent = CoreGui
        test:Destroy()
    end)
    if okCore then
        return CoreGui
    end

    local lp = game:GetService("Players").LocalPlayer
    return lp:WaitForChild("PlayerGui")
end

function UI.new(Hub)
    local self = setmetatable({}, UI)
    self.Hub = Hub
    self.API = Hub.API
    self._connections = {}
    self._alive = true
    self._selectedTarget = Hub.TargetService.NormalizeTarget(Hub.Config.DefaultTarget, "Both")
    self._targetButtons = {}
    return self
end

function UI:_connect(signal, fn)
    local conn = signal:Connect(fn)
    table.insert(self._connections, conn)
    return conn
end

function UI:_build()
    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "BaiMiaHubUI"
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.DisplayOrder = 999

    if syn and type(syn.protect_gui) == "function" then
        pcall(syn.protect_gui, screenGui)
    end
    screenGui.Parent = resolveGuiParent()
    self.ScreenGui = screenGui

    local frame = Instance.new("Frame")
    frame.Name = "Main"
    frame.Size = UDim2.fromOffset(290, 205)
    frame.Position = UDim2.new(0.5, -145, 0.35, 0)
    frame.BackgroundColor3 = COLORS.Bg
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.Parent = screenGui
    corner(frame, 10)
    stroke(frame, Color3.fromRGB(0, 120, 210), 1, 0.35)
    self.Frame = frame

    -- Header
    local header = Instance.new("Frame")
    header.Name = "Header"
    header.Size = UDim2.new(1, 0, 0, 40)
    header.BackgroundColor3 = COLORS.Header
    header.BorderSizePixel = 0
    header.Active = true
    header.Parent = frame
    corner(header, 10)

    local headerMask = Instance.new("Frame")
    headerMask.Size = UDim2.new(1, 0, 0, 10)
    headerMask.Position = UDim2.new(0, 0, 1, -10)
    headerMask.BackgroundColor3 = COLORS.Header
    headerMask.BorderSizePixel = 0
    headerMask.Parent = header

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -80, 1, 0)
    title.Position = UDim2.fromOffset(12, 0)
    title.BackgroundTransparency = 1
    title.Text = "Bã Mía Hub"
    title.TextColor3 = COLORS.Accent
    title.TextSize = 18
    title.Font = Enum.Font.GothamBold
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    local subtitle = Instance.new("TextLabel")
    subtitle.Size = UDim2.fromOffset(60, 40)
    subtitle.Position = UDim2.new(1, -100, 0, 0)
    subtitle.BackgroundTransparency = 1
    subtitle.Text = "API v2"
    subtitle.TextColor3 = COLORS.SubText
    subtitle.TextSize = 11
    subtitle.Font = Enum.Font.Gotham
    subtitle.TextXAlignment = Enum.TextXAlignment.Right
    subtitle.Parent = header

    local closeBtn = Instance.new("TextButton")
    closeBtn.Name = "Close"
    closeBtn.Size = UDim2.fromOffset(26, 24)
    closeBtn.Position = UDim2.new(1, -32, 0, 8)
    closeBtn.BackgroundColor3 = COLORS.Stop
    closeBtn.Text = "X"
    closeBtn.TextColor3 = COLORS.Text
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 13
    closeBtn.BorderSizePixel = 0
    closeBtn.AutoButtonColor = true
    closeBtn.Parent = header
    corner(closeBtn, 6)

    -- Label chọn đối tượng
    local targetLabel = Instance.new("TextLabel")
    targetLabel.Size = UDim2.new(1, -24, 0, 18)
    targetLabel.Position = UDim2.fromOffset(12, 46)
    targetLabel.BackgroundTransparency = 1
    targetLabel.Text = "Đối tượng:"
    targetLabel.TextColor3 = COLORS.SubText
    targetLabel.TextSize = 12
    targetLabel.Font = Enum.Font.GothamSemibold
    targetLabel.TextXAlignment = Enum.TextXAlignment.Left
    targetLabel.Parent = frame

    -- 3 nút chọn đối tượng: Enemy / Player / Cả 2
    local buttonWidth = 84
    for i, info in ipairs(TARGET_ORDER) do
        local btn = Instance.new("TextButton")
        btn.Name = "Target_" .. info.Key
        btn.Size = UDim2.fromOffset(buttonWidth, 30)
        btn.Position = UDim2.fromOffset(12 + (i - 1) * (buttonWidth + 7), 66)
        btn.BackgroundColor3 = COLORS.Button
        btn.Text = info.Label
        btn.TextColor3 = COLORS.Text
        btn.Font = Enum.Font.GothamSemibold
        btn.TextSize = 13
        btn.BorderSizePixel = 0
        btn.AutoButtonColor = true
        btn.Parent = frame
        corner(btn, 7)
        local btnStroke = stroke(btn, COLORS.Stroke, 1, 0)

        self._targetButtons[info.Key] = { Button = btn, Stroke = btnStroke }

        self:_connect(btn.MouseButton1Click, function()
            self._selectedTarget = info.Key
            -- UI chỉ gửi request SetTarget tới API
            self.API:Request("SetTarget", info.Key)
            self:_renderTargetButtons()
        end)
    end

    -- Nút Start / Stop
    local actionBtn = Instance.new("TextButton")
    actionBtn.Name = "StartStop"
    actionBtn.Size = UDim2.new(1, -24, 0, 38)
    actionBtn.Position = UDim2.fromOffset(12, 106)
    actionBtn.BackgroundColor3 = COLORS.Start
    actionBtn.Text = "Start Hit"
    actionBtn.TextColor3 = COLORS.Text
    actionBtn.Font = Enum.Font.GothamBold
    actionBtn.TextSize = 15
    actionBtn.BorderSizePixel = 0
    actionBtn.AutoButtonColor = true
    actionBtn.Parent = frame
    corner(actionBtn, 8)
    self.ActionButton = actionBtn

    -- Dòng trạng thái
    local statusLabel = Instance.new("TextLabel")
    statusLabel.Name = "Status"
    statusLabel.Size = UDim2.new(1, -24, 0, 36)
    statusLabel.Position = UDim2.fromOffset(12, 150)
    statusLabel.BackgroundTransparency = 1
    statusLabel.Text = "Đang tải trạng thái..."
    statusLabel.TextColor3 = COLORS.SubText
    statusLabel.TextSize = 11
    statusLabel.Font = Enum.Font.Gotham
    statusLabel.TextWrapped = true
    statusLabel.TextXAlignment = Enum.TextXAlignment.Left
    statusLabel.TextYAlignment = Enum.TextYAlignment.Top
    statusLabel.Parent = frame
    self.StatusLabel = statusLabel

    local credit = Instance.new("TextLabel")
    credit.Size = UDim2.new(1, -24, 0, 14)
    credit.Position = UDim2.new(0, 12, 1, -17)
    credit.BackgroundTransparency = 1
    credit.Text = "Request: StartHit(target) / StopHit"
    credit.TextColor3 = Color3.fromRGB(95, 105, 125)
    credit.TextSize = 10
    credit.Font = Enum.Font.Gotham
    credit.TextXAlignment = Enum.TextXAlignment.Left
    credit.Parent = frame

    -- Sự kiện nút Start / Stop: chỉ gửi request
    self:_connect(actionBtn.MouseButton1Click, function()
        local statusRes = self.API:Request("GetStatus")
        local running = statusRes and statusRes.state and statusRes.state.Running

        if running then
            self.API:Request("StopHit")
        else
            self.API:Request("StartHit", { Target = self._selectedTarget })
        end
    end)

    self:_connect(closeBtn.MouseButton1Click, function()
        self.API:Request("StopHit")
        self.API:Request("Destroy")
    end)

    self:_makeDraggable(frame, header)
end

function UI:_makeDraggable(frame, dragHandle)
    local dragging = false
    local dragInput = nil
    local dragStart = nil
    local startPos = nil

    self:_connect(dragHandle.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position

            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    self:_connect(dragHandle.InputChanged, function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    self:_connect(UserInputService.InputChanged, function(input)
        if dragging and input == dragInput and dragStart and startPos then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)
end

function UI:_renderTargetButtons()
    for key, entry in pairs(self._targetButtons) do
        local active = (key == self._selectedTarget)
        entry.Button.BackgroundColor3 = active and COLORS.ButtonActive or COLORS.Button
        entry.Stroke.Color = active and COLORS.Accent or COLORS.Stroke
    end
end

function UI:_render(state)
    if not self._alive or type(state) ~= "table" then
        return
    end

    if state.Target and self._targetButtons[state.Target] then
        self._selectedTarget = state.Target
    end
    self:_renderTargetButtons()

    self.ActionButton.Text = state.Running and "Stop" or "Start Hit"
    self.ActionButton.BackgroundColor3 = state.Running and COLORS.Stop or COLORS.Start

    local tokenText = state.TokenReady and "OK" or "Đang tìm..."
    local hits = (state.Stats and state.Stats.Hits) or 0
    local nearby = state.NearbyTargets or 0
    local runText = state.Running and "ON" or "OFF"

    self.StatusLabel.Text = string.format(
        "Trạng thái: %s (%s)  |  Token: %s\nTrong tầm: %d mục tiêu  |  Tổng hit: %d",
        runText,
        tostring(state.Target or "Both"),
        tokenText,
        nearby,
        hits
    )
    self.StatusLabel.TextColor3 = state.Running and Color3.fromRGB(110, 235, 160) or COLORS.SubText
end

function UI:Init()
    self:_build()
    self:_renderTargetButtons()

    self:_connect(self.API.StateChanged.Event, function(state)
        self:_render(state)
    end)

    local res = self.API:Request("GetStatus")
    if res and res.state then
        self:_render(res.state)
    end
end

function UI:Destroy()
    if not self._alive then
        return
    end
    self._alive = false

    for _, conn in ipairs(self._connections) do
        pcall(function()
            conn:Disconnect()
        end)
    end
    table.clear(self._connections)

    if self.ScreenGui then
        pcall(function()
            self.ScreenGui:Destroy()
        end)
        self.ScreenGui = nil
    end
end

return UI
