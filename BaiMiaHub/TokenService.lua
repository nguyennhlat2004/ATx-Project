--[[
    TokenService.lua
    Chịu trách nhiệm bắt, lưu và làm mới token xác thực đòn đánh.
    Không xử lý UI và không chọn mục tiêu.
]]

local VirtualInputManager = game:GetService("VirtualInputManager")

local TokenService = {}
TokenService.__index = TokenService

local function isToken(v)
    return type(v) == "string" and #v == 8 and v:match("^%x+$") ~= nil
end

local function protect(fn)
    if type(newcclosure) == "function" then
        return newcclosure(fn)
    end
    return fn
end

function TokenService.new(Hub)
    local self = setmetatable({}, TokenService)
    self.Hub = Hub
    self.LastToken = nil
    self.UpdatedAt = 0
    self.Source = nil
    self.Connections = {}
    self._ensuring = false
    self._hooked = false
    self._modulesScanned = false
    self._alive = true
    return self
end

function TokenService:IsToken(v)
    return isToken(v)
end

function TokenService:SetToken(token, source)
    if not isToken(token) then
        return false
    end

    local changed = token ~= self.LastToken
    self.LastToken = token
    self.UpdatedAt = os.clock()
    self.Source = source or self.Source

    if changed then
        self.Hub:Log("Token cập nhật từ:", self.Source)
        if self.Hub.API and self.Hub.API._NotifyState then
            self.Hub.API:_NotifyState()
        end
    end

    return true
end

function TokenService:HasToken()
    return self.LastToken ~= nil
end

function TokenService:GetToken()
    return self.LastToken
end

function TokenService:GetAge()
    if not self.LastToken then
        return math.huge
    end
    return os.clock() - self.UpdatedAt
end

function TokenService:IsStale()
    return (not self.LastToken) or (self:GetAge() > self.Hub.Config.TokenMaxAge)
end

function TokenService:_scanArgs(args, source)
    if type(args) ~= "table" then
        return false
    end

    -- Ưu tiên arg thứ 4 (chuẩn RegisterHit: part, hitList, nil, token)
    if isToken(args[4]) then
        return self:SetToken(args[4], source)
    end

    for i = 1, #args do
        local v = args[i]
        if isToken(v) then
            return self:SetToken(v, source)
        elseif type(v) == "table" then
            for _, sub in pairs(v) do
                if isToken(sub) then
                    return self:SetToken(sub, source)
                end
            end
        end
    end

    return false
end

function TokenService:_hookMetatable()
    if type(getrawmetatable) ~= "function" then
        self.Hub:Log("Executor không hỗ trợ getrawmetatable")
        return
    end

    local ok, mt = pcall(getrawmetatable, game)
    if not ok or type(mt) ~= "table" then
        return
    end

    pcall(setreadonly, mt, false)

    self._mt = mt
    self._oldNamecall = mt.__namecall
    self._oldIndex = mt.__index
    self._oldNewIndex = mt.__newindex

    local service = self
    local oldNamecall = self._oldNamecall
    local Hub = self.Hub

    local namecallHook = protect(function(obj, ...)
        local method = (type(getnamecallmethod) == "function") and getnamecallmethod() or nil
        local fromOurScript = (type(checkcaller) == "function") and checkcaller()

        if not fromOurScript then
            if method == "FireServer" then
                if obj == Hub.RegisterHit or obj == Hub.RegisterAttack then
                    service:_scanArgs({ ... }, "FireServer")
                end
            elseif method == "InvokeServer" then
                service:_scanArgs({ ... }, "InvokeArgs")
                local results = { oldNamecall(obj, ...) }
                service:_scanArgs(results, "InvokeResult")
                return unpack(results)
            end
        end

        return oldNamecall(obj, ...)
    end)

    mt.__namecall = namecallHook
    self._namecallHook = namecallHook

    -- Chi bat khi nguoi dung chu dong cau hinh vi hook __index/__newindex toan cuc rat nang
    if Hub.Config.HookIndexMetamethods then
        local oldIndex = self._oldIndex
        local oldNewIndex = self._oldNewIndex

        local indexHook = protect(function(obj, key)
            local value = oldIndex(obj, key)
            if isToken(value) then
                service:SetToken(value, "__index")
            end
            return value
        end)

        local newIndexHook = protect(function(obj, key, value)
            if isToken(value) then
                service:SetToken(value, "__newindex")
            end
            return oldNewIndex(obj, key, value)
        end)

        mt.__index = indexHook
        mt.__newindex = newIndexHook
        self._indexHook = indexHook
        self._newIndexHook = newIndexHook
    end

    pcall(setreadonly, mt, true)
    self._hooked = true
end

function TokenService:_watchRemote(remote)
    if not (remote and remote:IsA("RemoteEvent")) then
        return
    end
    if self._watchedRemotes and self._watchedRemotes[remote] then
        return
    end

    self._watchedRemotes = self._watchedRemotes or {}
    self._watchedRemotes[remote] = true

    pcall(function()
        local conn = remote.OnClientEvent:Connect(function(...)
            if not self._alive then
                return
            end
            self:_scanArgs({ ... }, "OnClientEvent")
        end)
        table.insert(self.Connections, conn)
    end)
end

function TokenService:_hookRemotes()
    for _, remote in ipairs(self.Hub.Net:GetDescendants()) do
        self:_watchRemote(remote)
    end

    local conn = self.Hub.Net.DescendantAdded:Connect(function(desc)
        if self._alive then
            self:_watchRemote(desc)
        end
    end)
    table.insert(self.Connections, conn)
end

function TokenService:Init()
    self:_hookMetatable()
    self:_hookRemotes()
end

function TokenService:_inspectValue(value, depth, visited)
    if not self._alive then
        return nil
    end
    if isToken(value) then
        return value
    end
    if depth <= 0 then
        return nil
    end

    local valueType = type(value)

    if valueType == "function" then
        if visited[value] then
            return nil
        end
        visited[value] = true

        if type(islclosure) == "function" and not islclosure(value) then
            return nil
        end

        if debug and type(debug.getupvalues) == "function" then
            local ok, upvalues = pcall(debug.getupvalues, value)
            if ok and type(upvalues) == "table" then
                for _, uv in pairs(upvalues) do
                    local found = self:_inspectValue(uv, depth - 1, visited)
                    if found then
                        return found
                    end
                end
            end
        end

        if debug and type(debug.getconstants) == "function" then
            local ok, constants = pcall(debug.getconstants, value)
            if ok and type(constants) == "table" then
                for _, cv in ipairs(constants) do
                    if isToken(cv) then
                        return cv
                    end
                end
            end
        end
    elseif valueType == "table" then
        if visited[value] then
            return nil
        end
        visited[value] = true

        for _, v in pairs(value) do
            local found = self:_inspectValue(v, depth - 1, visited)
            if found then
                return found
            end
        end
    end

    return nil
end

function TokenService:_tryInspect(root, depth, source)
    local ok, found = pcall(self._inspectValue, self, root, depth or 2, {})
    if ok and found then
        self:SetToken(found, source)
        return true
    end
    return false
end

function TokenService:ScanModules()
    if self._modulesScanned then
        return self:HasToken()
    end
    self._modulesScanned = true

    for _, module in ipairs(self.Hub.ReplicatedStorage:GetDescendants()) do
        if module:IsA("ModuleScript") and not self:HasToken() then
            local ok, loaded = pcall(require, module)
            if ok and type(loaded) == "table" then
                self:_tryInspect(loaded, 2, "Module:" .. module.Name)
            end
        end
        if self:HasToken() then
            break
        end
    end

    return self:HasToken()
end

function TokenService:ScanLocalScripts()
    if type(getsenv) ~= "function" then
        return false
    end

    local player = self.Hub.LocalPlayer
    local roots = {
        player:FindFirstChildOfClass("PlayerScripts"),
        player:FindFirstChildOfClass("PlayerGui"),
        player.Character,
    }

    for _, root in ipairs(roots) do
        if root then
            for _, scriptObj in ipairs(root:GetDescendants()) do
                if scriptObj:IsA("LocalScript") or scriptObj:IsA("ModuleScript") then
                    local ok, scriptEnv = pcall(getsenv, scriptObj)
                    if ok and type(scriptEnv) == "table" then
                        if self:_tryInspect(scriptEnv, 2, "Env:" .. scriptObj.Name) then
                            return true
                        end
                    end
                end
            end
        end
    end

    return false
end

function TokenService:ScanGC()
    if type(getgc) ~= "function" then
        return false
    end

    local ok, gcObjects = pcall(getgc, true)
    if not ok or type(gcObjects) ~= "table" then
        return false
    end

    local visited = {}
    local budget = 4000

    for _, obj in ipairs(gcObjects) do
        budget = budget - 1
        if budget <= 0 or self:HasToken() or not self._alive then
            break
        end

        local t = type(obj)
        if t == "function" or t == "table" then
            local okScan, found = pcall(self._inspectValue, self, obj, 1, visited)
            if okScan and found then
                self:SetToken(found, "GC")
                return true
            end
        end
    end

    return false
end

function TokenService:TriggerAttack()
    for _ = 1, 6 do
        if not self._alive or self:HasToken() then
            return self:HasToken()
        end
        pcall(function()
            self.Hub.RegisterAttack:FireServer(self.Hub.Config.AttackCooldown)
        end)
        task.wait(0.1)
    end
    return self:HasToken()
end

function TokenService:VirtualClick()
    local screenGui = self.Hub.UI and self.Hub.UI.ScreenGui
    local wasEnabled = screenGui and screenGui.Enabled

    -- Tạm ẩn UI của Hub trong lúc click ảo để không bấm nhầm vào nút UI
    if screenGui then
        screenGui.Enabled = false
    end

    local camera = workspace.CurrentCamera
    local x, y = 10, 60
    if camera then
        local vp = camera.ViewportSize
        x = math.max(10, math.floor(vp.X - 15))
        y = math.max(60, math.floor(vp.Y - 15))
    end

    for _ = 1, 4 do
        if not self._alive or not self:IsStale() then
            break
        end

        pcall(function()
            VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
            task.wait(0.05)
            VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
        end)

        if self:IsStale() and type(mouse1click) == "function" then
            pcall(mouse1click)
        end

        task.wait(0.2)
    end

    if screenGui and self._alive and wasEnabled ~= nil then
        screenGui.Enabled = wasEnabled
    end

    return self:HasToken()
end

function TokenService:EnsureToken(force)
    if not self._alive then
        return
    end
    if self._ensuring then
        return
    end
    if not force and not self:IsStale() then
        return
    end

    self._ensuring = true

    task.spawn(function()
        local ok, err = pcall(function()
            local hadNoToken = not self:HasToken()

            if hadNoToken then
                self:ScanLocalScripts()
            end

            if not self:HasToken() then
                self:ScanModules()
            end

            if not self:HasToken() then
                self:TriggerAttack()
            end

            -- Click ảo kích hoạt controller combat của game để lấy token mới nhất
            if self._alive and (not self:HasToken() or self:IsStale()) then
                self:VirtualClick()
            end

            if hadNoToken and not self:HasToken() and self._alive then
                self:ScanGC()
            end

            if self.Hub.API and self.Hub.API._NotifyState then
                self.Hub.API:_NotifyState()
            end
        end)

        self._ensuring = false
        if not ok then
            self.Hub:Log("Lỗi EnsureToken:", err)
        end
    end)
end

function TokenService:Destroy()
    self._alive = false

    for _, conn in ipairs(self.Connections) do
        pcall(function()
            conn:Disconnect()
        end)
    end
    table.clear(self.Connections)

    if self._hooked and self._mt then
        pcall(function()
            local mt = self._mt
            setreadonly(mt, false)

            -- Chỉ khôi phục nếu hook hiện tại vẫn là của Hub (tránh ghi đè script khác chạy sau)
            if mt.__namecall == self._namecallHook then
                mt.__namecall = self._oldNamecall
            end
            if self._indexHook and mt.__index == self._indexHook then
                mt.__index = self._oldIndex
            end
            if self._newIndexHook and mt.__newindex == self._newIndexHook then
                mt.__newindex = self._oldNewIndex
            end

            setreadonly(mt, true)
        end)
    end

    self._hooked = false
end

return TokenService
