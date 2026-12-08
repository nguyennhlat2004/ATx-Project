-- =========================================================
-- NEXUS STELLA UI — Redz UI V5 (14 tabs) bound to the BFF clean engine
-- Replaces upstream PANEL (19029..30750). Only ONE chunk-local (`local gui`),
-- matching upstream, so Luau's 200-local chunk budget stays unchanged.
-- =========================================================
local gui = nil

do
    local HttpService = game:GetService("HttpService")
    local UserInputService = game:GetService("UserInputService")
    local CoreGui = game:GetService("CoreGui")
    local TeleportService = game:GetService("TeleportService")
    local genv = (type(getgenv) == "function" and getgenv()) or _G

    local U = {
        building = false,
        syncing = false,
        modeCtrls = {},
        uiConns = {},
        Settings = { UIHidden = false, LogoX = 0.1, LogoY = 0.1 },
        uiFile = "RedzConfig/NexusUI.json",
    }
    P.ui = U

    pcall(function()
        if makefolder and isfolder and not isfolder("RedzConfig") then makefolder("RedzConfig") end
    end)

    function U.saveUI()
        pcall(function()
            if writefile then writefile(U.uiFile, HttpService:JSONEncode(U.Settings)) end
        end)
    end
    function U.loadUI()
        pcall(function()
            if isfile and readfile and isfile(U.uiFile) then
                local d = HttpService:JSONDecode(readfile(U.uiFile))
                if type(d) == "table" then
                    for k, v in pairs(d) do U.Settings[k] = v end
                end
            end
        end)
    end
    U.loadUI()

    -- Which primary mode is active right now (used by P.fightWeapon / FightWith).
    local MIRAGE_MODES = { mirage = true, dealer = true, mchest = true, gear = true }
    function P.modeNow()
        if CFG.Pvp then return "pvp" end
        if CFG.Factory then return "factory" end
        if CFG.LeviFight then return "levi" end
        if CFG.Hunt then
            local k = CFG.HuntKind
            return (k and MIRAGE_MODES[k]) and "mirage" or tostring(k or "elite")
        end
        if CFG.RandomMode then return "random" end
        if CFG.RaidMode then return "raid" end
        if CFG.Circuit then return "circuit" end
        if CFG.Volcano then return "volcano" end
        return "none"
    end

    function U.anyModeOn()
        return (CFG.Circuit or CFG.RaidMode or CFG.RandomMode or CFG.Hunt
            or CFG.LeviFight or CFG.Volcano or CFG.Factory) and true or false
    end

    -- Bridge legacy Nexus Stella / Bã Mía global flags so old scripts & habits keep working.
    function U.syncGlobals()
        genv.OnFarm = P.running == true
        _G.Level = (CFG.Circuit and CFG.Quests) and true or false
        _G.Raiding = CFG.RaidMode == true
        _G.StartRaid = CFG.RaidLoop == true
        _G.AutoFarmNear = CFG.RandomMode == true
        _G.BringMob = CFG.Magnet ~= false
        _G.FarmDistanceY = tonumber(CFG.HeightSafe) or 20
        _G.Fast_Delay = tonumber(CFG.M1Every) or 0.06
        _G.SilentAimFarm = CFG.SilentAim ~= false
        _G.AutoHaki = CFG.AutoBuso ~= false
        _G.AutoKen = CFG.AutoKen ~= false
        _G.RaceV3 = CFG.RaceV3 ~= false
        _G.RaceV4 = CFG.RaceV4 ~= false
        _G.SelectWeapon = (CFG.M1Weapon ~= "" and CFG.M1Weapon) or _G.SelectWeapon
        _G.TerrorShark = (CFG.Hunt and CFG.HuntKind == "seaevents") and true or false
        _G.SailBoats = (CFG.Hunt and CFG.HuntKind == "sail") and true or false
        _G.Prehistoric = (CFG.Hunt and CFG.HuntKind == "prehistoric") and true or false
        _G.Mirage = (CFG.Hunt and CFG.HuntKind == "mirage") and true or false
        _G.VolcanoEvent = CFG.Volcano == true
        _G.Leviathan = CFG.LeviFight == true
        _G.FarmMastery = (type(CFG.MasteryWeapon) == "string" and CFG.MasteryWeapon ~= "") and true or false
    end

    -- Start when a mode turns on; restart cleanly when switching primary mode; stop when all off.
    function U.kick(restartIfRunning)
        U.syncGlobals()
        if U.building or U.syncing then return end
        local want = U.anyModeOn()
        if want then
            if not P.running or restartIfRunning then
                task.defer(function()
                    if _G.BFF == P and U.anyModeOn() then P.start() end
                    if _G.BFF == P then genv.OnFarm = P.running == true end
                end)
            end
        elseif P.running then
            task.defer(function()
                if _G.BFF == P and not U.anyModeOn() then P.stop() end
                if _G.BFF == P then genv.OnFarm = P.running == true end
            end)
        end
    end

    -- Turn off every primary mode in CFG and on the Redz controls (one primary at a time).
    -- Redz Toggle:Set(false) fires its callback inside task.spawn, AFTER the new mode
    -- has already applied its flags. Stale `false` callbacks must NOT clear shared
    -- flags (farmLevel & circuit both drive CFG.Circuit/CFG.Quests): only the current
    -- owner may apply(false).
    U.activePrimary = nil
    function U.clearPrimary(exceptId, fromExtras)
        local nx = P.extras
        if exceptId ~= nil and not fromExtras and nx and nx.releaseConflicting then
            -- A real user switch to another primary yields any NX chain driving the farm;
            -- async Redz SetToggle(true) echoing NX's own uiOwner must NOT kill that chain.
            if nx.uiOwner ~= exceptId then pcall(nx.releaseConflicting) end
        end
        U.syncing = true
        for id, entry in pairs(U.modeCtrls) do
            if id ~= exceptId then
                pcall(entry.apply, false)
                if entry.ctrl then pcall(function() entry.ctrl:Set(false) end) end
            end
        end
        U.syncing = false
    end

    function U.registerMode(id, applyFn)
        U.modeCtrls[id] = { apply = applyFn, ctrl = nil }
        return function(ctrl) U.modeCtrls[id].ctrl = ctrl end
    end

    -- Redz UI loader: vendored patched Redz V5 first, official V5 + compatibility shim as fallback.
    local REDZ_URL = "https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/NexusStella/RedzUI.lua"
    local OFFICIAL_REDZ_URL = "https://raw.githubusercontent.com/nhat0258/Redz-UI-Library/main/Main.lua"
    U.usingPatchedRedz = false

    local function loadRedz()
        if U.redz then return U.redz end
        local ok, lib = pcall(function() return loadstring(game:HttpGet(REDZ_URL))() end)
        if ok and type(lib) == "table" and type(lib.MakeWindow) == "function" then
            U.usingPatchedRedz = true
            U.redz = lib
            return lib
        end
        local official = loadstring(game:HttpGet(OFFICIAL_REDZ_URL))()
        local origMakeWindow = official.MakeWindow
        official.MakeWindow = function(self, configs)
            configs = configs or {}
            if configs.SaveFolder == "RedzConfig" then configs.SaveFolder = "RedzConfig/NexusStella.json" end
            local win = origMakeWindow(self, configs)
            local visible = true
            win.IsVisible = function() return visible end
            win.SetVisible = function(_, state)
                state = not not state
                if state ~= visible then
                    visible = state
                    if type(win.MinimizeBtn) == "function" then
                        pcall(function() win:MinimizeBtn() end)
                    elseif type(win.Minimize) == "function" then
                        pcall(function() win:Minimize() end)
                    end
                end
            end
            return win
        end
        U.redz = official
        return official
    end
    U.loadRedz = loadRedz

    local function guiParent()
        local ok, cg = pcall(function() return CoreGui end)
        if ok and cg then
            local okT = pcall(function() local t = Instance.new("ScreenGui") t.Parent = cg t:Destroy() end)
            if okT then return cg end
        end
        return player:WaitForChild("PlayerGui")
    end

    function U.setVisible(vis)
        U.Settings.UIHidden = not vis
        if U.window then
            if type(U.window.SetVisible) == "function" then
                pcall(function() U.window:SetVisible(vis) end)
            else
                pcall(function() if U.window.Minimize then U.window:Minimize(not vis) end end)
            end
        end
        U.saveUI()
    end
    function U.toggleUI() U.setVisible(U.Settings.UIHidden == true) end

    function U.createLogo()
        local parent = guiParent()
        pcall(function()
            local old = parent:FindFirstChild("NexusLogoGui")
            if old then old:Destroy() end
            local oldC = CoreGui:FindFirstChild("NexusLogoGui")
            if oldC then oldC:Destroy() end
        end)
        local sg = Instance.new("ScreenGui")
        sg.Name = "NexusLogoGui"
        sg.ResetOnSpawn = false
        sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        sg.DisplayOrder = 10000
        if syn and type(syn.protect_gui) == "function" then pcall(syn.protect_gui, sg) end
        sg.Parent = parent
        U.logoGui = sg

        local btn = Instance.new("ImageButton")
        btn.Name = "Logo"
        btn.Parent = sg
        btn.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
        btn.BackgroundTransparency = 0.25
        btn.Position = UDim2.new(tonumber(U.Settings.LogoX) or 0.1, 0, tonumber(U.Settings.LogoY) or 0.1, 0)
        btn.Size = UDim2.new(0, 50, 0, 50)
        btn.Active = true
        btn.Image = "rbxassetid://13347535978"
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 12)
        corner.Parent = btn
        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(255, 255, 255)
        stroke.Thickness = 1
        stroke.Transparency = 0.5
        stroke.Parent = btn

        task.spawn(function()
            local ok, asset = pcall(function()
                if not (isfile and writefile and getcustomasset) then return nil end
                local fn = "RedzConfig/NexusLogo_ATx.png"
                if not isfile(fn) then
                    writefile(fn, game:HttpGet("https://raw.githubusercontent.com/nguyennhlat2004/Roblox-Api/main/ATx.png"))
                end
                return getcustomasset(fn)
            end)
            if ok and asset and sg.Parent then btn.Image = asset end
        end)

        local dragging, dragInput, dragStart, startPos, moved = false, nil, nil, nil, false
        btn.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging, moved = true, false
                dragStart, startPos = input.Position, btn.Position
                input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then
                        dragging = false
                        if moved then
                            U.Settings.LogoX, U.Settings.LogoY = btn.Position.X.Scale, btn.Position.Y.Scale
                            U.saveUI()
                        end
                    end
                end)
            end
        end)
        btn.InputChanged:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                dragInput = input
            end
        end)
        table.insert(U.uiConns, UserInputService.InputChanged:Connect(function(input)
            if dragging and input == dragInput and dragStart and startPos then
                local delta = input.Position - dragStart
                if math.abs(delta.X) + math.abs(delta.Y) > 6 then moved = true end
                if moved then
                    btn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X,
                        startPos.Y.Scale, startPos.Y.Offset + delta.Y)
                end
            end
        end))
        btn.MouseButton1Click:Connect(function()
            if not moved then U.toggleUI() end
        end)
    end

    -- Build option lists from live game/engine data
    function U.carriedList()
        local out = { "" }
        local seen = { [""] = true }
        for _, w in ipairs(P.carriedWeapons()) do
            if not seen[w.name] then seen[w.name] = true table.insert(out, w.name) end
        end
        return out
    end
    function U.speciesList()
        local out, seen = {}, {}
        for _, row in ipairs(LEVELS) do
            local n = row[3]
            if n and not seen[n] then seen[n] = true table.insert(out, n) end
        end
        return out
    end
    function U.bossList()
        local out, seen = { "" }, {}
        for _, b in ipairs(P.bosses) do
            local nm = (type(b.names) == "table" and b.names[1]) or b.name
            if nm and not seen[nm] then seen[nm] = true table.insert(out, nm) end
        end
        for _, extra in ipairs({ "Cake Prince", "Dough King", "rip_indra True Form", "Soul Reaper", "Tyrant of the Skies", "Don Swan", "Darkbeard", "Order", "Saber Expert", "The Saw", "Greybeard", "Ice Admiral" }) do
            if not seen[extra] then seen[extra] = true table.insert(out, extra) end
        end
        return out
    end

    local function cleanNum(v, fallback)
        local n = tonumber(v)
        if not n or n ~= n or n == math.huge or n == -math.huge then return fallback end
        return n
    end

    -- =========================================================
    -- P.panel(): builds (or reveals) the 14-tab Redz V5 window
    -- =========================================================
    function P.panel()
        if U.window and gui and gui.Parent then
            return U.window
        end
        local Redz = loadRedz()
        U.building = true

        local win = Redz:MakeWindow({
            Title = "Nexus Stella ⭐",
            SubTitle = "By nhat0258 · v4.0 Clean Core",
            SaveFolder = "RedzConfig",
        })
        U.window, U.redzLib = win, Redz
        gui = Redz.ScreenGui or { Parent = true } -- engine's P.start() checks `gui and gui.Parent`

        -- Guard initial Default callbacks (official Redz fires them asynchronously via task.spawn).
        local origMakeTab = win.MakeTab
        win.MakeTab = function(self, cfgTab)
            local tab = origMakeTab(self, cfgTab)
            local origToggle = tab.AddToggle
            tab.AddToggle = function(tSelf, cfgT)
                local userCb = cfgT.Callback
                local first = true
                cfgT.Callback = function(v, ...)
                    local extra = table.pack(...)
                    local wasFirst = first
                    first = false
                    local prevInit = U.initCall
                    U.initCall = wasFirst
                    local ok, err = pcall(function() if userCb then userCb(v, table.unpack(extra, 1, extra.n)) end end)
                    U.initCall = prevInit
                    if not ok then warn("[NexusStella] toggle callback error: " .. tostring(err)) end
                end
                return origToggle(tSelf, cfgT)
            end
            return tab
        end

        local Tabs = {}
        U.tabs = Tabs
        local function mkTab(key, title, icon)
            Tabs[key] = win:MakeTab({ Title = title, Icon = icon })
            return Tabs[key]
        end

        mkTab("Info", "Tab Home", "Info")
        mkTab("Main", "Tab Farming", "rbxassetid://7733960")
        mkTab("Settings", "Tab Setting", "rbxassetid://7734053")
        mkTab("Fish", "Tab Fishing", "rbxassetid://1276640")
        mkTab("Quests", "Tab Quest And Item", "rbxassetid://1307562")
        mkTab("SeaEvent", "Tab Sea Event", "waves")
        mkTab("Race", "Tab Mirage And Race", "rbxassetid://1116288")
        mkTab("Prehistoric", "Tab Volcano Event", "tent")
        mkTab("Esp", "Tab Stats And Esp", "rbxassetid://7040410")
        mkTab("Raids", "Tab Fruit And Raid", "rbxassetid://1115598")
        mkTab("Combat", "Tab Local Player", "rbxassetid://1307565")
        mkTab("Travel", "Tab Teleport", "locate")
        mkTab("Shop", "Tab Shopping", "rbxassetid://6031265")
        mkTab("Misc", "Tab Miscellaneous", "rbxassetid://1070978")

        local function bindMode(tab, id, name, desc, isOn, applyFn, flag)
            local bind = U.registerMode(id, applyFn)
            local ctrl = tab:AddToggle({
                Name = name,
                Description = desc,
                Default = isOn() and true or false,
                Flag = flag,
                Callback = function(v)
                    v = v and true or false
                    if v then
                        if not U.syncing then U.clearPrimary(id) end
                        U.activePrimary = id
                        applyFn(true)
                    else
                        -- Manual click turning OFF the exact primary a chain borrowed also stops that chain
                        -- (async Set(false) from clearPrimary runs after activePrimary changed / syncing).
                        if U.activePrimary == id and not U.syncing and P.extras and P.extras.uiOwner == id and P.extras.releaseConflicting then
                            pcall(P.extras.releaseConflicting)
                        end
                        if U.activePrimary == id or U.activePrimary == nil then
                            if U.activePrimary == id then U.activePrimary = nil end
                            applyFn(false)
                        end
                    end
                    U.kick(not U.initCall)
                end,
            })
            bind(ctrl)
            return ctrl
        end

        -- ---------------- INFO ----------------
        do
            local t = Tabs.Info
            t:AddSection("Nexus Stella · Clean Engine v4.0")
            U.statusPara = t:AddParagraph({ Title = "Status", Desc = "Idle" })
            U.statPara = t:AddParagraph({ Title = "Session Stats", Desc = "Kills: 0" })
            t:AddSection("Control")
            t:AddButton({
                Name = "Start Farm (Chế độ đã chọn)",
                Callback = function()
                    if not U.anyModeOn() then
                        CFG.Circuit, CFG.Quests = true, true
                        if U.modeCtrls.farmLevel and U.modeCtrls.farmLevel.ctrl then
                            U.syncing = true
                            pcall(function() U.modeCtrls.farmLevel.ctrl:Set(true) end)
                            U.syncing = false
                        end
                    end
                    U.kick(true)
                end,
            })
            t:AddButton({ Name = "Stop Farm (Dừng mọi hoạt động ngay)", Callback = function() P.stop() U.syncGlobals() end })
            t:AddButton({ Name = "Server Hop (qua __ServerBrowser của game)", Callback = function() task.spawn(P.hopNow) end })
            t:AddSection("Server & World News (đọc trực tiếp từ game)")
            U.serverPara = t:AddParagraph({ Title = "Server", Desc = "..." })
            U.newsPara = t:AddParagraph({ Title = "Moon & Events", Desc = "..." })
        end

        -- ---------------- MAIN (FARMING) ----------------
        do
            local t = Tabs.Main
            t:AddSection("Farm Level & Mobs")
            bindMode(t, "farmLevel", "Auto Farm Level (Theo Quest Game)",
                "Đọc trực tiếp RS.Quests + GuideModule của game: tự nhận quest đúng level, đếm kill thật, đổi đảo/quest khi lên cấp (Lv 1 -> Max).",
                function() return CFG.Circuit and CFG.Quests end,
                function(v) CFG.Circuit, CFG.Quests = v, v end, "NX_FarmLevel")
            U.questPara = t:AddParagraph({ Title = "Quest Tracker", Desc = "Off" })

            bindMode(t, "circuit", "Auto Farm Selected Mobs (Circuit)",
                "Cày danh sách quái/boss đã chọn bên dưới (tự gom đàn theo tâm spawn, không xả đàn giữa chừng).",
                function() return CFG.Circuit and not CFG.Quests and #CFG.Targets > 0 and not (#CFG.Targets == 1 and P.BOSS[CFG.Targets[1]] ~= nil) end,
                function(v) CFG.Circuit, CFG.Quests = v, false end, "NX_Circuit")
            local mobDD
            mobDD = t:AddDropdown({
                Name = "Add Mob To Circuit List",
                Options = U.speciesList(),
                Default = "",
                Callback = function(v)
                    if type(v) == "string" and v ~= "" then
                        local found = false
                        for _, n in ipairs(CFG.Targets) do if n == v then found = true end end
                        if not found then table.insert(CFG.Targets, v) end
                        if U.targetsPara then U.targetsPara:SetDesc(table.concat(CFG.Targets, ", ")) end
                    end
                end,
            })
            U.targetsPara = t:AddParagraph({ Title = "Circuit List", Desc = (#CFG.Targets > 0 and table.concat(CFG.Targets, ", ") or "Empty = quái theo level của bạn") })
            t:AddButton({ Name = "Clear Circuit List", Callback = function() P.clearTargets() U.targetsPara:SetDesc("Empty = quái theo level của bạn") end })
            t:AddToggle({ Name = "Bosses First (Ưu tiên Boss đang sống)", Default = CFG.BossFirst, Callback = function(v) CFG.BossFirst = v end })
            t:AddToggle({ Name = "Take Quests For Circuit List", Default = CFG.ListQuests, Callback = function(v) CFG.ListQuests = v end })

            t:AddSection("Farm Boss & Near")
            local bossDD = t:AddDropdown({
                Name = "Select Boss",
                Options = U.bossList(),
                Default = CFG.HuntBoss or "",
                Callback = function(v)
                    CFG.HuntBoss = (type(v) == "string") and v or ""
                    _G.FindBoss = CFG.HuntBoss
                end,
            })
            U.bossDD = bossDD
            bindMode(t, "farmBoss", "Auto Farm Selected Boss",
                "Bay tới boss đã chọn; nếu boss chưa ra thì chờ trên spawn, vừa ra là đánh ngay.",
                function() return CFG.Circuit and (CFG.HuntBoss ~= "" and not CFG.Quests and #CFG.Targets == 1) end,
                function(v)
                    if v then
                        local b = (CFG.HuntBoss ~= "" and CFG.HuntBoss) or "Cake Prince"
                        CFG.HuntBoss = b
                        CFG.Targets = { b }
                        CFG.Circuit, CFG.Quests = true, false
                        if U.targetsPara then U.targetsPara:SetDesc(b) end
                    elseif #CFG.Targets == 1 and P.BOSS[CFG.Targets[1]] then
                        CFG.Circuit = false
                    end
                end, "NX_FarmBoss")

            bindMode(t, "random", "Auto Farm Near (Farm Quanh Đây)",
                "Đánh mọi quái sống trong bán kính quanh bạn (gồm Pirate Raid ở Castle on the Sea).",
                function() return CFG.RandomMode end,
                function(v) CFG.RandomMode = v end, "NX_FarmNear")
            t:AddSlider({
                Name = "Farm Near Radius", Min = 100, Max = 1500, Default = CFG.RandomRadius, Increment = 25,
                Callback = function(v) CFG.RandomRadius = cleanNum(v, 750) end,
            })
            t:AddToggle({
                Name = "Auto Factory Core (Phá Factory ở Sea 2)",
                Description = "Khi Core xuất hiện trong server: bay tới đứng cạnh Core và đánh tới khi vỡ.",
                Default = CFG.Factory == true,
                Callback = function(v) P.factorySet(v and true or false) U.kick(false) end,
            })

            t:AddSection("Mastery Farm (Chỉ dùng 1 vũ khí gây sát thương)")
            local masDD = t:AddDropdown({
                Name = "Mastery Weapon (Trống = Tắt)",
                Options = U.carriedList(),
                Default = CFG.MasteryWeapon or "",
                Callback = function(v)
                    CFG.MasteryWeapon = (type(v) == "string") and v or ""
                    U.syncGlobals()
                end,
            })
            U.weaponDDs = { masDD }
            t:AddSlider({
                Name = "Stop Mastery At (0 = không dừng)", Min = 0, Max = 600, Default = CFG.MasteryStop or 500, Increment = 1,
                Callback = function(v) CFG.MasteryStop = math.floor(cleanNum(v, 500)) end,
            })
        end

        -- ---------------- SETTINGS ----------------
        do
            local t = Tabs.Settings
            t:AddSection("Combat & Aim (đọc cooldown bar thật của game)")
            local m1DD = t:AddDropdown({
                Name = "M1 With (Vũ khí đánh tay chính)",
                Options = U.carriedList(),
                Default = CFG.M1Weapon or "",
                Callback = function(v)
                    CFG.M1Weapon = (type(v) == "string") and v or ""
                    _G.SelectWeapon = CFG.M1Weapon
                end,
            })
            table.insert(U.weaponDDs, m1DD)
            t:AddButton({
                Name = "Refresh Weapon Lists",
                Callback = function()
                    local list = U.carriedList()
                    for _, dd in ipairs(U.weaponDDs) do
                        for _, n in ipairs(list) do if n ~= "" then pcall(function() dd:Add(n) end) end end
                    end
                end,
            })
            t:AddToggle({ Name = "Every Weapon You Carry (Tự xoay Z/X/C mọi vũ khí)", Default = CFG.AutoAttack, Callback = function(v) CFG.AutoAttack = v end })
            for _, k in ipairs({ "Z", "X", "C", "V" }) do
                t:AddToggle({
                    Name = "Use Skill " .. k, Default = CFG.AutoKeys[k] == true,
                    Callback = function(v) CFG.AutoKeys[k] = v and true or false end,
                })
            end
            t:AddToggle({ Name = "Rotate Swords/Guns From Inventory (LoadItem)", Default = CFG.InvSwap, Callback = function(v) CFG.InvSwap = v end })
            t:AddToggle({ Name = "Gun M1: Hold Button (Dragonstorm Gatling đúng nhiệt)", Default = CFG.GunHold, Callback = function(v) CFG.GunHold = v end })
            t:AddToggle({ Name = "Silent Aim (RS.Mouse + PlayerMouse khi cast)", Default = CFG.SilentAim, Callback = function(v) CFG.SilentAim = v end })
            t:AddToggle({ Name = "Aim Skills Onto Pile", Default = CFG.AimSkills, Callback = function(v) CFG.AimSkills = v end })
            t:AddToggle({ Name = "Camera Free Aim (Không xoay màn hình của bạn)", Default = CFG.AimHidden, Callback = function(v) CFG.AimHidden = v end })
            t:AddSlider({ Name = "M1 Delay (Fast Attack, giây)", Min = 0.02, Max = 0.5, Default = CFG.M1Every, Increment = 0.01,
                Callback = function(v) CFG.M1Every = cleanNum(v, 0.06) U.syncGlobals() end })
            t:AddSlider({ Name = "Remote Hit Range", Min = 20, Max = 100, Default = CFG.HitRange, Increment = 5,
                Callback = function(v) CFG.HitRange = cleanNum(v, 60) end })

            t:AddSection("Magnet & Farm Position")
            t:AddToggle({ Name = "Bring / Magnet Mobs (Gom quái về tâm spawn)", Default = CFG.Magnet, Callback = function(v) CFG.Magnet = v U.syncGlobals() end })
            t:AddToggle({ Name = "Pull Every Loaded Enemy Of Species", Default = CFG.PullAll, Callback = function(v) CFG.PullAll = v end })
            t:AddSlider({ Name = "Max Pull From Spawn (studs)", Min = 50, Max = 500, Default = CFG.MaxPull, Increment = 10,
                Callback = function(v) CFG.MaxPull = cleanNum(v, 300) end })
            t:AddSlider({ Name = "Put Back If No HP Loss (giây)", Min = 1, Max = 10, Default = CFG.PutBackAfter, Increment = 0.5,
                Callback = function(v) CFG.PutBackAfter = cleanNum(v, 3) end })
            t:AddToggle({ Name = "Always Stay Above Pile (Bay trên đầu quái)", Default = CFG.StayHigh, Callback = function(v) CFG.StayHigh = v end })
            t:AddSlider({ Name = "Farm Hover Height (Y + n)", Min = 3, Max = 150, Default = CFG.HeightSafe, Increment = 1,
                Callback = function(v) CFG.HeightSafe = cleanNum(v, 20) U.syncGlobals() end })

            t:AddSection("Safety, Haki & Client")
            t:AddToggle({ Name = "Auto Buso / Enhancement (J)", Default = CFG.AutoBuso, Callback = function(v) CFG.AutoBuso = v U.syncGlobals() end })
            t:AddToggle({ Name = "Auto Observation / Ken (E, tắt trong Raid)", Default = CFG.AutoKen, Callback = function(v) CFG.AutoKen = v U.syncGlobals() end })
            t:AddSlider({ Name = "Escape When HP Below (%)", Min = 5, Max = 80, Default = math.floor((CFG.EscapeBelow or 0.35) * 100), Increment = 5,
                Callback = function(v) CFG.EscapeBelow = cleanNum(v, 35) / 100 end })
            t:AddSlider({ Name = "Return When HP Above (%)", Min = 30, Max = 100, Default = math.floor((CFG.ReturnAt or 0.8) * 100), Increment = 5,
                Callback = function(v) CFG.ReturnAt = cleanNum(v, 80) / 100 end })
            t:AddToggle({ Name = "Light Mode (Fast Mode + Tắt nhạc + Tắt rung cam)", Default = CFG.LightMode == true,
                Callback = function(v) CFG.LightMode = v and true or false if v then task.spawn(P.lightRun) end end })
            t:AddToggle({ Name = "Auto Rejoin Khi Rớt Mạng", Default = CFG.AutoRejoin ~= false, Callback = function(v) CFG.AutoRejoin = v and true or false end })
            t:AddToggle({ Name = "Lock & Save My Settings (Giữ setting sau reload)", Default = (P.lock and P.lock.on) or false,
                Callback = function(v) if not U.initCall then P.lockSet(v) end end })
            t:AddSlider({ Name = "UI Scale", Min = 0.7, Max = 1.3, Default = 1.0, Increment = 0.05,
                Callback = function(v) pcall(function() Redz:SetScale(cleanNum(v, 1.0)) end) end })
        end

        -- ---------------- FISH ----------------
        -- ---------------- QUESTS & ITEMS ----------------
        do
            local t = Tabs.Quests
            t:AddSection("Elite Pirates & God's Chalice (Sea 3)")
            bindMode(t, "elite", "Auto Elite Hunter (Diablo / Deandre / Urban)",
                "Nhận quest Elite Hunter, last-hit Elite, giữ God's Chalice tuyệt đối không hop/death.",
                function() return CFG.Hunt and CFG.HuntKind == "elite" end,
                function(v) P.setHunt(v, "elite") end, "NX_Elite")
            t:AddToggle({ Name = "Take Elite Quest Automatically", Default = CFG.EliteQuest, Callback = function(v) CFG.EliteQuest = v end })

            t:AddSection("Haki Berry & Aura Recipe (Barista)")
            bindMode(t, "berry", "Auto Berry Hunt (Nhặt Berry Haki)",
                "Giữ E đúng HoldDuration của game (xác nhận bằng inventory tăng), rồi hop server.",
                function() return CFG.Hunt and CFG.HuntKind == "berry" end,
                function(v) P.setHunt(v, "berry") end)
            for _, b in ipairs({ "Pink Pig", "White Cloud", "Red Cherry" }) do
                t:AddToggle({ Name = "Berry: " .. b, Default = CFG.BerryWant[b] == true, Callback = function(v) CFG.BerryWant[b] = v end })
            end
            bindMode(t, "recipe", "Auto Aura Recipe (Barista Cousin)",
                "Hỏi ColorsDealer từ xa, học công thức Legendary (Winter Sky / Snow White / Pure Red).",
                function() return CFG.Hunt and CFG.HuntKind == "recipe" end,
                function(v) P.setHunt(v, "recipe") end)
            for _, r in ipairs({ "Winter Sky", "Snow White", "Pure Red" }) do
                t:AddToggle({ Name = "Recipe: " .. r, Default = CFG.RecipeWant[r] == true, Callback = function(v) CFG.RecipeWant[r] = v end })
            end

            t:AddSection("Legendary Sword / Fire Flower / Blaze Ember")
            bindMode(t, "sword", "Auto Legendary Sword Dealer",
                "Tìm Shizu / Saishi / Oroshi (Tushita road) qua Legendary Sword Dealer, không có thì hop.",
                function() return CFG.Hunt and CFG.HuntKind == "sword" end,
                function(v) P.setHunt(v, "sword") end)
            for _, sw in ipairs({ "Shizu", "Saishi", "Oroshi" }) do
                t:AddToggle({ Name = "Sword: " .. sw, Default = CFG.SwordWant[sw] == true, Callback = function(v) CFG.SwordWant[sw] = v end })
            end
            bindMode(t, "flower", "Auto Fire Flower (Draco V2)",
                "Farm Forest/Mythological Pirates không kéo quái, nhặt Fire Flower xác nhận bằng inventory.",
                function() return CFG.Hunt and CFG.HuntKind == "flower" end,
                function(v) P.setHunt(v, "flower") end)
            bindMode(t, "ember", "Auto Blaze Ember (Dragon Dojo)",
                "Quest Dragon Hunter (Hydra Enforcer / Venomous Assailant / phá cây bằng Skull Guitar & skill đã học).",
                function() return CFG.Hunt and CFG.HuntKind == "ember" end,
                function(v) P.setHunt(v, "ember") end)
            t:AddSlider({ Name = "Stop Blaze Ember At", Min = 1, Max = 99, Default = CFG.EmberStopAt or 99, Increment = 1,
                Callback = function(v) CFG.EmberStopAt = math.floor(cleanNum(v, 99)) end })

            t:AddSection("Seasonal & Nexus Chains")
            bindMode(t, "halloween", "Auto Halloween Event (Pumpkins / Doors / Candy)",
                "Đập bí ngô (ưu tiên Cursed Pumpkin Seed), gõ cửa, đánh quái từ cửa của bạn, nhặt kẹo.",
                function() return CFG.Hunt and CFG.HuntKind == "halloween" end,
                function(v) P.setHunt(v, "halloween") end)
        end

        -- ---------------- SEA EVENT ----------------
        do
            local t = Tabs.SeaEvent
            t:AddSection("Sea Travel & Sea Events (Sea 3)")
            bindMode(t, "sail", "Auto Sail Boat (Lái thuyền ra biển)",
                "Mua Beast Hunter ở Tiki back dealer, ngồi đúng ghế lái, ra Danger 6. W/A/S/D khi ở chế độ manual.",
                function() return CFG.Hunt and CFG.HuntKind == "sail" end,
                function(v) P.setHunt(v, "sail") end, "NX_Sail")
            bindMode(t, "seaevents", "Auto Sea Events (Terrorshark / Sea Beast / Piranha)",
                "Thuyền liên tục di chuyển vùng Danger 6, nâng thuyền lên 150 khi đánh, né chiêu theo animation/vận tốc, đếm số Sea Event cho Spy.",
                function() return CFG.Hunt and CFG.HuntKind == "seaevents" end,
                function(v) P.setHunt(v, "seaevents") end, "NX_SeaEvents")
            for _, evName in ipairs({ "Terrorshark", "Sea Beast", "Rumbling Waters", "Piranha", "Shark" }) do
                t:AddToggle({ Name = "Fight: " .. evName, Default = CFG.SeaEvFight[evName] == true,
                    Callback = function(v) CFG.SeaEvFight[evName] = v and true or false end })
            end
            U.seaPara = t:AddParagraph({ Title = "Sea Events Killed", Desc = "0" })

            t:AddSection("Leviathan (Frozen Dimension)")
            t:AddToggle({
                Name = "Auto Leviathan (Segments trước, Head cuối cùng)",
                Description = "Né vùng đỏ đuôi (né ngang), beam, bão băng, la băng; đảm bảo >=8% damage mỗi segment.",
                Default = CFG.LeviFight == true,
                Flag = "NX_Levi",
                Callback = function(v)
                    CFG.LeviFight = v and true or false
                    U.kick(not U.initCall)
                end,
            })
            t:AddSlider({ Name = "Leviathan Hover Height", Min = 25, Max = 150, Default = CFG.LeviHeight or 75, Increment = 5,
                Callback = function(v) CFG.LeviHeight = cleanNum(v, 75) end })
            t:AddSlider({ Name = "Move On After Segment Damage (%)", Min = 8, Max = 50, Default = CFG.LeviShare or 15, Increment = 1,
                Callback = function(v) CFG.LeviShare = cleanNum(v, 15) end })

            t:AddSection("Sea Combat & Dodge Settings")
            t:AddToggle({ Name = "Dodge Sea Attacks (Bay cao/vòng khi quái ra chiêu)", Default = CFG.SeaDodge ~= false, Callback = function(v) CFG.SeaDodge = v end })
            t:AddDropdown({
                Name = "Sea Loadout Form", Options = { "auto", "form", "noform" }, Default = CFG.SeaEvForm or "auto",
                Callback = function(v) CFG.SeaEvForm = v end,
            })
            t:AddSlider({ Name = "Terrorshark / Fish Height (Y trên mặt biển)", Min = 15, Max = 100, Default = CFG.FishHeight or 30, Increment = 5,
                Callback = function(v) CFG.FishHeight = cleanNum(v, 30) end })
            t:AddSlider({ Name = "Sea Beast Height", Min = 25, Max = 200, Default = CFG.BeastHeight or 90, Increment = 5,
                Callback = function(v) CFG.BeastHeight = cleanNum(v, 90) end })
            t:AddSlider({ Name = "Lift Boat While Fighting (0 = không nâng)", Min = 0, Max = 300, Default = CFG.BoatLift or 150, Increment = 10,
                Callback = function(v) CFG.BoatLift = cleanNum(v, 150) end })
            t:AddSlider({ Name = "Sea Event Goal Count (Spy: 20)", Min = 1, Max = 100, Default = CFG.SeaEvGoal or 20, Increment = 1,
                Callback = function(v) CFG.SeaEvGoal = math.floor(cleanNum(v, 20)) end })
            t:AddToggle({ Name = "Stop When Sea Event Goal Reached", Default = CFG.SeaEvStopAtGoal == true, Callback = function(v) CFG.SeaEvStopAtGoal = v end })

            t:AddSection("Boat & Steering")
            t:AddDropdown({
                Name = "Steering", Options = { "manual", "auto" }, Default = CFG.SeaSteer or "manual",
                Callback = function(v) CFG.SeaSteer = v end,
            })
            t:AddSlider({ Name = "Boat Speed (studs/s)", Min = 100, Max = 500, Default = CFG.SeaSpeed or 300, Increment = 10,
                Callback = function(v) CFG.SeaSpeed = cleanNum(v, 300) end })
        end

        -- ---------------- RACE & MIRAGE ----------------
        do
            local t = Tabs.Race
            t:AddSection("Mirage Island (Sea 3)")
            bindMode(t, "mirage", "Auto Mirage Hunt",
                "Tự lái thuyền tìm Mirage (không rờicrater/lava), lên đảo làm đúng việc đã chọn rồi trả nhân vật lại.",
                function() return CFG.Hunt and CFG.HuntKind == "mirage" end,
                function(v) P.setHunt(v, "mirage") end)
            t:AddDropdown({
                Name = "Mirage Job",
                Options = { "mirage", "dealer", "mchest", "gear" },
                Default = CFG.MirageJob or "mirage",
                Callback = function(v) CFG.MirageJob = v end,
            })
            t:AddDropdown({
                Name = "Blue Gear Sky Requirement",
                Options = { "night", "full moon", "any" },
                Default = CFG.MirageNeed or "night",
                Callback = function(v) CFG.MirageNeed = v end,
            })

            t:AddSection("Auto Race V3 / V4 (chỉ kích khi Farm/PvP đang chạy)")
            t:AddToggle({ Name = "Auto Race V3 (T theo chu kỳ hồi chiêu thật ~28s)", Default = CFG.RaceV3 ~= false, Callback = function(v) CFG.RaceV3 = v U.syncGlobals() end })
            t:AddToggle({ Name = "Auto Race V4 / Awakening (Y ngay khi đầy RaceEnergy)", Default = CFG.RaceV4 ~= false, Callback = function(v) CFG.RaceV4 = v U.syncGlobals() end })
            t:AddToggle({ Name = "V4: Fight With Every Weapon Carried", Default = CFG.RaceAll ~= false, Callback = function(v) CFG.RaceAll = v end })
            U.racePara = t:AddParagraph({ Title = "Race Status", Desc = "..." })
        end

        -- ---------------- PREHISTORIC & VOLCANO ----------------
        do
            local t = Tabs.Prehistoric
            t:AddSection("Prehistoric Island & Volcano Event")
            bindMode(t, "prehistoric", "Auto Prehistoric Hunt (Full Loop + Hop)",
                "Craft Volcanic Magnet (Net RF/Craft đúng chuẩn client) -> tìm đảo (đi vòng tránh miệng núi lửa 220 studs) -> giữ prompt relic -> bảo vệ relic & đóng vent -> nhặt xương/trứng xác nhận bằng inventory -> hop.",
                function() return CFG.Hunt and CFG.HuntKind == "prehistoric" end,
                function(v) P.setHunt(v, "prehistoric") end)
            t:AddToggle({
                Name = "Volcano Event Alongside Any Mode",
                Description = "Cứ có Prehistoric Island trong server là ưu tiên chạy event núi lửa trước mọi mode.",
                Default = CFG.Volcano == true,
                Callback = function(v) CFG.Volcano = v and true or false U.kick(false) end,
            })
            t:AddToggle({ Name = "Craft Volcanic Magnet Before Sailing", Default = CFG.SeaMagnet ~= false, Callback = function(v) CFG.SeaMagnet = v end })
            t:AddDropdown({
                Name = "Lava Golem M1 Weapon",
                Options = { "Cursed Dual Katana", "Hallow Scythe", "" },
                Default = CFG.GolemWeapon or "Cursed Dual Katana",
                Callback = function(v) CFG.GolemWeapon = v end,
            })
            t:AddToggle({ Name = "Skull Guitar M1 On Vents", Default = CFG.VentGuitar ~= false, Callback = function(v) CFG.VentGuitar = v end })
            t:AddToggle({ Name = "Collect Bones & Dragon Egg (xác nhận inventory)", Default = CFG.VolcanoLoot ~= false, Callback = function(v) CFG.VolcanoLoot = v end })
            t:AddToggle({ Name = "Home By Respawn After Loot", Default = CFG.RespawnHome ~= false, Callback = function(v) CFG.RespawnHome = v end })
            t:AddDropdown({ Name = "After Volcano Event", Options = { "hop", "again" }, Default = CFG.VolcanoAfter or "hop", Callback = function(v) CFG.VolcanoAfter = v end })
            t:AddSlider({ Name = "Stay After Loot (giây để game lưu)", Min = 0, Max = 120, Default = CFG.LootStay or 20, Increment = 5,
                Callback = function(v) CFG.LootStay = cleanNum(v, 20) end })
            t:AddSlider({ Name = "Search Cap Per Server (phút, 0 = tắt)", Min = 0, Max = 40, Default = CFG.SeaSearchMinutes or 21, Increment = 1,
                Callback = function(v) CFG.SeaSearchMinutes = cleanNum(v, 21) end })
        end

        -- ---------------- ESP & STATS ----------------
        do
            local t = Tabs.Esp
            t:AddSection("Live Combat Stats")
            U.statDetailPara = t:AddParagraph({ Title = "Combat Readout", Desc = "..." })
            U.noDmgPara = t:AddParagraph({ Title = "Why No Damage (diagnostics)", Desc = "None" })
            t:AddSection("Server News Filters")
            for _, key in ipairs({ "fruit", "moon", "mirage", "prehistoric", "kitsune" }) do
                if CFG.NewsShow[key] ~= nil then
                    t:AddToggle({ Name = "News: " .. key, Default = CFG.NewsShow[key] == true, Callback = function(v) CFG.NewsShow[key] = v end })
                end
            end
        end

        -- ---------------- FRUIT & RAID ----------------
        do
            local t = Tabs.Raids
            t:AddSection("Auto Raid (Đảo 1 -> 5 tiến một chiều + chống kẹt 12s)")
            bindMode(t, "raid", "Auto Raid (Clear mọi mob trên đảo raid mới nhất)",
                "Chỉ tính đảo mở trong tầm khi timer đang chạy; kéo quái không leash; con nào không nhận damage từ magnet sẽ tới tận chỗ nó đánh.",
                function() return CFG.RaidMode end,
                function(v) CFG.RaidMode = v end, "NX_Raid")
            t:AddToggle({ Name = "Auto Start / Loop Raid (Mua chip bằng trái rẻ nhất <= cap)", Default = CFG.RaidLoop ~= false, Callback = function(v) CFG.RaidLoop = v U.syncGlobals() end })
            t:AddDropdown({
                Name = "Raid Chip",
                Options = { "Flame", "Ice", "Quake", "Light", "Dark", "Spider", "Magma", "Buddha", "Sand", "Rumble", "Dough", "Phoenix" },
                Default = CFG.RaidChip or "Flame",
                Callback = function(v) CFG.RaidChip = v end,
            })
            t:AddSlider({ Name = "Raid Pull Radius", Min = 100, Max = 800, Default = CFG.RaidRadius or 450, Increment = 25,
                Callback = function(v) CFG.RaidRadius = cleanNum(v, 450) end })
            t:AddSlider({ Name = "Raid Stuck Relocate (giây không mất máu)", Min = 4, Max = 30, Default = CFG.RaidStuckSecs or 12, Increment = 1,
                Callback = function(v) CFG.RaidStuckSecs = cleanNum(v, 12) end })
            U.raidPara = t:AddParagraph({ Title = "Raid Status", Desc = "..." })

            t:AddSection("Fruit Hunt & Keeper Guard")
            bindMode(t, "fruit", "Auto Fruit Hunt (Nhặt trái toàn server + Hop)",
                "Nhận diện cả trái spawn tự nhiên lẫn ngườí drop qua mesh/OriginalName; trái đắt không cất được thì giữ ở safe zone, CẤM hop.",
                function() return CFG.Hunt and CFG.HuntKind == "fruit" end,
                function(v) P.setHunt(v, "fruit") end, "NX_FruitHunt")
            t:AddToggle({ Name = "Store Fruit Immediately", Default = CFG.FruitStore == true, Callback = function(v) CFG.FruitStore = v end })
            t:AddToggle({ Name = "Store Backpack Fruits Before Every Hop", Default = CFG.FruitStoreOnHop ~= false, Callback = function(v) CFG.FruitStoreOnHop = v end })
            t:AddToggle({ Name = "Pick Up Player-Dropped Fruits", Default = CFG.FruitPlayerDrops == true, Callback = function(v) CFG.FruitPlayerDrops = v end })
            t:AddToggle({ Name = "Use Portals On Long Fruit Trips", Default = CFG.FruitPortals ~= false, Callback = function(v) CFG.FruitPortals = v end })
            t:AddDropdown({
                Name = "Too Good To Lose (Trade Value)",
                Options = { "Off", "10M", "20M", "60M", "100M" },
                Default = "20M",
                Callback = function(v)
                    local map = { Off = 0, ["10M"] = 1e7, ["20M"] = 2e7, ["60M"] = 6e7, ["100M"] = 1e8 }
                    CFG.FruitKeepValue = map[tostring(v)] or 2e7
                end,
            })
            U.fruitLogPara = t:AddParagraph({ Title = "Fruit History", Desc = "..." })
        end

        -- ---------------- COMBAT / PVP ----------------
        do
            local t = Tabs.Combat
            t:AddSection("Vũ khí riêng theo chế độ (Per-Mode Weapon & Mastery Goal)")
            CFG.FightWith = type(CFG.FightWith) == "table" and CFG.FightWith or {}
            CFG.FightGoal = type(CFG.FightGoal) == "table" and CFG.FightGoal or {}
            U.fwMode = "circuit"
            local fwOpts = { "MIX" }
            for _, n in ipairs(U.carriedList()) do if n ~= "" then table.insert(fwOpts, n) end end
            local fwDD, fgTog
            local modeDD = t:AddDropdown({
                Name = "Chế độ áp dụng (Mode)",
                Options = { "circuit", "raid", "random", "seaevents", "levi", "prehistoric", "elite", "mirage", "factory", "volcano" },
                Default = U.fwMode,
                Callback = function(v)
                    if type(v) ~= "string" or v == "" then return end
                    U.fwMode = v
                    if not U.syncing then
                        U.syncing = true
                        pcall(function() fwDD:Set(CFG.FightWith[v] or "MIX") end)
                        pcall(function() fgTog:Set(CFG.FightGoal[v] == true) end)
                        U.syncing = false
                    end
                end,
            })
            fwDD = t:AddDropdown({
                Name = "Vũ khí cho chế độ này (MIX = xoay tất cả)",
                Options = fwOpts,
                Default = CFG.FightWith[U.fwMode] or "MIX",
                Callback = function(v)
                    if U.syncing then return end
                    local name = (type(v) == "string") and v or "MIX"
                    CFG.FightWith[U.fwMode] = (name ~= "" and name ~= "MIX") and name or nil
                end,
            })
            table.insert(U.weaponDDs, fwDD)
            fgTog = t:AddToggle({
                Name = "Mastery Goal: đủ Stop Mastery At thì tự về MIX",
                Default = CFG.FightGoal[U.fwMode] == true,
                Callback = function(v)
                    if U.syncing then return end
                    CFG.FightGoal[U.fwMode] = v and true or nil
                end,
            })
            t:AddButton({
                Name = "Refresh vũ khí đang mang cho danh sách trên",
                Callback = function()
                    for _, n in ipairs(U.carriedList()) do
                        if n ~= "" then pcall(function() fwDD:Add(n) end) end
                    end
                end,
            })
            t:AddParagraph({
                Title = "Ưu tiên vũ khí trong combat",
                Desc = "1) Vũ khí riêng của chế độ đang chạy (FightWith) > 2) Mastery Weapon > 3) MIX (xoay Z/X/C/V các vũ khí bật). Trái vật lý ('... Fruit') không bao giờ được dùng để đánh.",
            })

            t:AddSection("PvP Assist (bật PvP sẽ tạm dừng Farm, tắt PvP trả lại)")
            t:AddToggle({
                Name = "PvP Mode",
                Default = CFG.Pvp == true,
                Callback = function(v)
                    if not U.initCall then
                        if v and P.running then P.stop() end
                        task.defer(P.pvpSet, v and true or false)
                    end
                end,
            })
            t:AddToggle({ Name = "PvP Silent Aim (Skills / Fruit TAP / Gun lên ngườí chơi)", Default = CFG.PvpAim ~= false, Callback = function(v) CFG.PvpAim = v end })
            t:AddToggle({ Name = "PvP Vision (Nhìn xa qua Pale Scarf / hiệu ứng che)", Default = CFG.PvpVision ~= false, Callback = function(v) CFG.PvpVision = v end })
            t:AddToggle({ Name = "Highlight Target & Marker", Default = CFG.PvpMark ~= false, Callback = function(v) CFG.PvpMark = v end })
            t:AddToggle({ Name = "Auto Face Target", Default = CFG.PvpFace ~= false, Callback = function(v) CFG.PvpFace = v end })
            t:AddSlider({ Name = "PvP Target Range", Min = 100, Max = 1000, Default = CFG.PvpRange or 300, Increment = 25,
                Callback = function(v) CFG.PvpRange = cleanNum(v, 300) end })
            t:AddToggle({ Name = "Dash Multiplier (Q)", Default = CFG.PvpDash ~= false, Callback = function(v) CFG.PvpDash = v end })
            t:AddSlider({ Name = "Dash Speed x", Min = 1, Max = 5, Default = CFG.PvpDashX or 1.5, Increment = 0.1,
                Callback = function(v) CFG.PvpDashX = cleanNum(v, 1.5) end })
            t:AddToggle({ Name = "Run Speed (theo số thật của game)", Default = CFG.PvpSpeed ~= false, Callback = function(v) CFG.PvpSpeed = v end })
            t:AddSlider({ Name = "Run Speed Target", Min = 50, Max = 400, Default = CFG.PvpSpeedTo or 112.5, Increment = 2.5,
                Callback = function(v) CFG.PvpSpeedTo = cleanNum(v, 112.5) end })
        end

        -- ---------------- TRAVEL & SERVERS ----------------
        do
            local t = Tabs.Travel
            t:AddSection("Travel Engine (Water-Is-Rock + Dijkstra Portal/Home)")
            t:AddSlider({ Name = "Travel / Fly Speed (studs/s)", Min = 100, Max = 800, Default = CFG.TravelSpeed or 330, Increment = 10,
                Callback = function(v) CFG.TravelSpeed = cleanNum(v, 330) end })
            t:AddSlider({ Name = "Instant Hop Distance (< n studs = dịch chuyển tức thì)", Min = 0, Max = 500, Default = CFG.InstantHop or 150, Increment = 10,
                Callback = function(v) CFG.InstantHop = cleanNum(v, 150) end })
            t:AddToggle({ Name = "Shortest Route Graph (Cổng Portal Castle/Mansion/Hydra)", Default = CFG.TravelRoutes ~= false, Callback = function(v) CFG.TravelRoutes = v end })
            t:AddToggle({ Name = "Use Home Button (TeleportToSpawn cùng Sea khi lợi >3s)", Default = CFG.TravelHome ~= false, Callback = function(v) CFG.TravelHome = v end })

            t:AddSection("Team & Server Hop")
            t:AddToggle({ Name = "Auto Pick Team On Join", Default = CFG.AutoTeam ~= false, Callback = function(v) CFG.AutoTeam = v end })
            t:AddDropdown({
                Name = "Team", Options = { "Pirates", "Marines" }, Default = CFG.Team or "Pirates",
                Callback = function(v) CFG.Team = v P.teamSave() task.spawn(P.pickTeam) end,
            })
            t:AddToggle({ Name = "Hop When Hunt Target Not Here", Default = CFG.HuntHop ~= false, Callback = function(v) CFG.HuntHop = v end })
            t:AddToggle({ Name = "God's Chalice Guard (Cấm hop/chết khi có Chalice)", Default = CFG.ChaliceGuard ~= false, Callback = function(v) CFG.ChaliceGuard = v end })
            t:AddDropdown({ Name = "Hop Order", Options = { "fewest", "most", "random" }, Default = CFG.HopOrder or "fewest", Callback = function(v) CFG.HopOrder = v end })
            t:AddButton({ Name = "Hop Server Now", Callback = function() task.spawn(P.hopNow) end })
            U.hopPara = t:AddParagraph({ Title = "Hop / Ping", Desc = "..." })
        end

        -- ---------------- SHOP ----------------
        do
            local t = Tabs.Shop
            t:AddSection("Inventory & Quick Actions")
            t:AddButton({ Name = "Store All Backpack Fruits Now (xác nhận 2 bước)", Callback = function() task.spawn(function() P.storeBeforeHop() end) end })
            t:AddButton({ Name = "Restore Rotated Weapon (Trả lại vũ khí ban đầu)", Callback = function() task.spawn(P.rotRestore) end })
            t:AddButton({ Name = "Re-Probe Best M1 Method (RegisterHit / Fruit TAP / Key)", Callback = function() task.spawn(P.reprobe) end })
            t:AddButton({ Name = "Apply Light Mode Now (Fast Mode + Mute + No Shake)", Callback = function() task.spawn(P.lightRun) end })
        end

        -- ---------------- MISC ----------------
        do
            local t = Tabs.Misc
            t:AddSection("Presets & Diagnostics")
            t:AddButton({
                Name = "Preset: Safe Farm (Aim Hidden + Magnet + Auto Haki/V3/V4)",
                Callback = function()
                    CFG.AimSkills, CFG.AimHidden, CFG.SilentAim = true, true, true
                    CFG.Magnet, CFG.StayHigh = true, true
                    CFG.AutoBuso, CFG.RaceV3, CFG.RaceV4 = true, true, true
                    U.syncGlobals()
                end,
            })
            t:AddButton({
                Name = "Copy JobId (clipboard)",
                Callback = function()
                    pcall(function() if setclipboard then setclipboard(tostring(game.JobId)) end end)
                end,
            })
            t:AddButton({
                Name = "Rejoin Current Server",
                Callback = function()
                    task.spawn(function()
                        pcall(function() RS:FindFirstChild("__ServerBrowser"):InvokeServer("teleport", game.JobId) end)
                    end)
                end,
            })
            U.execPara = t:AddParagraph({ Title = "Executor Capabilities", Desc = "..." })
            t:AddSection("Shutdown")
            t:AddButton({
                Name = "Close & Cleanup Hub (Dừng mọi loop, xóa UI, trả camera/hitbox)",
                Callback = function()
                    if genv.NexusStellaCleanup then genv.NexusStellaCleanup() end
                end,
            })
        end

        -- Extended Phase-2 tabs & sections (Shop, ESP, Fishing, Style/Soul Guitar chains, Movement/Visuals, World/Codes)
        if P.extras and type(P.extras.buildUI) == "function" then
            local okX, errX = xpcall(function() P.extras.buildUI(Tabs, U, cleanNum) end, function(e) return debug.traceback(tostring(e), 1) end)
            if not okX then warn("[NexusStella] extras UI error: " .. tostring(errX)) end
        end

        -- Logo + RightControl + OnClose + live status updater
        U.createLogo()
        table.insert(U.uiConns, UserInputService.InputBegan:Connect(function(input, processed)
            if not processed and input.KeyCode == Enum.KeyCode.RightControl then U.toggleUI() end
        end))

        local function shutdown()
            if P.extras then pcall(P.extras.shutdown) end
            pcall(function() P.setHunt(false) end)
            CFG.LeviFight, CFG.Volcano, CFG.Pvp = false, false, false
            pcall(P.pvpSet, false)
            pcall(P.stop)
            for _, c in ipairs(U.uiConns) do pcall(function() c:Disconnect() end) end
            table.clear(U.uiConns)
            if U.logoGui then pcall(function() U.logoGui:Destroy() end) end
            if Redz.ScreenGui then pcall(function() Redz.ScreenGui:Destroy() end) end
            gui = nil
            U.window = nil
            U.syncGlobals()
        end
        Redz.OnClose = shutdown
        U.shutdown = shutdown
        genv.NexusStellaCleanup = shutdown
        genv.NexusStella = {
            Window = win,
            RedzLib = Redz,
            Engine = P,
            CFG = CFG,
            Tabs = Tabs,
            Start = function() U.kick(true) end,
            Stop = function() P.stop() U.syncGlobals() end,
            Shutdown = shutdown,
            SetVisible = U.setVisible,
            ToggleUI = U.toggleUI,
            UsingPatchedRedz = function() return U.usingPatchedRedz end,
            Version = "4.0",
        }

        -- Refresh weapon dropdowns whenever backpack/character tools change.
        -- Debounced + signature-guarded + per-dropdown dedup: rapid Equip/Unequip must never
        -- append duplicate Redz options (which previously snowballed into hundreds of Tween tasks).
        local lastWeaponSig = table.concat(U.carriedList(), "\n")
        local weaponRefreshQueued = false
        local function doRefreshWeapons()
            weaponRefreshQueued = false
            if gui == nil or not U.weaponDDs then return end
            local list = U.carriedList()
            local sig = table.concat(list, "\n")
            if sig == lastWeaponSig then return end
            lastWeaponSig = sig
            for _, dd in ipairs(U.weaponDDs) do
                local added = rawget(dd, "_nexusAdded")
                if type(added) ~= "table" then added = {} rawset(dd, "_nexusAdded", added) end
                for i = 2, #list do
                    local nm = list[i]
                    if type(nm) == "string" and not added[nm] then
                        local okAdd = pcall(function() dd:Add(nm) end)
                        if okAdd then added[nm] = true end
                    end
                end
            end
        end
        local function queueRefreshWeapons()
            if weaponRefreshQueued then return end
            weaponRefreshQueued = true
            task.delay(0.25, doRefreshWeapons)
        end
        local function watchToolContainer(container)
            if not container then return end
            table.insert(U.uiConns, container.ChildAdded:Connect(queueRefreshWeapons))
            table.insert(U.uiConns, container.ChildRemoved:Connect(queueRefreshWeapons))
        end
        watchToolContainer(player:FindFirstChildOfClass("Backpack"))
        watchToolContainer(player.Character)
        table.insert(U.uiConns, player.CharacterAdded:Connect(function(ch)
            lastWeaponSig = ""
            watchToolContainer(ch)
            queueRefreshWeapons()
        end))

        U.building = false
        U.syncGlobals()

        -- Live readouts (1 Hz, stops automatically when a new copy replaces _G.BFF)
        task.spawn(function()
            local tickN = 0
            while _G.BFF == P and U.window do
                tickN += 1
                pcall(function()
                    local st, line = P.state()
                    local mode = P.modeNow() or "none"
                    U.statusPara:Set("Status [" .. (P.running and "RUNNING" or "IDLE") .. "] · " .. tostring(mode),
                        tostring(st) .. " — " .. tostring(line))
                    local s = P.stats()
                    local mins = (s.startedAt and s.startedAt > 0) and math.max((os.clock() - s.startedAt) / 60, 1 / 60) or 0
                    local kpm = mins > 0 and (s.kills / mins) or 0
                    U.statPara:SetDesc(string.format("Kills: %d (%.1f/min) · Piles: %d · Quests: %d · Casts: %d (hit %d / miss %d)",
                        s.kills or 0, kpm, s.piles or 0, P.quest.done or 0, s.casts or 0, s.castsHit or 0, s.castsMissed or 0))
                    U.questPara:Set("Quest Tracker · done: " .. tostring(P.quest.done or 0), tostring(P.quest.note or ""))
                    U.serverPara:SetDesc(string.format("Players: %d/%d · Sea: %s · Team: %s · JobId: %s",
                        #Players:GetPlayers(), Players.MaxPlayers or 12,
                        tostring((game.PlaceId == 2753915549 or game.PlaceId == 85211729168715) and 1
                            or ((game.PlaceId == 4442272183 or game.PlaceId == 79091703265657) and 2 or 3)),
                        tostring(player.Team and player.Team.Name or "None"), tostring(game.JobId)))
                    if P.news and P.news.chip then
                        local okC, chip = pcall(P.news.chip, os.clock())
                        local okH, heads = pcall(P.news.headlines, os.clock())
                        local htxt = ""
                        if okH and type(heads) == "table" then
                            local bits = {}
                            for i = 1, math.min(3, #heads) do
                                local h = heads[i]
                                table.insert(bits, type(h) == "table" and (h.text or h.title or h.line or "") or tostring(h))
                            end
                            htxt = table.concat(bits, " · ")
                        end
                        U.newsPara:SetDesc((okC and tostring(chip) or "") .. (htxt ~= "" and ("\n" .. htxt) or ""))
                    end
                    if P.race and P.race.text then
                        local okR, rt = pcall(P.race.text)
                        U.racePara:SetDesc(okR and tostring(rt) or "...")
                    end
                    U.hopPara:SetDesc(tostring(P.pingNote and P.pingNote() or ""))
                    if P.seaev then
                        U.seaPara:SetDesc(string.format("Killed: %s / %d · Dodges: %s · Last dodge: %s",
                            tostring(P.seaev.killed or P.seaev.count or 0), CFG.SeaEvGoal or 20,
                            tostring(P.seaev.dodges or 0), tostring(P.seaev.lastDodge or "none")))
                    end
                    U.statDetailPara:SetDesc(string.format("M1 swings: %d · Swaps: %d · Flights: %d · Pulled back: %d · Put back: %d · Escapes: %d",
                        s.m1 or 0, s.swaps or 0, s.flights or 0, s.pulledBack or 0, s.putBack or 0, s.escapes or 0))
                    U.noDmgPara:SetDesc((type(P.noDamage) == "table" and #P.noDamage > 0) and table.concat(P.noDamage, "\n") or "None")
                    if tickN % 5 == 0 then
                        local okF, fl = pcall(P.fruitLogLines, 6)
                        if okF and type(fl) == "table" then
                            U.fruitLogPara:SetDesc(#fl > 0 and table.concat(fl, "\n") or "No fruits recorded yet")
                        elseif okF then
                            U.fruitLogPara:SetDesc(tostring(fl))
                        end
                        local have = {}
                        for _, nm in ipairs(EXEC_NEEDS) do have[nm] = (type(genv[nm]) == "function") or (type(_G[nm]) == "function") end
                        local nOk, miss = execChecks(have)
                        U.execPara:SetDesc(string.format("%d/%d executor APIs · missing: %s", nOk, #EXEC_NEEDS,
                            #miss > 0 and table.concat(miss, ", ") or "none"))
                    end
                end)
                task.wait(1)
            end
        end)

        if U.Settings.UIHidden then task.defer(U.setVisible, false) end
        return win
    end
end
