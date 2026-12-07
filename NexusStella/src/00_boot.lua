
-- THROUGH ROBLOX'S SCHEDULER FIRST (2026-11-06, Roblox 0.746 + Velocity 1.5.8:
-- every load killed the client on its first print, "RBXCRASH: DM Lock
-- Violation", inside print, with Velocity's frames under this script). Code
-- running straight on from game:HttpGet holds no DataModel lock, and the
-- loaders all run this file that way; one task.wait() comes back on Roblox's
-- own resume, which does. tools/checks.py (yieldcheck) keeps this first.
task.wait()
do local rawW = warn; rawBootWarn = function(...) rawW(...) end end

-- QUIET MODE (user, 2026-12-02: "why are we going to show Roblox what is
-- happening - that is a big safety issue"). print() lands in Roblox's own log
-- (%LOCALAPPDATA%\Roblox\logs), and Roblox's crash handler sends that log
-- with every crash report (its command line: --attachment=..._Player_...
-- _last.log). Chilli Hub writes nothing there at all. Every line of this file
-- now goes to its own log in the executor's workspace - bff_log_<UserId>.txt,
-- about the last 1.5 MB, the part before kept as bff_log_<UserId>.old.txt -
-- and NOTHING to Roblox's. Lines carry UTC time. _G.BFF_LOUD = true (set
-- before loading) puts them in Roblox's log as well, for a test session.
-- Two locals only (the main chunk is at Luau's local limit): the right-hand
-- side is read before they exist, so it is Roblox's own print and warn.
local print, warn = print, warn
do
    local rawPrint, rawWarn = print, warn
    local uid = 0
    pcall(function() uid = game:GetService("Players").LocalPlayer.UserId end)
    pcall(function() if makefolder and isfolder and not isfolder("NexusStella") then makefolder("NexusStella") end end)
    local FILE, OLD, MAX = "NexusStella/log_" .. tostring(uid) .. ".txt", "NexusStella/log_" .. tostring(uid) .. ".old.txt", 1500000
    local size, pending = 0, {}
    local function rotate()
        pcall(function()
            if isfile and isfile(FILE) then writefile(OLD, readfile(FILE)) end
            writefile(FILE, "")
        end)
        size = 0
    end
    pcall(function()
        if isfile and isfile(FILE) then
            size = #readfile(FILE)
            if size > MAX then rotate() end
        end
    end)
    local function flush()
        if #pending == 0 or not writefile then return end
        local chunk = table.concat(pending, "\n") .. "\n"
        table.clear(pending)
        pcall(function()
            if appendfile and isfile and isfile(FILE) then
                appendfile(FILE, chunk)
            else
                writefile(FILE, ((isfile and isfile(FILE) and readfile(FILE)) or "") .. chunk)
            end
        end)
        size += #chunk
        if size > MAX then rotate() end
    end
    local function line(tag, ...)
        local n = select("#", ...)
        local parts = { ... }
        for i = 1, n do parts[i] = tostring(parts[i]) end
        table.insert(pending, os.date("!%Y-%m-%dT%H:%M:%SZ ") .. tag .. table.concat(parts, " ", 1, n))
        if #pending > 200 then flush() end
        if _G.BFF_LOUD then
            if tag == "" then rawPrint(...) else rawWarn(...) end
        end
    end
    print = function(...) line("", ...) end
    warn = function(...) line("WARN ", ...) end
    -- Written twice a second, and at once when a teleport starts (a hop
    -- ends this copy: its last lines must not die with it). A newer copy
    -- takes over the file; this one's loop then ends.
    local token = {}
    _G.BFF_LOGTOKEN = token
    task.spawn(function()
        while _G.BFF_LOGTOKEN == token do
            task.wait(0.5)
            flush()
        end
        flush()
    end)
    pcall(function()
        game:GetService("Players").LocalPlayer.OnTeleport:Connect(function() flush() end)
    end)
    _G.BFF_LOGFLUSH = flush
end

-- ONLY IN BLOX FRUITS (user, 2026-11-15: two accounts open in Madium, and an
-- execute - or a hop's queued reload - landed in Steal a Brainrot / Steal an
-- Egg, whose anti-cheat caught it). Any other game: nothing runs, nothing is
-- stopped. The game is the only check - every account runs it.
do
    if not game:IsLoaded() then game.Loaded:Wait() end
    local BLOX_FRUITS = {
        [2753915549] = true, [85211729168715] = true,    -- First Sea
        [4442272183] = true, [79091703265657] = true,    -- Second Sea
        [7449423635] = true, [100117331123089] = true,   -- Third Sea
    }
    if not BLOX_FRUITS[game.PlaceId] then
        rawBootWarn("[Nexus Stella] Not Blox Fruits (PlaceId=" .. tostring(game.PlaceId) .. ") - not loaded")
        return
    end
end

-- Stop any previous Nexus Stella v3.x / v4.x instance cleanly before taking over.
do
    local g = (type(getgenv) == "function" and getgenv()) or _G
    if type(g.NexusStellaCleanup) == "function" then pcall(g.NexusStellaCleanup) end
    if type(g.NexusStella) == "table" and type(g.NexusStella.Shutdown) == "function" then
        pcall(g.NexusStella.Shutdown)
    end
    g.NexusStellaCleanup = nil
    pcall(function()
        local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
        local cg = game:GetService("CoreGui")
        for _, holder in ipairs({ pg, cg }) do
            if holder then
                for _, nm in ipairs({ "NexusLogoGui", "ControlGUI", "BFFHUD", "BFPHUD" }) do
                    local o = holder:FindFirstChild(nm)
                    if o then pcall(function() o:Destroy() end) end
                end
            end
        end
    end)
end

-- "reload": a new copy replacing this one, not you stopping -- an elite hunt
-- carried over a hop stays carried.
if _G.BFF and _G.BFF.stop then pcall(_G.BFF.stop, "reload") end
-- farm_pro and this both drive the character; two at once fight each other.
-- Clearing _G.BFP also ends farm_pro's water loop, which runs while it is itself.
if _G.BFP and _G.BFP.stop then
    pcall(_G.BFP.stop)
    _G.BFP = nil
end

local Players      = game:GetService("Players")
local RS           = game:GetService("ReplicatedStorage")
local RunService   = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local VirtualUser  = game:GetService("VirtualUser")
local VIM          = game:GetService("VirtualInputManager")
local player       = Players.LocalPlayer

pcall(function()
    local pg = player:FindFirstChild("PlayerGui")
    local old = pg and pg:FindFirstChild("BFPHUD")
    if old then old:Destroy() end
end)

-- =========================================================
