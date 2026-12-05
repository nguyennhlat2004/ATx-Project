--[[
    Bã Mía Hub v2.0 - API Driven Auto Hit (Enemy / Player / Both)
    Repo: https://github.com/nguyennhlat2004/ATx-Project

    Loadstring:
        loadstring(game:HttpGet("https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/BaiMiaHub.lua"))()

    Kiến trúc:
        UI / Script ngoài  --->  BaiMiaAPI:Request("StartHit", { Target = "Both" })
                                 BaiMiaAPI:Request("StopHit")
                              --->  AttackEngine + TargetService + TokenService
]]

local RAW_BASE = "https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/BaiMiaHub"

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local env = (type(getgenv) == "function" and getgenv()) or _G

-- Tắt phiên bản cũ nếu execute lại để không bị trùng hook / trùng UI
if env.BaiMiaAPI and type(env.BaiMiaAPI.Request) == "function" then
    pcall(function()
        env.BaiMiaAPI:Request("Destroy")
    end)
    task.wait(0.1)
end

local function httpGet(url)
    local ok, result = pcall(function()
        return game:HttpGet(url)
    end)
    if ok and type(result) == "string" and #result > 0 then
        return result
    end

    local req = (type(request) == "function" and request)
        or (type(http_request) == "function" and http_request)
        or (syn and type(syn.request) == "function" and syn.request)

    if req then
        local okReq, res = pcall(req, { Url = url, Method = "GET" })
        if okReq and type(res) == "table" and type(res.Body) == "string" then
            return res.Body
        end
    end

    error("[BaiMiaHub] Không thể tải: " .. url)
end

local sessionId = tostring(os.time())
local moduleCache = {}

local function import(fileName)
    if moduleCache[fileName] ~= nil then
        return moduleCache[fileName]
    end

    local url = string.format("%s/%s?_session=%s", RAW_BASE, fileName, sessionId)
    local source = httpGet(url)
    local fn, syntaxErr = loadstring(source)
    assert(fn, "[BaiMiaHub] Lỗi cú pháp module " .. fileName .. ": " .. tostring(syntaxErr))

    local ok, mod = pcall(fn)
    assert(ok, "[BaiMiaHub] Lỗi khởi tạo module " .. fileName .. ": " .. tostring(mod))

    moduleCache[fileName] = mod
    return mod
end

local userConfig = (type(env.BaiMiaConfig) == "table" and env.BaiMiaConfig) or {}

local defaultRange = tonumber(userConfig.Range) or 25

local Config = {
    AutoShowUI = userConfig.AutoShowUI ~= false,
    AutoStart = userConfig.AutoStart == true,
    DefaultTarget = userConfig.DefaultTarget or "Both",

    Range = defaultRange,                               -- Tầm đánh Enemy (studs)
    PlayerRange = tonumber(userConfig.PlayerRange) or defaultRange, -- Tầm đánh Player (studs)
    MaxTargetsPerSwing = tonumber(userConfig.MaxTargetsPerSwing) or 8,

    LoopInterval = tonumber(userConfig.LoopInterval) or 0.06,
    AttackCooldown = tonumber(userConfig.AttackCooldown) or 0.5,    -- arg gửi cho RegisterAttack
    HitDelay = tonumber(userConfig.HitDelay) or 0.035,              -- delay giữa Attack và Hit

    IgnoreSameTeam = userConfig.IgnoreSameTeam == true, -- true = không đánh cùng team
    RespectForceField = userConfig.RespectForceField ~= false, -- true = bo qua nguoi co ForceField

    TokenMaxAge = tonumber(userConfig.TokenMaxAge) or 8,            -- giây: token quá hạn thì tự làm mới
    HookIndexMetamethods = userConfig.HookIndexMetamethods == true, -- mặc định tắt để tránh lag toàn game
    Debug = userConfig.Debug == true,
}

local Net = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Net")
local RegisterAttack = Net:WaitForChild("RE/RegisterAttack", 10)
local RegisterHit = Net:WaitForChild("RE/RegisterHit", 10)

assert(RegisterAttack and RegisterHit, "[BaiMiaHub] Không tìm thấy RE/RegisterAttack hoặc RE/RegisterHit trong Modules.Net")

local Hub = {
    Version = "2.0.0",
    Env = env,
    Config = Config,
    Players = Players,
    LocalPlayer = LocalPlayer,
    ReplicatedStorage = ReplicatedStorage,
    Net = Net,
    RegisterAttack = RegisterAttack,
    RegisterHit = RegisterHit,
    Alive = true,
    Import = import,
}

function Hub:Log(...)
    if self.Config.Debug then
        warn("[BaiMiaHub]", ...)
    end
end

Hub.TokenService = import("TokenService.lua").new(Hub)
Hub.TargetService = import("TargetService.lua").new(Hub)
Hub.AttackEngine = import("AttackEngine.lua").new(Hub)
Hub.API = import("API.lua").new(Hub)

Hub.TokenService:Init()
Hub.AttackEngine:Init()
Hub.API:Init()

env.BaiMiaAPI = Hub.API

if Config.AutoShowUI then
    Hub.UI = import("UI.lua").new(Hub)
    Hub.UI:Init()
end

task.spawn(function()
    Hub.TokenService:EnsureToken()
    if Config.AutoStart and Hub.Alive then
        Hub.API:Request("StartHit", { Target = Config.DefaultTarget })
    end
end)

return Hub.API
