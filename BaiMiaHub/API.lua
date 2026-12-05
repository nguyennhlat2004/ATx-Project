--[[
    API.lua
    Lớp API duy nhất mà UI hoặc script bên ngoài giao tiếp.

    Ví dụ:
        local API = getgenv().BaiMiaAPI
        API:Request("StartHit", { Target = "Both" })   -- "Enemy" | "Player" | "Both"
        API:Request("StartHit", "Enemy")
        API:Request("StopHit")
        API:StartHit("Player")
        API:StopHit()

    Hoặc bất đồng bộ qua BindableEvent:
        API.RequestEvent:Fire("StartHit", { Target = "Both" })
        API.RequestEvent:Fire("StopHit")
        API.ResponseEvent.Event:Connect(function(res) print(res.ok, res.message) end)
        API.StateChanged.Event:Connect(function(state) print(state.Running, state.Target) end)
]]

local API = {}
API.__index = API

local ACTION_ALIASES = {
    starthit = "StartHit",
    start_hit = "StartHit",
    start = "StartHit",
    on = "StartHit",

    stophit = "StopHit",
    stop_hit = "StopHit",
    stop = "StopHit",
    off = "StopHit",

    settarget = "SetTarget",
    set_target = "SetTarget",
    target = "SetTarget",

    getstatus = "GetStatus",
    get_status = "GetStatus",
    status = "GetStatus",

    refreshtoken = "RefreshToken",
    refresh_token = "RefreshToken",

    setconfig = "SetConfig",
    set_config = "SetConfig",
    config = "SetConfig",

    destroy = "Destroy",
    unload = "Destroy",
    close = "Destroy",
}

local CONFIG_RULES = {
    Range = { type = "number", min = 1, max = 1000 },
    PlayerRange = { type = "number", min = 1, max = 1000 },
    MaxTargetsPerSwing = { type = "number", min = 1, max = 50, integer = true },
    LoopInterval = { type = "number", min = 0.01, max = 1 },
    HitDelay = { type = "number", min = 0, max = 0.5 },
    AttackCooldown = { type = "number", min = 0, max = 10 },
    TokenMaxAge = { type = "number", min = 1, max = 120 },
    IgnoreSameTeam = { type = "boolean" },
    RespectForceField = { type = "boolean" },
    BatchHits = { type = "boolean" },
}

local function normalizeAction(action)
    if type(action) ~= "string" then
        return nil
    end
    local key = action:lower():match("^%s*(.-)%s*$")
    return ACTION_ALIASES[key]
end

local function extractTarget(payload)
    if type(payload) == "string" then
        return payload
    end
    if type(payload) == "table" then
        return payload.Target or payload.target or payload.Mode or payload.mode or payload[1]
    end
    return nil
end

function API.new(Hub)
    local self = setmetatable({}, API)
    self.Hub = Hub
    self.Version = Hub.Version
    self.Targets = {
        Enemy = "Enemy",
        Player = "Player",
        Both = "Both",
    }
    self._alive = true
    self._connections = {}

    self.RequestEvent = Instance.new("BindableEvent")
    self.RequestEvent.Name = "BaiMiaRequest"

    self.ResponseEvent = Instance.new("BindableEvent")
    self.ResponseEvent.Name = "BaiMiaResponse"

    self.StateChanged = Instance.new("BindableEvent")
    self.StateChanged.Name = "BaiMiaStateChanged"

    return self
end

function API:Init()
    local conn = self.RequestEvent.Event:Connect(function(action, payload)
        local response = self:Request(action, payload)
        if self._alive then
            self.ResponseEvent:Fire(response)
        end
    end)
    table.insert(self._connections, conn)
end

function API:GetStatus()
    local Hub = self.Hub
    local engine = Hub.AttackEngine
    local tokenService = Hub.TokenService
    local targetService = Hub.TargetService

    local lastScanAge = os.clock() - (targetService.LastScanAt or 0)
    local nearby = (lastScanAge <= 1) and #targetService.LastTargets or 0

    return {
        Version = self.Version,
        Alive = self._alive,
        Running = engine:IsRunning(),
        Target = engine:GetTargetMode(),
        TokenReady = tokenService:HasToken(),
        TokenAge = tokenService:GetAge(),
        TokenSource = tokenService.Source,
        NearbyTargets = nearby,
        Range = Hub.Config.Range,
        PlayerRange = Hub.Config.PlayerRange,
        Stats = {
            Swings = engine.Stats.Swings,
            Hits = engine.Stats.Hits,
            Errors = engine.Stats.Errors,
            LastHitAt = engine.Stats.LastHitAt,
        },
    }
end

function API:_NotifyState()
    if self._alive then
        pcall(function()
            self.StateChanged:Fire(self:GetStatus())
        end)
    end
end

function API:_applyConfig(tbl)
    if type(tbl) ~= "table" then
        return false, "Config phải là table"
    end

    local cfg = self.Hub.Config
    local applied = {}

    for key, value in pairs(tbl) do
        local rule = CONFIG_RULES[key]
        if rule then
            if rule.type == "number" and type(value) == "number" and value == value then
                local clamped = math.clamp(value, rule.min, rule.max)
                if rule.integer then
                    clamped = math.floor(clamped)
                end
                cfg[key] = clamped
                table.insert(applied, key)
            elseif rule.type == "boolean" and type(value) == "boolean" then
                cfg[key] = value
                table.insert(applied, key)
            end
        end
    end

    return true, applied
end

function API:_dispatch(actionName, payload)
    local Hub = self.Hub
    local engine = Hub.AttackEngine

    if not self._alive then
        return false, "API đã bị hủy"
    end

    if actionName == "StartHit" then
        local rawTarget = extractTarget(payload)
        local target = rawTarget
        if target == nil then
            target = engine:GetTargetMode()
        end

        if type(payload) == "table" then
            self:_applyConfig(payload)
        end

        local ok, err = engine:Start(target)
        if not ok then
            return false, err
        end
        return true, "Đã bật Auto Hit: " .. engine:GetTargetMode()

    elseif actionName == "StopHit" then
        engine:Stop()
        return true, "Đã tắt Auto Hit"

    elseif actionName == "SetTarget" then
        local target = extractTarget(payload)
        local ok, err = engine:SetTarget(target)
        if not ok then
            return false, err
        end
        return true, "Đã đổi đối tượng: " .. engine:GetTargetMode()

    elseif actionName == "GetStatus" then
        return true, "OK"

    elseif actionName == "RefreshToken" then
        Hub.TokenService:EnsureToken(true)
        return true, "Đang làm mới token..."

    elseif actionName == "SetConfig" then
        local ok, result = self:_applyConfig(payload)
        self:_NotifyState()
        if not ok then
            return false, result
        end
        return true, "Đã cập nhật config: " .. table.concat(result, ", ")

    elseif actionName == "Destroy" then
        task.defer(function()
            self:_destroyInternal()
        end)
        return true, "Đã dừng và gỡ Bã Mía Hub"
    end

    return false, "Action không hợp lệ"
end

function API:Request(action, payload)
    local actionName = normalizeAction(action)
    if not actionName then
        return {
            ok = false,
            action = tostring(action),
            message = "Action không hợp lệ. Dùng: StartHit | StopHit | SetTarget | GetStatus | SetConfig | RefreshToken | Destroy",
            state = self._alive and self:GetStatus() or nil,
        }
    end

    local ok, resultOrErr, message = pcall(self._dispatch, self, actionName, payload)
    local success = ok and resultOrErr == true
    local msg = (not ok) and tostring(resultOrErr) or message

    return {
        ok = success,
        action = actionName,
        message = msg,
        state = self._alive and self:GetStatus() or { Alive = false, Running = false },
    }
end

-- Gửi request bất đồng bộ qua BindableEvent (UI chỉ cần gọi hàm này nếu muốn)
function API:Send(action, payload)
    if self._alive then
        self.RequestEvent:Fire(action, payload)
    end
end

-- Shortcut tiện dụng
function API:StartHit(target, options)
    local payload
    if type(options) == "table" then
        payload = {}
        for k, v in pairs(options) do
            payload[k] = v
        end
        if target ~= nil then
            payload.Target = target
        end
    else
        payload = target or options
    end
    return self:Request("StartHit", payload)
end

function API:StopHit()
    return self:Request("StopHit")
end

function API:SetTarget(target)
    return self:Request("SetTarget", target)
end

function API:SetConfig(configTable)
    return self:Request("SetConfig", configTable)
end

function API:_destroyInternal()
    if not self._alive then
        return
    end
    self._alive = false

    local Hub = self.Hub
    Hub.Alive = false

    pcall(function()
        Hub.AttackEngine:Destroy()
    end)
    pcall(function()
        if Hub.UI then
            Hub.UI:Destroy()
        end
    end)
    pcall(function()
        Hub.TokenService:Destroy()
    end)

    for _, conn in ipairs(self._connections) do
        pcall(function()
            conn:Disconnect()
        end)
    end
    table.clear(self._connections)

    self.RequestEvent:Destroy()
    self.ResponseEvent:Destroy()
    self.StateChanged:Destroy()

    if Hub.Env.BaiMiaAPI == self then
        Hub.Env.BaiMiaAPI = nil
    end
end

function API:Destroy()
    return self:Request("Destroy")
end

return API
