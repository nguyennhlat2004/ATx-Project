--[[
    API_Example.lua
    Ví dụ UI tùy chỉnh bên ngoài: KHÔNG có logic đánh / hook / remote.
    Chỉ gửi Request StartHit (Enemy / Player / Both) và StopHit tới BaiMiaAPI.

    Chạy thử:
        loadstring(game:HttpGet("https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/BaiMiaHub/API_Example.lua"))()
]]

-- 1. Khởi động Hub nhưng tắt UI mặc định để dùng UI riêng
getgenv().BaiMiaConfig = {
    AutoShowUI = false,
    DefaultTarget = "Both",
}

local API = loadstring(game:HttpGet("https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/BaiMiaHub.lua"))()

-- 2. Nhận phản hồi request (tùy chọn)
API.ResponseEvent.Event:Connect(function(res)
    print(string.format("[BaiMiaAPI] %s -> ok=%s | %s", tostring(res.action), tostring(res.ok), tostring(res.message)))
end)

-- 3. UI tối giản chỉ bắn request qua API.RequestEvent
local gui = Instance.new("ScreenGui")
gui.Name = "CustomAutoHitUI"
gui.ResetOnSpawn = false
gui.Parent = (type(gethui) == "function" and gethui()) or game:GetService("CoreGui")

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(260, 140)
frame.Position = UDim2.new(0.5, -130, 0.3, 0)
frame.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
frame.Active = true
frame.Draggable = true
frame.Parent = gui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

local selectedTarget = "Both"

local modes = {
    { text = "Enemy", value = "Enemy" },
    { text = "Player", value = "Player" },
    { text = "Cả 2", value = "Both" },
}

for i, m in ipairs(modes) do
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.fromOffset(76, 30)
    btn.Position = UDim2.fromOffset(12 + (i - 1) * 80, 12)
    btn.Text = m.text
    btn.Font = Enum.Font.GothamSemibold
    btn.TextSize = 13
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.BackgroundColor3 = Color3.fromRGB(45, 50, 65)
    btn.Parent = frame
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

    btn.MouseButton1Click:Connect(function()
        selectedTarget = m.value
    end)
end

local startBtn = Instance.new("TextButton")
startBtn.Size = UDim2.fromOffset(114, 36)
startBtn.Position = UDim2.fromOffset(12, 56)
startBtn.Text = "Start Hit"
startBtn.Font = Enum.Font.GothamBold
startBtn.TextSize = 14
startBtn.TextColor3 = Color3.new(1, 1, 1)
startBtn.BackgroundColor3 = Color3.fromRGB(0, 150, 70)
startBtn.Parent = frame
Instance.new("UICorner", startBtn).CornerRadius = UDim.new(0, 6)

local stopBtn = Instance.new("TextButton")
stopBtn.Size = UDim2.fromOffset(114, 36)
stopBtn.Position = UDim2.fromOffset(134, 56)
stopBtn.Text = "Stop"
stopBtn.Font = Enum.Font.GothamBold
stopBtn.TextSize = 14
stopBtn.TextColor3 = Color3.new(1, 1, 1)
stopBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
stopBtn.Parent = frame
Instance.new("UICorner", stopBtn).CornerRadius = UDim.new(0, 6)

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(236, 28)
closeBtn.Position = UDim2.fromOffset(12, 102)
closeBtn.Text = "Đóng UI (giữ nguyên engine)"
closeBtn.Font = Enum.Font.Gotham
closeBtn.TextSize = 12
closeBtn.TextColor3 = Color3.fromRGB(180, 180, 190)
closeBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
closeBtn.Parent = frame
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

-- CHỈ GỬI REQUEST - không chứa bất kỳ logic combat nào
startBtn.MouseButton1Click:Connect(function()
    API.RequestEvent:Fire("StartHit", { Target = selectedTarget })
end)

stopBtn.MouseButton1Click:Connect(function()
    API.RequestEvent:Fire("StopHit")
end)

closeBtn.MouseButton1Click:Connect(function()
    gui:Destroy()
end)
