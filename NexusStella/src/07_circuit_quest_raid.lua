-- THE CIRCUIT: THE SPECIES ON THE TARGETS PAGE
-- =========================================================
-- Each species' camp is piled and killed, then the next one; alone on the
-- circuit, it waits for the respawn. Quests by your level replace the list.
-- =========================================================
-- QUESTS BY YOUR LEVEL (the switch on the Circuit page)
-- =========================================================
-- For leveling a new account (user, 2026-11-07). The old engine went on
-- 2026-09-28 (tag quest-engine-2026-09-28); what came back is smaller, because
-- it all comes from the game now, so every sea works and an update cannot
-- leave a table behind (the old table's Hydra rows had already moved):
--   RS.Quests                     quest id -> tiers { LevelReq, Task = { enemy = n } }
--   RS.GuideModule Data.NPCList   THIS sea's givers: their quest id, where they stand
-- StartQuest answers 0 yes, 1 error, 2 done already, or the level it needs.
-- Asking again while a quest runs resets its count, so a running one is never
-- asked.
--
-- 2026-11-25 (user: "it is not counting how much kill have to do ... not
-- taking the quest reliably every time"). The log showed it: a quest taken
-- every ~185 s whatever the kills (Bandit x5 for 197 s, Gorilla x8 three times
-- at one level, 177 kills to 3 quests) - the tracker at Main.Quest was never
-- read, so every quest ran "blind" for the full 180 s hold and was then asked
-- again, its count reset. Now:
--   * THE TRACKER: read as the 2026-09-28 engine read it - the shown label
--     with a have/need counter in a block that says Defeat - found once, kept.
--   * NO TRACKER: the quest's own count. Its species' kills are counted here
--     against the number it asks for; full, or Beli paid (an enemy pays no
--     Beli, a quest does) = done. The 180 s hold is only for no kill at all.
--   * ASKED FROM WHERE YOU STAND (user: "it can take the quest from anywhere
--     on that island"): near its giver, asked from here; far, flown to the
--     species' camp and asked from there; refused from afar, to the giver.
P.quest = { note = "off", done = 0 }
do
    local Q = P.quest
    local RETRY, HOLD, GRACE, SCAN = 60, 180, 4, 3
    local refused = {}                 -- "id/tier" -> when to try it again
    local reach = {}                   -- quest id -> how far an ask may come from
    local gone, lookAt = 0, 0          -- looks in a row with no tracker
    local active = nil                 -- the quest taken by this run
    local label, scanAt = nil, -100    -- the tracker's label, once found

    -- A fresh Start: everything refused is tried again.
    function Q.reset()
        table.clear(refused)
        table.clear(reach)
        gone, lookAt, active, label, scanAt = 0, 0, nil, nil, -100
        Q.note, Q.done = "", 0
    end

    local function gameData()
        local function mod(n)
            local f = RS:FindFirstChild(n)
            if not f then return nil end
            local ok, m = pcall(require, f)
            return (ok and type(m) == "table") and m or nil
        end
        local quests, guide = mod("Quests"), mod("GuideModule")
        local npcs = guide and type(guide.Data) == "table" and guide.Data.NPCList or nil
        return quests, type(npcs) == "table" and npcs or nil
    end

    local function beliNow()
        local ok, v = pcall(function() return player.Data.Beli.Value end)
        return ok and tonumber(v) or nil
    end

    -- The enemy a text names: the longest match, so Desert Bandit is not Bandit.
    local function enemyIn(quests, txt)
        local best
        for _, tiers in pairs(quests) do
            if type(tiers) == "table" then
                for _, t in ipairs(tiers) do
                    for enemy in pairs(type(t) == "table" and t.Task or {}) do
                        if type(enemy) == "string" and string.find(txt, enemy, 1, true)
                            and (not best or #enemy > #best) then
                            best = enemy
                        end
                    end
                end
            end
        end
        return best
    end

    -- THE TRACKER, read the way the engine of 2026-09-28 read it (the one that
    -- looped quest after quest): not by a path - the label with a live
    -- have/need counter whose block also says Defeat (or Eliminate / Kill).
    -- The quest BOARD has words but no counter; a name tag has no Defeat. The
    -- counter and the title may be two labels of one block, so the block's
    -- words are read together. Main.Quest is not trusted: the 2026-11-25 log
    -- shows every quest of build 2026-11-23.2 run blind on it.
    local function noTags(t) return (string.gsub(t, "<[^>]->", "")) end
    local function blockText(frame)
        local acc = {}
        for _, d in ipairs(frame:GetDescendants()) do
            if (d:IsA("TextLabel") or d:IsA("TextButton")) and type(d.Text) == "string" then
                table.insert(acc, noTags(d.Text))
            end
        end
        return table.concat(acc, " ")
    end
    -- On screen: every frame up to its ScreenGui shown, and not this panel.
    local function onScreen(l, pg)
        local x = l
        while x and x ~= pg do
            if x:IsA("LayerCollector") then
                return x:IsA("ScreenGui") and x.Enabled ~= false and x.Name ~= "BFFHUD"
            end
            if x:IsA("GuiObject") and not x.Visible then return false end
            x = x.Parent
        end
        return false
    end
    -- One label: -> "<its counter text> | <its block's words>", or nil.
    local function readLabel(l, pg)
        if not l or not l.Parent then return nil end
        local t = l.Text
        if type(t) ~= "string" or t == "" then return nil end
        t = noTags(t)
        if not string.find(t, "%d+%s*/%s*%d+") then return nil end
        if not onScreen(l, pg) then return nil end
        local blob = blockText(l.Parent)
        local low = string.lower(blob)
        if not (string.find(low, "defeat", 1, true) or string.find(low, "eliminate", 1, true)
            or string.find(low, "kill", 1, true)) then return nil end
        return t .. " | " .. blob
    end

    -- The running quest's words, or nil. The label found once is re-read (a
    -- text compare); the screen is walked again only when it has gone, at
    -- most every SCAN seconds unless `force`.
    local function tracker(_, force)
        local found
        pcall(function()
            local pg = player:FindFirstChildOfClass("PlayerGui")
            if not pg then return end
            if label and label:IsDescendantOf(pg) then
                found = readLabel(label, pg)
                if found then return end
            end
            if not force and os.clock() - scanAt < SCAN then return end
            scanAt = os.clock()
            for _, d in ipairs(pg:GetDescendants()) do
                if d:IsA("TextLabel") then
                    local w = readLabel(d, pg)
                    if w then
                        if label ~= d then
                            print("[NexusStella] quest: the tracker is read at " .. d:GetFullName())
                        end
                        label, found = d, w
                        return
                    end
                end
            end
        end)
        return found
    end

    local function count(txt)
        local have, need = string.match(txt, "(%d+)%s*/%s*(%d+)")
        return tonumber(have), tonumber(need)
    end

    -- The best quest your level allows among this sea's givers, the nearest
    -- giver on a tie. `species`: that enemy's quests alone (My list), bosses too;
    -- otherwise boss tiers are left out (one kill on a long respawn).
    local function pick(quests, npcs, level, from, species)
        local best
        for _, npc in pairs(npcs) do
            local tiers = npc.InternalQuestName and quests[npc.InternalQuestName]
            if type(tiers) == "table" and npc.Position then
                for tier, t in ipairs(tiers) do
                    local enemy, n = next(t.Task or {})
                    local lv = t.LevelReq or 0
                    local key = npc.InternalQuestName .. "/" .. tier
                    if enemy and lv <= level and os.clock() >= (refused[key] or 0)
                        and ((species and enemy == species) or (not species and n > 1)) then
                        local dist = from and (npc.Position - from).Magnitude or 0
                        if not best or lv > best.lv or (lv == best.lv and dist < best.dist) then
                            best = { id = npc.InternalQuestName, tier = tier, lv = lv, enemy = enemy,
                                need = n, pos = npc.Position, dist = dist, giver = npc.NPCName, key = key }
                        end
                    end
                end
            end
        end
        return best
    end

    local function noteRunning(enemy, have, need)
        Q.note = string.format("%s %s/%s  ·  %d done", enemy, tostring(have or "?"), tostring(need or "?"), Q.done)
    end

    -- The quest running now: its enemy, or nil.
    local function runningNow(quests)
        local txt = tracker(quests)
        -- Its enemy: the game's name in its words; else the one taken here (a
        -- quest of ours is never dropped for a name not matched).
        local enemy = txt and (enemyIn(quests, txt) or (active and active.enemy))
        if enemy then
            local have, need = count(txt)
            if active and active.enemy == enemy then active.blind = false end
            noteRunning(enemy, have, need or (active and active.need))
            return enemy
        end
        if active and active.blind and not Q.finished() then
            noteRunning(active.enemy, active.kills, active.need)
            return active.enemy
        end
        return nil
    end

    -- What to fight: the running quest, or the one to take. -> nil: nothing to
    -- go on (the circuit then falls back on the species for your level).
    function Q.want()
        local quests, npcs = gameData()
        if not quests then Q.note = "the game's quest data cannot be read" return nil end
        local enemy = runningNow(quests)
        if enemy then return { enemy = enemy, running = true } end
        if not npcs or next(npcs) == nil then Q.note = "no quest giver known in this sea" return nil end
        local level = playerLevel()
        if not level then Q.note = "your level cannot be read" return nil end
        local _, r = parts()
        local w = pick(quests, npcs, level, r and r.Position)
        if not w then Q.note = "no quest for level " .. level .. " here" end
        return w
    end

    -- MY LIST: -> (quest to take for `name`, or nil), (the running quest's
    -- enemy, or nil). A running quest of any species on the list is kept.
    function Q.forList(names, name)
        local quests, npcs = gameData()
        if not quests then return nil, nil end
        local enemy = runningNow(quests)
        if enemy and names[enemy] then return nil, enemy end
        if not npcs or next(npcs) == nil then return nil, enemy end
        local level = playerLevel()
        if not level then return nil, enemy end
        local _, r = parts()
        return pick(quests, npcs, level, r and r.Position, name), enemy
    end

    -- An answer that is the server's word on the quest itself (not on where
    -- it was asked from): yes, done already, or a level.
    local function final(ok, r)
        return ok and (r == 0 or r == 2 or (type(r) == "number" and r > 2))
    end

    local function ended(why)
        if active then
            print(string.format("[NexusStella] quest done: %s (%s, %d kills)", active.enemy, why, active.kills))
        end
        active, gone = nil, 0
        Q.done += 1
        return true
    end

    function Q.take(w)
        local cf = commF()
        if not cf then Q.note = "no CommF_ remote" return false end
        local myEpoch = epoch
        local quests = gameData()
        -- A tracker here: this very quest already running (a look that came
        -- too soon missed it) is kept - asking would reset its count. Any
        -- other (an elite's, a story's) is dropped.
        local shown = tracker(quests, true)
        if shown and quests and enemyIn(quests, shown) == w.enemy then
            local have, need = count(shown)
            active = active or { enemy = w.enemy, need = need or w.need, beli0 = beliNow(), kills = have or 0,
                at = os.clock(), last = os.clock(), blind = false }
            gone = 0
            noteRunning(w.enemy, have, need or w.need)
            return true
        end
        -- The last quest's tracker gone before finished() had its two looks
        -- (the circuit looked first): it paid out - counted done here, not
        -- lost under the next one.
        if active and not shown then ended("tracker gone") end
        if shown then
            pcall(function() cf:InvokeServer("AbandonQuest") end)
            task.wait(0.4)
        end
        setState("QUEST")
        -- One ask. Taken = the server's yes, or its tracker up for this enemy
        -- (the old engine's test - an odd answer is not a refusal then).
        local function ask()
            local ok, r = pcall(function() return cf:InvokeServer("StartQuest", w.id, w.tier) end)
            if not final(ok, r) then
                task.wait(0.45)
                local up = tracker(quests, true)
                if up and enemyIn(quests, up) == w.enemy then return true, 0 end
            end
            return ok, r
        end
        local function away()
            local _, r = parts()
            return r and (r.Position - w.pos).Magnitude or math.huge
        end
        local giver = tostring(w.giver)
        local limit = math.min(CFG.QuestAskFrom or 1500, reach[w.id] or math.huge)
        local ok, r, from
        -- 1. Not near: to the species' camp (the fight is there), if it is near
        -- the giver; else to the giver.
        if away() > limit then
            local row = rowOf(w.enemy)
            local camp = campOf(w.enemy, row and row[4] or nil)
            releasePile()
            if camp and (camp - w.pos).Magnitude <= limit then
                say(string.format("to the %s camp for the %s quest", w.enemy, giver))
                flyTo(camp + Vector3.new(0, CFG.HeightSafe or 20, 0))
            else
                say(string.format("to %s for the %s quest", giver, w.enemy))
                flyTo(w.pos + Vector3.new(0, 3, 0))
            end
            if stale(myEpoch) then return false end
        end
        -- 2. Asked from here.
        local far = away()
        say(string.format("asking %s for the %s quest from %d studs", giver, w.enemy, math.floor(far)))
        ok, r = ask()
        from = string.format("asked from %d studs", math.floor(far))
        -- 3. Refused from afar: to the giver, asked again; asks for this giver
        -- come from closer from now on.
        if not final(ok, r) and far > 40 then
            reach[w.id] = math.max(40, far * 0.75)
            releasePile()
            say(string.format("%s did not answer from %d studs - to him", giver, math.floor(far)))
            flyTo(w.pos + Vector3.new(0, 3, 0))
            if stale(myEpoch) then return false end
            ok, r = ask()
            from = "asked at the giver"
        end
        if ok and r == 0 then
            gone = 0
            active = { enemy = w.enemy, need = w.need, beli0 = beliNow(), kills = 0,
                at = os.clock(), last = os.clock(), blind = false }
            local seen
            for i = 1, 15 do
                seen = tracker(quests, i % 5 == 0)
                if seen then break end
                task.wait(0.2)
            end
            if not seen then
                -- Asking again would reset the count: counted here instead.
                active.blind = true
                noteRunning(w.enemy, 0, w.need)
                Q.note ..= "  (counted here)"
            else
                local have, need = count(seen)
                noteRunning(w.enemy, have or 0, need or w.need)
            end
            print(string.format("[NexusStella] quest: %s x%d from %s (%s %d, level %d, %s)%s", w.enemy, w.need,
                giver, w.id, w.tier, w.lv, from, seen and "" or " - no tracker, counted here"))
            return true
        end
        refused[w.key] = (r == 2) and math.huge or (os.clock() + RETRY)
        local why = (not ok and tostring(r)) or (r == 1 and "the server said error")
            or (r == 2 and "done already") or (type(r) == "number" and ("needs level " .. r))
            or ("answered " .. tostring(r))
        Q.note = string.format("%s %d refused: %s", w.id, w.tier, why)
        print("[NexusStella] quest: " .. Q.note)
        return false
    end

    -- A kill of the quest's species (the fight's own count).
    function Q.onKill(name)
        if not active or name ~= active.enemy then return end
        active.kills += 1
        active.last = os.clock()
        if active.kills >= (active.need or math.huge) and not active.fullAt then
            active.fullAt = os.clock()
        end
        if active.blind then
            noteRunning(active.enemy, active.kills, active.need)
            Q.note ..= "  (counted here)"
        end
    end

    -- Its tracker gone, on two looks in a row: a UI that blinks must not end a
    -- quest, because the next one asked would replace a running count. No
    -- tracker at all: Beli paid, its count full, or no kill for HOLD seconds.
    function Q.finished()
        local now = os.clock()
        if now - lookAt < 0.5 then return false end
        lookAt = now
        if active and active.blind then
            if tracker(gameData()) then active.blind = false gone = 0 return false end
            local b = beliNow()
            if b and active.beli0 and b > active.beli0 then return ended("Beli paid") end
            if active.fullAt and now - active.fullAt >= GRACE then return ended("count full") end
            if now - active.last >= HOLD then return ended("no kill for " .. HOLD .. " s") end
            return false
        end
        if tracker(gameData(), gone >= 1) then gone = 0 return false end
        gone += 1
        if gone < 2 then return false end
        return ended("tracker gone")
    end
end
-- (end of quests)

P.circuitNote = ""
local function circuit()
    -- One species: the quest's, wherever the level table files it.
    if CFG.Quests then
        local w = P.quest.want()
        if w then
            local row = rowOf(w.enemy)
            P.circuitSkipped, P.circuitNote = {}, ""
            return { { name = w.enemy, quest = w,
                spot = row and row[4] or (BOSS[w.enemy] and BOSS[w.enemy].spot) or nil } }
        end
    end
    local names = CFG.Targets
    if #names == 0 then
        local row = levelRow()
        names = row and { row[3] } or {}
    end
    local sea = mySea()
    local out, skipped = {}, {}
    for _, n in ipairs(names) do
        local row, lv = rowOf(n), levelOf(n)
        if lv and sea and seaOfLevel(lv) ~= sea then
            table.insert(skipped, n)
        else
            table.insert(out, { name = n, spot = row and row[4] or (BOSS[n] and BOSS[n].spot) or nil })
        end
    end
    P.circuitSkipped = skipped
    if #out == 0 then
        P.circuitNote = (#skipped > 0)
            and ("every picked species lives in another sea: " .. table.concat(skipped, ", "))
            or "pick species on Targets"
    else
        P.circuitNote = ""
    end
    return out
end
P.circuit = circuit

local function advance(list)
    circuitIdx = (#list > 0) and (circuitIdx % #list + 1) or 1
end

function P.toggleTarget(name)
    for i, n in ipairs(CFG.Targets) do
        if n == name then
            table.remove(CFG.Targets, i)
            if circuitIdx > math.max(#CFG.Targets, 1) then circuitIdx = 1 end
            say("off the circuit: " .. name)
            return false
        end
    end
    table.insert(CFG.Targets, name)
    say("on the circuit: " .. name)
    return true
end

function P.clearTargets()
    table.clear(CFG.Targets)
    circuitIdx = 1
    say("circuit cleared - the species for your level")
end

local function onKill(name)
    stats.kills += 1
    if meas then meas.kills += 1 end
    P.quest.onKill(name)
end

-- ---------------------------------------------------------
-- THE FIGHT AT ONE CAMP
-- ---------------------------------------------------------
-- Pile, lock, hit, count -- until the camp is empty, you are hurt, or thirty
-- seconds pass (then the next step looks again).
local function fight(cur, names)
    local myEpoch = epoch
    setState("FIGHT")
    pileCur, pileNames = cur, names
    local pileStart = nil
    local lastHaki = 0
    local sweepEnd = os.clock() + 30
    m1Count = (CFG.StartWith == "M1") and 0 or (CFG.M1Between or 0)

    while P.running and not stale(myEpoch) and os.clock() < sweepEnd do
        if healthPct() < (CFG.EscapeBelow or 0.35) then
            attacking = false
            return "hurt"
        end
        local now = os.clock()

        for m, hum in pairs(pileWatch) do
            local dead = hum.Health <= 0
            if dead or not m.Parent then
                if dead and not countedDead[m] then
                    countedDead[m] = now
                    onKill(cleanName(m))
                end
                pileWatch[m] = nil
                -- If the game re-uses this model for the next spawn, it starts
                -- fresh: its own spawn spot, and a new no-damage clock.
                homePos[m], pileJoin[m], lastDest[m] = nil, nil, nil
            end
        end

        if cur.quest and P.quest.finished() then
            if pileStart then recordPile(now - pileStart) end
            attacking = false
            return "done"
        end

        if now - pileScanAt > 0.1 then refreshPile() end

        if #pile == 0 then
            if pileStart then recordPile(now - pileStart) end
            attacking = false
            return "empty"
        end
        if not pileStart then
            pileStart = now
            stats.piles += 1
            say(string.format("%s - pile of %d", cur.name, #pile))
        end
        if now - lastHaki > 1 then
            lastHaki = now
            pcall(keepHaki)
        end

        -- THE HUNT: the elite hunt switched off, or another hunt picked:
        -- this fight ends now, not at the end of its 30 s.
        if cur.elite and not (CFG.Hunt and CFG.HuntKind == "elite") then
            attacking = false
            return "preempt"
        end
        -- A hunt's own reason to stop now (the Fire Flower hunt: a flower
        -- lies there, or this server has had its time).
        if cur.breakIf and cur.breakIf() then
            attacking = false
            return "break"
        end

        pileActive = true
        attacking  = true
        applyPose()
        attackTick()
        checkPutBack()
    end
    attacking = false
    return "sweep"
end

local function waitRespawn(cur, names)
    local myEpoch = epoch
    setState("WAIT")
    local t0 = os.clock()
    while P.running and not stale(myEpoch) and os.clock() - t0 < (CFG.RespawnMax or 45) do
        say(string.format("waiting for %s to respawn  %.0fs", cur.name, os.clock() - t0))
        if healthPct() < (CFG.EscapeBelow or 0.35) then return true end
        if #buildPile(cur, names) > 0 then return true end
        task.wait(0.1)
    end
    return false
end

-- ---------------------------------------------------------
-- ESCAPE
-- ---------------------------------------------------------
-- Straight up out of everyone's reach, the pile let go, and wait there for
-- the health to come back. The next step flies back down to the camp.
local function escape()
    stats.escapes += 1
    setState("ESCAPE")
    releasePile()
    releaseCamera()
    local _, r = parts()
    if not r then return end
    say(string.format("HP %.0f%% - up out of reach", healthPct() * 100))
    flyTo(r.Position + Vector3.new(0, 250, 0))
    local myEpoch, t0 = epoch, os.clock()
    while P.running and not stale(myEpoch) and os.clock() - t0 < 40 do
        local _, r2 = parts()
        if not r2 then break end
        if healthPct() >= (CFG.ReturnAt or 0.8) then break end
        say(string.format("recovering  HP %.0f%%", healthPct() * 100))
        task.wait(0.25)
    end
end

-- =========================================================
-- RAID MODE
-- =========================================================
-- A fruit raid: five islands, each a wave of enemies of every kind; clear one
-- and the next opens. The game shows it (the public raid scripts, 2025-07 and
-- 2026-08): a raid timer on screen -- PlayerGui.Main.TopHUDList.RaidTimer,
-- older builds Main.Timer -- and each island that has opened is a part in
-- workspace._WorldOrigin.Locations named "Island 1" .. "Island 5". So: the
-- newest island there is where the fight is; nobody left near it = wait over
-- it for the wave, or for the next island to open.
-- The user, 2026-10-10: the raid over (the game puts you back at the Castle
-- on the Sea), it flew off to the raid's islands - their markers stay. Now a
-- marker counts within RaidReach of you (any distance only while the timer
-- is up), and OUTSIDE A RAID nothing is fought and you stay put; with the
-- loop on, a chip and the button (Map["Boat Castle"].RaidSummon2) start the
-- next one. And the last island's last enemies "stuck, not killing": the
-- stuck watch relocates (RaidStuckSecs).
local raidStep, randomStep
do
    local function raidState()
        local pg   = player:FindFirstChild("PlayerGui")
        local main = pg and pg:FindFirstChild("Main")
        local hud  = main and main:FindFirstChild("TopHUDList")
        local t = (hud and hud:FindFirstChild("RaidTimer")) or (main and main:FindFirstChild("Timer"))
        local on = t ~= nil and t:IsA("GuiObject") and t.Visible
        local text
        if on then
            local l = t:IsA("TextLabel") and t or t:FindFirstChildWhichIsA("TextLabel", true)
            text = l and l.Text or nil
        end
        local wo  = workspace:FindFirstChild("_WorldOrigin")
        local loc = wo and wo:FindFirstChild("Locations")
        if loc then
            -- STALE ISLANDS (user, 2026-10-10): the newest within RaidReach
            -- of you; one only farther counts while the timer is up (a raid's
            -- islands left behind after it ended are not a raid).
            local _, r = parts()
            local reach = tonumber(CFG.RaidReach) or 2500
            local far, farN = nil, 0
            for i = 5, 1, -1 do
                local p = loc:FindFirstChild("Island " .. i)
                local pos = p and ((p:IsA("BasePart") and p.Position) or (p:IsA("Model") and p:GetPivot().Position))
                if pos then
                    if not r or (pos - r.Position).Magnitude <= reach then return on, pos, i, text end
                    if not far then far, farN = pos, i end
                end
            end
            if on and far then return on, far, farN, text end
        end
        return on, nil, 0, text
    end
    P.raidState = raidState

    -- The raid's life, the stuck watch and the loop: a function of their own
    -- (the main chunk is at Luau's register limit). Only P.raid leaves it.
    local function build()
        -- inside: in a raid now; done: raids over this session; n: the newest
        -- island this raid; prog: the stuck watch's last progress; streak:
        -- relocations since the last kill.
        local RD = { inside = false, done = 0, n = 0, overAt = nil, prog = nil, moves = 0, streak = 0,
            checkAt = 0, note = nil }
        -- The loop: tries since the last raid began, when it may try again, what it says.
        local RL = { nextAt = 0, tries = 0, note = "-", chips = 0, presses = 0, paid = nil }
        RD.loop = RL
        P.raid = RD

        -- ---------- THE STUCK FIGHT ----------
        -- Every live enemy within RaidStuckReach of `at`, skipped or not.
        local function wideList(at)
            local out = {}
            local reach = tonumber(CFG.RaidStuckReach) or 1500
            for _, e in ipairs(liveEnemies(nil)) do
                if (e.root.Position - at).Magnitude <= reach then table.insert(out, e) end
            end
            return out
        end
        -- Pure (tools/raidloop_test.py): where relocation k stands round
        -- `pos` - 1 straight over it, close; then round it, 120 deg apart.
        local function spotFor(pos, k)
            local i = (math.max(k, 1) - 1) % 4
            if i == 0 then return pos + Vector3.new(0, 8, 0) end
            local a = math.rad((i - 1) * 120)
            return pos + Vector3.new(math.cos(a) * 14, 5, math.sin(a) * 14)
        end
        -- Progress = a kill, HP off any of them, or how many changed (a wave
        -- came, one left). None for RaidStuckSecs while some are alive =
        -- RELOCATE: the nearest one is THE target (P.raidFocus, fought where
        -- it stands, buildRaidPile), every skip forgotten, a new spot
        -- (spotFor), the pile let go. true = it relocated now.
        local function watch(list, n)
            local now = os.clock()
            local hp = 0
            for _, e in ipairs(list) do hp += e.hum.Health end
            local p = RD.prog
            if not p or #list == 0 or #list ~= p.n or stats.kills ~= p.kills or hp < p.hp - 1 then
                if p and stats.kills ~= p.kills then RD.streak = 0 end
                RD.prog = { at = now, hp = hp, n = #list, kills = stats.kills }
                return false
            end
            if now - p.at < (tonumber(CFG.RaidStuckSecs) or 12) then return false end
            local _, r = parts()
            local from = r and r.Position or list[1].root.Position
            local best, bd = nil, math.huge
            for _, e in ipairs(list) do
                P.randomSkip[e.model] = nil
                local d = (e.root.Position - from).Magnitude
                if d < bd then best, bd = e, d end
            end
            RD.moves += 1
            RD.streak += 1
            P.raidFocus = best.model
            RD.note = string.format("stuck %ds on Island %d (%d left, no HP off) - relocating (%d): %s",
                math.floor(now - p.at), n, #list, RD.streak, best.name)
            print("[NexusStella] raid: " .. RD.note)
            RD.prog = { at = now, hp = hp, n = #list, kills = stats.kills }
            releasePile()
            return true
        end
        -- The raid's fight: the stuck watch runs inside it (a fight lasts up
        -- to 30 s), twice a second; the relocation's spot while it has a target.
        local RAID_CUR = { name = "raid", raid = true }
        function RAID_CUR.breakIf()
            local now = os.clock()
            if now - RD.checkAt < 0.5 then return false end
            RD.checkAt = now
            local _, r = parts()
            local at = P.raidAt or (r and r.Position)
            return at ~= nil and watch(wideList(at), RD.n)
        end
        function RAID_CUR.pose()
            local f = P.raidFocus
            local root = f and f.Parent and f:FindFirstChild("HumanoidRootPart")
            if not (root and RD.streak > 0) then return nil end
            return spotFor(root.Position, RD.streak)
        end

        -- ---------- THE LOOP: a chip, the button ----------
        -- By the Castle on the Sea's raid button (the Kaitun hub flies here
        -- when the button has not streamed in).
        local BUTTON3 = Vector3.new(-5036, 315, -3179)
        -- Map["Boat Castle"] (Third Sea) / Map.CircleIsland (Second Sea):
        -- RaidSummon2.Button.Main and its ClickDetector (every public hub).
        local function raidButton()
            local map = workspace:FindFirstChild("Map")
            local where = { "Boat Castle", "CircleIsland" }
            for i = 1, 2 do
                local m = map and map:FindFirstChild(where[i])
                local s = m and m:FindFirstChild("RaidSummon2")
                local b = s and s:FindFirstChild("Button")
                local main = b and b:FindFirstChild("Main")
                local cd = main and main:FindFirstChildWhichIsA("ClickDetector")
                if main and cd then return main, cd end
            end
            return nil, nil
        end
        -- Tools you carry (backpack + hand) that `test` says yes to.
        local function carried(test)
            local out = {}
            local holders = { player:FindFirstChild("Backpack"), player.Character }
            for i = 1, 2 do
                local h = holders[i]
                for _, t in ipairs(h and h:GetChildren() or {}) do
                    if t:IsA("Tool") and test(t) then table.insert(out, t) end
                end
            end
            return out
        end
        local function chipTool()
            return carried(function(t) return string.find(string.lower(t.Name), "microchip", 1, true) ~= nil end)[1]
        end
        local function physical() return carried(P.isPhysicalFruit) end
        -- A physical fruit's own name ("Rocket Fruit" -> "Rocket-Rocket").
        local function origOf(t)
            local o = t:GetAttribute("OriginalName")
            if type(o) == "string" and o ~= "" then return o end
            local base = string.match(t.Name, "^(.-) Fruit$")
            return base and (base .. "-" .. base) or t.Name
        end
        -- Prices: the game's list (GetFruits), read every 5 min; these when
        -- it gives nothing (the cheap ones only - the wiki).
        local PRICE_FALLBACK = {
            ["Rocket-Rocket"] = 5000, ["Spin-Spin"] = 7500, ["Blade-Blade"] = 30000, ["Spring-Spring"] = 60000,
            ["Bomb-Bomb"] = 80000, ["Smoke-Smoke"] = 100000, ["Spike-Spike"] = 180000, ["Flame-Flame"] = 250000,
            ["Ice-Ice"] = 350000, ["Sand-Sand"] = 420000, ["Dark-Dark"] = 500000,
        }
        local prices, pricesAt = nil, -1e9
        local function priceOf(orig)
            if os.clock() - pricesAt > 300 then
                pricesAt = os.clock()
                local cf = commF()
                local ok, res = pcall(function() return cf and cf:InvokeServer("GetFruits", false) end)
                if ok and type(res) == "table" then
                    prices = {}
                    for _, f in pairs(res) do
                        if type(f) == "table" and f.Name then prices[f.Name] = tonumber(f.Price) end
                    end
                end
            end
            return (prices and prices[orig]) or PRICE_FALLBACK[orig]
        end
        -- STORED FRUITS. The game's item list counts them under their
        -- "PhysicalFruit" ItemIds (ReplicatedStorage.Economy.ItemId.RawSource,
        -- client v4623); the module itself is read when it loads, these
        -- when it does not.
        local PHYS_IDS = {
            [1389] = "Quake-Quake", [1390] = "Rocket-Rocket", [1391] = "Magma-Magma", [1392] = "Ice-Ice",
            [1393] = "Buddha-Buddha", [1394] = "Flame-Flame", [1395] = "Dark-Dark", [1396] = "Rubber-Rubber",
            [1397] = "Bomb-Bomb", [1398] = "Spike-Spike", [1399] = "Blade-Blade", [1400] = "Smoke-Smoke",
            [1401] = "Phoenix-Phoenix", [1402] = "Spring-Spring", [1403] = "Spider-Spider", [1404] = "Sand-Sand",
            [1405] = "Gravity-Gravity", [1406] = "Pain-Pain", [1407] = "Light-Light", [1408] = "Love-Love",
            [1409] = "Control-Control", [1410] = "Venom-Venom", [1411] = "Spin-Spin", [1412] = "Ghost-Ghost",
            [1413] = "Shadow-Shadow", [1414] = "Portal-Portal", [1415] = "Spirit-Spirit", [1416] = "Blizzard-Blizzard",
            [1417] = "Dough-Dough", [1418] = "Mammoth-Mammoth", [1419] = "Sound-Sound", [1420] = "T-Rex-T-Rex",
            [1421] = "Diamond-Diamond", [1422] = "Gas-Gas", [1423] = "Kitsune-Kitsune", [1424] = "Yeti-Yeti",
            [1425] = "Eagle-Eagle", [1426] = "Creation-Creation", [1427] = "Lightning-Lightning",
            [1428] = "Celestial-Celestial", [1429] = "Oni-Oni", [1430] = "Tiger-Tiger", [1431] = "Meme-Meme",
            [1447] = "Dragon-Dragon",
        }
        local physMap = nil
        local function physIds()
            if physMap then return physMap end
            physMap = {}
            for id, n in pairs(PHYS_IDS) do physMap[id] = n end
            pcall(function()
                local src = require((RS :: any).Economy.ItemId.RawSource)
                for _, row in pairs(src) do
                    local id = type(row) == "table" and row.Id
                    if type(id) == "table" and id.Type == "PhysicalFruit" and tonumber(id.ItemId)
                        and type(id.StorageKey) == "string" then
                        physMap[tonumber(id.ItemId)] = id.StorageKey
                    end
                end
            end)
            return physMap
        end
        -- { [name] = count } of your stored fruits and where it was read;
        -- nil + why. getInventoryFruits (the hubs), the game's item list,
        -- getInventory (legacy) - the first that names any.
        local function storedFruits()
            local cf = commF()
            local ok, res = pcall(function() return cf and cf:InvokeServer("getInventoryFruits") end)
            if ok and type(res) == "table" then
                local out, any = {}, false
                for _, f in pairs(res) do
                    if type(f) == "table" and type(f.Name) == "string" then
                        out[f.Name] = (out[f.Name] or 0) + (tonumber(f.Count) or 1)
                        any = true
                    end
                end
                if any then return out, "getInventoryFruits" end
            end
            local rf = netRemote("RF", "GetAllItemValues")
            local ok2, list = pcall(function() return rf and rf:InvokeServer() end)
            if ok2 and type(list) == "table" then
                local ids, out, any = physIds(), {}, false
                for _, it in pairs(list) do
                    if type(it) == "table" and it.Key == "Quantity" then
                        local n, q = ids[tonumber(it.ItemId) or -1], tonumber(it.Value) or 0
                        if n and q > 0 then
                            out[n] = (out[n] or 0) + q
                            any = true
                        end
                    end
                end
                if any then return out, "the game's item list" end
            end
            local ok3, inv = pcall(function() return cf and cf:InvokeServer("getInventory") end)
            if ok3 and type(inv) == "table" then
                local out, any = {}, false
                for _, it in pairs(inv) do
                    if type(it) == "table" and it.Type == "Blox Fruit" and type(it.Name) == "string" then
                        out[it.Name] = (out[it.Name] or 0) + (tonumber(it.Count) or 1)
                        any = true
                    end
                end
                if any then return out, "getInventory" end
            end
            return nil, "no stored fruit read"
        end
        P.storedFruits = storedFruits
        -- Pure (tools/raidloop_test.py): the cheapest of `stored` at most
        -- `cap` (priceFn(name) -> Beli or nil; unpriced = never). -> name, price.
        local function cheapest(stored, cap, priceFn)
            local best, bp = nil, math.huge
            for name, count in pairs(stored) do
                local pr = (count or 0) > 0 and priceFn(name) or nil
                if pr and pr <= cap and (pr < bp or (pr == bp and name < best)) then best, bp = name, pr end
            end
            return best, best and bp or nil
        end

        -- A chip from the Mysterious Scientist (RaidsNpc "Select" <theme>:
        -- 1 = given, 0 = under level 1100, a string = why not - the game's
        -- dialogue). He takes a PHYSICAL fruit (or $100,000 every 2 h): one
        -- you carry worth more than the cap could be the one he takes - none
        -- traded then. -> true, or false + why.
        local function buyChip(myEpoch)
            local theme = tostring(CFG.RaidChip or "Flame")
            local cap = tonumber(CFG.RaidFruitMax) or 200000
            local spend = nil
            for _, t in ipairs(physical()) do
                local o = origOf(t)
                local pr = priceOf(o)
                if not pr or pr > cap then
                    return false, string.format("%s is in your backpack (%s) - the scientist could take it; store it first",
                        t.Name, pr and ("$" .. tostring(pr)) or "price unknown")
                end
                spend = spend or o
            end
            if not spend then
                local st, src = storedFruits()
                local pick, pr = nil, nil
                if st then pick, pr = cheapest(st, cap, priceOf) end
                if pick then
                    local before = #physical()
                    local cf = commF()
                    pcall(function() return cf and cf:InvokeServer("LoadFruit", pick) end)
                    local t0 = os.clock()
                    while #physical() <= before and os.clock() - t0 < 3 and not stale(myEpoch) do task.wait(0.1) end
                    if #physical() <= before then
                        return false, "LoadFruit " .. pick .. " put nothing in your backpack (" .. tostring(src) .. ")"
                    end
                    spend = pick .. " ($" .. tostring(pr) .. ", from " .. tostring(src) .. ")"
                else
                    spend = "no fruit (none stored at most $" .. tostring(cap) .. ": " .. tostring(src)
                        .. ") - his $100,000 way"
                end
            end
            local cf = commF()
            local ok, res = pcall(function() return cf and cf:InvokeServer("RaidsNpc", "Select", theme) end)
            local t0 = os.clock()
            while not chipTool() and os.clock() - t0 < 3 and not stale(myEpoch) do task.wait(0.1) end
            if chipTool() or (ok and res == 1) then
                RL.chips += 1
                RL.paid = spend
                print(string.format("[NexusStella] raid loop: a %s chip - paid with %s", theme, spend))
                return true
            end
            if ok and res == 0 then
                CFG.RaidLoop = false
                return false, "raids need level 1100 - the raid loop is off"
            end
            return false, string.format("no %s chip - the scientist said %s (offered %s)", theme,
                ok and tostring(res) or ("an error: " .. tostring(res)), spend)
        end

        -- The raid button: flown to, clicked; the raid's start awaited
        -- (the timer, or Island 1 in reach). -> true, or false + why.
        local function pressButton(myEpoch)
            local main, cd = raidButton()
            if not main then
                if mySea() ~= 3 then return false, "the raid button is not loaded here" end
                setState("FLY")
                say("raid loop: to the raid button (Castle on the Sea)")
                flyTo(BUTTON3)
                if stale(myEpoch) then return false, "stopped" end
                task.wait(1)
                main, cd = raidButton()
                if not main then return false, "the raid button did not load at the Castle on the Sea" end
            end
            local _, r = parts()
            if r and (r.Position - main.Position).Magnitude > 12 then
                setState("FLY")
                flyTo(main.Position + Vector3.new(0, 4, 0))
                if stale(myEpoch) then return false, "stopped" end
            end
            if not fireclickdetector then
                return false, "this executor has no fireclickdetector - press the raid button yourself"
            end
            pcall(fireclickdetector, cd)
            RL.presses += 1
            local t0 = os.clock()
            while os.clock() - t0 < 20 and not stale(myEpoch) do
                local on, pos = raidState()
                if on or pos then return true end
                say(string.format("raid loop: button pressed - the raid starting  %.0fs", os.clock() - t0))
                task.wait(0.25)
            end
            return false, "the button was pressed - no raid in 20 s"
        end

        local function loopFail(why, secs)
            RL.note, RL.nextAt = why, os.clock() + secs
            print(string.format("[NexusStella] raid loop: %s - staying here, again in %d s", why, secs))
        end
        -- OUTSIDE A RAID with the loop on: a chip if you have none, then the
        -- button. Anything that fails = you stay where you are.
        local function loopStep(myEpoch)
            local now = os.clock()
            if RD.overAt and now - RD.overAt < 5 then
                P.raidNote = "raid over - staying here a moment"
                return
            end
            if now < RL.nextAt then
                P.raidNote = string.format("%s - staying here, again in %ds", RL.note, math.ceil(RL.nextAt - now))
                return
            end
            if mySea() == 1 then
                loopFail("raids are Second / Third Sea", 60)
                return
            end
            if not chipTool() then
                P.raidNote = "raid loop: a " .. tostring(CFG.RaidChip) .. " chip from the Mysterious Scientist"
                say(P.raidNote)
                setState("CHIP")
                local ok, why = buyChip(myEpoch)
                if stale(myEpoch) then return end
                if not ok then
                    loopFail(why, 60)
                    return
                end
            end
            P.raidNote = "raid loop: the raid button"
            say(P.raidNote)
            local ok, why = pressButton(myEpoch)
            if stale(myEpoch) then return end
            if ok then
                RL.note, RL.tries = "raid started", 0
                print("[NexusStella] raid loop: the raid started")
                return
            end
            RL.tries += 1
            loopFail(why, RL.tries >= 3 and 120 or 10)
        end

        function raidStep()
            local myEpoch = epoch
            local on, islandPos, n, text = raidState()
            P.raidAt = islandPos
            local now = os.clock()
            local inRaid = islandPos ~= nil or on
            if inRaid then
                if not RD.inside then
                    RD.inside, RD.n, RD.prog, RD.streak = true, 0, nil, 0
                    print("[NexusStella] raid: in a raid")
                end
                if n > RD.n then
                    RD.n, RD.prog = n, nil
                    print(string.format("[NexusStella] raid: Island %d", n))
                end
                RL.tries = 0
            elseif RD.inside then
                RD.inside, RD.overAt = false, now
                RD.done += 1
                P.raidFocus, RD.streak = nil, 0
                print(string.format("[NexusStella] raid: over (Island %d) - %d this session; staying here%s", RD.n, RD.done,
                    CFG.RaidLoop and ", then the next chip" or ""))
            end
            if not inRaid then
                -- OUTSIDE A RAID (user, 2026-10-10): nothing fought, never
                -- anywhere else - you stay where the game put you (the Castle
                -- on the Sea after a raid). The loop's own steps excepted.
                if pileCur then releasePile() end
                if CFG.RaidLoop then
                    loopStep(myEpoch)
                else
                    P.raidNote = "not in a raid - staying here (the raid loop is off)"
                end
                say(P.raidNote)
                setState("WAIT")
                task.wait(0.25)
                return
            end
            local list = buildRaidPile()
            P.raidNote = string.format("in a raid  ·  Island %d%s  ·  %d enemies here", n,
                text and ("  ·  " .. text) or "", #list)
            -- The damage check at work: fought where it stands (it took no damage
            -- when pulled), and how many could not be hurt at all.
            if P.pileInPlace then P.raidNote = P.raidNote .. "  ·  one fought where it stands" end
            if P.randomCant > 0 then P.raidNote = P.raidNote .. "  ·  could not hurt " .. P.randomCant end
            if RD.streak > 0 and P.raidFocus then
                P.raidNote = P.raidNote .. string.format("  ·  RELOCATED %d", RD.streak)
            end
            local _, r = parts()
            local at = islandPos or (r and r.Position)
            if at and watch(wideList(at), n) then return end
            if #list > 0 then
                activeName = "raid"
                fight(RAID_CUR, nil)
                return
            end
            -- Nobody here: over the newest island, and wait for its wave.
            if islandPos and r then
                local over = islandPos + Vector3.new(0, 45, 0)
                if (r.Position - over).Magnitude > 60 then
                    releasePile()
                    setState("FLY")
                    say("raid: to Island " .. n)
                    flyTo(over, { portal = false })
                end
            end
            setState("WAIT")
            say(islandPos and ("raid: Island " .. n .. " - waiting for enemies") or "raid: waiting for enemies")
            task.wait(0.25)
        end

        -- For the tests.
        RD._t = { spotFor = spotFor, cheapest = cheapest, origOf = origOf, watch = watch, wideList = wideList,
            storedFruits = storedFruits, buyChip = buyChip, pressButton = pressButton, RAID_CUR = RAID_CUR }
    end
    build()

    -- =========================================================
    -- RANDOM MODE
    -- =========================================================
    -- Castle on the Sea pirate raid (Third Sea, every ~1 h 15): the game tags its
    -- mobs "BasicMob", and a raid pirate is one that appears within 750 studs of
    -- (-5556, 314, -2988) -- the redz hub's own definition (2025-10); the 2026-09
    -- hub teleports to (-5128, 314, -2957) when farther than 1000. There, the
    -- area is that circle, however far the pirates spread over the yard. Anywhere
    -- else: RandomRadius round you.
    local CASTLE_RAID = Vector3.new(-5556, 314, -2988)
    P.castleRaidAt = CASTLE_RAID     -- the news's castle raid (R4 F1) reads the same circle
    function randomStep()
        local _, r = parts()
        if not r then return end
        local sea = mySea()
        local atCastle = (sea == 3 or sea == nil) and (r.Position - CASTLE_RAID).Magnitude <= 1500
        P.randomAt = atCastle and CASTLE_RAID or nil
        local list, _, inPlace = buildRandomPile()
        P.randomNote = string.format("%s  ·  %d to fight%s%s",
            atCastle and "Castle on the Sea raid area" or ("everything within " .. math.floor(CFG.RandomRadius or 750) .. " studs of you"),
            #list, inPlace and "  ·  one fought where it stands" or "",
            P.randomCant > 0 and ("  ·  could not hurt " .. P.randomCant) or "")
        if #list > 0 then
            activeName = "random"
            fight({ name = "random", random = true }, nil)
            return
        end
        -- Nobody: at the castle, over the raid area for the next wave.
        if atCastle then
            local over = CASTLE_RAID + Vector3.new(0, math.max(CFG.HeightSafe or 20, 30), 0)
            if (r.Position - over).Magnitude > 80 then
                releasePile()
                setState("FLY")
                say("random: to the castle's raid area")
                flyTo(over)
            end
        end
        setState("WAIT")
        say(atCastle and "random: waiting for the pirates" or "random mode: no enemy near you")
        task.wait(0.25)
    end
end

-- =========================================================
