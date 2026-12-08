-- WEAPONS: WHAT EACH ONE FIRES
-- =========================================================
local KEYS    = { "Z", "X", "C", "V", "F" }
local KEYCODE = {
    Z = Enum.KeyCode.Z, X = Enum.KeyCode.X, C = Enum.KeyCode.C,
    V = Enum.KeyCode.V, F = Enum.KeyCode.F,
}
P.keys = KEYS

local function wcfg(name)
    local w = CFG.Weapons[name]
    if not w then
        w = { use = false, M1 = false, Z = false, X = false, C = false, V = false, F = false,
              hold = { Z = 0.05, X = 0.05, C = 0.05, V = 0.05, F = 0.05 } }
        CFG.Weapons[name] = w
        table.insert(CFG.WeaponOrder, name)
    end
    return w
end
P.wcfg = wcfg

local function wSummary(name)
    local w = CFG.Weapons[name]
    if not w then return "off" end
    local bits, keys = {}, {}
    if w.M1 then table.insert(bits, "M1") end
    for _, k in ipairs(KEYS) do if w[k] then table.insert(keys, k) end end
    if #keys > 0 then table.insert(bits, table.concat(keys, " ")) end
    if #bits == 0 then return "off" end
    return table.concat(bits, " + ") .. (w.use and "" or "  (use off)")
end
P.wSummary = wSummary

-- Every tool you carry gets an entry, all switches off. The very first time
-- this runs, M1 of the one in your hand is switched on, so the first run is
-- plain fast M1 and you add the rest yourself. Fruit first, then fighting
-- style, sword, gun.
local syncWeapons
do
    local TYPE_RANK = { ["Blox Fruit"] = 1, Melee = 2, Sword = 3, Gun = 4 }
    local seeded = false
    function syncWeapons()
        local tools = toolNames()
        local fresh = {}
        for _, t in ipairs(tools) do
            if not CFG.Weapons[t.Name] then table.insert(fresh, t) end
        end
        table.sort(fresh, function(a, b)
            local ra, rb = TYPE_RANK[toolType(a)] or 9, TYPE_RANK[toolType(b)] or 9
            if ra ~= rb then return ra < rb end
            return a.Name < b.Name
        end)
        for _, t in ipairs(fresh) do wcfg(t.Name) end
        if not seeded then
            local held = heldTool()
            if held then
                seeded = true
                -- Only if you have not switched anything on yourself already.
                local anyOn = false
                for _, w in pairs(CFG.Weapons) do
                    if w.M1 then anyOn = true end
                    for _, k in ipairs({ "Z", "X", "C", "V", "F" }) do if w[k] then anyOn = true end end
                end
                if not anyOn then
                    local w = wcfg(held.Name)
                    w.use, w.M1 = true, true
                end
            end
        end
    end
    P.syncWeapons = syncWeapons
end

function P.moveWeaponUp(name)
    local o = CFG.WeaponOrder
    for i, n in ipairs(o) do
        if n == name and i > 1 then
            o[i], o[i - 1] = o[i - 1], o[i]
            return true
        end
    end
    return false
end

-- =========================================================
-- FIGHT WITH (Plan 2 R2, 2026-11-22): ONE decider per mode
-- =========================================================
-- CFG.FightWith[mode] = a weapon name: that weapon alone fights in that mode
-- (M1 and the moves lit on its card), and MasteryWeapon, the M1 pick, the
-- weapon order, AutoAttack, V4's every-weapon and the inventory swap are all
-- out of it. "MIX" / missing / not carried = nothing here acts: every call
-- site below keeps its old code for that. P.weaponsFor(mode) is the one place
-- that answers: "MIX", or a one-entry attack list {{ name, cfg, tool }}.
-- mode nil = the mode running now (P.modeNow, set by the panel).
do
    local told = {}
    local function carried()
        local out = {}
        for _, t in ipairs(toolNames()) do table.insert(out, t.Name) end
        return out
    end
    -- The one weapon in force, or nil = MIX. quiet: no status line.
    function P.fightWeapon(mode, quiet)
        local tbl = CFG.FightWith
        -- A live card's start (R4 F1, the castle raid): its weapon for this
        -- start only (P.fightOnce, cleared by Stop); the mode's own pick wins.
        local once = (P :: any).fightOnce
        if (type(tbl) ~= "table" or next(tbl) == nil) and not once then return nil end
        if mode == nil then
            local mn = (P :: any).modeNow
            mode = mn and mn() or nil
        end
        local want = mode and type(tbl) == "table" and tbl[mode] or nil
        if (type(want) ~= "string" or want == "" or want == "MIX") and once and once.mode == mode then
            want = once.name
        end
        if type(want) ~= "string" or want == "" or want == "MIX" then return nil end
        local _, missing = fightPick(want, carried(), nil)
        if missing then
            local key = tostring(mode) .. "|" .. want
            if not quiet and not told[key] then
                told[key] = true
                say(want .. " is not carried - " .. tostring(mode) .. " fights with the mix")
            end
            return nil
        end
        return want
    end
    function P.weaponsFor(mode)
        local name = P.fightWeapon(mode)
        if not name then return "MIX" end
        local tool = findTool(name)
        if not tool then return "MIX" end
        local w = wcfg(name)
        -- A move its mastery has not unlocked is never pressed (the rule the
        -- mastery farm and V4 use).
        local se = (P :: any).seaev
        local function on(k)
            if w[k] ~= true then return false end
            if se and se.unlocked then return se.unlocked(name, k) ~= false end
            return true
        end
        return { { name = name, tool = tool, cfg = {
            use = true, M1 = true, hold = w.hold,
            Z = on("Z"), X = on("X"), C = on("C"), V = on("V"), F = on("F"),
        } } }
    end
    -- A weapon's mastery as far as it can be read without asking the server:
    -- its tool's Level, else what the last tick read.
    P.fightMasteryCache = {}
    function P.fightMastery(name)
        local t = findTool(name)
        local lv = t and t:FindFirstChild("Level")
        local v = lv and tonumber(lv.Value)
        return v or P.fightMasteryCache[name]
    end
    -- The weapons you carry right now as { name, type, mastery } (R4 F1:
    -- the castle card's strongest M1, onceWeaponOf).
    function P.carriedWeapons()
        local out = {}
        for _, t in ipairs(toolNames()) do
            local ty = toolType(t)
            if M1_STRENGTH[ty] then
                table.insert(out, { name = t.Name, type = ty, mastery = P.fightMastery(t.Name) })
            end
        end
        return out
    end
    -- Once a second (the side loop): a mode whose goal is on and whose weapon
    -- reached MasteryStop goes back to MIX, goal off.
    function P.fightGoalTick()
        local goals, tbl = CFG.FightGoal, CFG.FightWith
        if type(goals) ~= "table" or type(tbl) ~= "table" or next(goals) == nil then return end
        local stop = tonumber(CFG.MasteryStop) or 0
        for mode, on in pairs(goals) do
            local name = tbl[mode]
            if on and type(name) == "string" and name ~= "" and name ~= "MIX" and findTool(name) then
                local m = P.fightMastery(name)
                if m == nil and (P :: any).masteryOf then m = (P :: any).masteryOf(name) end
                if m ~= nil then P.fightMasteryCache[name] = m end
                if fightGoalDone(m, stop) then
                    tbl[mode] = nil
                    goals[mode] = nil
                    local text = string.format("%s reached %d mastery - %s fights with the mix again",
                        name, m, tostring(mode))
                    print("[NexusStella] " .. text)
                    say(text)
                end
            end
        end
    end
end

-- The weapons that are on AND in your backpack, in your order. AutoAttack:
-- every one you carry (P.autoWeapons, WEAPON ROTATION).
local function usedWeapons()
    -- FIGHT WITH: the mode's one weapon, whatever else is set.
    local fw = (P :: any).weaponsFor()
    if fw ~= "MIX" then return fw end
    -- The mastery farm (THE GUN): that weapon alone, whatever else is set.
    local mu = (P :: any).masteryUsed
    local only = mu and mu()
    if only then return only end
    -- A sea event (SEA EVENTS; user, 2026-10-08): M1 AND every skill of every
    -- weapon you carry, whatever the Attack page says.
    if pileCur and pileCur.allKeys and (P :: any).autoWeapons then
        local list = (P :: any).autoWeapons(pileCur.allKeys())
        -- ...the fight's own weapon rule (SEA EVENTS: fruit + melee, the form's).
        if pileCur.toolOk then
            local only = {}
            for _, u in ipairs(list) do
                if pileCur.toolOk(u.name) then table.insert(only, u) end
            end
            list = only
        end
        -- ...and per key (SEA EVENTS: never V on a transformation fruit;
        -- a key its mastery has not unlocked).
        if pileCur.keyOk then
            for _, u in ipairs(list) do
                for _, k in ipairs(KEYS) do
                    if u.cfg[k] and not pileCur.keyOk(u.name, k) then u.cfg[k] = false end
                end
            end
        end
        return list
    end
    -- RACE V4 (user, 2026-10-12): transformed = every weapon you carry, every
    -- key - the V4 gear's MAX STATS make a weapon with 0 points hit like a
    -- maxed one (P.race.weapons: never a transformation fruit's V, nor a key
    -- not unlocked; in a fruit's form only that fruit). The mastery farm and
    -- a sea fight keep their own rule (above).
    local race = (P :: any).race
    if race and race.allNow() then return race.weapons() end
    if CFG.AutoAttack and (P :: any).autoWeapons then return (P :: any).autoWeapons() end
    local out = {}
    for _, name in ipairs(CFG.WeaponOrder) do
        local w = CFG.Weapons[name]
        if w and w.use then
            local any = w.M1
            for _, k in ipairs(KEYS) do if w[k] then any = true end end
            local tool = any and findTool(name)
            if tool then table.insert(out, { name = name, cfg = w, tool = tool }) end
        end
    end
    return out
end

local function equip(name)
    -- When an extras job (Auto Fishing) owns the held tool, never tug-of-war it back into Backpack.
    if P.toolHold and name ~= P.toolHold then return false end
    local held = heldTool()
    if held and held.Name == name then return true end
    local tool = findTool(name)
    local _, _, h = parts()
    if not tool or not h then return false end
    pcall(function() h:EquipTool(tool) end)
    stats.swaps += 1
    task.wait(CFG.EquipWait or 0.12)
    local now = heldTool()
    return now ~= nil and now.Name == name
end

-- =========================================================
-- COOLDOWNS, READ OFF THE GAME'S OWN BARS
-- =========================================================
-- PlayerGui.Main.Skills[<weapon>][<key>].Cooldown is the bar the game draws
-- over each skill. Width 0 = ready. The bar is the only place the client
-- learns the real cooldown; the timer itself lives on the server, which is
-- why a cooldown cannot be removed from here -- only never wasted.
--
-- While a weapon is in hand its bars are watched and each skill's full
-- cooldown is learned. A weapon NOT in hand may show no bar, so it is judged
-- by that learned time since its last cast.
local cd = {}
local function cdOf(w, k)
    cd[w] = cd[w] or {}
    local c = cd[w][k]
    if not c then c = {} cd[w][k] = c end
    return c
end

local barReady
do
    local function skillBar(w, k)
        local pg = player:FindFirstChild("PlayerGui")
        local main = pg and pg:FindFirstChild("Main")
        local sk = main and main:FindFirstChild("Skills")
        local wf = sk and sk:FindFirstChild(w)
        local kf = wf and wf:FindFirstChild(k)
        local bar = kf and kf:FindFirstChild("Cooldown")
        if bar and bar:IsA("GuiObject") then return bar end
        return nil
    end

    -- true ready, false cooling, nil no bar to read.
    function barReady(w, k)
        local bar = skillBar(w, k)
        if not bar then return nil end
        return bar.AbsoluteSize.X <= 0
    end
end

-- Ten times a second: learn how long each switched-on skill cools.
local function cdTick()
    local now = os.clock()
    local race = (P :: any).race
    local raceAll = race ~= nil and race.allNow()
    for name, w in pairs(CFG.Weapons) do
        for _, k in ipairs(KEYS) do
            if w[k] or CFG.AutoAttack or (pileCur and pileCur.allKeys) or raceAll then
                local b = barReady(name, k)
                if b ~= nil then
                    local c = cdOf(name, k)
                    if b == false then
                        c.coolStart = c.coolStart or now
                    elseif c.coolStart then
                        c.learned = now - c.coolStart
                        c.coolStart = nil
                    end
                end
            end
        end
    end
end

local function skillReady(w, k)
    -- Sent, and its bar never moved: not this weapon's (or not unlocked yet).
    local dead = cd[w] and cd[w][k] and cd[w][k].deadUntil
    if dead and os.clock() < dead then return false end
    -- The game's own block on the key (FruitSkillUtil.isToolSkillDisabled,
    -- decompiled v4623): the tool's DisabledSkill<key>, which the SERVER sets
    -- - a move switched off for now. Not pressed until the game lifts it.
    local t = findTool(w)
    local okD, dis = pcall(function() return t and t:GetAttribute("DisabledSkill" .. k) end)
    if okD and dis == true then return false end
    local b = barReady(w, k)
    local held = heldTool()
    -- The bar of the weapon in hand is the truth. Others: trust a bar that
    -- says cooling, and otherwise the clock.
    if held and held.Name == w and b ~= nil then return b end
    if b == false then return false end
    local c = cdOf(w, k)
    if c.lastCast then
        return os.clock() - c.lastCast >= (c.learned or 2)
    end
    return true
end

function P.skillState(w)
    local out = {}
    local ww = CFG.Weapons[w]
    if not ww then return "" end
    for _, k in ipairs(KEYS) do
        if ww[k] then
            local c = cdOf(w, k)
            local ready = skillReady(w, k)
            local left = (c.lastCast and c.learned) and math.max(0, c.learned - (os.clock() - c.lastCast)) or nil
            table.insert(out, k .. " " .. (ready and "ready"
                or (left and string.format("%.1fs", left) or "cooling")))
        end
    end
    return table.concat(out, "   ")
end

-- =========================================================
-- WEAPON ROTATION
-- =========================================================
-- EVERY WEAPON YOU CARRY (CFG.AutoAttack): the attack list is simply what
-- you carry - M1 with your SWORD (user, 2026-10-05: Hallow Scythe hits 3755 a
-- swing, the fighting style far less; else a fighting style, the fruit, a
-- gun) and CFG.AutoKeys of all of them, each fired when its bar says ready.
-- The M1 sword is never swapped out by the rotation (P.keepSword).
-- FROM YOUR INVENTORY (CFG.InvSwap): a sword or gun's skills cool per
-- weapon, so when every carried skill is cooling the next sword / gun in
-- your inventory is put in your hands - CommF_("LoadItem", name), the game's
-- own call (the public hubs use it), no menu - and fired. The one loaded
-- longest ago and rested (none of its keys cast within their cooldown) goes
-- first. What you carried when it started goes back when the farm stops.
-- Only P.autoWeapons / P.rotate / P.rotRestore / P.rot leave the block.
do
    local function build()
        local R: { [string]: any } = {
            inv = nil, invAt = 0, lastLoad = 0, loads = 0, note = "-",
            loadedAt = {}, failUntil = {}, original = nil, originalText = nil,
        }
        P.rot = R
        local M1_RANK = { Sword = 1, Melee = 2, ["Blox Fruit"] = 3, Gun = 4 }

        -- THE M1 WEAPON of a fight, from `used` (the attack list): your pick
        -- (CFG.M1Weapon) when you carry it, even if its own M1 switch is off;
        -- else, of the ones with M1 on, a sword first. The old rule - the
        -- FIRST in the weapon list with M1 on - put a fighting style (listed
        -- before swords, and switched on for you on the first run) ahead of
        -- the sword you picked.
        function P.m1Of(used)
            -- The fight's own weapon (the volcano's golems: CFG.GolemWeapon),
            -- then your pick; whichever you carry first.
            local own = pileCur and pileCur.m1Weapon and pileCur.m1Weapon() or nil
            -- FIGHT WITH: the mode's one weapon. THE WHEEL IS SUPREME (user,
            -- 2026-11-28): no fight's own weapon (the golems'), M1 pick or
            -- mastery pick can change it.
            local fw = (P :: any).weaponsFor()
            if fw ~= "MIX" then return fw[1] end
            -- The mastery weapon before your pick: another weapon's swing
            -- would share its kills.
            for _, want in ipairs({ own or "", CFG.MasteryWeapon or "", CFG.M1Weapon or "" }) do
                if type(want) == "string" and want ~= "" then
                    local t = findTool(want)
                    if t then return { name = want, cfg = wcfg(want), tool = t } end
                end
            end
            local best, br = nil, math.huge
            for _, u in ipairs(used) do
                if u.cfg.M1 then
                    local r = M1_RANK[toolType(u.tool)] or 9
                    if r < br then best, br = u, r end
                end
            end
            return best
        end

        -- keysIn: a fight's own keys (SEA EVENTS: CFG.SeaEvKeys, F included);
        -- nil = CFG.AutoKeys, never F.
        function P.autoWeapons(keysIn)
            local tools = toolNames()
            table.sort(tools, function(a, b)
                local ra, rb = M1_RANK[toolType(a)] or 9, M1_RANK[toolType(b)] or 9
                if ra ~= rb then return ra < rb end
                return a.Name < b.Name
            end)
            local keys = keysIn or CFG.AutoKeys or {}
            local out = {}
            for _, t in ipairs(tools) do
                local w = wcfg(t.Name)
                -- M1 allowed on all; P.m1Of picks the one that swings.
                local cfg = { use = true, M1 = true, hold = w.hold,
                    Z = keys.Z == true, X = keys.X == true, C = keys.C == true, V = keys.V == true,
                    F = keysIn ~= nil and keys.F == true }
                table.insert(out, { name = t.Name, cfg = cfg, tool = t })
            end
            local m1 = P.m1Of(out)
            P.keepSword = (m1 and toolType(m1.tool) == "Sword") and m1.name or nil
            return out
        end

        -- Your inventory's swords and guns: { name, type, mastery }. 30 s cache.
        local function inventory()
            if R.inv and os.clock() - R.invAt < 30 then return R.inv end
            local cf = commF()
            local ok, inv = pcall(function() return cf and cf:InvokeServer("getInventory") end)
            if ok and type(inv) == "table" then
                local out = {}
                for _, it in pairs(inv) do
                    if type(it) == "table" and (it.Type == "Sword" or it.Type == "Gun") and type(it.Name) == "string" then
                        table.insert(out, { name = it.Name, type = it.Type, mastery = tonumber(it.Mastery) or 0 })
                    end
                end
                R.inv, R.invAt = out, os.clock()
            end
            return R.inv or {}
        end

        -- Every key of it we cast has cooled (by its learned time, 8 s unknown).
        local function rested(name, now)
            for _, k in ipairs(KEYS) do
                local c = cd[name] and cd[name][k]
                if c and c.lastCast and now - c.lastCast < (c.learned or 8) then return false end
            end
            return true
        end

        -- Pure (tools/rotate_test.py): the next one to load, or nil. Not one
        -- you carry, not one switched off, not one that failed to load lately,
        -- rested; the one loaded longest ago (never = first).
        local function pickNext(list, carried, skip, failUntil, loadedAt, now, restedFn)
            local best, bestAt = nil, math.huge
            for _, it in ipairs(list) do
                if not carried[it.name] and not skip[it.name] and now >= (failUntil[it.name] or 0)
                    and restedFn(it.name, now) then
                    local at = loadedAt[it.name] or -math.huge
                    if at < bestAt then best, bestAt = it, at end
                end
            end
            return best
        end
        R.pickNext = pickNext
        R.rested = rested

        -- What you carried, once, to put back at the stop.
        local function remember(tools)
            if R.original then return end
            R.original = {}
            local names = {}
            for _, t in ipairs(tools) do
                local ty = toolType(t)
                if ty == "Sword" or ty == "Gun" then
                    R.original[ty] = t.Name
                    table.insert(names, t.Name)
                end
            end
            R.originalText = (#names > 0) and table.concat(names, ", ") or "nothing"
        end

        function P.invHas(name)
            for _, it in ipairs(inventory()) do
                if it.name == name then return true end
            end
            return false
        end

        -- One by name into your hands (the volcano's Skull Guitar). true = in hand.
        function P.loadItem(name)
            if findTool(name) then return true end
            remember(toolNames())
            local cf = commF()
            pcall(function() cf:InvokeServer("LoadItem", name) end)
            local t0 = os.clock()
            while not findTool(name) and os.clock() - t0 < 1.5 do task.wait(0.05) end
            if findTool(name) then
                R.loads += 1
                R.note = "loaded " .. name .. " (for the vents)"
                return true
            end
            return false
        end

        -- vents = true: the volcano asks (any attack mode). true = a new one
        -- is in your hands. P.keepGun (the volcano's vent gun) = no gun is
        -- swapped in over it.
        function P.rotate(vents)
            if not CFG.InvSwap then return false end
            -- RACE V4: every weapon you CARRY - nothing is loaded (user, 2026-10-12).
            local race = (P :: any).race
            if not vents and race and race.allNow() then return false end
            if not vents and not CFG.AutoAttack and not (pileCur and pileCur.allKeys) then return false end
            -- A fight that takes no sword / gun (SEA EVENTS: fruit + melee): none loaded.
            if not vents and pileCur and pileCur.noRotate and pileCur.noRotate() then return false end
            -- The mastery farm: nothing else is put in your hands.
            if not vents and (CFG.MasteryWeapon or "") ~= "" then return false end
            -- FIGHT WITH: one weapon, nothing is put in your hands.
            if not vents and (P :: any).fightWeapon() then return false end
            local now = os.clock()
            if now - R.lastLoad < (CFG.InvSwapGap or 1.5) then return false end
            local carried = {}
            local tools = toolNames()
            for _, t in ipairs(tools) do carried[t.Name] = true end
            -- Kept: the vent gun (P.keepGun), the M1 sword (P.keepSword) - their
            -- slot is never swapped.
            local list = inventory()
            local keep = {}
            if P.keepGun and carried[P.keepGun] then keep.Gun = true end
            if P.keepSword and carried[P.keepSword] then keep.Sword = true end
            if next(keep) then
                local only = {}
                for _, it in ipairs(list) do
                    if not keep[it.type] then table.insert(only, it) end
                end
                list = only
            end
            local pick = pickNext(list, carried, CFG.InvSkip or {}, R.failUntil, R.loadedAt, now, rested)
            if not pick then
                R.note = "nothing rested in your inventory"
                return false
            end
            remember(tools)
            R.lastLoad = now
            local cf = commF()
            pcall(function() cf:InvokeServer("LoadItem", pick.name) end)
            local t0 = os.clock()
            while not findTool(pick.name) and os.clock() - t0 < 1.5 do task.wait(0.05) end
            if findTool(pick.name) then
                R.loads += 1
                R.loadedAt[pick.name] = now
                R.note = "loaded " .. pick.name .. " (" .. pick.type .. ")"
                stats.swaps += 1
                return true
            end
            R.failUntil[pick.name] = now + 120
            R.note = pick.name .. " did not come - left 2 min"
            return false
        end

        -- The farm stopped: what you carried back in your hands.
        function P.rotRestore()
            local o = R.original
            R.original = nil
            if not o then return end
            local cf = commF()
            for _, name in pairs(o) do
                if not findTool(name) then
                    pcall(function() cf:InvokeServer("LoadItem", name) end)
                    task.wait(0.3)
                end
            end
            R.note = "put back: " .. tostring(R.originalText)
        end
    end
    build()
end

-- =========================================================
-- M1: THREE WAYS TO LAND IT, FOUND BY TRYING
-- =========================================================
-- remote : ReplicatedStorage.Modules.Net "RE/RegisterAttack" then
--          "RE/RegisterHit" naming EVERY enemy in the pile -- one swing, the
--          whole pile. Fighting styles and swords. Two argument shapes: the
--          one in the newest public scripts (2026-09-25), and the older one.
-- click  : a fruit's own M1 -- tool.LeftClickRemote, aimed at each enemy.
-- keys   : the mouse click farm_pro uses. Slow, needs you close, but proven.
-- Any of these can stop working with a game update, so none is trusted:
-- each is fired at the pile for a moment and the first that takes HP off is
-- kept, per weapon. The panel says which. The game's own hit sender
-- (_G.SendHitsToServer), when it can be reached, is tried first.
local m1Plan  = {}           -- [weapon] = chosen way, or false (nothing landed)
local m1Retry = {}           -- [weapon] = when a "nothing landed" is tried again
P.m1Notes     = {}
P.m1Fails     = {}           -- [weapon] = "nothing landed" in a row (the wait grows)

-- Try the ways now? Never tried, or a "nothing landed" whose wait is over.
local function m1Due(name)
    local way = m1Plan[name]
    return way == nil or (way == false and os.clock() >= (m1Retry[name] or 0))
end

-- A FRUIT WITH NO M1 (user, 2026-11-26, the second account: "fruit M1 not
-- landing"). The game's own table (Remotes.GetFruitData, what its
-- FruitSkillUtil reads) lists each fruit's moves, and TAP is its M1. Ice's
-- reads "Cooldown Z 6, X 9, C 10, V 16" - no TAP: a click with Ice in hand
-- does nothing, by hand too, so every way "landed nothing" because there was
-- nothing to land. Read once per server (again after 30 s while unreadable).
-- true = it has one (a LeftClickRemote fruit too), false = none, nil = not
-- known (its ways are tried as before).
local fruitTable, fruitTableAt = nil, -1e9
function P.fruitM1(name, tool)
    if tool and tool:FindFirstChild("LeftClickRemote") then return true end
    if not fruitTable and os.clock() - fruitTableAt >= 30 then
        fruitTableAt = os.clock()
        local ok, all = pcall(function()
            return RS:WaitForChild("Remotes", 5):WaitForChild("GetFruitData", 5):InvokeServer()
        end)
        if ok and type(all) == "table" then fruitTable = all end
    end
    local d = fruitTable and fruitTable[name]
    if type(d) ~= "table" or type(d.Cooldown) ~= "table" then return nil end
    for _, part in ipairs({ "Cooldown", "Cost", "Lvl" }) do
        local t = d[part]
        if type(t) == "table" and t.TAP ~= nil then return true end
    end
    return false
end

local fireM1
do
    local HIT_TAG = "078da341"
    -- Your reach, or far enough to reach the pile from the height you set
    -- (60 up with a 60 reach named nobody at all). Whether the server takes a
    -- hit from that far is its call: "M1: what landed" shows it. On P so the
    -- no-damage note (checkPutBack) reads the same number the hit uses.
    function P.hitReach()
        local _, r = parts()
        local range = CFG.HitRange or 60
        if r and pileCentre then
            range = math.max(range, (r.Position - pileCentre).Magnitude + (CFG.PileSpread or 3) + 5)
        end
        return range
    end
    -- WHO IS NAMED FIRST TAKES TURNS, one swing each. The pile is ordered
    -- nearest-spawn first; a way that lands on the first names only (a fruit
    -- click per enemy, a cap per call) never reached the back of the pile --
    -- 3 s there with no damage = put back to its spawn mid-fight, and the ones
    -- in front "proved" a pull limit. Same names, same swing, same moment:
    -- only the order turns.
    local hitTurn = 0
    local function hitTargets()
        local _, r = parts()
        if not r then return {} end
        local out = {}
        local range = P.hitReach()
        for _, e in ipairs(pile) do
            if e.model.Parent and e.hum.Health > 0
                and (e.root.Position - r.Position).Magnitude <= range then
                table.insert(out, e)
            end
        end
        if #out > 1 then
            hitTurn += 1
            local k = hitTurn % #out
            if k > 0 then
                local turned = table.move(out, k + 1, #out, 1, {})
                out = table.move(out, 1, k, #turned + 1, turned)
            end
        end
        return out
    end

    -- THE GAME'S OWN HIT SENDER. The game's client sends its hits through
    -- its own function, _G.SendHitsToServer (in its PlayerScripts); a server
    -- whose Flags module has COMBAT_REMOTE_THREAD on appears to take hits
    -- only that way. The 2026-04 and 2026-09-29 public hubs both call it
    -- first and fire RegisterHit themselves only without it. Flags come with
    -- the SERVER's version: servers started after an update run the new
    -- combat, older ones the old -- a raw RegisterHit then lands in some
    -- servers and not in others. Looked for once per server (again every 5 s
    -- while missing).
    local gameHit, gameHitAt = nil, -1e9
    P.hitSender, P.combatFlag = "not looked for yet", nil
    local function findGameHit()
        if gameHit then return gameHit end
        if os.clock() - gameHitAt < 5 then return nil end
        gameHitAt = os.clock()
        pcall(function()
            local fl = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Flags")
            if fl then P.combatFlag = require(fl).COMBAT_REMOTE_THREAD end
        end)
        if getrenv then
            local ok, f = pcall(function() return getrenv()._G.SendHitsToServer end)
            if ok and type(f) == "function" then
                gameHit, P.hitSender = f, "the game's SendHitsToServer (getrenv)"
            end
        end
        if not gameHit and getsenv then
            local ps = player:FindFirstChild("PlayerScripts")
            for _, c in ipairs(ps and ps:GetChildren() or {}) do
                if c:IsA("LocalScript") then
                    local ok, f = pcall(function() return getsenv(c)._G.SendHitsToServer end)
                    if ok and type(f) == "function" then
                        gameHit, P.hitSender = f, "the game's SendHitsToServer (" .. c.Name .. ")"
                        break
                    end
                end
            end
        end
        if not gameHit then
            P.hitSender = (getrenv or getsenv) and "raw RegisterHit - the game has no SendHitsToServer here"
                or "raw RegisterHit - this executor has no getrenv / getsenv"
        end
        print(string.format("[NexusStella] hits: %s  ·  COMBAT_REMOTE_THREAD = %s", P.hitSender, tostring(P.combatFlag)))
        return gameHit
    end
    P.findGameHit = findGameHit

    local function m1Remote(variant, list)
        local ra = netRemote("RE", "RegisterAttack")
        local rh = netRemote("RE", "RegisterHit")
        if variant == "game" then
            local f = findGameHit()
            if not f or #list == 0 then return false end
            local hits = {}
            for _, e in ipairs(list) do table.insert(hits, { e.model, e.root }) end
            if ra then pcall(function() ra:FireServer(0) end) end
            pcall(f, list[1].root, hits)
            return true
        end
        if not (ra and rh) or #list == 0 then return false end
        local head = list[1].model:FindFirstChild("Head") or list[1].root
        local hits = {}
        for _, e in ipairs(list) do
            if variant == "new" then
                table.insert(hits, { e.model, e.root })
                table.insert(hits, e.model)
            else
                table.insert(hits, { e.model, e.model:FindFirstChild("Head") or e.root })
            end
        end
        pcall(function() ra:FireServer(0) end)
        if variant == "new" then
            pcall(function() rh:FireServer(head, hits, nil, HIT_TAG) end)
        else
            pcall(function() rh:FireServer(head, hits) end)
        end
        return true
    end
    P.m1Remote = m1Remote          -- FACTORY swings with it, at what is in reach of you

    local function m1Click(tool, list)
        local rem = tool and tool:FindFirstChild("LeftClickRemote")
        local _, r = parts()
        if not rem or not r or #list == 0 then return false end
        for _, e in ipairs(list) do
            local d = e.root.Position - r.Position
            if d.Magnitude > 0.1 then pcall(function() rem:FireServer(d.Unit, 1) end) end
        end
        return true
    end

    -- A FRUIT'S OWN M1 (decompiled v4623, MovesetClientRunner): the fruit's
    -- tool turns its own Activated into the TAP move - casFunc, the call a
    -- real click makes, with every gate the game keeps (TAP's own cooldown, a
    -- move still playing, energy, mastery). Tool:Activate() is that click
    -- without the mouse; Deactivate a moment later is the button let go. The
    -- move aims at require(RS.Mouse).Hit - the SILENT AIM's table - so the
    -- aim is held on ONE enemy, as for a gun (P.gunAimFor): the rest of the
    -- pile waits its turn instead of being judged as taking no damage (put
    -- back, the camp left half done - user, 2026-10-24, Lightning). Pressed
    -- every tick: the game takes it the moment its cooldown lets it.
    local function m1Tap(tool, list)
        if not tool or heldTool() ~= tool or P.isPhysicalFruit(tool) or #list == 0 then return false end
        local ga = (P :: any).gunAimFor
        if ga then ga(0.6, P.hitReach()) end
        pcall(function() tool:Activate() end)
        task.wait(0.05)
        pcall(function() tool:Deactivate() end)
        return true
    end

    function fireM1(way, tool)
        local list = hitTargets()
        if way.path == "remote" then
            m1Remote(way.variant, list)
        elseif way.path == "click" then
            m1Click(tool, list)
        elseif way.path == "tap" then
            m1Tap(tool, list)
        elseif way.path == "hold" then
            (P :: any).gunHoldTick(tool)
        elseif way.path == "gunshot" then
            (P :: any).gunShotTick(tool)
        else
            -- A gun's click fires a burst (Dragonstorm: 3 shots, 0.08 s
            -- apart) and the game reads the mouse for EACH shot: the aim is
            -- kept on one enemy for the whole burst, not only the click.
            local ga = (P :: any).gunAimFor
            if ga and toolType(tool) == "Gun" then ga(0.5) end
            -- The click is sent at the middle of the screen, so for this click the
            -- line through the middle has to be the one that lands on the pile.
            local cam = workspace.CurrentCamera
            if CFG.AimSkills and pileCentre and cam then
                aimPixel = cam.ViewportSize * 0.5
                if CFG.AimHidden then
                    RunService.Heartbeat:Wait()
                    aimSwapIn(aimPoint(), pileCentre)
                else
                    aimCamera(aimPoint(), pileCentre)
                end
            end
            pressM1()
            aimPixel = nil
        end
        stats.m1 += 1
        actions += 1
    end
end

local function describeWay(way)
    if not way then return "-" end
    local where = (way.pose == "melee") and "close" or "from above"
    if way.path == "remote" then return "remote hit (" .. way.variant .. "), " .. where end
    if way.path == "click" then return "fruit click, " .. where end
    if way.path == "tap" then return "the fruit's own M1 (the game's click), " .. where end
    if way.path == "hold" then return "held like a player (the game's own fire), " .. where end
    if way.path == "gunshot" then return "the game's own shot, past the heat, " .. where end
    return "key press, " .. where
end
P.describeWay = describeWay

local probeM1
do
    local function waysFor(tool)
        local t = toolType(tool)
        local all = {}
        if t == "Melee" or t == "Sword" then
            if P.findGameHit() then
                table.insert(all, { path = "remote", variant = "game", pose = "safe" })
            end
            table.insert(all, { path = "remote", variant = "new", pose = "safe" })
            table.insert(all, { path = "remote", variant = "old", pose = "safe" })
            table.insert(all, { path = "keys", pose = "melee" })
        elseif t == "Blox Fruit" then
            if tool:FindFirstChild("LeftClickRemote") then
                table.insert(all, { path = "click", pose = "safe" })
                table.insert(all, { path = "click", pose = "melee" })
            end
            -- A FRUIT'S OWN M1: every fruit the game runs through its moveset
            -- (a Holding flag on the tool - without one it binds no M1).
            if tool:FindFirstChild("Holding") then
                table.insert(all, { path = "tap", pose = "safe" })
                table.insert(all, { path = "tap", pose = "melee" })
            end
            -- THE REAL CLICK (2026-12-02): the mouse button itself, aimed at
            -- the pile - whatever the game binds a fruit's M1 to, a click
            -- reaches it. From above first (a fruit's M1 flies), then close.
            table.insert(all, { path = "keys", pose = "safe" })
            table.insert(all, { path = "keys", pose = "melee" })
            table.insert(all, { path = "remote", variant = "new", pose = "safe" })
        else
            -- A gun (THE GUN): the game's own shot past the heat when that is
            -- switched on, held like a player when it fires while held
            -- (Dragonstorm), a click per M1 last. Range 400: from above.
            local gi = (P :: any).gunInfo and (P :: any).gunInfo(tool)
            if gi and not gi.custom and CFG.GunFast and (P :: any).gunShotFn() then
                table.insert(all, { path = "gunshot", pose = "safe" })
            end
            if gi and gi.gatling and CFG.GunHold then
                table.insert(all, { path = "hold", pose = "safe" })
            end
            table.insert(all, { path = "keys", pose = "melee" })
        end
        if CFG.StayHigh then
            -- Every way tried from up there; a way listed twice (high and close)
            -- is tried once.
            local out, seen = {}, {}
            for _, w in ipairs(all) do
                local key = w.path .. (w.variant or "")
                if not seen[key] then
                    seen[key] = true
                    table.insert(out, { path = w.path, variant = w.variant, pose = "safe" })
                end
            end
            all = out
        end
        -- NO PICK (user, 2026-11-26: "why I need to select remote hit, not
        -- remote hit? ... locked how it lands a hit"). "How M1 lands" is gone:
        -- a picked way was handed to weapons that do not have it (a fruit tap
        -- for a fighting style) and made M1 land "sometimes". Each weapon's
        -- own ways, in this order, always.
        return all
    end

    function probeM1(name, tool)
        -- EVERY FRUIT IS TRIED (user, 2026-12-02: "Kitsune, Tiger, Light,
        -- Ice - all have M1 attacks; we did the mastery on them. Fruit M1
        -- should land the way a sword's M1 lands"). The game's fruit table
        -- (GetFruitData, P.fruitM1) was read as proof: no TAP in it = "no M1
        -- in the game", nothing tried, false for good. It is not proof - the
        -- log 2026-12-02: Light-Light's table reads Z X C V F only, and
        -- Light's moveset HAS a TAP (the normal attack; V2's Light Spear).
        -- With the fruit on the wheel (supreme: never handed on) that was no
        -- M1 at all. Now only what lands decides: its own ways are fired
        -- at the pile, the first that takes HP off is kept.
        stats.probes += 1
        probing = true
        -- A SKILL'S DAMAGE IS NOT AN M1's (user, 2026-10-24: Lightning's M1
        -- "never clicks" - the log said "remote hit (new)", a sword's way, for
        -- a fruit). The probe ran right after the casts, and what they still
        -- did (a storm, a strike that lands later) took the HP inside the M1's
        -- window. So the moves end first (up to 2.5 s after the last cast),
        -- and each way is judged against what the pile lost with NOTHING
        -- fired just before it (another player, a burn).
        local cc = (P :: any).canCast
        local ts = os.clock()
        while P.running and #pile > 0 and os.clock() - ts < 2.5
            and ((cc and not cc()) or os.clock() - (P.lastCastAt or -1e9) < 1.5) do
            task.wait(0.1)
        end
        local tried = {}
        for _, way in ipairs(waysFor(tool)) do
            if not P.running or #pile == 0 then break end
            say("trying M1: " .. describeWay(way))
            setPose(way.pose)
            task.wait(0.12)
            local snap = {}
            for _, e in ipairs(pile) do table.insert(snap, e) end
            local function sumHP()
                local s = 0
                for _, e in ipairs(snap) do
                    if e.model.Parent and e.hum.Parent then s += math.max(e.hum.Health, 0) end
                end
                return s
            end
            local q0, tq = sumHP(), os.clock()
            task.wait(0.5)
            local quiet = math.max(q0 - sumHP(), 0) / math.max(os.clock() - tq, 0.05)
            local hp0, t0 = sumHP(), os.clock()
            while os.clock() - t0 < 1.6 and P.running and #pile > 0 do
                fireM1(way, tool)
                task.wait(math.max(CFG.M1Every or 0.06, 0.06))
            end
            task.wait(0.2)
            local lost = hp0 - sumHP()
            local landed = lost > 0.5 and lost > quiet * (os.clock() - t0) * 1.5 + 0.5
            -- A held button that landed nothing is let go before the next way.
            local gr = (P :: any).gunRelease
            if not landed and way.path == "hold" and gr then gr() end
            table.insert(tried, describeWay(way) .. (landed and ": landed" or ": nothing"))
            if landed then
                probing = false
                m1Plan[name] = way
                P.m1Fails[name] = nil
                P.m1Notes[name] = describeWay(way)
                say(name .. " M1: " .. describeWay(way))
                print("[NexusStella] M1 " .. name .. ": " .. describeWay(way))
                return way
            end
        end
        probing = false
        if #tried == 0 then return nil end              -- interrupted: try again later
        -- NOT FINAL: one bad moment (just arrived, the target turning away)
        -- used to leave M1 off for the rest of the server. Tried again soon -
        -- and later each time it finds nothing again (12 s, 24, 48, 96, then
        -- every 2 min): a weapon whose M1 lands nowhere spent about 10 s of
        -- every 22 probing instead of casting.
        local fails = (P.m1Fails[name] or 0) + 1
        P.m1Fails[name] = fails
        local again = math.min(12 * 2 ^ (fails - 1), 120)
        m1Plan[name] = false
        m1Retry[name] = os.clock() + again
        P.m1Notes[name] = "nothing landed  (" .. table.concat(tried, "; ") .. string.format(")  - trying again in %d s", again)
        print("[NexusStella] M1 " .. name .. ": " .. P.m1Notes[name])
        return false
    end
end

function P.reprobe()
    table.clear(m1Retry)
    table.clear(m1Plan)
    table.clear(P.m1Notes)
    table.clear(P.m1Fails)
    say("M1 ways forgotten - each weapon is tried again on the next pile")
end

-- =========================================================
-- THE RHYTHM
-- =========================================================
-- Skills: the first READY one, in your weapon order, Z X C V F inside a
-- weapon; the weapon is swapped to if it is not in hand. M1: the first weapon
-- with M1 on. "M1 swings between skills" is how many M1s come after each
-- cast before the next ready skill is looked for; while nothing is ready M1
-- just keeps going. Nothing ready and no M1 on anywhere: wait.
local m1Count    = 0
P.nextNote = ""
P.lastCast = "none yet"
P.skillTally = {}            -- ["weapon key"] = { cast, fired, hit }

-- THE GAME'S OWN GATES (the decompiled casFunc, v4623): a key is refused
-- while the character is Busy, stunned, or another tool's move is Holding.
-- A key pressed then is not "a key that does not fire" - it was too early.
local function canCast()
    local ch = player and player.Character
    if not ch then return false end
    local busy, stun = ch:FindFirstChild("Busy"), ch:FindFirstChild("Stun")
    if busy and busy.Value == true then return false end
    if stun and (tonumber(stun.Value) or 0) > 0 then return false end
    local tool = ch:FindFirstChildOfClass("Tool")
    local holding = tool and tool:FindFirstChild("Holding")
    if holding and holding.Value == true then return false end
    return true
end
P.canCast = canCast

local function castSkill(u, k)
    -- A gun's held M1 (THE GUN) is let go: the key is pressed alone.
    local gr = (P :: any).gunRelease
    if gr then gr() end
    if not equip(u.name) then return false end
    -- In hand now, so its bar is the truth: if the guess was wrong, no key.
    if barReady(u.name, k) == false then return false end
    local t = toolType(u.tool)
    if CFG.HeightMode ~= "fixed" then
        setPose((t == "Melee" or t == "Sword") and "melee" or "safe")
    end
    local hold = (u.cfg.hold and u.cfg.hold[k]) or 0.05
    local hidden = CFG.AimSkills and CFG.AimHidden and pileCentre ~= nil
    if CFG.AimSkills and pileCentre and not CFG.AimHidden then
        aimCamera(aimPoint(), pileCentre)
        task.wait()
    end
    -- The pile's HP now, to tell a hit from a miss afterwards.
    local snap = {}
    for _, e in ipairs(pile) do snap[e] = e.hum.Health end
    local before = nil
    if hidden then
        -- Held in every frame of the cast (a skill may read the aim on the
        -- press, on the release, or while it plays), and put in right before
        -- each key event.
        aimUntil = os.clock() + hold + (CFG.CastWait or 0.45) + 0.5
        before = function()
            RunService.Heartbeat:Wait()
            if pileCentre then aimSwapIn(aimPoint(), pileCentre) end
        end
    end
    -- A sea event's fight (pileCur.fastCast, user 2026-10-09: "the moment it
    -- is out of cooldown it is pressed"): the key the moment the game takes
    -- it, the next one the frame this one's bar starts - no fixed wait.
    -- ...and while V4 is on (RACE: every weapon's keys, user 2026-10-12).
    -- ...and the mastery farm (user, 2026-10-24: "Lightning's Z every 1 to
    -- 1.5 s"): a fixed wait after each key was a third of a cooldown that short.
    local race = (P :: any).race
    local fast = (pileCur and pileCur.fastCast) or (race ~= nil and race.allNow())
        or ((CFG.MasteryWeapon or "") ~= "" and not (P :: any).fightWeapon())
    if fast then
        -- The move before still playing: wait for it (up to 3 s), never press into it.
        local tw = os.clock()
        while os.clock() - tw < 3 and not canCast() do RunService.Heartbeat:Wait() end
        if not canCast() then return false end
    end
    holdKey(KEYCODE[k], hold, before)
    local c = cdOf(u.name, k)
    c.lastCast = os.clock()
    P.lastCastAt = c.lastCast        -- the M1 probe waits for the move to end
    stats.casts += 1
    actions += 1
    -- DID IT START (user, 2026-10-09: "Kitsune Z and X missed, only C and F"):
    -- a long move's bar starts only when it ENDS, so "no bar yet" read as
    -- refused and the key was put aside. The game marks a move it took at
    -- once - the tool's Holding / the character's Busy (the decompiled
    -- casFunc) - so that counts as fired too.
    local started = false
    if fast then
        local tf = os.clock()
        repeat
            RunService.Heartbeat:Wait()
            if not canCast() then started = true end
        until started or barReady(u.name, k) == false or os.clock() - tf > 0.4
    else
        local tf = os.clock()
        repeat
            RunService.Heartbeat:Wait()
            if not canCast() then started = true end
        until os.clock() - tf >= (CFG.CastWait or 0.45)
    end
    aimUntil = 0
    -- Did it fire (its bar is cooling now)? Did it hit (the pile lost HP)?
    local lost = 0
    for e, hp in pairs(snap) do
        local now = e.hum.Parent and math.max(e.hum.Health, 0) or 0
        lost += math.max(hp - now, 0)
    end
    local hit = lost > 0.5
    local key = u.name .. " " .. k
    local tally = P.skillTally[key] or { cast = 0, fired = 0, hit = 0 }
    P.skillTally[key] = tally
    tally.cast += 1
    if hit then stats.castsHit += 1 tally.hit += 1 end
    local b = barReady(u.name, k)
    local tail = hit and string.format(", hit the pile (-%.0f HP)", lost) or ", MISSED the pile"
    if b == true and started then
        stats.castsTook += 1
        tally.fired += 1
        P.lastCast = key .. ": fired (a long move - its bar starts when it ends)" .. tail
    elseif b == false then
        stats.castsTook += 1
        tally.fired += 1
        P.lastCast = key .. ": fired" .. tail
    elseif b == true then
        stats.castsMissed += 1
        -- A sea event's fight: tried again in 3 s (it may only have been too early).
        c.deadUntil = os.clock() + (fast and 3 or 60)
        P.lastCast = key .. ": key sent, the skill did NOT fire - left " .. (fast and "3 s" or "1 min")
    else
        P.lastCast = key .. ": key sent (no bar to check)" .. tail
    end
    return true
end

local function attackTick()
    local used = usedWeapons()
    if #used == 0 then
        say((used :: any).race and "V4: no weapon to use" or "nothing switched on - Attack page")
        task.wait(0.3)
        return
    end
    local m1u, anySkill = nil, false
    for _, u in ipairs(used) do
        if u.cfg.M1 and not m1u then m1u = u end
        for _, k in ipairs(KEYS) do if u.cfg[k] then anySkill = true end end
    end
    -- Your M1 pick, else a sword first (P.m1Of, WEAPON ROTATION). A sword
    -- that swings M1 is never swapped out by the rotation (P.keepSword).
    local m1Of = (P :: any).m1Of
    if m1Of then m1u = m1Of(used) end
    -- RACE V4 (user, 2026-10-12): every weapon's M1 in turn, RaceM1Burst
    -- swings each (one whose M1 lands nowhere is passed over) - your M1 pick
    -- does not count while transformed; a fight that names its own M1 weapon
    -- (the volcano's golems) keeps it.
    local race = (used :: any).race and (P :: any).race or nil
    if race and not (pileCur and pileCur.m1Weapon and pileCur.m1Weapon()) then
        m1u = race.m1Turn(used, function(u) return m1Plan[u.name] == false and not m1Due(u.name) end)
    end
    -- A fight that swings no M1 at all (SEA EVENTS out of Kitsune form, user
    -- 2026-10-09) - whatever the Attack page, your M1 pick or the mastery say.
    if pileCur and pileCur.noM1 and pileCur.noM1() then m1u = nil end
    -- M1 IS M1 (user, 2026-11-26: "If we select M1, it's gonna do M1"). A
    -- weapon whose M1 lands nothing right
    -- now hands it on: to another weapon of this fight with M1 on, else to
    -- your fighting style - the M1 every character has. It used to be "no M1
    -- lands with Ice - let the skills carry it": Ice picked, its keys off =
    -- nothing at all. Kept as it was: V4's turn, a fight's own M1 weapon, and
    -- a mastery farm (another weapon's swing would share its kills).
    local function m1Lands(u)
        return not (m1Plan[u.name] == false and not m1Due(u.name))
    end
    local mastery = (CFG.MasteryWeapon or "") ~= "" and not (P :: any).fightWeapon()
    if not mastery and type(CFG.FightGoal) == "table" and (P :: any).fightWeapon() then
        local mn = (P :: any).modeNow
        local mode = mn and mn() or nil
        mastery = mode ~= nil and CFG.FightGoal[mode] == true
    end
    -- THE WHEEL IS SUPREME (user, 2026-11-28: the Soul Reaper fight swung the
    -- fighting style with a sword on the wheel): its weapon is never handed on.
    if m1u and not race and not mastery and not m1Lands(m1u)
        and not (pileCur and pileCur.m1Weapon and pileCur.m1Weapon())
        and not (P :: any).fightWeapon(nil, true) then
        local stand = nil
        for _, u in ipairs(used) do
            if u ~= m1u and u.cfg.M1 and m1Lands(u) then
                stand = u
                break
            end
        end
        if not stand then
            for _, t in ipairs(toolNames()) do
                if toolType(t) == "Melee" and t.Name ~= m1u.name then
                    local u = { name = t.Name, cfg = { use = true, M1 = true }, tool = t }
                    if m1Lands(u) then stand = u end
                    break
                end
            end
        end
        if stand then m1u = stand end
    end
    P.m1Now = m1u and m1u.name or nil
    if m1u and m1u.tool and toolType(m1u.tool) == "Sword" then P.keepSword = m1u.name end

    -- A held gun (THE GUN) heats while it fires and cools while it does
    -- not, at the same rate - so the time a skill takes costs it no shots
    -- at all. Skills whenever ready, the gun held in between. Past the heat
    -- the same: nothing to wait for.
    local between = CFG.M1Between or 0
    local gi = m1u and m1u.tool and (P :: any).gunInfo and (P :: any).gunInfo(m1u.tool)
    if gi and ((gi.gatling and CFG.GunHold) or CFG.GunFast) then between = 0 end
    -- A sea event: every skill the moment it is ready, M1 in the gaps.
    if pileCur and pileCur.allKeys then between = 0 end
    -- V4: every weapon's skill the moment it is ready, the M1s in the gaps.
    if race then between = 0 end
    -- The mastery farm: the same - its one weapon's every key the moment it
    -- is ready, its M1 in the gaps (a Lightning M1 is also what refills its orbs).
    if (CFG.MasteryWeapon or "") ~= "" and not (P :: any).fightWeapon() then between = 0 end

    if anySkill and (not m1u or m1Count >= between) then
        for _, u in ipairs(used) do
            for _, k in ipairs(KEYS) do
                if u.cfg[k] and skillReady(u.name, k) then
                    P.nextNote = u.name .. " " .. k
                    if castSkill(u, k) then
                        m1Count = 0
                        return
                    end
                end
            end
        end
        -- Every carried skill cooling: a rested sword / gun from your inventory.
        local rot = (P :: any).rotate
        if rot and rot(false) then return end
        if not m1u then
            P.nextNote = "every skill cooling"
            task.wait(0.1)
            return
        end
    end

    if m1u then
        if not equip(m1u.name) then
            if race then race.m1Skip() end
            task.wait(0.1)
            return
        end
        local way = m1Plan[m1u.name]
        if m1Due(m1u.name) then
            way = probeM1(m1u.name, m1u.tool)
            if way == nil then return end
        end
        if way then
            if CFG.HeightMode ~= "fixed" then setPose(way.pose) end
            P.nextNote = anySkill
                and string.format("%s M1  %d/%d before the next skill", m1u.name,
                    m1Count, CFG.M1Between or 0)
                or (m1u.name .. " M1")
            fireM1(way, m1u.tool)
            m1Count += 1
            if race then race.m1Swung() end
            task.wait(math.max(CFG.M1Every or 0.06, 0.03))
        else
            -- No way of landing this weapon's M1: let the skills carry it.
            m1Count = CFG.M1Between or 0
            P.nextNote = "no M1 lands with " .. m1u.name
            if race then race.m1Skip() end
            task.wait(0.1)
        end
    end
end

-- =========================================================
-- WHICH SETUP IS BETTER: MEASURED
-- =========================================================
-- Kills per minute of FIGHTING (flying and quest-taking left out, so a setup
-- is not punished for a long flight), and how long a pile takes to clear.
-- Change any attack switch or the M1 count and the old setup is filed under
-- "tried" with its numbers; a fresh count starts.
local meas  = nil
local tried = {}
P.tried = tried

local function setupKey()
    local bits, anyM1, anyKey, anyGun = {}, false, false, false
    for _, name in ipairs(CFG.WeaponOrder) do
        local w = CFG.Weapons[name]
        if w and w.use then
            local s = wSummary(name)
            if s ~= "off" then table.insert(bits, name .. " " .. s) end
            if w.M1 then anyM1 = true end
            for _, k in ipairs(KEYS) do if w[k] then anyKey = true end end
            if w.M1 and toolType(findTool(name)) == "Gun" then anyGun = true end
        end
    end
    -- The mastery farm is its own setup, and a gun's way of firing is part
    -- of one (held vs past the heat: kills per minute side by side).
    local mw = CFG.MasteryWeapon or ""
    -- FIGHT WITH: the one weapon is its own setup, MasteryWeapon out of it.
    local fwo = (P :: any).fightWeapon(nil, true)
    if fwo then mw = "" anyGun = toolType(findTool(fwo)) == "Gun" end
    if mw ~= "" then anyGun = toolType(findTool(mw)) == "Gun" end
    local gun = not anyGun and ""
        or CFG.GunFast and string.format(",  gun past the heat %.2f s", CFG.GunFastEvery or 0.08)
        or (CFG.GunHold and ",  gun held" or ",  gun clicked")
    if fwo then return "fight with: " .. fwo .. gun end
    if mw ~= "" then return "mastery: " .. mw .. gun end
    if #bits == 0 then return "nothing on" end
    local key = table.concat(bits, "  +  ")
    if anyM1 and anyKey then
        key = key .. string.format(",  %d M1 between, %s first", CFG.M1Between or 0,
            CFG.StartWith == "M1" and "M1" or "skills")
    end
    return key .. gun
end
P.setupKey = setupKey

local function newMeas()
    meas = { key = setupKey(), kills = 0, fight = 0, piles = 0, pileSecs = 0 }
end

local function rollMeas()
    if meas and meas.fight >= 5 then
        table.insert(tried, 1, {
            key  = meas.key,
            kpm  = meas.kills / (meas.fight / 60),
            avg  = (meas.piles > 0) and (meas.pileSecs / meas.piles) or nil,
            secs = meas.fight,
        })
        while #tried > 6 do table.remove(tried) end
    end
    newMeas()
end
newMeas()

function P.measure() return meas end

local function recordPile(secs)
    if meas then
        meas.piles += 1
        meas.pileSecs += secs
    end
end

-- =========================================================
-- THE GUN: HELD LIKE A PLAYER
-- =========================================================
-- How a gun fires, read in the game's own client (decompiled v4623:
-- CombatController, WeaponToolClient, HitscanSingleShot; 2026-10-07):
--   * A click is UserInputService.InputBegan MouseButton1 -> Attack(tool,
--     input). A Gatling gun (Dragonstorm) then fires every 0.08 s for as
--     long as THAT input has not ended - the button held.
--   * Heat: +1 a second while it fires, -1 a second while it does not; at
--     3 it locks for 1 s. Held for good = 3 s of fire, then ~1 s on, 1 s
--     off. A skill cast in the off half costs the gun nothing.
--   * EVERY shot reads the mouse (Mouse.Hit) and casts ONE ray: one enemy a
--     shot, never the whole pile. The old way - a 0.04 s tap, the camera
--     aimed only at the instant of the click - sent the first shot of each
--     3-shot burst at the pile and the other two where your cursor was.
-- So: the button held while the gun can fire and let go when its loop
-- ends, and the silent aim on ONE enemy for every shot - the one being shot
-- while it lives, then the weakest (a kill sooner, the next one sooner).
-- PAST THE HEAT (CFG.GunFast): the game's own shot function on this
-- script's clock - the game's validator advances with it, as it would.
-- THE MASTERY FARM (CFG.MasteryWeapon): that weapon alone; the farm stops at
-- CFG.MasteryStop. Only P.gun* / P.mastery* / P.inGameShot leave the block.
do
    local function build()
        local G: { [string]: any } = {
            down = nil, downAt = 0, holdUntil = 0, focusUntil = 0, bx = 0, by = 0,
            presses = 0, locks = 0, wasLocked = false, lastShot = 0, fast = 0,
            shots0 = nil, shotsAt = 0, rate = 0, loadTry = -100,
        }
        P.gun = G
        P.gunFocus = nil
        P.inGameShot = false
        P.gunNote = "no gun fired yet"
        P.masteryNote = "off"

        -- The game's own table of every weapon (ShootStyle, OverheatLimit,
        -- Cooldown, Range). Read once; false = it cannot be read.
        local wd = nil
        local function weaponData(name)
            if wd == nil then
                local ok, m = pcall(function() return require(RS.Modules.WeaponData) end)
                wd = (ok and type(m) == "table") and m or false
            end
            if not wd then return nil end
            local d = wd[name] or wd[(string.gsub(name, "%s", ""))]
            return type(d) == "table" and d or nil
        end

        -- nil = not a gun. gatling = fires while held. custom = a way of its
        -- own (Skull Guitar's TAP): the game's shot function is not its.
        -- projectile (PvP lead, 2026-10-13): the SERVER flies the shot at
        -- `speed` (Cannon 170, Bazooka 225); every other gun is a ray your
        -- own client casts at what you see (HitscanSingleShot / Burst / Shotgun).
        function P.gunInfo(tool)
            if not tool or toolType(tool) ~= "Gun" then return nil end
            local wn = tool:GetAttribute("WeaponName")
            local d = (type(wn) == "string" and weaponData(wn)) or weaponData(tool.Name)
            return {
                gatling = (d and d.ShootStyle == "Gatling") or tool.Name == "Dragonstorm",
                limit   = (d and tonumber(d.OverheatLimit)) or 3,
                range   = (d and tonumber(d.Range)) or 400,
                custom  = (d and d.ShootType == "Custom") or false,
                projectile = (d and d.ShootType == "Projectile") or false,
                speed   = d and tonumber(d.Speed) or nil,
                data    = d,      -- the game's own entry (PvP: a ray gun's spread)
            }
        end

        -- Pure (tools/gun_test.py). The enemy every shot goes at: the one
        -- being shot while it lives and is in reach, else the weakest in
        -- reach. Its root part, or nil.
        local function pickFocus(list, cur, from, range)
            local keep, best, bestHp = false, nil, math.huge
            for _, e in ipairs(list) do
                if e.model.Parent and e.hum.Health > 0 and from
                    and (e.root.Position - from).Magnitude <= range then
                    if e.root == cur then keep = true end
                    if e.hum.Health < bestHp then best, bestHp = e.root, e.hum.Health end
                end
            end
            if keep then return cur end
            return best
        end
        G.pickFocus = pickFocus

        -- Pure (tools/gun_test.py). What the button does now: "press",
        -- "keep", "release" or "wait". down = held by this script; shooting
        -- = the game's loop is firing (IsAutoShooting); locked = overheated or
        -- not enabled; heldFor = seconds since the press.
        local function holdStep(down, shooting, locked, heat, limit, heldFor)
            if down then
                -- Its loop ended (the heat, a skill, a stun): only a NEW press
                -- starts it again.
                if not shooting and heldFor > 0.35 then return "release" end
                return "keep"
            end
            if locked or heat >= limit - 0.05 then return "wait" end
            return "press"
        end
        G.holdStep = holdStep

        -- The aim on one enemy for `secs`: the silent aim and the hidden
        -- camera both read P.gunFocus. false = nobody to shoot.
        function P.gunAimFor(secs, range)
            local _, r = parts()
            local f = pickFocus(pile, P.gunFocus, r and r.Position, range or 400)
            P.gunFocus = f
            if not f then return false end
            local now = os.clock()
            G.focusUntil = now + secs
            aimUntil = math.max(aimUntil, now + secs)
            -- In before the first shot reads the mouse, not a frame later.
            local st = (P :: any).silentTick
            if st then pcall(st, true) end
            return true
        end

        function P.gunRelease()
            if not G.down then return end
            G.down = nil
            local x, y = G.bx, G.by
            pcall(function() VIM:SendMouseButtonEvent(x, y, 0, false, game, 0) end)
        end

        local function press(tool)
            if heldTool() ~= tool then return end
            local cam = workspace.CurrentCamera
            if not cam then return end
            -- The middle of the screen, as the click: a press on a panel's
            -- button is the button's, never the gun's.
            local vs = cam.ViewportSize
            G.bx, G.by = vs.X * 0.5, vs.Y * 0.5
            local x, y = G.bx, G.by
            pcall(function() VIM:SendMouseButtonEvent(x, y, 0, true, game, 0) end)
            G.down, G.downAt = tool, os.clock()
            G.presses += 1
        end

        -- Shots a second, off the game's own count (LocalTotalShots).
        local function countShots(tool, now)
            local n = tonumber(tool:GetAttribute("LocalTotalShots"))
            if not n then return end
            if G.shots0 == nil or now - G.shotsAt > 3 then
                G.shots0, G.shotsAt = n, now
            elseif now - G.shotsAt >= 1 then
                G.rate = (n - G.shots0) / (now - G.shotsAt)
                G.shots0, G.shotsAt = n, now
            end
        end

        local function focusText()
            local f = P.gunFocus
            local m = f and f.Parent
            local h = m and m:FindFirstChildOfClass("Humanoid")
            if not h then return "nobody" end
            return string.format("%s %.0f HP", m.Name, h.Health)
        end

        -- One M1 tick of a gun that fires while held: the button pressed when
        -- it can fire, kept while the game's loop fires, let go when it ends.
        function P.gunHoldTick(tool)
            local gi = P.gunInfo(tool)
            if not gi then return false end
            local now = os.clock()
            if not P.gunAimFor(0.45, gi.range) then
                P.gunRelease()
                P.gunNote = tool.Name .. ": nobody in reach"
                return false
            end
            G.holdUntil = now + 0.45
            if G.down and G.down ~= tool then P.gunRelease() end
            local heat = tonumber(tool:GetAttribute("LocalOverheat")) or 0
            local shooting = tool:GetAttribute("IsAutoShooting") == true
            local locked = (not tool.Enabled) or tool:GetAttribute("IsReloading_Client") == true
            if locked and not G.wasLocked then G.locks += 1 end
            G.wasLocked = locked
            local act = holdStep(G.down ~= nil, shooting, locked, heat, gi.limit, now - G.downAt)
            if act == "release" then
                P.gunRelease()
            elseif act == "press" then
                press(tool)
            end
            countShots(tool, now)
            P.gunNote = string.format("%s held  ·  %s  ·  %.1f shots/s  ·  heat %.1f of %g%s\nat %s  ·  pressed %d  ·  overheated %d",
                tool.Name, act, G.rate, heat, gi.limit, locked and "  LOCKED" or "",
                focusText(), G.presses, G.locks)
            return true
        end

        -- THE GAME'S OWN SHOT: the function CombatController.Attack calls for
        -- every shot - found among Attack's upvalues as the one whose own
        -- upvalues hold the mouse and the validator's numbers. Looked for
        -- again every 10 s while missing.
        local shotFn, shotAt = nil, -1e9
        P.gunShotWhy = "not looked for yet"
        function P.gunShotFn()
            if shotFn then return shotFn end
            if os.clock() - shotAt < 10 then return nil end
            shotAt = os.clock()
            local gu = (debug and (debug :: any).getupvalues) or getupvalues
            if type(gu) ~= "function" then
                P.gunShotWhy = "this executor has no getupvalues"
                return nil
            end
            local okC, cc = pcall(function() return require(RS.Controllers.CombatController) end)
            if not okC or type(cc) ~= "table" or type(cc.Attack) ~= "function" then
                P.gunShotWhy = "the game's CombatController cannot be read"
                return nil
            end
            local okU, ups = pcall(gu, cc.Attack)
            for _, f in pairs((okU and type(ups) == "table") and ups or {}) do
                if type(f) == "function" then
                    local okF, inner = pcall(gu, f)
                    if okF and type(inner) == "table" then
                        local hasMouse, nums = false, 0
                        for _, u in pairs(inner) do
                            if typeof(u) == "Instance" and u:IsA("PlayerMouse") then
                                hasMouse = true
                            elseif type(u) == "number" then
                                nums += 1
                            end
                        end
                        if hasMouse and nums >= 4 then
                            shotFn = f
                            break
                        end
                    end
                end
            end
            P.gunShotWhy = shotFn and "the game's own shot - found" or "the game's shot function not found"
            print("[NexusStella] gun: " .. P.gunShotWhy)
            return shotFn
        end

        -- One M1 tick past the heat: as many of the game's own shots as
        -- GunFastEvery allows since the last (4 at most), each at the enemy.
        local FAKE_CLICK = { UserInputType = Enum.UserInputType.MouseButton1 }
        function P.gunShotTick(tool)
            local f = P.gunShotFn()
            local gi = P.gunInfo(tool)
            if not (f and gi) then return false end
            if not P.gunAimFor(0.45, gi.range) then
                P.gunNote = tool.Name .. ": nobody in reach"
                return false
            end
            local now = os.clock()
            local every = math.max(tonumber(CFG.GunFastEvery) or 0.08, 0.01)
            local n = math.min(math.floor((now - G.lastShot) / every), 4)
            if n < 1 then return true end
            G.lastShot = now
            P.inGameShot = true
            for _ = 1, n do
                pcall(f, tool, FAKE_CLICK)
                G.fast += 1
            end
            P.inGameShot = false
            countShots(tool, now)
            P.gunNote = string.format("%s past the heat  ·  %.1f shots/s  ·  the server's heat %s\nat %s  ·  %d shots",
                tool.Name, G.rate, tostring(tool:GetAttribute("Overheat") or "-"), focusText(), G.fast)
            return true
        end

        -- Every frame: the button let go and the aim off once the fight stops
        -- calling (a death, a weapon swap, the pile done, the stop).
        function P.gunWatch()
            local now = os.clock()
            if G.down and (not P.running or not attacking or now > G.holdUntil
                or heldTool() ~= G.down) then
                P.gunRelease()
            end
            if P.gunFocus and now > G.focusUntil then P.gunFocus = nil end
        end

        -- ---------- the mastery farm ----------
        -- A weapon's mastery: its tool's Level, else your inventory's.
        function P.masteryOf(name)
            local t = findTool(name)
            local lv = t and t:FindFirstChild("Level")
            local v = lv and tonumber(lv.Value)
            if v then return v end
            local has = (P :: any).invHas
            if has then pcall(has, name) end
            local R = (P :: any).rot
            for _, it in ipairs(R and R.inv or {}) do
                if it.name == name then return it.mastery end
            end
            return nil
        end

        -- usedWeapons() asks first: the mastery weapon alone, {} while it is
        -- being loaded, nil = the farm is off.
        function P.masteryUsed()
            local name = CFG.MasteryWeapon
            if type(name) ~= "string" or name == "" then return nil end
            local tool = findTool(name)
            if not tool then return {} end
            local keys = CFG.AutoKeys or {}
            local w = wcfg(name)
            -- A key its mastery has not unlocked is never pressed (SEA EVENTS'
            -- unlocked, the rule V4 uses too): pressed, the game only says
            -- "Skill locked!" - and every fast cast waited on it for nothing.
            local se = (P :: any).seaev
            local function on(k)
                if keys[k] ~= true then return false end
                if se and se.unlocked then return se.unlocked(name, k) ~= false end
                return true
            end
            return { { name = name, tool = tool, cfg = {
                use = true, M1 = true, hold = w.hold, F = false,
                Z = on("Z"), X = on("X"), C = on("C"), V = on("V"),
            } } }
        end

        -- THE GAME'S OWN NUMBERS for the mastery weapon, printed once (user,
        -- 2026-10-24: "research how fast Lightning can attack"): its cooldown,
        -- cost and mastery per key from Remotes.GetFruitData - the table the
        -- game's own FruitSkillUtil asks for (a key's seconds = its number
        -- x 1.5, less your gear's cut) - and what its tool carries: which M1
        -- ways it has, which attributes (where a fruit keeps its orbs).
        local factsFor = {}
        function P.masteryFacts(name)
            if factsFor[name] then return end
            factsFor[name] = true
            local bits = {}
            local ok, all = pcall(function()
                return RS:WaitForChild("Remotes", 5):WaitForChild("GetFruitData", 5):InvokeServer()
            end)
            local d = ok and type(all) == "table" and all[name] or nil
            if type(d) == "table" then
                for _, part in ipairs({ "Cooldown", "Cost", "Lvl" }) do
                    local t = d[part]
                    if type(t) == "table" then
                        local kv = {}
                        for _, k in ipairs({ "TAP", "Z", "X", "C", "V", "F" }) do
                            if t[k] ~= nil then table.insert(kv, k .. " " .. tostring(t[k])) end
                        end
                        table.insert(bits, part .. " " .. table.concat(kv, ", "))
                    end
                end
            else
                table.insert(bits, "the game's numbers: " .. (ok and "none for it" or "not readable"))
            end
            local tool = findTool(name)
            if tool then
                local kids, attrs = {}, {}
                for _, c in ipairs(tool:GetChildren()) do table.insert(kids, c.Name .. " (" .. c.ClassName .. ")") end
                for k, v in pairs(tool:GetAttributes()) do table.insert(attrs, k .. "=" .. tostring(v)) end
                table.sort(attrs)
                table.insert(bits, "tool: " .. table.concat(kids, ", "))
                table.insert(bits, "tool attributes: " .. table.concat(attrs, ", "))
            end
            local ch = player.Character
            local base = string.lower(string.match(name, "^([^-]+)") or name)
            local mine = {}
            for k, v in pairs(ch and ch:GetAttributes() or {}) do
                local lk = string.lower(k)
                if string.find(lk, "orb", 1, true) or string.find(lk, "cooldown", 1, true)
                    or string.find(lk, base, 1, true) then
                    table.insert(mine, k .. "=" .. tostring(v))
                end
            end
            table.sort(mine)
            table.insert(bits, "your character: " .. (#mine > 0 and table.concat(mine, ", ") or "nothing of it"))
            print("[NexusStella] mastery " .. name .. " - " .. table.concat(bits, "  ·  "))
        end

        -- Once a second (the side loop): not carried = loaded from your
        -- inventory (every 10 s at most); its mastery read; the stop.
        function P.masteryTick()
            -- FIGHT WITH decides the weapon: the mastery farm is out of it.
            if (P :: any).fightWeapon(nil, true) then
                P.masteryNote = "off - FIGHT WITH decides the weapon in this mode"
                return
            end
            local name = CFG.MasteryWeapon
            if type(name) ~= "string" or name == "" then
                P.masteryNote = "off"
                return
            end
            local now = os.clock()
            if not findTool(name) then
                if now - G.loadTry > 10 then
                    G.loadTry = now
                    local has, load = (P :: any).invHas, (P :: any).loadItem
                    if has and load and has(name) then
                        P.masteryNote = name .. ": not carried - loading it from your inventory"
                        task.spawn(function() pcall(load, name) end)
                    else
                        P.masteryNote = name .. ": not carried, and not in your inventory"
                    end
                end
                return
            end
            task.spawn(function() pcall(P.masteryFacts, name) end)
            local m = P.masteryOf(name)
            local stopAt = tonumber(CFG.MasteryStop) or 0
            P.masteryNote = string.format("%s  mastery %s%s", name, m and tostring(m) or "not readable",
                (stopAt > 0) and ("  ·  stops at " .. stopAt) or "")
            if stopAt > 0 and m and m >= stopAt and P.running then
                local text = string.format("%s reached %d mastery - the farm stopped", name, m)
                P.masteryNote = text
                print("[NexusStella] " .. text)
                say(text)
                pcall(function()
                    game:GetService("StarterGui"):SetCore("SendNotification", {
                        Title = "Fast Farm", Text = text, Duration = 30,
                    })
                end)
                task.spawn(function() pcall(P.stop) end)
            end
        end
    end
    build()
end

-- =========================================================
-- HAKI, AND WHAT A DEATH TAKES WITH IT
-- =========================================================
-- Dying drops the tool, turns Enhancement (J) off and turns Observation (E)
-- off. In the Third Sea the swing does not land without Enhancement, so a
-- respawn without it walks back to the camp and dies again.
--
-- Enhancement can be CHECKED: the character carries a child named HasBuso
-- while it is on. So it is re-asserted whenever it is missing, capped at
-- three presses per life so a wrong marker name can never become a toggle
-- war.
-- OBSERVATION CAN BE READ AFTER ALL. While it is on, the game shows its dodge
-- counter, and that counter is an ImageLabel directly under
-- PlayerGui.ScreenGui -- the same check the public hubs use for their own
-- auto-Ken. Present = on, gone = off. E is a toggle, so it is pressed ONLY
-- when the counter is gone: a press can never turn an on Observation off.
-- It is looked at after every death and every KenEvery seconds (5 minutes).
--
-- The marker is trusted once it has been seen. Until then, a press that does
-- not make it appear is a miss; two misses in a row (two presses, so E is
-- left where it started) and the timed check stops pressing and says so on
-- the panel. A new life still gets its one press either way: a death always
-- turns Observation off, so that press is safe with or without a marker.
P.busoOK   = false
P.kenDone  = false
local kenChar     = nil    -- the life E has been checked for
local seenChar    = nil
local seenCharAt  = 0
local busoTries   = 0
local lastBusoAt  = 0
local kenNextAt   = 0      -- next timed look
local kenVerifyAt = nil    -- a press is waiting to be checked at this time
local kenSeen     = false  -- the marker has been seen: it is real
local kenMisses   = 0
local kenBlind    = false  -- marker never seen and two presses missed
P.kenNote = "not checked yet"

local function hasBuso()
    local char = player.Character
    return char ~= nil and char:FindFirstChild("HasBuso") ~= nil
end
P.hasBuso = hasBuso

-- true = on, false = off, nil = cannot tell (no ScreenGui to look in).
local function kenOn()
    local pg = player:FindFirstChildOfClass("PlayerGui")
    local sg = pg and pg:FindFirstChild("ScreenGui")
    if not sg then return nil end
    return sg:FindFirstChild("ImageLabel") ~= nil
end
P.kenOn = kenOn
P.kenNextIn = function() return math.max(0, kenNextAt - os.clock()) end

local function keepHaki()
    local char, root, hum = parts()
    if not char or not root or not hum then return end
    if char ~= seenChar then
        seenChar, seenCharAt = char, os.clock()
        busoTries = 0
    end
    if os.clock() - seenCharAt < 1.5 then return end   -- let the spawn settle

    if CFG.AutoBuso then
        if hasBuso() then
            P.busoOK = true
        else
            P.busoOK = false
            if busoTries < 3 and os.clock() - lastBusoAt > 2.5 then
                lastBusoAt = os.clock()
                busoTries += 1
                stats.hakiPresses += 1
                pressKey(Enum.KeyCode.J)
                say("enhancement off - pressing J")
            end
        end
    end

    if not CFG.AutoKen or CFG.RaidMode then return end   -- raids switch Observation off
    local now = os.clock()
    local on  = kenOn()
    if on then kenSeen, kenBlind, kenMisses = true, false, 0 end

    -- The last press: did the counter come up?
    if kenVerifyAt and now >= kenVerifyAt then
        kenVerifyAt = nil
        if on then
            P.kenNote = "ON - E worked, dodge counter showing"
        elseif on == false then
            -- Out of dodges puts Observation on a cooldown and E does nothing
            -- until it ends; or the marker is wrong. Look again soon.
            kenMisses += 1
            kenNextAt = now + 20
            if not kenSeen and kenMisses >= 2 then
                kenBlind = true
                P.kenNote = "E pressed twice, dodge counter never appeared - "
                    .. "timed check paused (a death still gets its one press)"
            else
                P.kenNote = "E pressed, counter not up yet - trying again in 20s"
            end
        end
    end
    if kenVerifyAt then return end

    local newLife = (kenChar ~= char)
    if not newLife and now < kenNextAt then return end

    -- A new life waits until the character has proved it takes input (the
    -- Enhancement press landed). A timed look on a settled life does not.
    if newLife then
        local ready
        if CFG.AutoBuso then
            ready = hasBuso()
        else
            ready = (now - seenCharAt) > 3
        end
        if not ready then return end
    end
    kenChar   = char
    kenNextAt = now + math.max(30, CFG.KenEvery or 300)
    P.kenDone = true

    if on then
        P.kenNote = "ON - checked, left alone"
        return
    end
    if on == false and kenBlind and not newLife then
        P.kenNote = "counter not showing, but the marker is unproven - not pressing"
        return
    end
    if on == nil and not newLife then
        P.kenNote = "cannot see PlayerGui.ScreenGui - timed check skipped"
        return
    end
    stats.hakiPresses += 1
    pressKey(Enum.KeyCode.E)
    say("observation off - pressing E")
    P.kenNote = "OFF - pressed E, checking"
    if on ~= nil then kenVerifyAt = now + 2.5 end
end

-- =========================================================
-- FACTORY: STAY AND SWING (user, 2026-11-27)
-- =========================================================
-- "The factory raid (Second Sea): you climb the factory, stand at its core
-- and swing. I need a mode: stay in one place, swing faster. Where I start
-- it, it keeps swinging; I move myself if I need to." So: never a move,
-- never a flight - your character is yours. Every FactoryEvery s the M1 of
-- the sword / fighting style in your hand (none in hand: the first sword
-- you carry, else your fighting style) lands on every enemy within
-- FactoryReach of you, the Core first (it is one: workspace.Enemies "Core").
-- The hit is the farm's remote hit, its three shapes in turn - the game's
-- own sender, the new, the old: the one that takes HP off is kept, one that
-- takes none for 2 s (4 s once it landed) hands on to the next. Buso kept
-- on. Like PvP it sits over your mode: the farm stops, off gives it back.
do
    local F = { on = false, epoch = 0, note = "off", swings = 0, variant = 1,
        judgeAt = nil, judgeHp = nil, landed = false }
    P.factory = F
    local VARIANTS = { "game", "new", "old" }

    -- every enemy within reach of you: the Core first, then the nearest
    function F.inReach(r)
        local out = {}
        local folder = workspace:FindFirstChild("Enemies")
        if not folder then return out end
        local reach = tonumber(CFG.FactoryReach) or 30
        for _, m in ipairs(folder:GetChildren()) do
            local hum = m:FindFirstChildOfClass("Humanoid")
            local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
            if hum and root and hum.Health > 0 then
                local d = (root.Position - r.Position).Magnitude
                if d <= reach then table.insert(out, { model = m, hum = hum, root = root, d = d }) end
            end
        end
        table.sort(out, function(a, b)
            local ca, cb = a.model.Name == "Core", b.model.Name == "Core"
            if ca ~= cb then return ca end
            return a.d < b.d
        end)
        return out
    end

    -- the sword / fighting style in your hand, else the first sword you
    -- carry, else your fighting style
    function F.weapon()
        -- THE WHEEL IS SUPREME: Factory's own pick on the Attack page first.
        local fw = P.fightWeapon and P.fightWeapon("factory", true)
        if fw then
            if equip(fw) then return heldTool() end
            return nil
        end
        local t = heldTool()
        local k = t and toolType(t)
        if k == "Sword" or k == "Melee" then return t end
        local pick
        for _, x in ipairs(toolNames()) do
            local kx = toolType(x)
            if kx == "Sword" then pick = x break end
            if kx == "Melee" and not pick then pick = x end
        end
        if pick and equip(pick.Name) then return heldTool() end
        return nil
    end

    function F.step()
        local _, r, hum = parts()
        if not r or not hum or hum.Health <= 0 then F.note = "waiting for your character" return end
        local list = F.inReach(r)
        if #list == 0 then
            F.judgeAt = nil
            F.note = string.format("nothing within %d studs - stand by the Core", math.floor(tonumber(CFG.FactoryReach) or 30))
            return
        end
        local tool = F.weapon()
        if not tool then F.note = "no sword or fighting style to swing" return end
        -- Does the hit in use take HP off? (another player's damage counts
        -- too - it only keeps a shape a little longer)
        local now, hp = os.clock(), 0
        for _, e in ipairs(list) do hp += e.hum.Health end
        if not F.judgeAt then
            F.judgeAt, F.judgeHp = now, hp
        elseif hp < F.judgeHp - 0.01 then
            if not F.landed then print("[NexusStella] factory: the " .. VARIANTS[F.variant] .. " hit lands") end
            F.landed, F.judgeAt, F.judgeHp = true, now, hp
        elseif hp > F.judgeHp then
            F.judgeHp = hp                       -- healed, or a new one in reach
        elseif now - F.judgeAt > (F.landed and 4 or 2) then
            F.landed = false
            F.variant = F.variant % #VARIANTS + 1
            F.judgeAt, F.judgeHp = now, hp
            print("[NexusStella] factory: no damage - the " .. VARIANTS[F.variant] .. " hit next")
        end
        -- the game's own sender missing here: the next shape at once
        if P.m1Remote(VARIANTS[F.variant], list) == false then
            F.variant = F.variant % #VARIANTS + 1
            F.judgeAt = nil
        end
        F.swings += 1
        F.note = string.format("%s  ·  %d in reach%s  ·  %s hit%s  ·  %d swings", tool.Name, #list,
            list[1].model.Name == "Core" and " (the Core)" or "", VARIANTS[F.variant],
            F.landed and ", landing" or "", F.swings)
    end

    local function loop(my)
        local hakiAt = 0
        while F.on and F.epoch == my and _G.BFF == P do
            pcall(F.step)
            if os.clock() - hakiAt > 1 then
                hakiAt = os.clock()
                pcall(keepHaki)
            end
            task.wait(math.max(tonumber(CFG.FactoryEvery) or 0.06, 0.03))
        end
    end

    function P.factorySet(on)
        on = on and true or false
        CFG.Factory = on
        if on == F.on then return end
        F.on = on
        F.epoch += 1
        if on then
            if P.running then P.stop() end
            if P.pvp and P.pvp.on then pcall(P.pvpSet, false) end
            F.swings, F.judgeAt, F.landed = 0, nil, false
            task.spawn(loop, F.epoch)
            say("Factory on - you stay, it swings; the farm is stopped")
            print("[NexusStella] factory: on - swinging at what is within " .. tostring(CFG.FactoryReach) .. " studs")
        else
            F.note = "off"
            say("Factory off")
            print("[NexusStella] factory: off")
        end
    end
end


-- =========================================================
-- WALK ON WATER
-- =========================================================
-- The sea in Blox Fruits is one slab, workspace.Map["WaterBase-Plane"], and it
-- is the FLOOR you stand on in the sea: it sits under the surface, so standing
-- on it means standing in water, which is what hurts a fruit user, and it is
-- why getting out means climbing an island edge from below. Make the slab
-- taller (Size.Y 80 -> 112) and its top comes up to the surface: you run ON
-- the water. No damage, and no edge to climb, because you never went down.
-- The public hubs all do exactly this, and one re-applies it every tenth of a
-- second, so the game evidently puts it back; it is kept here the same way.
-- It is your client's copy of the slab. Nobody else's sea changes.
-- ALWAYS ON, no switch: you never want water damage, so water is land.
local keepWater
do
    local WATER_Y = 112          -- raised: the top is at the surface (the game's is 80)
    P.waterNote = "not looked yet"
    P.waterSets = 0

    function keepWater()
        local map = workspace:FindFirstChild("Map")
        local wp = map and map:FindFirstChild("WaterBase-Plane")
        if not (wp and wp:IsA("BasePart")) then
            P.waterNote = "no WaterBase-Plane in workspace.Map here"
            return
        end
        if math.abs(wp.Size.Y - WATER_Y) > 0.5 then
            wp.Size = Vector3.new(wp.Size.X, WATER_Y, wp.Size.Z)
            P.waterSets += 1
        end
        P.waterNote = "solid - standing on the surface"
    end

    -- ---------------------------------------------------------
    -- THE DEEP SEA: SUBMERGED ISLAND
    -- ---------------------------------------------------------
    -- Submerged Island is not ON the sea, it is at the BOTTOM of it: about
    -- 1900-2200 studs below sea level, reached only by the submarine at Tiki
    -- Outpost, with a sea of its own round it. The slab raised above is the one
    -- at sea level, nowhere near there -- which is why water was land on every
    -- island from Port Town to the Sea of Treats and not on this one.
    --
    -- Nothing public says what that deep sea is made of, so all three things a
    -- Roblox sea can be are handled -- and ONLY down there (below DEEP_Y), so no
    -- other island is touched:
    --   * its own floor slab like the one at sea level (a part named WaterBase):
    --     raised the same way, 32 taller, so its top comes up 16;
    --   * terrain water: the surface is read from the voxels under you;
    --   * a see-through water part you sink into: its top.
    -- For the last two an invisible floor is kept at the surface, under your
    -- feet, following you every frame; if you are already under the surface you
    -- are lifted onto it. The panel says which one it found.
end

local parkFloor, deepTick
do
    local DEEP_Y = -1000
    local deepNote = "not down there"
    local deepSurf, deepSurfAt, deepLiftAt = nil, 0, 0
    local slabOrig = {}
    P.deepLifts = 0
    P.deepNote = function() return deepNote end

    local function deepExcl()
        local excl = {}
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl.Character then table.insert(excl, pl.Character) end
        end
        local enemies = workspace:FindFirstChild("Enemies")
        if enemies then table.insert(excl, enemies) end
        if waterFloor then table.insert(excl, waterFloor) end
        return excl
    end

    -- The highest terrain water in this column between yLo and yHi, or nil; and
    -- whether it reached the very top of the window (the surface is higher).
    local function terrainWaterTop(x, z, yLo, yHi)
        local region = Region3.new(Vector3.new(x - 2, yLo, z - 2),
            Vector3.new(x + 2, yHi, z + 2)):ExpandToGrid(4)
        local mats, occs = workspace.Terrain:ReadVoxels(region, 4)
        local sz = mats.Size
        local minY = region.CFrame.Position.Y - region.Size.Y / 2
        for iy = sz.Y, 1, -1 do
            for ix = 1, sz.X do
                for iz = 1, sz.Z do
                    if mats[ix][iy][iz] == Enum.Material.Water then
                        return minY + (iy - 1) * 4 + 4 * math.min(1, occs[ix][iy][iz] or 1),
                            iy == sz.Y
                    end
                end
            end
        end
        return nil
    end

    -- Water parts in this column: the top of the highest one you would sink into
    -- (not collidable, named water or made of water), and any floor slab named
    -- WaterBase.
    local function partWater(pos, yLo, yHi)
        local op = OverlapParams.new()
        op.FilterType = Enum.RaycastFilterType.Exclude
        op.FilterDescendantsInstances = deepExcl()
        op.RespectCanCollide = false
        local hits = workspace:GetPartBoundsInBox(CFrame.new(pos.X, (yLo + yHi) / 2, pos.Z),
            Vector3.new(4, yHi - yLo, 4), op)
        local top, slab = nil, nil
        for _, part in ipairs(hits) do
            local n = string.lower(part.Name)
            if string.find(n, "waterbase", 1, true) then
                slab = slab or part
            elseif not part.CanCollide and (string.find(n, "water", 1, true)
                or part.Material == Enum.Material.Water) then
                local t = part.Position.Y + part.Size.Y / 2
                if t <= yHi and (not top or t > top) then top = t end
            end
        end
        return top, slab
    end

    function parkFloor()
        if waterFloor and waterFloor.Parent then waterFloor.Parent = nil end
    end

    function deepTick()
        -- While the farm runs the body is held by the lock; a lift here
        -- would fight it. Manual play still gets the deep-sea floor.
        if P.running then parkFloor() return end
        local _, r, h = parts()
        if not r or not h then parkFloor() return end
        local pos, now = r.Position, os.clock()
        if pos.Y > DEEP_Y then
            parkFloor()
            deepSurf, deepNote = nil, "not down there"
            return
        end

        -- Read the surface ten times a second; follow it every frame.
        if now - deepSurfAt > 0.1 then
            deepSurfAt = now
            local yLo, yHi = pos.Y - 60, pos.Y + 12
            local okT, tw, capped = pcall(terrainWaterTop, pos.X, pos.Z, yLo, yHi)
            if not okT then tw, capped = nil, false end
            -- Deep under: the water fills the window to its top, so the surface
            -- is higher still. Look further up, 64 studs at a time. Still water
            -- 256 up is the ocean itself, not a sea to stand on: no floor.
            local climbs = 0
            while tw and capped and climbs < 4 do
                climbs += 1
                local ok2, t2, c2 = pcall(terrainWaterTop, pos.X, pos.Z, tw - 4, tw + 64)
                if not ok2 or not t2 then break end
                tw, capped = t2, c2
            end
            if tw and capped then tw = nil end
            local okP, pw, slab = pcall(partWater, pos, yLo, yHi)
            if not okP then pw, slab = nil, nil end
            if slab then
                local o = slabOrig[slab] or slab.Size.Y
                slabOrig[slab] = o
                if math.abs(slab.Size.Y - (o + 32)) > 0.5 then
                    slab.Size = Vector3.new(slab.Size.X, o + 32, slab.Size.Z)
                end
            end
            deepSurf = tw or pw
            if tw and pw then deepSurf = math.max(tw, pw) end
            if deepSurf then
                deepNote = string.format("%s at Y %.0f - standing on it",
                    tw and "terrain water" or ("water part"), deepSurf)
            elseif slab then
                deepNote = "deep floor slab '" .. slab.Name .. "' raised"
            else
                deepNote = "no water under you here"
            end
        end
        if not deepSurf then parkFloor() return end

        if not waterFloor then
            local f = Instance.new("Part")
            f.Name = "BFP_WaterFloor"
            f.Anchored, f.CanCollide, f.CanTouch = true, true, false
            f.Transparency = 1
            f.Size = Vector3.new(24, 1, 24)
            waterFloor = f
        end
        waterFloor.CFrame = CFrame.new(pos.X, deepSurf - 0.5, pos.Z)
        if waterFloor.Parent ~= workspace then waterFloor.Parent = workspace end

        -- Under the surface already: up onto it.
        local feet = pos.Y - (h.HipHeight + r.Size.Y / 2)
        if feet < deepSurf - 0.75 and deepSurf - feet < 300 and now - deepLiftAt > 0.4 then
            deepLiftAt = now
            r.CFrame = r.CFrame + Vector3.new(0, deepSurf - feet + 0.2, 0)
            local v = r.AssemblyLinearVelocity
            r.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, 0), v.Z)
            P.deepLifts += 1
        end
    end
end


-- =========================================================
