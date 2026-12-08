-- =========================================================
-- NEXUS STELLA v4.0 — EXTENDED FEATURES (Phase 2)
-- =========================================================
-- Clean, un-obfuscated ports of the Nexus Stella / v3.4 extra tabs:
-- Shop & Crafting, Auto Stats, Billboard ESP, Auto Fishing (reel-bar aware),
-- Fighting-style / Material / Item chains, Movement & Visuals, Raid Awakener,
-- World Travel / Teleports, Redeem Codes.
--
-- Every background job runs under its own abort token (NX.jobs[id].token):
-- turning a toggle OFF invalidates its token immediately and releases any BFF
-- farm claim it held (P.stop -> epoch bump). Nothing loops forever after OFF
-- or OnClose, and nothing is obfuscated.
-- =========================================================

local NX = {
    flags = {},
    jobs = {},
    svc = {},
    farmOwner = nil,
    farmPrev = nil,
    closed = false,
    note = {},
    paras = {},
}
P.extras = NX
_G.NexusExtras = NX

do
    local Players = game:GetService("Players")
    local player = Players.LocalPlayer
    local function svc(n)
        local s = NX.svc[n]
        if not s then s = game:GetService(n) NX.svc[n] = s end
        return s
    end
    NX.svcOf = svc

    local function RS() return svc("ReplicatedStorage") end
    local function WS() return workspace end

    function NX.say(id, text)
        NX.note[id] = tostring(text)
        local p = NX.paras[id]
        if p then pcall(function() p:SetDesc(tostring(text)) end) end
    end

    -- Safe remote wrappers (all verified against Blox Fruits client v4623).
    function NX.commF(...)
        local args = table.pack(...)
        local cf = RS():FindFirstChild("Remotes") and RS().Remotes:FindFirstChild("CommF_")
        if not cf then return nil, "no CommF_" end
        local ok, r = pcall(function() return cf:InvokeServer(table.unpack(args, 1, args.n)) end)
        if not ok then return nil, r end
        return r
    end
    function NX.commE(...)
        local args = table.pack(...)
        local ce = RS():FindFirstChild("Remotes") and RS().Remotes:FindFirstChild("CommE")
        if not ce then return nil end
        local ok, r = pcall(function() return ce:FireServer(table.unpack(args, 1, args.n)) end)
        return ok and r or nil
    end
    function NX.net(path)
        local mods = RS():FindFirstChild("Modules")
        local net = mods and mods:FindFirstChild("Net")
        return net and net:FindFirstChild(path) or RS():FindFirstChild(path)
    end
    function NX.netCall(path, ...)
        local args = table.pack(...)
        local r = NX.net(path)
        if not r then return nil end
        local ok, res = pcall(function()
            if r:IsA("RemoteFunction") then return r:InvokeServer(table.unpack(args, 1, args.n)) end
            return r:FireServer(table.unpack(args, 1, args.n))
        end)
        return ok and res or nil
    end

    -- ---------- Abortable job registry ----------
    function NX.isOn(id) return NX.flags[id] == true and not NX.closed end
    function NX.syncToolHold()
        if NX.isOn("AutoFish") then P.toolHold = NX.fish and NX.fish.rod or "Fishing Rod"
        else P.toolHold = nil end
    end
    function NX.startJob(id, fn)
        if NX.isOn(id) and NX.jobs[id] then return end
        NX.flags[id] = true
        if id == "AutoFish" then NX.syncToolHold() end
        local rec = { token = (NX.jobs[id] and NX.jobs[id].token or 0) + 1 }
        NX.jobs[id] = rec
        task.spawn(function()
            local ok, err = xpcall(function() fn(rec.token) end, function(e)
                return debug.traceback(tostring(e), 1)
            end)
            if not ok then
                NX.lastJobExit = id .. ": " .. tostring(err)
                warn("[NexusStella] job " .. id .. " error: " .. tostring(err))
            end
            if NX.jobs[id] == rec then
                NX.jobs[id] = nil
                if not ok and not NX.closed then
                    -- A crashed job must never leave its toggle/flag stuck ON or keep holding the farm.
                    NX.flags[id] = false
                    if id == "AutoFish" then NX.syncToolHold() end
                    NX.releaseFarm(id)
                    if NX.onJobStopped then pcall(NX.onJobStopped, id) end
                elseif NX.flags[id] == true and not NX.closed then
                    NX.lastJobExit = id .. ": exited early while flag ON (tok=" .. tostring(rec.token) .. ")"
                end
            end
        end)
    end
    function NX.alive(id, tok)
        return not NX.closed and NX.flags[id] == true and NX.jobs[id] ~= nil and NX.jobs[id].token == tok
    end
    function NX.wait(id, tok, secs)
        -- Accumulate actual task.wait time (do NOT poll os.clock(), which is CPU-only under some hosts).
        local rem = math.max(tonumber(secs) or 0.1, 0)
        while rem > 0 do
            if not NX.alive(id, tok) then return false end
            local step = math.min(0.1, rem)
            -- Parenthesize: task.wait() returns (elapsed, totalElapsed); without () the 2nd value
            -- becomes tonumber's `base` argument and throws "base out of range" on Roblox.
            local waited = tonumber((task.wait(step))) or step
            rem -= math.max(step, waited)
        end
        return NX.alive(id, tok)
    end
    local function isNxPrimary(id)
        return id == "farmLevel" or id == "circuit" or id == "farmBoss"
    end
    function NX.releaseFarm(id)
        if NX.farmOwner ~= id then
            if NX._parkedOwner == id then
                local prev = NX.farmPrev
                NX._parkedOwner, NX.farmPrev, NX.uiOwner = nil, nil, nil
                if prev then
                    if prev.masteryWeapon ~= nil then CFG.MasteryWeapon = prev.masteryWeapon end
                    if prev.masteryStop ~= nil then CFG.MasteryStop = prev.masteryStop end
                end
            end
            return
        end
        local prev = NX.farmPrev
        NX.farmOwner, NX.farmPrev, NX.uiOwner, NX._parkedOwner = nil, nil, nil, nil
        local U = P.ui
        if U and isNxPrimary(U.activePrimary) then
            U.clearPrimary(nil, true)
            U.activePrimary = nil
        elseif U then
            U.syncing = true
        end
        CFG.Circuit = false
        CFG.Quests = false
        CFG.Targets = {}
        if prev then
            if prev.masteryWeapon ~= nil then CFG.MasteryWeapon = prev.masteryWeapon end
            if prev.masteryStop ~= nil then CFG.MasteryStop = prev.masteryStop end
        end
        if U then U.syncing = false U.kick(false) end
        if P.running and not (U and U.anyModeOn()) then P.stop("extras toggle off") end
    end
    function NX.stopJob(id)
        NX.flags[id] = false
        if id == "AutoFish" then NX.syncToolHold() end
        if NX.jobs[id] then NX.jobs[id].token += 1 NX.jobs[id] = nil end
        NX.releaseFarm(id)
    end
    function NX.toggleJob(id, on, fn)
        if on then NX.startJob(id, fn) else NX.stopJob(id) end
    end
    function NX.stopAll()
        for id in pairs(NX.flags) do NX.stopJob(id) end
        P.toolHold = nil
        NX.esp.clear()
        NX.move.stopFly()
        NX.move.setNoClip(false)
        if NX.visual and NX.visual.restore then NX.visual.restore() end
    end
    -- Called when the user switches primary mode (or manually turns off the primary toggle
    -- a chain is borrowing): stop farm-capable NX jobs even while parked between steps,
    -- so a parked chain never re-claims the engine over the user's new mode.
    -- (Helper kept function-local to stay well under Luau's 200-register block limit.)
    function NX.releaseConflicting()
        local function canDriveFarm(id)
            return id == "AutoMaterial" or id == "raid:Law"
                or (type(id) == "string" and (id:sub(1, 6) == "style:" or id:sub(1, 6) == "chain:"))
        end
        local ids = {}
        for id, on in pairs(NX.flags) do
            if on == true and canDriveFarm(id) then table.insert(ids, id) end
        end
        for _, id in ipairs(ids) do
            NX.stopJob(id)
            if NX.onJobStopped then pcall(NX.onJobStopped, id) end
        end
        if NX.farmOwner then NX.releaseFarm(NX.farmOwner) end
    end

    -- Claim the BFF engine (fly + spawn-centre magnet + combat + water guard)
    -- for a list of species, optionally with a single mastery weapon.
    function NX.claimFarm(id, targets, useQuest, masteryWeapon, masteryStop)
        targets = targets or {}
        if NX.farmOwner ~= id and NX.farmPrev == nil then
            NX.farmPrev = { masteryWeapon = CFG.MasteryWeapon, masteryStop = CFG.MasteryStop }
        end
        NX.farmOwner = id
        local U = P.ui
        local ownerId = (#targets == 0) and "farmLevel"
            or (#targets == 1 and P.BOSS and P.BOSS[targets[1]] ~= nil) and "farmBoss"
            or "circuit"
        if U then
            if not (U.modeCtrls and U.modeCtrls[ownerId]) then ownerId = (#targets == 0) and "farmLevel" or "circuit" end
            U.syncing = true
            pcall(P.setHunt, false)
            U.clearPrimary(ownerId, true)
            U.activePrimary = ownerId
            NX.uiOwner = ownerId
            U.syncing = true
        else
            CFG.RaidMode, CFG.RandomMode, CFG.LeviFight, CFG.Volcano = false, false, false, false
        end
        CFG.Targets = targets
        CFG.Quests = useQuest == true
        CFG.Circuit = true
        CFG.MasteryWeapon = (type(masteryWeapon) == "string" and masteryWeapon) or ""
        if masteryStop ~= nil then CFG.MasteryStop = masteryStop end
        if U then
            -- Do NOT call entry.ctrl:Set(true) here: Redz defers SetToggle via task.spawn, so if the
            -- chain parks within the same step the late ON echo would look like a fresh user click.
            -- The chain's own toggle already shows it is active; activePrimary/uiOwner guard stale OFFs.
            U.syncing = false
            U.kick(true)
        end
    end
    -- Idle claim while waiting for a material/currency/quest step: stop driving
    -- the character until the next tick needs combat again.
    function NX.parkFarm(id)
        if NX.farmOwner == id then
            local savedPrev, owner = NX.farmPrev, id
            NX.releaseFarm(id)
            NX.farmPrev = savedPrev -- keep original user picks until the chain truly ends
            NX._parkedOwner = owner
        end
    end

    -- ---------- Character / Currency / Inventory helpers ----------
    function NX.hrp()
        local c = player.Character
        return c and c:FindFirstChild("HumanoidRootPart") or nil, c
    end
    function NX.seaNow()
        local pid = game.PlaceId
        if pid == 2753915549 then return 1 end
        if pid == 4442272183 then return 2 end
        if pid == 7449423635 then return 3 end
        -- Mock / unknown place: default to Sea 3 tables
        return 3
    end
    function NX.currency()
        local d = player:FindFirstChild("Data")
        if not d then return 0, 0, 0 end
        local beli = d:FindFirstChild("Beli")
        local frag = d:FindFirstChild("Fragments")
        local lv = d:FindFirstChild("Level")
        return (beli and tonumber(beli.Value)) or 0, (frag and tonumber(frag.Value)) or 0, (lv and tonumber(lv.Value)) or 0
    end
    NX._lastTravel = 0
    function NX.ensureSea(sea, id)
        if not sea or NX.seaNow() == sea then return true end
        local cmd = (sea == 1 and "TravelMain") or (sea == 2 and "TravelDressrosa") or "TravelZou"
        NX.say(id or "chain", ("Cần ở Sea %d (hiện tại Sea %d) — gọi %s..."):format(sea, NX.seaNow(), cmd))
        if os.clock() - NX._lastTravel >= 8 then
            NX._lastTravel = os.clock()
            NX.commF(cmd)
        end
        return false
    end

    NX._invCache, NX._invAt = nil, 0
    function NX.inventory(force)
        if not force and NX._invCache and os.clock() - NX._invAt < 2.5 then return NX._invCache end
        local inv = NX.commF("getInventory")
        if type(inv) == "table" then NX._invCache, NX._invAt = inv, os.clock() end
        return NX._invCache or {}
    end
    function NX.matCount(name, force)
        local want = tostring(name)
        local alias = (want == "Bone") and "Bones" or ((want == "Bones") and "Bone" or nil)
        local fallback = nil
        for _, item in pairs(NX.inventory(force)) do
            if type(item) == "table" then
                local nm = item.Name
                if nm == want or (alias and nm == alias) then
                    local cnt = tonumber(item.Count) or 0
                    if item.Type == "Material" then return cnt end
                    if fallback == nil then fallback = cnt end
                end
            end
        end
        return fallback or 0
    end
    function NX.invItem(name)
        for _, item in pairs(NX.inventory()) do
            if type(item) == "table" and item.Name == name then return item end
        end
        return nil
    end
    function NX.findTool(name)
        local bp = player:FindFirstChildOfClass("Backpack")
        local ch = player.Character
        return (bp and bp:FindFirstChild(name)) or (ch and ch:FindFirstChild(name)) or nil
    end
    function NX.ownsItem(name)
        return NX.findTool(name) ~= nil or NX.invItem(name) ~= nil
    end
    function NX.mastery(name)
        local t = NX.findTool(name)
        local lv = t and t:FindFirstChild("Level")
        if lv and tonumber(lv.Value) then return tonumber(lv.Value) end
        if t and tonumber(t:GetAttribute("Level")) then return tonumber(t:GetAttribute("Level")) end
        local it = NX.invItem(name)
        if it then return tonumber(it.Mastery or it.Level or (it.Count and 0)) or 0 end
        return 0
    end

    -- =========================================================
    -- 1. SHOP & CRAFTING (CommF_ exact v4623 commands)
    -- =========================================================
    NX.shop = {}
    NX.shop.abilities = {
        { "Buso (Enhancement) — 25.000 Beli", "BuyHaki", "Buso" },
        { "Geppo (Sky Jump) — 10.000 Beli", "BuyHaki", "Geppo" },
        { "Soru — 50.000 Beli", "BuyHaki", "Soru" },
        { "Ken / Observation Haki — 750.000 Beli", "KenTalk", "Buy" },
        { "Observation V2 (KenTalk2)", "KenTalk2", "Buy" },
        { "Flash Step (Đảo 2/3 nếu có)", "BuyHaki", "FlashStep" },
    }
    NX.shop.styles = {
        { "Black Leg — 150.000 Beli", "BuyBlackLeg" },
        { "Electro — 500.000 Beli", "BuyElectro" },
        { "Fishman Karate — 750.000 Beli", "BuyFishmanKarate" },
        { "Dragon Claw — 1.500 Fragments", "BlackbeardReward", "DragonClaw", "2" },
        { "Superhuman — 3.000.000 Beli", "BuySuperhuman" },
        { "Death Step — 2.500.000 Beli + 5.000 Frag", "BuyDeathStep" },
        { "Sharkman Karate — 2.500.000 Beli + 5.000 Frag", "BuySharkmanKarate" },
        { "Electric Claw — 3.000.000 Beli + 3.000 Frag", "BuyElectricClaw" },
        { "Dragon Talon — 3.000.000 Beli + 5.000 Frag + Fire Essence", "BuyDragonTalon" },
        { "Godhuman — 5.000.000 Beli + 5.000 Frag + Materials", "BuyGodhuman" },
        { "Sanguine Art — 5.000.000 Beli + 5.000 Frag + Materials", "BuySanguineArt" },
    }
    NX.shop.weapons = {
        { "Cutlass", "BuyItem", "Cutlass" }, { "Katana", "BuyItem", "Katana" },
        { "Iron Mace", "BuyItem", "Iron Mace" }, { "Dual Katana", "BuyItem", "Duel Katana" },
        { "Triple Katana", "BuyItem", "Triple Katana" }, { "Pipe", "BuyItem", "Pipe" },
        { "Dual-Headed Blade", "BuyItem", "Dual-Headed Blade" }, { "Bisento", "BuyItem", "Bisento" },
        { "Soul Cane", "BuyItem", "Soul Cane" }, { "Slingshot", "BuyItem", "Slingshot" },
        { "Musket", "BuyItem", "Musket" }, { "Flintlock", "BuyItem", "Flintlock" },
        { "Refined Flintlock", "BuyItem", "Refined Flintlock" }, { "Dual Flintlock", "BuyItem", "Dual Flintlock" },
        { "Cannon", "BuyItem", "Cannon" }, { "Kabucha — 1.500 Frag", "BlackbeardReward", "Slingshot", "2" },
        { "Bizarre Rifle", "BuyItem", "Bizarre Rifle" },
    }
    NX.shop.accessories = {
        { "Black Cape", "BuyItem", "Black Cape" }, { "Swordsman Hat", "BuyItem", "Swordsman Hat" },
        { "Tomoe Ring — 500 Frag", "BuyItem", "Tomoe Ring" }, { "Ghoul Mask", "BuyItem", "Ghoul Mask" },
        { "Buso Color (ColorsDealer)", "ColorsDealer", "2" },
        { "Legendary Sword: Saddi / Shisui / Wando (3.000.000 Beli — thử cả 3)", "__LegendarySword" },
        { "True Triple Katana — 2.000.000 Beli", "MysteriousMan", "2" },
    }
    NX.shop.fragmentsAndRaces = {
        { "Stats Refund — 2.500 Frag", "BlackbeardReward", "Refund", "2" },
        { "Race Reroll — 3.000 Frag", "BlackbeardReward", "Reroll", "2" },
        { "Ghoul Race (Ectoplasm Change 4)", "Ectoplasm", " Change", 4 },
        { "Cyborg Race — 2.500 Frag", "CyborgTrainer", " Buy" },
        { "Upgrade Race V2/V3 (UpgradeRace Buy)", "UpgradeRace", "Buy" },
        { "Random Fruit Cousin (Cousin Buy)", "Cousin", "Buy" },
        { "Bones Random Surprise x1 (50 Bones)", "Bones", "Buy", 1, 1 },
        { "Bones Random Surprise x10 (500 Bones)", "Bones", "Buy", 1, 10 },
        { "Gravestone: Pray", "gravestoneEvent", 1 },
        { "Gravestone: Try Luck", "gravestoneEvent", 2, true },
    }
    NX.shop.candies = {
        { "Candy: x2 EXP 15 phút (75 Candy)", "Candies", "Buy", 1, 1 },
        { "Candy: Stats Refund (75 Candy)", "Candies", "Buy", 1, 2 },
        { "Candy: Race Reroll (100 Candy)", "Candies", "Buy", 1, 3 },
        { "Candy: 200 Fragments (50 Candy)", "Candies", "Buy", 2, 1 },
        { "Candy: 500 Fragments (100 Candy)", "Candies", "Buy", 2, 2 },
    }
    NX.craft = {
        sea = {
            { "Shark Tooth Necklace", "SharkTooth" }, { "Terror Jaw", "TerrorJaw" },
            { "Shark Anchor", "SharkAnchor" }, { "Leviathan Crown", "LeviathanCrown" },
            { "Leviathan Shield", "LeviathanShield" }, { "Beast Hunter (Leviathan Boat)", "LeviathanBoat" },
            { "Legendary Scroll", "LegendaryScroll" }, { "Mythical Scroll", "MythicalScroll" },
        },
        volcano = {
            { "Dragonheart", "Dragonheart" }, { "Dragonstorm", "Dragonstorm" },
            { "Dino Hood", "DinoHood" }, { "T-Rex Skull", "TRexSkull" },
            { "Volcanic Magnet", "__VolcanicMagnet" },
        },
    }
    function NX.shopRun(row)
        if row[2] == "__LegendarySword" then
            NX.commF("LegendarySwordDealer", "1")
            NX.commF("LegendarySwordDealer", "2")
            return NX.commF("LegendarySwordDealer", "3")
        end
        return NX.commF(row[2], row[3], row[4], row[5])
    end
    function NX.craftRun(key)
        if key == "__VolcanicMagnet" then
            local r = NX.netCall("RF/Craft", "Craft", "Volcanic Magnet", {})
            if r == nil then r = NX.commF("CraftItem", "Craft", "VolcanicMagnet") end
            return r
        end
        return NX.commF("CraftItem", "Craft", key)
    end

    -- =========================================================
    -- 2. AUTO STATS (single bulk AddPoint call per tick)
    -- =========================================================
    NX.statMap = { Melee = "Melee", Defense = "Defense", Sword = "Sword", Gun = "Gun", ["Blox Fruit"] = "Demon Fruit" }
    NX.statSel = { Melee = true, Defense = true, Sword = false, Gun = false, ["Blox Fruit"] = false }
    function NX.allocateStats()
        local d = player:FindFirstChild("Data")
        local ptsObj = d and d:FindFirstChild("Points")
        local pts = ptsObj and tonumber(ptsObj.Value) or 0
        if not pts or pts <= 0 then return 0 end
        local chosen = {}
        for label, on in pairs(NX.statSel) do
            if on then table.insert(chosen, NX.statMap[label]) end
        end
        if #chosen == 0 then return 0 end
        local per = math.max(1, math.floor(pts / #chosen))
        local sent = 0
        for i, stat in ipairs(chosen) do
            local n = (i == #chosen) and (pts - sent) or per
            if n > 0 then
                NX.commF("AddPoint", stat, n)
                sent += n
            end
        end
        return sent
    end

    -- =========================================================
    -- 3. ESP (BillboardGui + Highlight — works on every executor, no Drawing lib)
    -- =========================================================
    NX.esp = { kinds = {}, folder = nil, tracked = {} }
    NX.esp.colors = {
        Player = Color3.fromRGB(255, 120, 90),
        Fruit = Color3.fromRGB(255, 80, 220),
        Chest = Color3.fromRGB(255, 215, 60),
        Island = Color3.fromRGB(110, 220, 255),
        Flower = Color3.fromRGB(255, 110, 160),
        Berry = Color3.fromRGB(160, 255, 120),
        Mirage = Color3.fromRGB(190, 150, 255),
    }
    local function espParent()
        local ok, cg = pcall(function() return game:GetService("CoreGui") end)
        if ok and cg then
            local okT = pcall(function() local t = Instance.new("ScreenGui") t.Parent = cg t:Destroy() end)
            if okT then return cg end
        end
        return player:WaitForChild("PlayerGui")
    end
    local function espFolder()
        if NX.esp.folder and NX.esp.folder.Parent then return NX.esp.folder end
        local par = espParent()
        local old = par:FindFirstChild("NexusESP")
        if old then old:Destroy() end
        local f = Instance.new("Folder")
        f.Name = "NexusESP"
        f.Parent = par
        NX.esp.folder = f
        return f
    end
    function NX.esp.anyOn()
        if NX.closed then return false end
        for _, v in pairs(NX.esp.kinds) do if v then return true end end
        return false
    end
    local ISLANDS = {
        [1] = { "Starter Island", "Jungle", "Pirate Village", "Desert", "Frozen Village", "Marine Fortress", "Middle Town", "Skylands", "Prison", "Colosseum", "Magma Village", "Underwater City", "Fountain City" },
        [2] = { "Kingdom of Rose", "Green Zone", "Graveyard", "Snow Mountain", "Hot and Cold", "Cursed Ship", "Ice Castle", "Forgotten Island", "Dark Arena", "Cafe", "Mansion" },
        [3] = { "Port Town", "Hydra Island", "Great Tree", "Floating Turtle", "Castle on the Sea", "Haunted Castle", "Sea of Treats", "Tiki Outpost", "Mirage Island", "Kitsune Island", "Prehistoric Island", "Frozen Dimension" },
    }
    local FLOWER_NAMES = { ["Flower1"] = "Blue Flower", ["Flower2"] = "Red Flower", ["Flower3"] = "Yellow Flower" }
    local function isFruitInst(o)
        if o:IsA("Tool") then return P.isPhysicalFruit and P.isPhysicalFruit(o) or o.Name:find(" Fruit") ~= nil end
        if o:IsA("Model") then
            local n = o.Name
            if n:find(" Fruit") then return true end
            if P.fruitOrig then
                local ok, r = pcall(P.fruitOrig, n)
                if ok and type(r) == "string" and r ~= "" then return true end
            end
        end
        return false
    end
    local CHEST_NAMES = { Chest1 = "Silver Chest", Chest2 = "Gold Chest", Chest3 = "Diamond Chest", MirageChest = "Fragment Chest", ["Chest"] = "Chest" }
    local SE_ISLANDS = { ["Mirage Island"] = "Mirage Island", ["Prehistoric Island"] = "Prehistoric Island", ["Kitsune Island"] = "Kitsune Island", ["Frozen Dimension"] = "Frozen Dimension" }

    local function espPosOf(o)
        if not o or not o.Parent then return nil end
        if o:IsA("Model") then
            local ok, cf = pcall(function() return o:GetPivot() end)
            return ok and cf and cf.Position or (o.PrimaryPart and o.PrimaryPart.Position) or nil
        end
        if o:IsA("BasePart") then return o.Position end
        if o:IsA("Tool") then
            local h = o:FindFirstChild("Handle")
            return h and h.Position or nil
        end
        return nil
    end
    local function setEspEntry(o, kind, title, color, adornee)
        local rec = NX.esp.tracked[o]
        if not rec then
            local bb = Instance.new("BillboardGui")
            bb.Name = "NX_ESP_" .. kind
            bb.Size = UDim2.new(0, 180, 0, 40)
            bb.StudsOffset = Vector3.new(0, 3.5, 0)
            bb.AlwaysOnTop = true
            bb.MaxDistance = 50000
            local tl = Instance.new("TextLabel")
            tl.Name = "Tag"
            tl.Size = UDim2.new(1, 0, 1, 0)
            tl.BackgroundTransparency = 1
            tl.TextStrokeTransparency = 0.2
            tl.TextScaled = true
            tl.Font = Enum.Font.GothamBold
            tl.TextColor3 = color
            tl.Parent = bb
            bb.Parent = espFolder()
            bb.Adornee = adornee or o
            rec = { bb = bb, tl = tl }
            NX.esp.tracked[o] = rec
        end
        if not adornee or not adornee.Parent then
            local p = espPosOf(o)
            if not p then return end
            local anchor = rec.anchor
            if not anchor then
                anchor = Instance.new("Part")
                anchor.Name = "NXAnchor"
                anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
                anchor.Transparency = 1
                anchor.Size = Vector3.new(0.5, 0.5, 0.5)
                anchor.Parent = espFolder()
                rec.anchor = anchor
            end
            anchor.Position = p
            rec.bb.Adornee = anchor
        end
        rec.kind, rec.title, rec.color, rec.seen = kind, title, color, true
    end

    function NX.esp.scan()
        for _, rec in pairs(NX.esp.tracked) do rec.seen = false end
        local k = NX.esp.kinds
        if k.Player then
            for _, pl in ipairs(Players:GetPlayers()) do
                if pl ~= player and pl.Character then
                    local hr = pl.Character:FindFirstChild("HumanoidRootPart")
                    local hm = pl.Character:FindFirstChildOfClass("Humanoid")
                    if hr and hm and hm.Health > 0 then
                        local team = (pl.Team and type(pl.Team.Name) == "string" and pl.Team.Name) or "No Team"
                        local col = (team == "Marines") and Color3.fromRGB(100, 170, 255) or Color3.fromRGB(255, 110, 90)
                        local disp = (type(pl.DisplayName) == "string" and pl.DisplayName ~= "" and pl.DisplayName) or tostring(pl.Name)
                        local title = string.format("%s [%s]\nHP %d/%d", disp, team, math.floor(tonumber(hm.Health) or 0), math.floor(tonumber(hm.MaxHealth) or 0))
                        setEspEntry(pl.Character, "Player", title, col, hr)
                    end
                end
            end
        end
        if k.Fruit or k.Chest or k.Flower or k.Berry then
            for _, o in ipairs(WS():GetChildren()) do
                if k.Fruit and isFruitInst(o) then
                    setEspEntry(o, "Fruit", "🍈 " .. o.Name, NX.esp.colors.Fruit)
                end
                if k.Chest and CHEST_NAMES[o.Name] and (o:IsA("BasePart") or o:IsA("Model")) then
                    local tr = o:IsA("BasePart") and o.Transparency or 0
                    if tr < 1 then setEspEntry(o, "Chest", "💰 " .. CHEST_NAMES[o.Name], NX.esp.colors.Chest) end
                end
                if k.Flower and FLOWER_NAMES[o.Name] then
                    setEspEntry(o, "Flower", "🌸 " .. FLOWER_NAMES[o.Name], NX.esp.colors.Flower)
                end
            end
            if k.Fruit then
                local drops = WS():FindFirstChild("Dropped") or WS():FindFirstChild("Fruits")
                if drops then
                    for _, o in ipairs(drops:GetChildren()) do
                        if isFruitInst(o) then setEspEntry(o, "Fruit", "🍈 " .. o.Name, NX.esp.colors.Fruit) end
                    end
                end
            end
            if k.Berry then
                local map = WS():FindFirstChild("Map")
                if map then
                    for _, d in ipairs(map:GetDescendants()) do
                        if d:IsA("Model") and d.Name:find("Berry") then
                            local has = false
                            for _, c in ipairs(d:GetChildren()) do if c.Name:find("Berry") then has = true break end end
                            if has or d:GetAttribute("BerryType") then
                                setEspEntry(d, "Berry", "🫐 " .. d.Name, NX.esp.colors.Berry)
                            end
                        end
                    end
                end
            end
        end
        if k.Island or k.Mirage then
            local locs = WS():FindFirstChild("Locations") or WS():FindFirstChild("_WorldOrigin") and WS()._WorldOrigin:FindFirstChild("Locations")
            if locs then
                for _, loc in ipairs(locs:GetChildren()) do
                    local isSeaEvent = SE_ISLANDS[loc.Name] ~= nil
                    if (k.Mirage and isSeaEvent) or (k.Island and not isSeaEvent) then
                        local col = isSeaEvent and NX.esp.colors.Mirage or NX.esp.colors.Island
                        setEspEntry(loc, isSeaEvent and "Mirage" or "Island", (isSeaEvent and "⭐ " or "🏝️ ") .. loc.Name, col)
                    end
                end
            end
        end
        for o, rec in pairs(NX.esp.tracked) do
            if not rec.seen or not o.Parent then
                if rec.bb then rec.bb:Destroy() end
                if rec.anchor then rec.anchor:Destroy() end
                NX.esp.tracked[o] = nil
            end
        end
    end
    function NX.esp.updateDist()
        local hrp = NX.hrp()
        if not hrp then return end
        for o, rec in pairs(NX.esp.tracked) do
            local pos = (rec.anchor and rec.anchor.Position) or espPosOf(o)
            if pos and rec.tl then
                local meters = math.floor((pos - hrp.Position).Magnitude / 5 + 0.5)
                rec.tl.Text = string.format("%s\n[%dm]", rec.title, meters)
            end
        end
    end
    function NX.esp.clear()
        for o, rec in pairs(NX.esp.tracked) do
            if rec.bb then rec.bb:Destroy() end
            if rec.anchor then rec.anchor:Destroy() end
            NX.esp.tracked[o] = nil
        end
        if NX.esp.folder then NX.esp.folder:Destroy() NX.esp.folder = nil end
    end

    -- =========================================================
    -- 4. AUTO FISHING (FishReplicated + reel bar UI aware, fully abortable)
    -- =========================================================
    NX.fish = { rod = "Fishing Rod", bait = "Basic Bait", maxDist = 60 }
    local function waterYAt(pos)
        local ok, y = pcall(function()
            local util = RS():FindFirstChild("Util")
            local gwh = util and util:FindFirstChild("GetWaterHeightAtLocation")
            if gwh then return require(gwh)(pos) end
        end)
        if ok and type(y) == "number" then return y end
        local wl = P.waterLine and P.waterLine(pos)
        if type(wl) == "number" then return wl end
        local map = WS():FindFirstChild("Map")
        local plane = map and map:FindFirstChild("WaterBase-Plane")
        if plane then return plane.Position.Y + plane.Size.Y / 2 end
        return 0.5
    end
    -- Reads the live fishing minigame GUI (fish marker vs catch zone) when present.
    -- Returns wantHold (true/false) or nil when no minigame bar is on screen.
    function NX.fish.reelDecision(pg)
        if not pg then return nil end
        local gui
        for _, name in ipairs({ "Fishing", "FishingGui", "Reel", "FishingMinigame" }) do
            local g = pg:FindFirstChild(name)
            if g and (not g:IsA("GuiObject") or g.Visible) and (not g:IsA("LayerCollector") or g.Enabled ~= false) then
                gui = g break
            end
        end
        if not gui then return nil end
        local fishX, barX, barW
        local function frameXScale(f, rootW)
            local pos, sz = f.Position, f.Size
            local ax = (f.AnchorPoint and f.AnchorPoint.X) or 0
            local x = pos.X.Scale + pos.X.Offset / math.max(rootW, 1)
            local w = sz.X.Scale + sz.X.Offset / math.max(rootW, 1)
            return x - ax * w, w
        end
        local rootW = 1
        local okAbs = pcall(function() rootW = (gui.AbsoluteSize and gui.AbsoluteSize.X) or 1 end)
        if not okAbs or rootW <= 1 then rootW = 1 end
        for _, d in ipairs(gui:GetDescendants()) do
            if d:IsA("GuiObject") and d.Visible then
                local n = string.lower(d.Name)
                local x, w = frameXScale(d, rootW)
                if n:find("fish") or n:find("icon") or n:find("marker") or n:find("player") then
                    if not fishX then fishX = x + w * 0.5 end
                elseif n:find("zone") or n:find("bar") or n:find("catch") or n:find("safe") or n:find("area") then
                    if not barX and w > 0.05 then barX, barW = x, w end
                end
            end
        end
        if fishX and barX and barW then
            local lo, hi = barX + barW * 0.15, barX + barW * 0.85
            if fishX < lo then return false end
            if fishX > hi then return true end
            return true
        end
        local progTxt
        for _, d in ipairs(gui:GetDescendants()) do
            if d:IsA("TextLabel") and d.Text:find("%%") then progTxt = d.Text break end
        end
        if progTxt then return nil end
        return nil
    end
    function NX.fish.pickTarget(hrp, char)
        local look = hrp.CFrame.LookVector
        local dist = NX.fish.maxDist or 60
        local origin = (char:FindFirstChild("Head") and char.Head.Position) or hrp.Position
        local ray = Ray.new(origin, look * dist)
        local ignore = { char }
        local chars = WS():FindFirstChild("Characters")
        local enems = WS():FindFirstChild("Enemies")
        if chars then table.insert(ignore, chars) end
        if enems then table.insert(ignore, enems) end
        local _, hit = WS():FindPartOnRayWithIgnoreList(ray, ignore)
        local wy = waterYAt(hrp.Position)
        if hit then return Vector3.new(hit.X, math.max(hit.Y, wy), hit.Z) end
        local ahead = hrp.Position + look * math.min(dist, 30)
        return Vector3.new(ahead.X, math.max(ahead.Y, wy), ahead.Z)
    end
    function NX.fish.tick(id, tok)
        if not NX.alive(id, tok) then return false end
        local fr = RS():FindFirstChild("FishReplicated")
        local req = fr and fr:FindFirstChild("FishingRequest")
        if not req then
            NX.say("fish", "FishReplicated.FishingRequest chưa có ở Sea này (hãy đứng gần mặt nước ở map có Fishing).")
            return NX.wait(id, tok, 2)
        end
        local fc = fr:FindFirstChild("FishingClient")
        local cfgM = fc and fc:FindFirstChild("Config")
        if cfgM then
            local ok, c = pcall(require, cfgM)
            if ok and type(c) == "table" and c.Rod and c.Rod.MaxLaunchDistance then
                NX.fish.maxDist = c.Rod.MaxLaunchDistance
            end
        end
        if NX.flags.AutoBuyBait then
            if os.clock() - (NX._baitAt or 0) >= 6 then
                NX._baitAt = os.clock()
                NX.netCall("RF/Craft", "Craft", NX.fish.bait, {})
            end
        end
        local hrp, char = NX.hrp()
        if not hrp or not char then return NX.wait(id, tok, 0.5) end
        local hum = char:FindFirstChildOfClass("Humanoid")
        local tool = char:FindFirstChildOfClass("Tool")
        if not tool or tool.Name ~= NX.fish.rod then
            local bp = player:FindFirstChildOfClass("Backpack")
            local rod = bp and bp:FindFirstChild(NX.fish.rod)
            if rod and hum then pcall(function() hum:EquipTool(rod) end) tool = rod end
        end
        if not tool then
            NX.say("fish", "Không tìm thấy cần câu '" .. tostring(NX.fish.rod) .. "' trong túi.")
            return NX.wait(id, tok, 1.5)
        end
        local st = tool:GetAttribute("State")
        local sst = tool:GetAttribute("ServerState")
        if st == "ReeledIn" or sst == "ReeledIn" or (st == nil and sst == nil) then
            local target = NX.fish.pickTarget(hrp, char)
            pcall(function() req:InvokeServer("StartCasting") end)
            if not NX.wait(id, tok, 0.15) then return false end
            pcall(function() req:InvokeServer("CastLineAtLocation", target, 100, true) end)
            NX.say("fish", "Đã thả cần — đang chờ cá cắn...")
            return NX.wait(id, tok, 0.6)
        elseif st == "Biting" or sst == "Biting" or st == "Catching" or sst == "Catching" then
            local elapsed = 0
            local hold = true
            while NX.alive(id, tok) and elapsed < 12 do
                local dec = NX.fish.reelDecision(player:FindFirstChildOfClass("PlayerGui"))
                if dec ~= nil then hold = dec else hold = true end
                pcall(function() req:InvokeServer("Catching", hold) end)
                local prog = tonumber(tool:GetAttribute("Progress") or tool:GetAttribute("CatchProgress")) or 0
                local sn = tool:GetAttribute("ServerState") or tool:GetAttribute("State")
                NX.say("fish", string.format("Đang kéo cá: %.0f%% (%s)%s", math.min(prog, 1) * 100, tostring(sn), dec ~= nil and " · Reel Bar" or ""))
                if prog >= 1 or sn == "ReeledIn" or sn == "Caught" then break end
                if not NX.wait(id, tok, 0.12) then return false end
                elapsed += 0.12
            end
            if NX.alive(id, tok) then pcall(function() req:InvokeServer("Catch", 1) end) end
            return NX.wait(id, tok, 0.5)
        end
        return NX.wait(id, tok, 0.4)
    end

    -- =========================================================
    -- 5. MATERIALS & FIGHTING-STYLE CHAINS
    -- =========================================================
    -- material -> { mobs = {...}, sea = n, entrance = Vector3|nil }
    NX.materials = {
        ["Leather + Scrap Metal (Sea 1)"] = { sea = 1, mobs = { "Pirate", "Brute" } },
        ["Fish Tail (Sea 1)"] = { sea = 1, mobs = { "Fishman Warrior", "Fishman Commando" }, entrance = Vector3.new(61163.85, 5.34, 1819.78) },
        ["Magma Ore (Sea 1)"] = { sea = 1, mobs = { "Military Soldier", "Military Spy" } },
        ["Angel Wings (Sea 1)"] = { sea = 1, mobs = { "Royal Squad", "Royal Soldier" } },
        ["Yeti Fur (Sea 1)"] = { sea = 1, mobs = { "Yeti" } },
        ["Leather + Scrap Metal (Sea 2)"] = { sea = 2, mobs = { "Marine Captain" } },
        ["Magma Ore (Sea 2)"] = { sea = 2, mobs = { "Magma Ninja", "Lava Pirate" } },
        ["Ectoplasm (Sea 2)"] = { sea = 2, mobs = { "Ship Deckhand", "Ship Engineer", "Ship Steward", "Ship Officer" }, entrance = Vector3.new(61163.85, 5.34, 1819.78) },
        ["Mystic Droplet (Sea 2)"] = { sea = 2, mobs = { "Water Fighter", "Sea Soldier" } },
        ["Radioactive Material (Sea 2)"] = { sea = 2, mobs = { "Factory Staff" } },
        ["Vampire Fang (Sea 2)"] = { sea = 2, mobs = { "Vampire" } },
        ["Scrap Metal (Sea 3)"] = { sea = 3, mobs = { "Jungle Pirate", "Forest Pirate" } },
        ["Fish Tail (Sea 3)"] = { sea = 3, mobs = { "Fishman Raider", "Fishman Captain" } },
        ["Conjured Cocoa (Sea 3)"] = { sea = 3, mobs = { "Chocolate Bar Battler", "Cocoa Warrior" } },
        ["Dragon Scale (Sea 3)"] = { sea = 3, mobs = { "Dragon Crew Archer", "Dragon Crew Warrior" } },
        ["Gunpowder (Sea 3)"] = { sea = 3, mobs = { "Pistol Billionaire" } },
        ["Mini Tusk (Sea 3)"] = { sea = 3, mobs = { "Mythological Pirate" } },
        ["Demonic Wisp (Sea 3)"] = { sea = 3, mobs = { "Demonic Soul" } },
    }
    NX.matChoice = "Dragon Scale (Sea 3)"

    -- Material name (as in getInventory) -> label in NX.materials
    NX.matLookup = {
        ["Mystic Droplet"] = "Mystic Droplet (Sea 2)",
        ["Magma Ore"] = (nil), -- resolved by current chain sea below
        ["Fish Tail"] = "Fish Tail (Sea 3)",
        ["Dragon Scale"] = "Dragon Scale (Sea 3)",
        ["Vampire Fang"] = "Vampire Fang (Sea 2)",
        ["Demonic Wisp"] = "Demonic Wisp (Sea 3)",
        ["Scrap Metal"] = "Scrap Metal (Sea 3)",
        ["Ectoplasm"] = "Ectoplasm (Sea 2)",
        ["Conjured Cocoa"] = "Conjured Cocoa (Sea 3)",
    }
    function NX.farmMaterial(id, matName, seaHint)
        local label = NX.matLookup[matName]
        if matName == "Magma Ore" then
            label = (seaHint == 1) and "Magma Ore (Sea 1)" or "Magma Ore (Sea 2)"
        elseif matName == "Fish Tail" and seaHint == 1 then
            label = "Fish Tail (Sea 1)"
        end
        local spec = label and NX.materials[label]
        if not spec then return false end
        if not NX.ensureSea(spec.sea, id) then return false end
        if spec.entrance then
            local hrp = NX.hrp()
            if hrp and (hrp.Position - spec.entrance).Magnitude > 12000 then
                NX.commF("requestEntrance", spec.entrance)
            end
        end
        NX.claimFarm(id, spec.mobs, true)
        return true
    end

    -- Each style chain is a pure step function: inspect -> farm prereq / mat -> buy.
    -- Keeping it stateless across ticks makes Abort Epoch trivial and hop-safe.
    local BASE4 = { "Dark Step", "Electro", "Water Kung Fu", "Dragon Breath" }
    local GOD_PREREQ = {
        { "Superhuman", 400 }, { "Death Step", 400 }, { "Sharkman Karate", 400 },
        { "Electric Claw", 400 }, { "Dragon Talon", 400 },
    }
    NX.styleRemote = {
        ["Dark Step"] = { "BuyBlackLeg" }, ["Electro"] = { "BuyElectro" }, ["Water Kung Fu"] = { "BuyFishmanKarate" },
        ["Dragon Breath"] = { "BlackbeardReward", "DragonClaw", "2" },
        ["Superhuman"] = { "BuySuperhuman" }, ["Death Step"] = { "BuyDeathStep" },
        ["Sharkman Karate"] = { "BuySharkmanKarate" }, ["Electric Claw"] = { "BuyElectricClaw" },
        ["Dragon Talon"] = { "BuyDragonTalon" }, ["Godhuman"] = { "BuyGodhuman" }, ["Sanguine Art"] = { "BuySanguineArt" },
    }
    function NX.buyStyle(name)
        local cmd = NX.styleRemote[name]
        if not cmd then return nil end
        return NX.commF(cmd[1], cmd[2], cmd[3])
    end
    -- Farm mobs suited to current level while locking damage to `styleName` until `targetMas`.
    function NX.farmMasteryFor(id, styleName, targetMas)
        if not NX.findTool(styleName) then
            NX.inventory(true)
        end
        if NX.mastery(styleName) >= targetMas then return true end
        -- Do NOT pre-write CFG.MasteryWeapon/Stop here: claimFarm must snapshot the user's
        -- original picks into NX.farmPrev before applying the chain's temporary mastery lock.
        NX.claimFarm(id, {}, true, styleName, targetMas) -- {} + Quests=true -> dynamic level quest mobs!
        NX.say(id, string.format("Cày Mastery %s: %d/%d (Farm Level quest tự động, chỉ dùng %s)", styleName, NX.mastery(styleName), targetMas, styleName))
        return false
    end

    function NX.stepSuperhuman(id)
        if NX.ownsItem("Superhuman") then NX.say(id, "✅ Đã sở hữu Superhuman!") return true end
        if not NX.ensureSea(2, id) then return false end
        -- Modern tool names: Dark Step / Electro / Water Kung Fu / Dragon Breath
        -- (v3.4 aliases: Black Leg / Fishman Karate / Dragon Claw -> Dragon Breath).
        local aliases = { ["Dark Step"] = "Black Leg", ["Water Kung Fu"] = "Fishman Karate", ["Dragon Breath"] = "Dragon Claw" }
        for _, base in ipairs(BASE4) do
            local ownName = NX.findTool(base) and base or (aliases[base] and NX.findTool(aliases[base]) and aliases[base]) or nil
            if not ownName and NX.ownsItem(base) then ownName = base end
            if not ownName and aliases[base] and NX.ownsItem(aliases[base]) then ownName = aliases[base] end
            if not ownName then
                NX.say(id, "Mua võ nền: " .. base)
                NX.buyStyle(base)
                return false
            end
            if NX.mastery(ownName) < 300 then
                return NX.farmMasteryFor(id, ownName, 300)
            end
        end
        NX.parkFarm(id)
        local beli = NX.currency()
        if beli < 3000000 then NX.say(id, ("Đủ 4 võ 300+ — cần 3.000.000 Beli (có %s)"):format(tostring(beli))) return false end
        NX.say(id, "Đủ điều kiện — mua Superhuman!")
        NX.buyStyle("Superhuman")
        NX.inventory(true)
        return NX.ownsItem("Superhuman")
    end

    function NX.stepSimplePrereq(id, base, baseAlias, target, needFrag, needBeli, sea, keyInfo)
        if NX.ownsItem(target) then NX.say(id, "✅ Đã sở hữu " .. target .. "!") return true end
        if not NX.ensureSea(sea, id) then return false end
        local ownName = (NX.ownsItem(base) and base) or (baseAlias and NX.ownsItem(baseAlias) and baseAlias) or nil
        if not ownName then
            NX.say(id, "Mua võ nền: " .. base)
            NX.buyStyle(base)
            return false
        end
        if NX.mastery(ownName) < 400 then
            return NX.farmMasteryFor(id, ownName, 400)
        end
        NX.parkFarm(id)
        if keyInfo and keyInfo.gate then
            local okGate = keyInfo.gate(id)
            if not okGate then return false end
        end
        local beli, frag = NX.currency()
        if beli < needBeli or frag < needFrag then
            NX.say(id, string.format("Đủ %s 400 — cần %s Beli + %s Frag (có %d Beli, %d Frag)", ownName, tostring(needBeli), tostring(needFrag), beli, frag))
            return false
        end
        NX.say(id, "Mua " .. target .. "...")
        if target == "Electric Claw" then NX.commF("BuyElectricClaw", "Start") end
        if target == "Sharkman Karate" then NX.commF("BuySharkmanKarate", true) end
        NX.buyStyle(target)
        NX.inventory(true)
        return NX.ownsItem(target)
    end

    function NX.stepGodhuman(id)
        if NX.ownsItem("Godhuman") then NX.say(id, "✅ Đã sở hữu Godhuman!") return true end
        if not NX.ensureSea(3, id) then return false end
        for _, p in ipairs(GOD_PREREQ) do
            local st, req = p[1], p[2]
            if not NX.ownsItem(st) then
                NX.say(id, "Thiếu võ tiền đề: " .. st .. " — hãy bật chuỗi " .. st .. " trước (hoặc mua ở tab Shop).")
                return false
            end
            if NX.mastery(st) < req then
                return NX.farmMasteryFor(id, st, req)
            end
        end
        local reqs = { { "Dragon Scale", 10, 3 }, { "Fish Tail", 20, 3 }, { "Mystic Droplet", 10, 2 }, { "Magma Ore", 20, 2 } }
        for _, r in ipairs(reqs) do
            local have = NX.matCount(r[1])
            if have < r[2] then
                NX.say(id, string.format("Godhuman — cày %s: %d/%d", r[1], have, r[2]))
                NX.farmMaterial(id, r[1], r[3])
                return false
            end
        end
        NX.parkFarm(id)
        if not NX.ensureSea(3, id) then return false end
        local beli, frag = NX.currency()
        if beli < 5000000 or frag < 5000 then
            NX.say(id, string.format("Đủ võ + nguyên liệu — cần 5.000.000 Beli & 5.000 Frag (có %d Beli, %d Frag)", beli, frag))
            return false
        end
        NX.buyStyle("Godhuman")
        NX.inventory(true)
        return NX.ownsItem("Godhuman")
    end

    function NX.stepSanguine(id)
        if NX.ownsItem("Sanguine Art") then NX.say(id, "✅ Đã sở hữu Sanguine Art!") return true end
        if NX.matCount("Leviathan Heart") >= 1 then
            NX.parkFarm(id)
            if not NX.ensureSea(3, id) then return false end
            -- Cold heart delivery / Shafi gate: commF("Sanguine Art") is the game's NPC check
            NX.commF("Sanguine Art")
        end
        local reqs = { { "Vampire Fang", 20, 2 }, { "Demonic Wisp", 20, 3 }, { "Dark Fragment", 2, 3 } }
        for _, r in ipairs(reqs) do
            local have = NX.matCount(r[1])
            if have < r[2] then
                if r[1] == "Dark Fragment" then
                    NX.say(id, string.format("Cần Dark Fragment %d/%d — săn Darkbeard (đặt Fist of Darkness ở Dark Arena Sea 2)", have, r[2]))
                    if NX.ensureSea(2, id) then NX.claimFarm(id, { "Darkbeard" }, false) end
                    return false
                end
                NX.say(id, string.format("Sanguine Art — cày %s: %d/%d", r[1], have, r[2]))
                NX.farmMaterial(id, r[1], r[3])
                return false
            end
        end
        NX.parkFarm(id)
        if not NX.ensureSea(3, id) then return false end
        local beli, frag = NX.currency()
        if beli < 5000000 or frag < 5000 then
            NX.say(id, string.format("Đủ nguyên liệu Sanguine — cần 5.000.000 Beli & 5.000 Frag (có %d Beli, %d Frag)", beli, frag))
            return false
        end
        NX.buyStyle("Sanguine Art")
        NX.inventory(true)
        return NX.ownsItem("Sanguine Art")
    end

    function NX.runStyleJob(styleName)
        return function(tok)
            local id = "style:" .. styleName
            while NX.alive(id, tok) do
                local okStep, done = pcall(function()
                    if styleName == "Superhuman" then return NX.stepSuperhuman(id) end
                    if styleName == "Godhuman" then return NX.stepGodhuman(id) end
                    if styleName == "Sanguine Art" then return NX.stepSanguine(id) end
                    if styleName == "Death Step" then
                        return NX.stepSimplePrereq(id, "Dark Step", "Black Leg", "Death Step", 5000, 2500000, 2, {
                            gate = function(jid)
                                if NX.ownsItem("Library Key") then return true end
                                NX.say(jid, "Cần Library Key — đánh Awakened Ice Admiral (Sea 2)...")
                                NX.claimFarm(jid, { "Awakened Ice Admiral" }, false)
                                return false
                            end,
                        })
                    end
                    if styleName == "Sharkman Karate" then
                        return NX.stepSimplePrereq(id, "Water Kung Fu", "Fishman Karate", "Sharkman Karate", 5000, 2500000, 2, {
                            gate = function(jid)
                                if NX.ownsItem("Water Key") then return true end
                                NX.say(jid, "Cần Water Key — đánh Tide Keeper (Sea 2)...")
                                NX.claimFarm(jid, { "Tide Keeper" }, false)
                                return false
                            end,
                        })
                    end
                    if styleName == "Electric Claw" then
                        return NX.stepSimplePrereq(id, "Electro", nil, "Electric Claw", 3000, 3000000, 3)
                    end
                    if styleName == "Dragon Talon" then
                        return NX.stepSimplePrereq(id, "Dragon Breath", "Dragon Claw", "Dragon Talon", 5000, 3000000, 3, {
                            gate = function(jid)
                                if NX.ownsItem("Fire Essence") then return true end
                                NX.say(jid, "Cần Fire Essence — quay Random Surprise (Bones Buy 1 1)...")
                                if NX.matCount("Bones") >= 50 then NX.commF("Bones", "Buy", 1, 1) end
                                return false
                            end,
                        })
                    end
                    return true
                end)
                if not okStep then
                    NX.say(id, "Lỗi bước chuỗi: " .. tostring(done))
                elseif done == true then
                    NX.inventory(true)
                    if NX.ownsItem(styleName) then
                        NX.say(id, "✅ Hoàn tất " .. styleName .. "!")
                        NX.releaseFarm(id)
                        NX.flags[id] = false
                        if NX.onJobStopped then pcall(NX.onJobStopped, id) end
                        return
                    end
                end
                if not NX.wait(id, tok, 2.5) then break end
            end
        end
    end

    -- =========================================================
    -- 6. ITEM / QUEST HELPERS (verified remote sequences)
    -- =========================================================
    NX.questActions = {
        ["Saber: mở cửa & nhận Torch/Cup (Sea 1)"] = function()
            NX.commF("ProQuestProgress", "GetTorch")
            NX.commF("ProQuestProgress", "GetCup")
            NX.commF("ProQuestProgress", "RichSon")
        end,
        ["Bartilo Quest (Sea 2) — hỏi tiến độ"] = function()
            local r = NX.commF("BartiloQuestProgress", "Bartilo")
            return "BartiloQuestProgress = " .. tostring(type(r) == "table" and "table" or r)
        end,
        ["Citizen Quest (Sea 3) — hỏi tiến độ"] = function()
            local r = NX.commF("CitizenQuestProgress", "Citizen")
            return "CitizenQuestProgress = " .. tostring(type(r) == "table" and "table" or r)
        end,
        ["Rainbow Haki — nhận quest HornedMan"] = function() NX.commF("HornedMan", "Bet") end,
        ["Soul Guitar — hỏi tiến độ & giao Ghost (cần đủ 500 Ecto, 250 Bones, 1 Dark Frag, 1 Mirror Fractal + Full Moon)"] = function()
            NX.commF("GuitarPuzzleProgress", "Check")
            NX.commF("GuitarPuzzleProgress", "Ghost")
            NX.commF("GuitarPuzzleProgress", "Ghost", true)
        end,
        ["CDK — hỏi tiến độ Good/Evil & OpenDoor"] = function()
            NX.commF("CDKQuest", "Progress", "Good")
            NX.commF("CDKQuest", "Progress", "Evil")
            local r = NX.commF("CDKQuest", "OpenDoor")
            if tostring(r) ~= "opened" then NX.commF("CDKQuest", "OpenDoor", true) end
        end,
        ["Race V4 — Talk With Stone (Begin/Check/Teleport/Continue)"] = function()
            NX.commF("RaceV4Progress", "Begin")
            NX.commF("RaceV4Progress", "Check")
            NX.commF("RaceV4Progress", "Teleport")
            NX.commF("RaceV4Progress", "Continue")
        end,
        ["Kitsune Shrine — giao Azure Ember (RF/KitsuneStatuePray)"] = function()
            NX.netCall("RF/KitsuneStatuePray")
        end,
        ["Leviathan — mua Spy bribes (InfoLeviathan 2)"] = function() NX.commF("InfoLeviathan", "2") end,
        ["Leviathan — hỏi số segment đã bribe (InfoLeviathan 1)"] = function() NX.commF("InfoLeviathan", "1") end,
        ["Leviathan — mở cổng Frozen (OpenLeviathanGate)"] = function() NX.commF("OpenLeviathanGate") end,
        ["Uzoth — Upgrade Dragon Talon (InteractDragonQuest)"] = function()
            NX.netCall("RF/InteractDragonQuest", { NPC = "Uzoth", Command = "Upgrade" })
        end,
        ["Dragon Dojo — nhận/kiểm tra nhiệm vụ belt (RF/DragonHunter)"] = function()
            NX.netCall("RF/DragonHunter", { Context = "Check" })
            NX.netCall("RF/DragonHunter", { Context = "RequestQuest" })
        end,
        ["Dough V2 — CakeScientist / SweetChaliceNpc / Dough King raid"] = function()
            NX.commF("CakeScientist", "Check")
            NX.commF("SweetChaliceNpc")
        end,
        ["Phoenix V2 — SickScientist Heal"] = function()
            NX.commF("SickScientist", "Check")
            NX.commF("SickScientist", "Heal")
        end,
    }

    -- Soul Guitar material chain: farms the 3 farmable mats, then reports Full Moon puzzle step.
    function NX.runSoulGuitar()
        return function(tok)
            local id = "chain:SoulGuitar"
            while NX.alive(id, tok) do
                if NX.ownsItem("Soul Guitar") then
                    NX.say(id, "✅ Đã có Soul Guitar!")
                    NX.stopJob(id)
                    if NX.onJobStopped then pcall(NX.onJobStopped, id) end
                    return
                end
                NX.commF("GuitarPuzzleProgress", "Check")
                if not NX.ensureSea(3, id) then
                    if not NX.wait(id, tok, 3) then break end
                else
                    local ecto, bones, dark = NX.matCount("Ectoplasm"), NX.matCount("Bones"), NX.matCount("Dark Fragment")
                    if ecto < 500 then
                        NX.say(id, ("Soul Guitar — cày Ectoplasm %d/500 (sang Sea 2 tàu Cursed Ship)"):format(ecto))
                        NX.commF("TravelDressrosa")
                        NX.farmMaterial(id, "Ectoplasm", 2)
                    elseif bones < 250 then
                        NX.say(id, ("Soul Guitar — cày Bones %d/250 (Haunted Castle)"):format(bones))
                        if NX.farmOwner == id then NX.releaseFarm(id) NX.farmPrev = { masteryWeapon = CFG.MasteryWeapon, masteryStop = CFG.MasteryStop } NX.farmOwner = id end
                        P.setHunt(true, "halloween")
                        if P.ui then P.ui.kick(true) end
                    elseif dark < 1 then
                        NX.say(id, ("Soul Guitar — cần Dark Fragment %d/1 (đánh Darkbeard ở Sea 2)"):format(dark))
                        if NX.ensureSea(2, id) then NX.claimFarm(id, { "Darkbeard" }, false) end
                    else
                        NX.parkFarm(id)
                        if not NX.ensureSea(3, id) then
                            NX.say(id, "Đủ nguyên liệu — đang về Sea 3...")
                        else
                            NX.say(id, "Đủ 500 Ecto / 250 Bones / Dark Fragment! Đợi Full Moon (hoặc gọi Ghost) tại Haunted Castle...")
                            NX.commF("GuitarPuzzleProgress", "Ghost")
                            NX.commF("GuitarPuzzleProgress", "Ghost", true)
                            NX.commF("GuitarPuzzleProgress", "Trophies")
                            NX.commF("GuitarPuzzleProgress", "Pipes")
                            NX.commF("GuitarPuzzleProgress", "Craft")
                        end
                    end
                    if not NX.wait(id, tok, 3) then break end
                end
            end
        end
    end

    -- =========================================================
    -- 7. MOVEMENT & VISUALS (client-side, auto-yields while BFF farm runs)
    -- =========================================================
    NX.move = { flySpeed = 120, walkSpeed = 30, jumpPower = 50, flyConn = nil, clipConn = nil, savedCollide = {} }
    function NX.move.stopFly()
        if NX.move.flyConn then NX.move.flyConn:Disconnect() NX.move.flyConn = nil end
        local hrp, char = NX.hrp()
        if char then
            for _, n in ipairs({ "NXFlyVel", "NXFlyGyro" }) do
                local o = hrp and hrp:FindFirstChild(n)
                if o then o:Destroy() end
            end
            local h = char:FindFirstChildOfClass("Humanoid")
            if h then h.PlatformStand = false end
        end
    end
    function NX.move.setFly(on)
        if not on then NX.move.stopFly() return end
        if NX.move.flyConn then return end
        local uis = svc("UserInputService")
        local rs = svc("RunService")
        NX.move.flyConn = rs.Heartbeat:Connect(function()
            if not NX.flags.Fly or NX.closed then NX.move.stopFly() return end
            -- Never fight the BFF farm driver for the character
            if P.running and not P.handsOff then return end
            local hrp, char = NX.hrp()
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if not hrp or not hum then return end
            local vel = hrp:FindFirstChild("NXFlyVel")
            if not vel then
                vel = Instance.new("BodyVelocity")
                vel.Name = "NXFlyVel"
                vel.MaxForce = Vector3.new(1e9, 1e9, 1e9)
                vel.Parent = hrp
            end
            local cam = WS().CurrentCamera
            local dir = Vector3.zero
            local md = hum.MoveDirection
            if md.Magnitude > 0 then
                local cf = cam and cam.CFrame or hrp.CFrame
                local flat = Vector3.new(md.X, 0, md.Z)
                if flat.Magnitude > 0 then
                    local f = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
                    local r = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z)
                    if f.Magnitude > 0 and r.Magnitude > 0 then
                        local z = -(flat:Dot(f.Unit))
                        local x = flat:Dot(r.Unit)
                        dir += cf.LookVector * z + cf.RightVector * x
                    else
                        dir += md
                    end
                end
            end
            if uis:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.new(0, 1, 0) end
            if uis:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.new(0, 1, 0) end
            vel.Velocity = (dir.Magnitude > 0 and dir.Unit or Vector3.zero) * (NX.move.flySpeed or 120)
            hum.PlatformStand = false
        end)
    end
    function NX.move.setNoClip(on)
        if NX.move.clipConn then NX.move.clipConn:Disconnect() NX.move.clipConn = nil end
        if not on then
            for part, was in pairs(NX.move.savedCollide) do
                if part and part.Parent then pcall(function() part.CanCollide = was end) end
            end
            NX.move.savedCollide = {}
            return
        end
        NX.move.clipConn = svc("RunService").Stepped:Connect(function()
            if not NX.flags.NoClip or NX.closed then NX.move.setNoClip(false) return end
            local _, char = NX.hrp()
            if not char then return end
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then
                    if NX.move.savedCollide[p] == nil then NX.move.savedCollide[p] = true end
                    p.CanCollide = false
                end
            end
        end)
    end
    NX._infJumpBound = false
    function NX.move.bindInfJump()
        if NX._infJumpBound then return end
        NX._infJumpBound = true
        svc("UserInputService").JumpRequest:Connect(function()
            if not NX.flags.InfJump or NX.closed then return end
            local _, char = NX.hrp()
            local h = char and char:FindFirstChildOfClass("Humanoid")
            if h then pcall(function() h:ChangeState(Enum.HumanoidStateType.Jumping) end) end
        end)
    end
    function NX.move.applySpeedJump()
        if P.running then return end -- farm pose / travel owns movement while farming
        local _, char = NX.hrp()
        local h = char and char:FindFirstChildOfClass("Humanoid")
        if not h then return end
        if NX.flags.WalkSpeed then h.WalkSpeed = NX.move.walkSpeed end
        if NX.flags.JumpPower then
            if h.UseJumpPower ~= false then h.JumpPower = NX.move.jumpPower else h.JumpHeight = NX.move.jumpPower / 5 end
        end
    end

    NX.visual = { savedLighting = nil }
    function NX.visual.apply()
        local light = svc("Lighting")
        if NX.flags.NoFog then
            if not NX.visual.savedLighting then
                NX.visual.savedLighting = { FogEnd = light.FogEnd, Brightness = light.Brightness, ClockTime = light.ClockTime, Ambient = light.Ambient, OutdoorAmbient = light.OutdoorAmbient, GlobalShadows = light.GlobalShadows }
            end
            pcall(function()
                light.FogEnd = 1e9
                local at = light:FindFirstChildOfClass("Atmosphere")
                if at then at.Density = 0 end
                for _, e in ipairs(light:GetChildren()) do
                    if e:IsA("BlurEffect") or e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect") or e:IsA("ColorCorrectionEffect") then
                        if NX.flags.NoFog then e.Enabled = false end
                    end
                end
            end)
        end
        if NX.flags.FullBright then
            if not NX.visual.savedLighting then
                NX.visual.savedLighting = { FogEnd = light.FogEnd, Brightness = light.Brightness, ClockTime = light.ClockTime, Ambient = light.Ambient, OutdoorAmbient = light.OutdoorAmbient, GlobalShadows = light.GlobalShadows }
            end
            pcall(function()
                light.Brightness = 2
                light.ClockTime = 14
                light.Ambient = Color3.fromRGB(178, 178, 178)
                light.OutdoorAmbient = Color3.fromRGB(178, 178, 178)
                light.GlobalShadows = false
            end)
        end
    end
    function NX.visual.restore()
        local s = NX.visual.savedLighting
        if not s then return end
        local light = svc("Lighting")
        pcall(function()
            for k, v in pairs(s) do light[k] = v end
        end)
        NX.visual.savedLighting = nil
    end
    function NX.visual.removeVFX()
        local eff = WS():FindFirstChild("Effects") or RS():FindFirstChild("Effect")
        if not eff then return end
        for _, d in ipairs(eff:GetDescendants()) do
            if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Explosion") then
                pcall(function() d.Enabled = false end)
            elseif d:IsA("Sound") then
                pcall(function() d.Volume = 0 end)
            end
        end
    end
    function NX.visual.lowCPU()
        NX.flags._lowCPUDone = true
        svc("Lighting").GlobalShadows = false
        pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
        local map = WS():FindFirstChild("Map")
        local function strip(root)
            for _, d in ipairs(root:GetDescendants()) do
                if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Smoke") or d:IsA("Fire") or d:IsA("Sparkles") then
                    pcall(function() d.Enabled = false end)
                elseif d:IsA("Decal") or d:IsA("Texture") then
                    pcall(function() d:Destroy() end)
                elseif d:IsA("BasePart") and d.Name ~= "WaterBase-Plane" then
                    pcall(function() d.Material = Enum.Material.SmoothPlastic d.CastShadow = false d.Reflectance = 0 end)
                end
            end
        end
        if map then strip(map) end
        NX.visual.removeVFX()
    end

    -- =========================================================
    -- 8. RAID EXTRAS: AUTO AWAKEN + LAW RAID
    -- =========================================================
    NX.raid = {}
    function NX.raid.tickAwaken(id)
        -- Outside the church: step into the Awakening room first.
        local hrp = NX.hrp()
        local inChurch = hrp and hrp.Position.Y > 250 and (hrp.Position - Vector3.new(-5373, 315, -3053)).Magnitude < 250
        local inLab = hrp and (hrp.Position - Vector3.new(-6436, 250, -4502)).Magnitude < 400
        if not inChurch and not inLab then
            -- Also accept raid map position (raid islands are around -6438, 250, -4502 .. -5373, 315, -3053)
            if not hrp or (hrp.Position.Y < 200) then return false end
        end
        if os.clock() - (NX._awkTp or 0) >= 2 and not inChurch then
            NX._awkTp = os.clock()
            NX.commF("Awakener", "Teleport")
            return false
        end
        local chk = NX.commF("Awakener", "Check")
        if type(chk) ~= "table" then
            if chk ~= 0 and chk ~= nil then NX.commF("Awakener", "Teleport") end
            return false
        end
        local cost = tonumber(chk.Cost) or 0
        local _, frags = NX.currency()
        if frags >= cost then
            NX.say("raid", string.format("Awakening chiêu mới (%d Frag)...", cost))
            NX.commF("Awakener", "Awaken")
            task.wait(0.4)
            NX.commF("Awakener", "Teleport")
            return true
        else
            NX.say("raid", string.format("Không đủ Fragment thức tỉnh (%d/%d) — rồi phòng Awaken", frags, cost))
            NX.commF("Awakener", "Teleport")
            return false
        end
    end
    function NX.raid.buyChipBeli()
        NX.commF("RaidsNpc", "Select", CFG.RaidChip or "Flame")
        return NX.commF("RaidsNpc", "Buy")
    end
    function NX.raid.lawStart()
        NX.commF("BlackbeardReward", "Microchip", "2")
        local ok = pcall(function()
            local btn = WS().Map.CircleIsland.RaidSummon.Button.Main:FindFirstChildOfClass("ClickDetector")
            if btn and fireclickdetector then fireclickdetector(btn) end
        end)
        return ok
    end

    -- =========================================================
    -- 9. REDEEM CODES & WORLD TELEPORTS
    -- =========================================================
    NX.codes = {
        "KITT_RESET", "SUB2GAMERROBOT_RESET1", "JULYUPDATE_RESET", "ADMINHACKED", "SEATROLLING", "24NOADMIN",
        "ADMIN_TROLL", "NEWTROLL", "SECRET_ADMIN", "staffbattle", "NOEXPLOIT", "NOOB2ADMIN", "CODESLIDE",
        "fruitconcepts", "krazydares", "EARN_FRUITS", "FIGHT4FRUIT", "TRIPLEABUSE", "SUB2GAMERROBOT_EXP1",
        "Bignews", "CHANDLER", "Fudd10", "fudd10_v2", "Sub2UncleKizaru", "kittgaming", "Sub2CaptainMaui",
        "Sub2Fer999", "Enyu_is_Pro", "Magicbus", "JCWK", "Starcodeheo", "Bluxxy", "Sub2NoobMaster123",
        "Sub2Daigrock", "Axiore", "TantaiGaming", "StrawHatMaine", "Sub2OfficialNoobie", "TheGreatAce",
        "Sub2Fer999", "EXP_5B", "RESET_5B", "3BVISITS", "UPD16", "1MLIKES_RESET", "2BILLION", "THIRDSEA",
        "UPD15", "UPD14", "1BILLION", "ShutDownFix2", "XMASEXP", "XMASRESET", "UPDATE11", "POINTSRESET",
        "CONTROL", "UPDATE10",
    }
    function NX.redeemAll(id, tok)
        local rem = RS():FindFirstChild("Remotes") and RS().Remotes:FindFirstChild("Redeem")
        if not rem then return "Remotes.Redeem not found" end
        local seen, n = {}, 0
        for _, code in ipairs(NX.codes) do
            if tok and not NX.alive(id, tok) then return "cancelled" end
            if not seen[code] then
                seen[code] = true
                n += 1
                pcall(function()
                    if rem:IsA("RemoteFunction") then rem:InvokeServer(code) else rem:FireServer(code) end
                end)
                if tok then NX.wait(id, tok, 0.05) else task.wait(0.05) end
            end
        end
        return "Đã gửi " .. n .. " gift codes qua Remotes.Redeem"
    end

    function NX.tpTo(pos)
        if not pos then return false end
        if P.running then P.stop("manual teleport") end
        local hrp = NX.hrp()
        if not hrp then return false end
        local d = (pos - hrp.Position).Magnitude
        if d <= 600 or not P.flyTo then
            hrp.CFrame = CFrame.new(pos + Vector3.new(0, 5, 0))
            return true
        end
        task.spawn(function()
            local U = P.ui
            P.running = true
            pcall(P.flyTo, pos + Vector3.new(0, 6, 0))
            P.running = (U and U.anyModeOn()) or false
            if P.running and P.start then P.start() end
        end)
        return true
    end
    function NX.islandList()
        local out = {}
        local locs = WS():FindFirstChild("Locations") or (WS():FindFirstChild("_WorldOrigin") and WS()._WorldOrigin:FindFirstChild("Locations"))
        if locs then
            for _, l in ipairs(locs:GetChildren()) do table.insert(out, l.Name) end
        end
        if #out == 0 then
            for _, n in ipairs(ISLANDS[NX.seaNow()] or ISLANDS[3]) do table.insert(out, n) end
        end
        table.sort(out)
        return out
    end
    function NX.islandPos(name)
        local locs = WS():FindFirstChild("Locations") or (WS():FindFirstChild("_WorldOrigin") and WS()._WorldOrigin:FindFirstChild("Locations"))
        local l = locs and locs:FindFirstChild(name)
        if l then return espPosOf(l) end
        local map = WS():FindFirstChild("Map")
        local m = map and map:FindFirstChild(name, true)
        return m and espPosOf(m) or nil
    end
    function NX.npcList()
        local out, seen = {}, {}
        local npcs = WS():FindFirstChild("NPCs")
        if npcs then
            for _, n in ipairs(npcs:GetChildren()) do
                if not seen[n.Name] then seen[n.Name] = true table.insert(out, n.Name) end
            end
        end
        table.sort(out)
        if #out == 0 then table.insert(out, "Dragon Talon") end
        return out
    end
    function NX.npcPos(name)
        local npcs = WS():FindFirstChild("NPCs")
        if not npcs then return nil end
        for _, n in ipairs(npcs:GetChildren()) do
            if n.Name == name then return espPosOf(n) end
        end
        return nil
    end
    function NX.playerList()
        local out = {}
        for _, pl in ipairs(Players:GetPlayers()) do if pl ~= player then table.insert(out, pl.Name) end end
        if #out == 0 then table.insert(out, "") end
        return out
    end
    function NX.teleportJob(jobId)
        if type(jobId) ~= "string" or #jobId < 10 then return false end
        local sb = RS():FindFirstChild("__ServerBrowser")
        if sb then sb:InvokeServer("teleport", jobId) return true end
        svc("TeleportService"):TeleportToPlaceInstance(game.PlaceId, jobId, player)
        return true
    end

    -- =========================================================
    -- 10. BACKGROUND HEARTBEAT DISPATCHER (single 0.5s scheduler for all NX extras)
    -- =========================================================
    NX._espScanAt, NX._espDistAt = 0, 0
    NX._awakenAt = 0
    function NX.tick()
        if NX.closed then return end
        NX.syncToolHold()
        local now = os.clock()
        -- ESP
        if NX.esp.anyOn() then
            if now - NX._espScanAt >= 1.2 then
                NX._espScanAt = now
                pcall(NX.esp.scan)
            end
            if now - NX._espDistAt >= 0.3 then
                NX._espDistAt = now
                pcall(NX.esp.updateDist)
            end
        elseif NX.esp.folder and next(NX.esp.tracked) ~= nil then
            NX.esp.clear()
        end
        -- Auto Stats
        if NX.flags.AutoStats then pcall(NX.allocateStats) end
        -- Speed / Jump override
        if NX.flags.WalkSpeed or NX.flags.JumpPower then pcall(NX.move.applySpeedJump) end
        -- Visuals
        if NX.flags.NoFog or NX.flags.FullBright then pcall(NX.visual.apply) end
        if NX.flags.NoVFX then pcall(NX.visual.removeVFX) end
        -- Fishing quests / sell
        if NX.flags.FishQuest then pcall(function() NX.netCall("RF/JobsRemoteFunction", "FishingNPC", "Angler", "AskQuest") end) end
        if NX.flags.FishComplete then pcall(function() NX.netCall("RF/JobsRemoteFunction", "FishingNPC", "FinishQuest") end) end
        if NX.flags.SellFish then pcall(function() NX.netCall("RF/JobsRemoteFunction", "FishingNPC", "SellFish") end) end
        -- Auto Awaken (checked every 2s only when raid mode / raid map nearby)
        if NX.flags.AutoAwaken and now - NX._awakenAt >= 2 then
            NX._awakenAt = now
            local hrp = NX.hrp()
            if hrp and ((hrp.Position - Vector3.new(-5373, 315, -3053)).Magnitude < 800 or (hrp.Position - Vector3.new(-6436, 250, -4502)).Magnitude < 900) then
                pcall(NX.raid.tickAwaken, "raid")
            end
        end
        -- Uzoth Dragon Talon upgrade loop
        if NX.flags.UzothUpgrade then
            pcall(function() NX.netCall("RF/InteractDragonQuest", { NPC = "Uzoth", Command = "Upgrade" }) end)
        end
    end
    task.spawn(function()
        while not NX.closed and _G.BFF == P do
            pcall(NX.tick)
            task.wait(0.5)
        end
    end)
    task.spawn(function()
        while not NX.closed and _G.BFF == P do
            if NX.isOn("AutoFish") then
                local rec = NX.jobs.AutoFish
                if not rec then
                    -- Flag still on but controller finished: never spin without yielding.
                    task.wait(0.25)
                else
                    local t0 = os.clock()
                    local ok, err = pcall(NX.fish.tick, "AutoFish", rec.token)
                    if not ok then
                        NX.lastFishErr = tostring(err)
                        task.wait(1)
                    elseif os.clock() - t0 < 0.08 then
                        -- Mandatory back-off: fish.tick returning early (aborted / no wait) must still yield.
                        task.wait(0.15)
                    end
                end
            else
                task.wait(0.5)
            end
        end
    end)

    -- =========================================================
    -- 11. REDZ UI WIRING (called once by P.panel() after all tabs exist)
    -- =========================================================
    NX.toggleCtrls = {}
    NX.onJobStopped = function(id)
        local c = NX.toggleCtrls[id]
        if c then pcall(function() c:Set(false) end) end
    end
    local function bindJob(t, id, name, desc, factory, flag)
        local ctrl
        ctrl = t:AddToggle({
            Name = name,
            Description = desc or "",
            Default = false,
            Flag = flag,
            Callback = function(v)
                if NX.closed then return end
                if v then NX.startJob(id, factory(id)) else NX.stopJob(id) end
            end,
        })
        NX.toggleCtrls[id] = ctrl
        return ctrl
    end
    local function shopSection(t, title, rows)
        t:AddSection(title)
        for _, row in ipairs(rows) do
            t:AddButton({
                Name = row[1],
                Callback = function() task.spawn(function() pcall(NX.shopRun, row) end) end,
            })
        end
    end

    function NX.buildUI(Tabs, U, cleanNum)
        -- ----- MAIN: Material farm & Boss/Cake helpers -----
        do
            local t = Tabs.Main
            t:AddSection("Auto Farm Material (Dùng engine gom quái + quest của BFF)")
            local matNames = {}
            for k in pairs(NX.materials) do table.insert(matNames, k) end
            table.sort(matNames)
            t:AddDropdown({
                Name = "Chọn nguyên liệu (Material)",
                Options = matNames,
                Default = NX.matChoice,
                Callback = function(v) if type(v) == "string" then NX.matChoice = v end end,
            })
            NX.paras.material = t:AddParagraph({ Title = "Material Status", Desc = "Chọn nguyên liệu rồi bật Auto Farm Material." })
            bindJob(t, "AutoMaterial", "Auto Farm Material", "Tự đổi danh sách quái rơi nguyên liệu đã chọn (gồm requestEntrance tàu/thủy cung). Tắt là dừng ngay.",
                function(id)
                    return function(tok)
                        while NX.alive(id, tok) do
                            local spec = NX.materials[NX.matChoice]
                            if spec then
                                local short = NX.matChoice:gsub(" %(.*%)", "")
                                local have = NX.matCount(short == "Leather + Scrap Metal" and "Scrap Metal" or short)
                                NX.say("material", string.format("%s — quái: %s (Sea %d) · Scrap/Fish/Scale hiện có: %d", NX.matChoice, table.concat(spec.mobs, ", "), spec.sea, have))
                                if NX.ensureSea(spec.sea, "material") then
                                    if spec.entrance then
                                        local hrp = NX.hrp()
                                        if hrp and (hrp.Position - spec.entrance).Magnitude > 12000 then NX.commF("requestEntrance", spec.entrance) end
                                    end
                                    NX.claimFarm(id, spec.mobs, true)
                                end
                            end
                            if not NX.wait(id, tok, 3) then break end
                        end
                    end
                end, "NX_AutoMaterial")
        end

        -- ----- FISH -----
        do
            local t = Tabs.Fish
            t:AddSection("Auto Fishing (FishReplicated + Reel Bar, hủy tức thì khi tắt)")
            t:AddDropdown({
                Name = "Chọn cần câu (Fishing Rod)",
                Options = { "Fishing Rod", "Gold Rod", "Shell Rod", "Treasure Rod", "Corrupted Rod", "Dragon Rod", "Magma Rod", "Frozen Rod" },
                Default = NX.fish.rod,
                Callback = function(v) if type(v) == "string" then NX.fish.rod = v NX.syncToolHold() end end,
            })
            t:AddDropdown({
                Name = "Chọn mồi (Bait để Craft)",
                Options = { "Basic Bait", "Fish Bait", "Shark Bait", "Octopus Bait", "Luminous Bait" },
                Default = NX.fish.bait,
                Callback = function(v) if type(v) == "string" then NX.fish.bait = v end end,
            })
            t:AddToggle({ Name = "Auto Buy / Craft Bait", Default = false, Callback = function(v) NX.flags.AutoBuyBait = v and true or false end })
            bindJob(t, "AutoFish", "Auto Fishing", "Tự trang bị cần câu, thả cần xuống mặt nước phía trước và kéo cá (đọc Reel Bar UI nếu có).",
                function(id) return function(tok) while NX.alive(id, tok) do if not NX.wait(id, tok, 1) then break end end end end, "NX_AutoFish")
            t:AddToggle({ Name = "Auto Quest Fishing (Angler AskQuest)", Default = false, Callback = function(v) NX.flags.FishQuest = v and true or false end })
            t:AddToggle({ Name = "Auto Complete Fishing Quest (FinishQuest / 0.5s)", Default = false, Callback = function(v) NX.flags.FishComplete = v and true or false end })
            t:AddToggle({ Name = "Auto Sell Fish", Default = false, Callback = function(v) NX.flags.SellFish = v and true or false end })
            NX.paras.fish = t:AddParagraph({ Title = "Fishing Status", Desc = "Đứng quay mặt ra biển/hồ rồi bật Auto Fishing." })
        end

        -- ----- QUESTS: Fighting styles + Soul Guitar + Item/Quest shortcuts -----
        do
            local t = Tabs.Quests
            t:AddSection("Chuỗi Võ Tự Động (Mua võ nền → Cày Mastery → Đủ điều kiện mua)")
            local styles = { "Superhuman", "Death Step", "Sharkman Karate", "Electric Claw", "Dragon Talon", "Godhuman", "Sanguine Art" }
            for _, st in ipairs(styles) do
                local id = "style:" .. st
                NX.paras[id] = t:AddParagraph({ Title = "📋 " .. st, Desc = "Sẵn sàng." })
                bindJob(t, id, "Auto " .. st,
                    "Tự mua võ nền, cày mastery bằng Farm Level quest, farm nguyên liệu/key cần thiết rồi mua " .. st .. ". Tự tắt khi xong.",
                    function() return NX.runStyleJob(st) end, "NX_Style_" .. st:gsub(" ", ""))
            end

            t:AddSection("Soul Guitar & Chuỗi Vũ Khí / Quest")
            NX.paras["chain:SoulGuitar"] = t:AddParagraph({ Title = "🎸 Soul Guitar", Desc = "500 Ectoplasm + 250 Bones + 1 Dark Fragment + 1 Mirror Fractal (Full Moon)." })
            bindJob(t, "chain:SoulGuitar", "Auto Soul Guitar Materials + Puzzle", "Tự farm Ectoplasm/Bones/Dark Fragment đủ định mức rồi gọi Ghost/Trophies/Pipes/Craft.",
                function() return NX.runSoulGuitar() end, "NX_SoulGuitar")
            for label, fn in pairs(NX.questActions) do
                if not label:find("Leviathan") and not label:find("Kitsune") and not label:find("Uzoth") and not label:find("Dojo") and not label:find("Race V4") then
                    t:AddButton({ Name = label, Callback = function() task.spawn(function() pcall(fn) end) end })
                end
            end
            t:AddButton({ Name = "Săn Legendary Sword Dealer (gọi 1/2/3)", Callback = function() task.spawn(function() NX.shopRun({ "", "__LegendarySword" }) end) end })
            t:AddButton({ Name = "Farm CDK Boss Trials (StartTrial Boss/Evil/Good)", Callback = function()
                task.spawn(function()
                    NX.commF("CDKQuest", "StartTrial", "Boss")
                    NX.commF("CDKQuest", "StartTrial", "Evil")
                    NX.commF("CDKQuest", "StartTrial", "Good")
                end)
            end })
        end

        -- ----- ESP & AUTO STATS -----
        do
            local t = Tabs.Esp
            t:AddSection("Auto Stats (Cộng điểm 1 lần toàn bộ, không spam từng điểm)")
            for _, label in ipairs({ "Melee", "Defense", "Sword", "Gun", "Blox Fruit" }) do
                t:AddToggle({ Name = "Stat: " .. label, Default = NX.statSel[label] == true, Callback = function(v) NX.statSel[label] = v and true or false end })
            end
            t:AddToggle({ Name = "Bật Auto Stats", Default = false, Flag = "NX_AutoStats", Callback = function(v) NX.flags.AutoStats = v and true or false if v then NX.allocateStats() end end })

            t:AddSection("ESP (BillboardGui + màu theo Team + khoảng cách mét /5)")
            local espItems = {
                { "Player", "ESP Player (skip-self, HP & Team)" },
                { "Fruit", "ESP Fruit (trái spawn & drop)" },
                { "Chest", "ESP Chest (Silver / Gold / Diamond / Mirage)" },
                { "Island", "ESP Island (vị trí các đảo)" },
                { "Flower", "ESP Flower (Red / Blue / Yellow — Race V2)" },
                { "Berry", "ESP Berry Bush" },
                { "Mirage", "ESP Mirage / Prehistoric / Kitsune / Frozen Island" },
            }
            for _, it in ipairs(espItems) do
                t:AddToggle({
                    Name = it[2], Default = false, Flag = "NX_ESP_" .. it[1],
                    Callback = function(v)
                        NX.esp.kinds[it[1]] = v and true or false
                        if v then pcall(NX.esp.scan) pcall(NX.esp.updateDist) end
                    end,
                })
            end
        end

        -- ----- RAIDS: Awakening, Chip & Law -----
        do
            local t = Tabs.Raids
            t:AddSection("Awakening & Law Raid (Order)")
            t:AddToggle({ Name = "Auto Awaken Sau Raid (Awakener Check → Awaken → Teleport)", Default = false, Flag = "NX_AutoAwaken",
                Callback = function(v) NX.flags.AutoAwaken = v and true or false end })
            t:AddButton({ Name = "Mua Microchip bằng Beli ngay (RaidsNpc Buy)", Callback = function() task.spawn(NX.raid.buyChipBeli) end })
            t:AddButton({ Name = "Mua Law Microchip + Bấm nút Start Law Raid", Callback = function() task.spawn(NX.raid.lawStart) end })
            bindJob(t, "raid:Law", "Auto Farm Law (Order Boss)",
                "Tự đánh boss Order trong khu Law Raid.",
                function(id) return function(tok)
                    while NX.alive(id, tok) do
                        if NX.ensureSea(2, "raid") then NX.claimFarm(id, { "Order" }, false) end
                        if not NX.wait(id, tok, 2) then break end
                    end
                end end, "NX_LawFarm")
            NX.paras.raid = t:AddParagraph({ Title = "Awakener Status", Desc = "Bật Auto Awaken để tự thức tỉnh chiêu sau mỗi raid khi đủ Fragment." })
        end

        -- ----- COMBAT: Player utilities -----
        do
            local t = Tabs.Combat
            t:AddSection("Ngườí Chơi (Teleport / Spectate / PvP / Allies)")
            NX.selPlayer = ""
            local plDD = t:AddDropdown({
                Name = "Chọn ngườí chơi", Options = NX.playerList(), Default = "",
                Callback = function(v) NX.selPlayer = type(v) == "string" and v or "" end,
            })
            t:AddButton({ Name = "Refresh danh sách ngườí chơi", Callback = function()
                for _, n in ipairs(NX.playerList()) do if n ~= "" then pcall(function() plDD:Add(n) end) end end
            end })
            t:AddButton({ Name = "Teleport tới ngườí chơi đã chọn", Callback = function()
                local pl = Players:FindFirstChild(NX.selPlayer)
                local hr = pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
                if hr then NX.tpTo(hr.Position) end
            end })
            t:AddToggle({ Name = "Spectate (Camera theo ngườí chơi đã chọn)", Default = false, Callback = function(v)
                local cam = WS().CurrentCamera
                if not cam then return end
                if v then
                    local pl = Players:FindFirstChild(NX.selPlayer)
                    local hm = pl and pl.Character and pl.Character:FindFirstChildOfClass("Humanoid")
                    if hm then cam.CameraSubject = hm end
                else
                    local _, ch = NX.hrp()
                    local hm = ch and ch:FindFirstChildOfClass("Humanoid")
                    if hm then cam.CameraSubject = hm end
                end
            end })
            t:AddButton({ Name = "Enable PvP (bật cờ PvP với server)", Callback = function() task.spawn(function() NX.commF("EnablePvp") end) end })
            t:AddButton({ Name = "Accept Ally với ngườí đã chọn", Callback = function() task.spawn(function() if NX.selPlayer ~= "" then NX.commF("AcceptAlly", NX.selPlayer) end end) end })
            t:AddButton({ Name = "Nhận / Hỏi Player Hunter (Bounty Quest)", Callback = function() task.spawn(function() NX.commF("PlayerHunter") end) end })
        end

        -- ----- PREHISTORIC: Dojo / Draco / Volcanic Craft -----
        do
            local t = Tabs.Prehistoric
            t:AddSection("Dragon Dojo, Uzoth & Volcanic Crafting")
            t:AddButton({ Name = "Bay tới Dragon Dojo (Hydra — 5814, 1208, 884)", Callback = function() NX.tpTo(Vector3.new(5814.4, 1208.3, 884.6)) end })
            t:AddButton({ Name = "Bay tới Uzoth (5662, 1211, 865)", Callback = function() NX.tpTo(Vector3.new(5661.9, 1211.3, 864.8)) end })
            t:AddButton({ Name = "Dragon Dojo — Check & Request Belt Quest", Callback = function()
                task.spawn(function()
                    NX.netCall("RF/DojoTrainer", { NPC = "Dojo Trainer", Command = "Check" })
                    NX.netCall("RF/DojoTrainer", { NPC = "Dojo Trainer", Command = "RequestQuest" })
                    NX.netCall("RF/DragonHunter", { Context = "Check" })
                    NX.netCall("RF/DragonHunter", { Context = "RequestQuest" })
                end)
            end })
            t:AddButton({ Name = "Dojo — Claim Belt / ClaimQuest", Callback = function()
                task.spawn(function()
                    NX.netCall("RF/DojoTrainer", { NPC = "Dojo Trainer", Command = "ClaimQuest" })
                    NX.netCall("RF/DragonHunter", { Context = "Claim" })
                end)
            end })
            t:AddButton({ Name = "Mua / Đổi Draco (InteractDragonQuest DragonWizard)", Callback = function()
                task.spawn(function()
                    NX.netCall("RF/InteractDragonQuest", { NPC = "Dragon Wizard", Command = "Learn" })
                    NX.netCall("RF/InteractDragonQuest", { NPC = "Dragon Wizard", Command = "Draco" })
                end)
            end })
            t:AddToggle({ Name = "Auto Upgrade Dragon Talon với Uzoth", Default = false, Callback = function(v) NX.flags.UzothUpgrade = v and true or false end })
            for _, row in ipairs(NX.craft.volcano) do
                t:AddButton({ Name = "Craft " .. row[1], Callback = function() task.spawn(function() NX.craftRun(row[2]) end) end })
            end
        end

        -- ----- RACE: Mirage / V2 / V3 / V4 -----
        do
            local t = Tabs.Race
            t:AddSection("Mirage, Race V2/V3 & V4 Trial Shortcuts")
            t:AddButton({ Name = "Talk With Stone (RaceV4Progress Begin/Check/Teleport/Continue)", Callback = function()
                task.spawn(NX.questActions["Race V4 — Talk With Stone (Begin/Check/Teleport/Continue)"])
            end })
            t:AddButton({ Name = "Kéo cần gạt Temple of Time (Pull Lever prompt)", Callback = function()
                task.spawn(function()
                    local ok = pcall(function()
                        local lever = WS().Map:FindFirstChild("Temple of Time", true)
                        for _, d in ipairs(lever and lever:GetDescendants() or {}) do
                            if d:IsA("ProximityPrompt") and fireproximityprompt then fireproximityprompt(d) end
                        end
                        NX.commF("RaceV4Progress", "Continue")
                    end)
                    return ok
                end)
            end })
            t:AddButton({ Name = "Alchemist / Wenlocktoad — giao hoa & mua Race V2/V3", Callback = function()
                task.spawn(function()
                    NX.commF("Alchemist", "1")
                    NX.commF("Alchemist", "2")
                    NX.commF("Wenlocktoad", "1")
                    NX.commF("Wenlocktoad", "2")
                    NX.commF("UpgradeRace", "Buy")
                    NX.commF("UpgradeRace", "Buy", 2)
                end)
            end })
            t:AddButton({ Name = "Bay lên điểm cao nhất Mirage (tìm Blue Gear)", Callback = function()
                local p = NX.islandPos("Mirage Island")
                if p then NX.tpTo(p + Vector3.new(0, 220, 0)) end
            end })
            t:AddToggle({ Name = "ESP Mirage / Sea Event Islands", Default = false, Callback = function(v) NX.esp.kinds.Mirage = v and true or false end })
        end

        -- ----- SEA EVENT: Craft, Boats, Leviathan & Kitsune -----
        do
            local t = Tabs.SeaEvent
            t:AddSection("Craft Phụ Kiện Biển & Scroll (CraftItem)")
            for _, row in ipairs(NX.craft.sea) do
                t:AddButton({ Name = "Craft " .. row[1], Callback = function() task.spawn(function() NX.craftRun(row[2]) end) end })
            end
            t:AddSection("Thuyền, Leviathan Spy & Kitsune")
            NX.selBoat = "Dinghy"
            t:AddDropdown({
                Name = "Chọn thuyền mua", Options = { "Dinghy", "Sloop", "Brig", "Grand Brig", "Guardian", "Lantern", "Beast Hunter" },
                Default = "Dinghy", Callback = function(v) if type(v) == "string" then NX.selBoat = v end end,
            })
            t:AddButton({ Name = "Mua thuyền đã chọn (BuyBoat)", Callback = function() task.spawn(function() NX.commF("BuyBoat", NX.selBoat) end) end })
            t:AddButton({ Name = "Buy Spy — Bribe Leviathan (InfoLeviathan 2)", Callback = function() task.spawn(function() NX.commF("InfoLeviathan", "2") end) end })
            t:AddButton({ Name = "Hỏi số Spy đã mua (InfoLeviathan 1)", Callback = function() task.spawn(function() NX.commF("InfoLeviathan", "1") end) end })
            t:AddButton({ Name = "Mở cổng Frozen Dimension (OpenLeviathanGate)", Callback = function() task.spawn(function() NX.commF("OpenLeviathanGate") end) end })
            t:AddButton({ Name = "Kitsune Shrine — Trade Azure Ember (KitsuneStatuePray)", Callback = function() task.spawn(function() NX.netCall("RF/KitsuneStatuePray") end) end })
            t:AddButton({ Name = "Xóa sương mù / bóng tối vùng biển (Remove Sea Lighting)", Callback = function()
                NX.flags.NoFog = true
                NX.visual.apply()
            end })
        end

        -- ----- TRAVEL: World 1/2/3, Islands, NPCs -----
        do
            local t = Tabs.Travel
            t:AddSection("Đổi Sea & Dịch Chuyển (Travel / Island / NPC)")
            t:AddButton({ Name = "Travel Sea 1 — East Blue (TravelMain)", Callback = function() task.spawn(function() NX.commF("TravelMain") end) end })
            t:AddButton({ Name = "Travel Sea 2 — Dressrosa (TravelDressrosa)", Callback = function() task.spawn(function() NX.commF("TravelDressrosa") end) end })
            t:AddButton({ Name = "Travel Sea 3 — Zou (TravelZou)", Callback = function() task.spawn(function() NX.commF("TravelZou") end) end })
            t:AddButton({ Name = "Set Spawn Point tại đảo hiện tại (SetSpawnPoint)", Callback = function() task.spawn(function() NX.commF("SetSpawnPoint") end) end })
            NX.selIsland, NX.selNPC = "", ""
            local islDD = t:AddDropdown({ Name = "Chọn đảo (theo Sea hiện tại)", Options = NX.islandList(), Default = "", Callback = function(v) NX.selIsland = type(v) == "string" and v or "" end })
            t:AddButton({ Name = "Refresh đảo & Bay tới đảo đã chọn", Callback = function()
                for _, n in ipairs(NX.islandList()) do pcall(function() islDD:Add(n) end) end
                if NX.selIsland ~= "" then local p = NX.islandPos(NX.selIsland) if p then NX.tpTo(p) end end
            end })
            local npcDD = t:AddDropdown({ Name = "Chọn NPC", Options = NX.npcList(), Default = "", Callback = function(v) NX.selNPC = type(v) == "string" and v or "" end })
            t:AddButton({ Name = "Refresh NPC & Bay tới NPC đã chọn", Callback = function()
                for _, n in ipairs(NX.npcList()) do pcall(function() npcDD:Add(n) end) end
                if NX.selNPC ~= "" then local p = NX.npcPos(NX.selNPC) if p then NX.tpTo(p) end end
            end })
        end

        -- ----- SHOP -----
        do
            local t = Tabs.Shop
            shopSection(t, "Kỹ Năng & Haki (Abilities)", NX.shop.abilities)
            shopSection(t, "Mua Võ (Fighting Styles)", NX.shop.styles)
            shopSection(t, "Fragment Shop, Race, Bones & Gravestone", NX.shop.fragmentsAndRaces)
            shopSection(t, "Candy Shop (Sự kiện)", NX.shop.candies)
            shopSection(t, "Kiếm & Súng (Weapons / Guns)", NX.shop.weapons)
            shopSection(t, "Phụ Kiện & Kiếm Hiếm", NX.shop.accessories)
            t:AddSection("Buso Stage")
            t:AddDropdown({
                Name = "ChangeBusoStage (0 → 5)", Options = { "0", "1", "2", "3", "4", "5" }, Default = "0",
                Callback = function(v) local n = tonumber(v) if n then task.spawn(function() NX.commF("ChangeBusoStage", n) end) end end,
            })
        end

        -- ----- SETTINGS: Movement & Visuals + Panic -----
        do
            local t = Tabs.Settings
            t:AddSection("Di Chuyển & Hình Ảnh (Nexus Extras — tự nhường khi Farm chạy)")
            t:AddToggle({ Name = "Manual Fly (WASD + Space lên / LeftCtrl xuống)", Default = false, Flag = "NX_Fly", Callback = function(v)
                NX.flags.Fly = v and true or false
                NX.move.setFly(NX.flags.Fly)
            end })
            t:AddSlider({ Name = "Fly Speed", Min = 30, Max = 400, Default = NX.move.flySpeed, Increment = 10, Callback = function(v) NX.move.flySpeed = cleanNum(v, 120) end })
            t:AddToggle({ Name = "No Clip (Xuyên tường, hoàn trả CanCollide khi tắt)", Default = false, Flag = "NX_NoClip", Callback = function(v)
                NX.flags.NoClip = v and true or false
                NX.move.setNoClip(NX.flags.NoClip)
            end })
            NX.move.bindInfJump()
            t:AddToggle({ Name = "Infinite Jump", Default = false, Flag = "NX_InfJump", Callback = function(v) NX.flags.InfJump = v and true or false end })
            t:AddToggle({ Name = "WalkSpeed tùy chỉnh (khi không farm)", Default = false, Flag = "NX_WalkSpeed", Callback = function(v) NX.flags.WalkSpeed = v and true or false end })
            t:AddSlider({ Name = "WalkSpeed Value", Min = 16, Max = 300, Default = NX.move.walkSpeed, Increment = 2, Callback = function(v) NX.move.walkSpeed = cleanNum(v, 30) end })
            t:AddToggle({ Name = "JumpPower tùy chỉnh (khi không farm)", Default = false, Flag = "NX_JumpPower", Callback = function(v) NX.flags.JumpPower = v and true or false end })
            t:AddSlider({ Name = "JumpPower Value", Min = 50, Max = 350, Default = NX.move.jumpPower, Increment = 5, Callback = function(v) NX.move.jumpPower = cleanNum(v, 50) end })
            t:AddToggle({ Name = "Remove Hit / Skill VFX", Default = false, Callback = function(v) NX.flags.NoVFX = v and true or false end })
            t:AddToggle({ Name = "Remove Fog / Sea Darkness / Blur", Default = false, Callback = function(v)
                NX.flags.NoFog = v and true or false
                if not v and not NX.flags.FullBright then NX.visual.restore() end
            end })
            t:AddToggle({ Name = "Full Bright (Sáng ban ngày)", Default = false, Callback = function(v)
                NX.flags.FullBright = v and true or false
                if not v and not NX.flags.NoFog then NX.visual.restore() end
            end })
            t:AddButton({ Name = "Low CPU Mode (Giảm đồ họa Map, GIỮ NGUYÊN WaterBase-Plane)", Callback = function() task.spawn(NX.visual.lowCPU) end })
            t:AddButton({ Name = "🛑 PANIC: Stop ALL Extras + Farm + Fly + NoClip NGAY", Callback = function()
                NX.stopAll()
                U.clearPrimary(nil)
                CFG.LeviFight, CFG.Volcano, CFG.Pvp = false, false, false
                pcall(P.pvpSet, false)
                P.stop("panic")
                U.syncGlobals()
                for _, c in pairs(NX.toggleCtrls) do pcall(function() c:Set(false) end) end
            end })
        end

        -- ----- MISC: Codes & Menus -----
        do
            local t = Tabs.Misc
            t:AddSection("Gift Codes & Menu Game")
            bindJob(t, "RedeemCodes", "Redeem All Codes (1 chạy xong tự tắt)", "Gửi toàn bộ gift code x2 EXP / Reset Stats / Beli qua Remotes.Redeem.",
                function(id) return function(tok)
                    local msg = NX.redeemAll(id, tok)
                    NX.say("codes", msg)
                    if NX.alive(id, tok) then
                        NX.flags[id] = false
                        if NX.onJobStopped then NX.onJobStopped(id) end
                    end
                end end)
            NX.paras.codes = t:AddParagraph({ Title = "Codes", Desc = tostring(#NX.codes) .. " mã sẵn sàng." })
            NX.jobIdInput = ""
            t:AddTextBox({
                Name = "Teleport tới Job ID (dán JobId rồi Enter)",
                Default = "",
                Callback = function(v) if type(v) == "string" and #v >= 10 then task.spawn(function() NX.teleportJob(v) end) end end,
            })
            t:AddButton({ Name = "Mở bảng Titles (getTitles)", Callback = function()
                task.spawn(function()
                    NX.commF("getTitles", true)
                    pcall(function() local tg = player.PlayerGui.Main:FindFirstChild("Titles") if tg then tg.Visible = true end end)
                end)
            end })
            t:AddButton({ Name = "Mở Awakenings Expert (Awakener Check + Teleport)", Callback = function()
                task.spawn(function() NX.commF("Awakener", "Check") NX.commF("Awakener", "Teleport") end)
            end })
        end
    end

    function NX.shutdown()
        if NX.closed then return end
        NX.closed = true
        P.toolHold = nil
        NX.stopAll()
        pcall(NX.esp.clear)
    end
end
