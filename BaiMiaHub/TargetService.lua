--[[
    TargetService.lua
    Quản lý và lọc mục tiêu: Enemy / Player / Both (loại trừ LocalPlayer).
    Không gửi remote và không chứa logic UI.
]]

local Players = game:GetService("Players")

local TargetService = {}
TargetService.__index = TargetService

local ALIASES = {
    enemy = "Enemy",
    enemies = "Enemy",
    mob = "Enemy",
    mobs = "Enemy",
    npc = "Enemy",
    npcs = "Enemy",
    quai = "Enemy",

    player = "Player",
    players = "Player",
    pvp = "Player",
    nguoi = "Player",

    both = "Both",
    all = "Both",
    ca2 = "Both",
    ["ca 2"] = "Both",
    tatca = "Both",
    ["enemy+player"] = "Both",
    enemyplayer = "Both",
    enemy_player = "Both",
}

function TargetService.new(Hub)
    local self = setmetatable({}, TargetService)
    self.Hub = Hub
    self.LastTargets = {}
    self.LastScanAt = 0
    return self
end

function TargetService.NormalizeTarget(target, fallback)
    if type(target) ~= "string" then
        return fallback
    end

    local key = target:lower():match("^%s*(.-)%s*$")
    if key == "" then
        return fallback
    end

    return ALIASES[key] or fallback
end

function TargetService:IsValidTarget(target)
    return self.NormalizeTarget(target, nil) ~= nil
end

function TargetService:GetHitPart(model, hrp)
    local part = model:FindFirstChild("LeftHand")
        or model:FindFirstChild("Left Arm")
        or hrp
        or model:FindFirstChild("Head")

    if part and part:IsA("BasePart") then
        return part
    end
    return nil
end

function TargetService:_checkModel(model, origin, maxDist, isPlayer)
    if not model or not model:IsA("Model") then
        return nil
    end

    local localPlayer = self.Hub.LocalPlayer

    if isPlayer then
        -- Loại trừ chính bản thân (ví dụ workspace.Characters.TkGqyO16752)
        if model == localPlayer.Character or model.Name == localPlayer.Name then
            return nil
        end

        local player = Players:GetPlayerFromCharacter(model)
        if player == localPlayer then
            return nil
        end

        if self.Hub.Config.IgnoreSameTeam and player and localPlayer.Team ~= nil then
            if player.Team == localPlayer.Team and not localPlayer.Neutral then
                return nil
            end
        end

        if self.Hub.Config.RespectForceField and model:FindFirstChildOfClass("ForceField") then
            return nil
        end
    end

    local humanoid = model:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 then
        return nil
    end

    local hrp = model:FindFirstChild("HumanoidRootPart")
    if not hrp or not hrp:IsA("BasePart") then
        return nil
    end

    local distance = (hrp.Position - origin).Magnitude
    if distance > maxDist then
        return nil
    end

    local hitPart = self:GetHitPart(model, hrp)
    if not hitPart then
        return nil
    end

    return {
        Model = model,
        Part = hitPart,
        Root = hrp,
        Distance = distance,
        Kind = isPlayer and "Player" or "Enemy",
    }
end

function TargetService:GetLocalRoot()
    local char = self.Hub.LocalPlayer.Character
    if not char then
        return nil
    end

    local humanoid = char:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 then
        return nil
    end

    local hrp = char:FindFirstChild("HumanoidRootPart")
    if hrp and hrp:IsA("BasePart") then
        return hrp
    end

    return nil
end

function TargetService:GetTargets(mode, origin)
    mode = self.NormalizeTarget(mode, self.Hub.Config.DefaultTarget) or "Both"

    local root = origin or self:GetLocalRoot()
    if not root then
        self.LastTargets = {}
        return {}
    end

    local originPos = (typeof(origin) == "Vector3") and origin or root.Position
    local cfg = self.Hub.Config
    local targets = {}
    local seen = {}

    local wantEnemy = (mode == "Enemy" or mode == "Both")
    local wantPlayer = (mode == "Player" or mode == "Both")

    if wantEnemy then
        local enemiesFolder = workspace:FindFirstChild("Enemies")
        if enemiesFolder then
            for _, model in ipairs(enemiesFolder:GetChildren()) do
                seen[model] = true
                local entry = self:_checkModel(model, originPos, cfg.Range, false)
                if entry then
                    table.insert(targets, entry)
                end
            end
        end
    end

    if wantPlayer then
        local charactersFolder = workspace:FindFirstChild("Characters")
        if charactersFolder then
            for _, model in ipairs(charactersFolder:GetChildren()) do
                if not seen[model] then
                    seen[model] = true
                    local entry = self:_checkModel(model, originPos, cfg.PlayerRange, true)
                    if entry then
                        table.insert(targets, entry)
                    end
                end
            end
        end

        -- Fallback nếu game không đặt toàn bộ nhân vật trong workspace.Characters
        for _, player in ipairs(Players:GetPlayers()) do
            local char = player.Character
            if char and not seen[char] then
                seen[char] = true
                local entry = self:_checkModel(char, originPos, cfg.PlayerRange, true)
                if entry then
                    table.insert(targets, entry)
                end
            end
        end
    end

    table.sort(targets, function(a, b)
        return a.Distance < b.Distance
    end)

    local maxTargets = math.max(1, math.floor(cfg.MaxTargetsPerSwing or 8))
    if #targets > maxTargets then
        local trimmed = {}
        for i = 1, maxTargets do
            trimmed[i] = targets[i]
        end
        targets = trimmed
    end

    self.LastTargets = targets
    self.LastScanAt = os.clock()
    return targets
end

function TargetService:GetClosest(mode)
    local targets = self:GetTargets(mode)
    return targets[1]
end

return TargetService
