--[[
    AttackEngine.lua
    Vòng lặp đánh tự động. Chỉ nhận lệnh từ API (StartHit / StopHit / SetTarget).
]]

local AttackEngine = {}
AttackEngine.__index = AttackEngine

function AttackEngine.new(Hub)
    local self = setmetatable({}, AttackEngine)
    self.Hub = Hub
    self._running = false
    self._alive = true
    self._started = false
    self._lastNotify = 0
    self._targetMode = Hub.TargetService.NormalizeTarget(Hub.Config.DefaultTarget, "Both")
    self.Stats = {
        Swings = 0,
        Hits = 0,
        Errors = 0,
        LastSwingAt = 0,
        LastHitAt = 0,
    }
    return self
end

function AttackEngine:IsRunning()
    return self._running
end

function AttackEngine:GetTargetMode()
    return self._targetMode
end

function AttackEngine:_notify(force)
    local api = self.Hub.API
    if not (api and api._NotifyState) then
        return
    end

    local now = os.clock()
    if force or (now - self._lastNotify) >= 0.5 then
        self._lastNotify = now
        api:_NotifyState()
    end
end

function AttackEngine:Start(targetMode)
    if not self._alive then
        return false, "Engine đã bị hủy"
    end

    if targetMode ~= nil then
        local normalized = self.Hub.TargetService.NormalizeTarget(targetMode, nil)
        if not normalized then
            return false, "Đối tượng không hợp lệ (dùng: Enemy, Player hoặc Both)"
        end
        self._targetMode = normalized
    end

    self._running = true
    self.Hub.TokenService:EnsureToken()
    self:_notify(true)
    return true
end

function AttackEngine:Stop()
    self._running = false
    self:_notify(true)
    return true
end

function AttackEngine:SetTarget(targetMode)
    local normalized = self.Hub.TargetService.NormalizeTarget(targetMode, nil)
    if not normalized then
        return false, "Đối tượng không hợp lệ (dùng: Enemy, Player hoặc Both)"
    end
    self._targetMode = normalized
    self:_notify(true)
    return true
end

function AttackEngine:_swing(targets)
    local Hub = self.Hub
    local cfg = Hub.Config
    local tokenService = Hub.TokenService

    local okAttack = pcall(function()
        Hub.RegisterAttack:FireServer(cfg.AttackCooldown)
    end)

    if not okAttack then
        self.Stats.Errors += 1
    end

    self.Stats.Swings += 1
    self.Stats.LastSwingAt = os.clock()

    if cfg.HitDelay > 0 then
        task.wait(cfg.HitDelay)
    end

    if not self._running or not self._alive then
        return
    end

    local token = tokenService:GetToken()
    if not token then
        tokenService:EnsureToken()
        return
    end

    local hitCount = 0

    if cfg.BatchHits then
        -- Chế độ gộp danh sách hit vào arg 2 (cho game dùng hitTable)
        local hitList = {}
        local primaryPart = nil

        for _, target in ipairs(targets) do
            if target.Part and target.Part.Parent then
                primaryPart = primaryPart or target.Part
                table.insert(hitList, { target.Model, target.Part })
            end
        end

        if primaryPart and #hitList > 0 then
            local ok = pcall(function()
                Hub.RegisterHit:FireServer(primaryPart, hitList, nil, token)
            end)
            if ok then
                hitCount = #hitList
            else
                self.Stats.Errors += 1
            end
        end
    else
        -- Mặc định: giữ nguyên format 4 tham số đã hoạt động của bản gốc
        for _, target in ipairs(targets) do
            if not self._running or not self._alive then
                break
            end

            local part = target.Part
            local model = target.Model
            local humanoid = model and model:FindFirstChildOfClass("Humanoid")

            if part and part.Parent and humanoid and humanoid.Health > 0 then
                local ok = pcall(function()
                    Hub.RegisterHit:FireServer(part, {}, nil, token)
                end)
                if ok then
                    hitCount += 1
                else
                    self.Stats.Errors += 1
                end
            end
        end
    end

    if hitCount > 0 then
        self.Stats.Hits += hitCount
        self.Stats.LastHitAt = os.clock()
    end

    -- Làm mới token ở nền nếu sắp/đã hết hạn, không chặn vòng lặp
    if tokenService:IsStale() then
        tokenService:EnsureToken()
    end
end

function AttackEngine:_loop()
    local Hub = self.Hub
    local targetService = Hub.TargetService
    local tokenService = Hub.TokenService

    while self._alive do
        local interval = Hub.Config.LoopInterval
        task.wait(type(interval) == "number" and interval > 0 and interval or 0.06)

        if not self._running or not self._alive then
            continue
        end

        local ok, err = pcall(function()
            local root = targetService:GetLocalRoot()
            if not root then
                return
            end

            local targets = targetService:GetTargets(self._targetMode, root)
            if #targets == 0 then
                self:_notify(false)
                return
            end

            if not tokenService:HasToken() then
                tokenService:EnsureToken()
                self:_notify(false)
                return
            end

            self:_swing(targets)
            self:_notify(false)
        end)

        if not ok then
            self.Stats.Errors += 1
            Hub:Log("Lỗi vòng lặp AttackEngine:", err)
            task.wait(0.25)
        end
    end
end

function AttackEngine:Init()
    if self._started then
        return
    end
    self._started = true
    task.spawn(function()
        self:_loop()
    end)
end

function AttackEngine:Destroy()
    self._running = false
    self._alive = false
end

return AttackEngine
