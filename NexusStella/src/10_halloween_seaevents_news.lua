-- HALLOWEEN HUNT
-- =========================================================
-- THE HELLFIRE HALLOWEEN EVENT (HuntKind "halloween", every sea; user,
-- 2026-10-31: "break the pumpkins, sometimes an NPC comes up and you have to
-- kill it - both count"). Live 2026-10-31 14:00 UTC .. 11-15 (the guides).
-- Spooky Tokens (last year: Candy Corn) from three things:
--   THE PUMPKINS (Jack-o'-lanterns) on every island, smashed with a
--     fighting style; some come alive and fight. (A guide's "dangerous Gray
--     Pumpkin": none in the game - 195 seen, all orange - so no skip for it.)
--   THE DOORS at the Harvest Moon (XX:00, 10 min, all seas): knock, a treat
--     (tokens) or a trick (enemies / a minigame). A hellfire door opens a
--     portal to the Hell Rider (tokens + a Special Spooky Concoction).
--   WHAT JUMPS OUT of either: enemies carrying attribute LocalEnemy = your
--     name (the game's client hides everyone else's).
-- READ IN THE GAME'S OWN CLIENT (decompiled v4623 - last year's door code,
-- which the 2026 event brings back; HalloweenLocal + SharedTreatEvents):
--   doors   workspace.Map descendants named "HalloweenDoor", Proximity
--           .ProximityPrompt; attrs CooldownUntil (server time), DoorOpen.
--           The prompt's Triggered -> 1.2 s -> Remotes.HalloweenFunction
--           :InvokeServer(door). Remotes.HalloweenEvent tells DoorOpened
--           (door, who, { Event, Scene }), EventFinished(door), and
--           PromptEventTeleport / PromptEventReturn (the game's free ride to
--           the doors and back = FireServer "AcceptEventTeleport" /
--           "AcceptTeleportReturn"). A treat = FireServer("AcceptReward") -
--           the game's client sends it itself. workspace attr
--           HalloweenEventActive = the moon is up.
--   smash   CombatUtil.RunHitDetection: a melee M1's box touching a part
--           tagged "M1HitRegistry" -> Net "RE/RegisterHit":FireServer(part).
--   pumpkins  READ IN THE USER'S PROBE (2026-10-31, build .3): workspace
--           .PumpkinHunt = every one in the server, Model "Pumpkin", attr
--           PumpkinState "Idle", small MeshParts tagged M1HitRegistry. The
--           Map's big pumpkins are decorations (build .3 went for those: its
--           Gray test read every real one's invisible grey RootPart).
-- NOT READ YET: what a smash does (the state it goes to, how many hits) - the
-- way that breaks one (the remote hit, a real click facing it, its prompt or
-- click detector) is FOUND BY TRYING and kept. "Record what I smash" writes
-- down what the game does while the user smashes by hand
-- (workspace/bff_halloween_watch.txt); the probe and the event's scripts'
-- bytecode go to workspace/bff_halloween_probe.txt / bff_halloween_dump/.
do
    local function build()
        local M: { [string]: any } = {
            note = "off", why = nil, way = nil,
            tally = { pumpkins = 0, kills = 0, doors = 0, treats = 0, tricks = 0, bosses = 0, tokens0 = nil },
            kinds = {},                                              -- kind -> { tries, broke }
            skip = setmetatable({}, { __mode = "k" }),               -- pumpkin root -> until when
            doorSkip = setmetatable({}, { __mode = "k" }),
            tagged = {},                                             -- kinds ever seen tagged
            door = nil, domain = nil, tour = nil, tpTried = {},
            probed = false, dumped = 0, have = nil,
        }
        P.halloween = M
        local SAVE = "NexusStella/halloween.json"
        local DUMP = "NexusStella/halloween_dump"
        local SWING = 0.2            -- s between smashes (the game's own combo is ~0.3)
        local PER_WAY = 15           -- smashes a way gets on one pumpkin before the next way
        local DOOR_MAX = 45          -- s a door's event is waited for (a minigame never ends by itself)

        -- ---------- pure (tools/halloween_test.py) ----------
        -- A pumpkin's name: "Pumpkin", "pumpkin3", "Jack O Lantern", "JackOLantern".
        -- Not a plain "Lantern" (ships, the Kitsune shrine).
        local function pumpkinName(n)
            if type(n) ~= "string" then return false end
            if string.find(n, "umpkin", 1, true) or string.find(n, "UMPKIN", 1, true) then return true end
            local low = string.lower(n)
            return string.find(low, "jack", 1, true) ~= nil and string.find(low, "lantern", 1, true) ~= nil
        end

        -- The door to knock: nearest of the ones open to a knock now.
        -- d = { pos, open, cool (server time), enabled, skipUntil }.
        local function pickDoor(list, from, now, serverNow)
            local best, bd = nil, math.huge
            for _, d in ipairs(list) do
                if not d.open and (d.cool or 0) <= serverNow and d.enabled ~= false
                    and (d.skipUntil or 0) <= now then
                    local dist = (d.pos - from).Magnitude
                    if dist < bd then best, bd = d, dist end
                end
            end
            return best
        end

        -- Seconds until the soonest door cools down (nil = none cooling).
        local function soonestCool(list, serverNow)
            local s = nil
            for _, d in ipairs(list) do
                if not d.open and (d.cool or 0) > serverNow then
                    local w = d.cool - serverNow
                    if not s or w < s then s = w end
                end
            end
            return s
        end

        -- A pumpkin there to smash: PumpkinState "Idle" (no state at all = the
        -- same, should a server not set one).
        local function idle(st)
            return st == nil or st == "Idle"
        end

        -- THE SEED PUMPKIN (user, 2026-10-31: "the cursed pumpkin seed is not from
        -- the ordinary jack-o'-lantern - it is a pile of three pumpkins together,
        -- Floating Turtle or the Castle on the Sea"; the game's PumpkinHunt
        -- strings: "Pumpkin Snowman", PumpkinSnowmanFormed / Headbutt / Death).
        -- The recorder saw one come: a PumpkinHunt model with PumpkinRare =
        -- true. The one to smash: a rare one first, from ANY distance (the seed;
        -- the Bits stop at 1000), else the nearest within `within`.
        -- c = { pos, rare }.
        -- rareOnly (CFG.HalloweenRareOnly): an ordinary one is never the answer.
        local function pickPumpkin(list, from, within, rareFirst, rareOnly)
            local best, bd, br = nil, math.huge, false
            if rareOnly then rareFirst = true end
            for _, c in ipairs(list) do
                local d = (c.pos - from).Magnitude
                local rare = rareFirst and c.rare == true
                if (rare or d <= (within or math.huge)) and (rare or not rareOnly) then
                    if (rare and not br) or (rare == br and d < bd) then best, bd, br = c, d, rare end
                end
            end
            return best
        end

        -- Its look: "pumpkinv1.007" -> "pumpkinv1" (the mesh set it is cut from).
        local function variant(n)
            return (string.gsub(tostring(n or "?"), "%.%d+$", ""))
        end

        -- The event's item ids off Economy.ItemId.RawSource. The rewards (user,
        -- 2026-10-31: "two types - the pumpkin seeds and the candy corn, same as
        -- last year"): Cursed Pumpkin Seed (1608) and Candy Corn (832); Pumpkin
        -- Bits (1607) counted too, should it be one. names = every id's name
        -- (the recorder); all = every event-sounding one (the probe).
        local COUNTED = { "Cursed Pumpkin Seed", "Candy Corn", "Pumpkin Bits", "Spooky Token" }
        local function tokenIds(list)
            local out = { byName = {}, names = {}, all = {} }
            for _, n in ipairs(COUNTED) do out.byName[n] = {} end
            for _, e in ipairs(list) do
                local id = type(e) == "table" and type(e.Id) == "table" and e.Id or nil
                local key = id and id.StorageKey
                if type(key) == "string" then
                    out.names[id.ItemId] = key
                    local low = string.lower(key)
                    for _, n in ipairs(COUNTED) do
                        if low == string.lower(n) then table.insert(out.byName[n], id.ItemId) end
                    end
                    for _, w in ipairs({ "spook", "pumpkin", "hallow", "hellfire", "hell rider", "candy", "lantern", "poltergeist", "soul swap" }) do
                        if string.find(low, w, 1, true) then
                            table.insert(out.all, string.format("%s %s %s", tostring(id.ItemId), tostring(id.Type), key))
                            break
                        end
                    end
                end
            end
            return out
        end

        -- What a door gave: "boss" (the Hell Rider's hellfire door), "treat"
        -- (an NPC with candy: the names in the game's SharedTreatEvents, or
        -- EasyTreat), "fight" (an attack), else "game" (a minigame, or new).
        local TREATS = {
            rip_indra = true, ["Stone Mygame"] = true, Shafi = true, Uzoth = true,
            ["Mysterious Scientist"] = true, ["Luxury Boat Dealer"] = true, ["Dog House"] = true,
            ["Dragon Hunter"] = true, ["Ancient Monk"] = true, ["Experienced Captain"] = true,
            ["Boat Dealer"] = true, ["Barista Cousin"] = true, ["Awakenings Expert"] = true,
            ["Bandit Quest Giver"] = true, EasyTreat = true, ["Easy Treat Reward"] = true,
        }
        local function eventKind(ev)
            if type(ev) ~= "string" then return "game" end
            if ev == "Boss Fight" or string.find(string.lower(ev), "hell", 1, true) then return "boss" end
            if TREATS[ev] or string.find(string.lower(ev), "treat", 1, true) then return "treat" end
            local low = string.lower(ev)
            if string.find(low, "attack", 1, true) or string.find(low, "fight", 1, true) then return "fight" end
            return "game"
        end

        -- Ways to break a pumpkin, in the order to try: what it carries first
        -- (a prompt, a click detector), the way that broke one before, then
        -- the remote hit (needs the M1HitRegistry tag), then a real click.
        local function wayOrder(c, learned)
            local out, seen = {}, {}
            local function add(w) if not seen[w] then seen[w] = true table.insert(out, w) end end
            if c.prompt then add("prompt") end
            if c.detector then add("detector") end
            if learned then add(learned) end
            if #c.hits > 0 then add("remote") end
            add("click")
            add("remote")
            return out
        end

        -- A kind of pumpkin is dropped after it stood through 2 tries and
        -- never broke once (a decoration named like one).
        local function kindDropped(k)
            return k ~= nil and k.tries >= 2 and k.broke == 0
        end

        -- ---------- the game ----------
        -- The doors, indexed below (index()).
        local doors = setmetatable({}, { __mode = "k" })
        local function huntOn() return CFG.Hunt and CFG.HuntKind == "halloween" end
        local function remotes()
            local f = RS:FindFirstChild("Remotes")
            return f and f:FindFirstChild("HalloweenEvent"), f and f:FindFirstChild("HalloweenFunction")
        end
        -- The game's flag; if the 2026 build renamed it, the guides' clock
        -- (the first 10 minutes of every hour, UTC) - a door must be there too.
        local function moonFlag()
            local ok, v = pcall(function() return workspace:GetAttribute("HalloweenEventActive") end)
            return ok and v == true
        end
        local function moonUp()
            if moonFlag() then return true end
            local ok, m = pcall(function() return os.date("!*t").min end)
            if not (ok and m and m < 10) then return false end
            for d in pairs(doors) do
                local pr = d.Parent and d:FindFirstChild("Proximity")
                pr = pr and pr:FindFirstChildOfClass("ProximityPrompt")
                if pr and pr.Enabled then return true end
            end
            return false
        end
        M.moonUp = moonUp
        local function serverNow()
            local ok, t = pcall(function() return workspace:GetServerTimeNow() end)
            return ok and t or os.time()
        end
        local function fullName(i)
            local ok, s = pcall(function() return i:GetFullName() end)
            return ok and s or tostring(i)
        end

        -- The saved door spots (per place): the moon up, no door streamed in,
        -- and the game's ride there already gone by.
        local saved = { v = 1, doors = {} }
        pcall(function()
            if isfile and isfile(SAVE) then
                local t = game:GetService("HttpService"):JSONDecode(readfile(SAVE))
                if type(t) == "table" and type(t.doors) == "table" then saved = t end
            end
        end)
        if type(saved.way) == "string" then M.way = saved.way end
        local function save()
            pcall(function()
                if writefile then writefile(SAVE, game:GetService("HttpService"):JSONEncode(saved)) end
            end)
        end
        local function doorSpots()
            local key = tostring(game.PlaceId)
            saved.doors[key] = saved.doors[key] or {}
            return saved.doors[key]
        end
        local function rememberDoor(pos)
            local list = doorSpots()
            for _, p in ipairs(list) do
                if (Vector3.new(p[1], p[2], p[3]) - pos).Magnitude < 150 then return end
            end
            table.insert(list, { math.floor(pos.X), math.floor(pos.Y), math.floor(pos.Z) })
            save()
        end

        -- ---------- the tokens ----------
        local function resolveIds()
            if M.ids then return M.ids end
            local ok, list = pcall(function() return require(RS.Economy.ItemId.RawSource) end)
            if not (ok and type(list) == "table") then return nil end
            M.ids = tokenIds(list)
            local S = (P :: any).sea
            local said = {}
            for _, n in ipairs(COUNTED) do
                if S and S.addIds then S.addIds(n, M.ids.byName[n]) end
                table.insert(said, n .. " " .. (#M.ids.byName[n] > 0 and table.concat(M.ids.byName[n], ",") or "-"))
            end
            print("[NexusStella] halloween: reward ids  ·  " .. table.concat(said, "  ·  "))
            return M.ids
        end
        -- { [name] = count } of the rewards (nil = unreadable). M.have = the
        -- seeds (the panel's Home line); the start is kept for "+N this session".
        local function readTokens()
            local S = (P :: any).sea
            if not (S and S.have and resolveIds()) then return nil end
            local h = S.have(COUNTED, false)
            if not h then return nil end
            local out = {}
            for _, n in ipairs(COUNTED) do
                if #M.ids.byName[n] > 0 then out[n] = h[n] end
            end
            M.counts = out
            M.counts0 = M.counts0 or table.clone(out)
            M.have = out["Cursed Pumpkin Seed"]
            if M.have and not M.tally.tokens0 then M.tally.tokens0 = M.have end
            return out
        end
        M.readTokens = readTokens

        -- ---------- what is out there ----------
        -- The doors, kept current the way the game keeps them: one scan, then
        -- DescendantAdded (a plain name compare - this runs for every effect a
        -- fight spawns).
        local indexed, indexing = false, false
        local function maybeAdd(d)
            if d.Name == "HalloweenDoor" then doors[d] = true end
        end
        local function index()
            if indexed or indexing then return end
            indexing = true
            task.spawn(function()
                local conn
                conn = workspace.DescendantAdded:Connect(function(d)
                    if _G.BFF ~= P then conn:Disconnect() return end
                    pcall(maybeAdd, d)
                end)
                local map = workspace:FindFirstChild("Map")
                local all = map and map:GetDescendants() or {}
                for i, d in ipairs(all) do
                    pcall(maybeAdd, d)
                    if i % 20000 == 0 then task.wait() end
                end
                indexed, indexing = true, false
            end)
        end

        local function hasTag(i)
            local ok, t = pcall(function() return i:HasTag("M1HitRegistry") end)
            return ok and t
        end
        local function visible(p)
            return p and p.Parent ~= nil and p.Transparency < 0.99
        end
        -- The biggest part you can SEE (the probe: a pumpkin's PrimaryPart is an
        -- invisible grey 0.1-stud RootPart - its colour made every pumpkin
        -- "gray" in build .3, so every one was skipped).
        local function bodyOf(m)
            if m:IsA("BasePart") then return m end
            local best, bv = nil, -1
            for _, d in ipairs(m:GetDescendants()) do
                if d:IsA("BasePart") and visible(d) then
                    local v = d.Size.X * d.Size.Y * d.Size.Z
                    if v > bv then best, bv = d, v end
                end
            end
            return best
        end

        -- THE PUMPKINS (the probe, 2026-10-31 15:37Z, Third Sea; user: "big
        -- pumpkins are decoration, the small ones break - it attacks the wrong
        -- ones"). workspace.PumpkinHunt holds every one in the server (~200,
        -- on every island, all replicated - no streaming, so no tour): a Model
        -- "Pumpkin", attr PumpkinState ("Idle" = there to smash), ~11 small
        -- MeshParts tagged M1HitRegistry (pumpkin / pumpkinv1 / pumpkinv2 /
        -- PumpkinV4 = the four looks). The Map's own pumpkins (pumpkin1 /
        -- pumpkin2, 7.8 studs, untagged, e.g. the Turtle's HalloweenHotel) are
        -- decorations: never looked at. -> { root, part, hits, kind, pos,
        -- prompt, detector, tagged, rare }.
        local function pumpkins()
            local folder = workspace:FindFirstChild("PumpkinHunt")
            local out, now = {}, os.clock()
            if not folder then return out end
            for _, m in ipairs(folder:GetChildren()) do
                if m:IsA("Model") and idle(m:GetAttribute("PumpkinState")) and now >= (M.skip[m] or 0) then
                    local hits, body, bv, prompt, detector = {}, nil, -1, nil, nil
                    for _, d in ipairs(m:GetDescendants()) do
                        if d:IsA("BasePart") and visible(d) then
                            if hasTag(d) then table.insert(hits, d) end
                            local v = d.Size.X * d.Size.Y * d.Size.Z
                            if v > bv then body, bv = d, v end
                        elseif not prompt and d:IsA("ProximityPrompt") and d.Enabled then
                            prompt = d
                        elseif not detector and d:IsA("ClickDetector") then
                            detector = d
                        end
                    end
                    -- Not on the sea floor (the probe saw one at Y -2158:
                    -- Submerged Island, the submarine's, not a flight).
                    if body and body.Position.Y > -50 then
                        local kind = variant((hits[1] or body).Name)
                        if not kindDropped(M.kinds[kind]) then
                            table.insert(out, {
                                root = m, part = hits[1] or body, hits = hits, kind = kind, pos = body.Position,
                                prompt = prompt, detector = detector,
                                tagged = #hits > 0, rare = m:GetAttribute("PumpkinRare") == true,
                            })
                        end
                    end
                end
            end
            return out
        end
        P.halloweenPumpkins = pumpkins

        -- How many there are, by state, and the rare ones Idle (the panel; the probe).
        function M.census()
            local folder = workspace:FindFirstChild("PumpkinHunt")
            local by, total, rare = {}, 0, 0
            for _, m in ipairs(folder and folder:GetChildren() or {}) do
                if m:IsA("Model") then
                    local st = tostring(m:GetAttribute("PumpkinState") or "none")
                    by[st] = (by[st] or 0) + 1
                    total += 1
                    if m:GetAttribute("PumpkinRare") == true and idle(m:GetAttribute("PumpkinState")) then rare += 1 end
                end
            end
            return by, total, folder ~= nil, rare
        end

        local function nearestPumpkin(list, from, within)
            return pickPumpkin(list, from, within, CFG.HalloweenRareFirst ~= false, CFG.HalloweenRareOnly == true)
        end

        local function doorList()
            index()
            local out = {}
            for d in pairs(doors) do
                if d.Parent and d:IsDescendantOf(workspace) then
                    local prox = d:FindFirstChild("Proximity")
                    if prox and prox:IsA("BasePart") then
                        local pr = prox:FindFirstChildOfClass("ProximityPrompt")
                        table.insert(out, {
                            inst = d, pos = prox.Position, prompt = pr,
                            open = d:GetAttribute("DoorOpen") == true,
                            cool = tonumber(d:GetAttribute("CooldownUntil")) or 0,
                            enabled = pr and pr.Enabled,
                            skipUntil = M.doorSkip[d] or 0,
                        })
                    end
                end
            end
            return out
        end
        P.halloweenDoors = doorList

        -- Mine: what a door or a pumpkin sent at ME (attr LocalEnemy = my
        -- name), anything pumpkin-named, and in the Hell Rider's domain
        -- everyone there.
        -- BORN OF YOUR DOOR (user, 2026-11-14: "the Snow Yeti door - 4 or 5
        -- snow bandits spawn at the end, the script does not kill them";
        -- "with Halloween mode it attacks the jungle pirates at Floating
        -- Turtle, the factory workers at the cafe - it should not"). Both
        -- from one fact: the 2026 event's scripts never set LocalEnemy (not
        -- one of the 154 dumped scripts names it), so nothing a door sent was
        -- "mine" - and the only rule left was "in the boss's domain everyone
        -- is", which the game's BossTeleportSound switched on for ANYONE's
        -- boss door, wherever you stood: the island's own NPCs.
        -- Now, with no mark to read, an enemy is your door's by its BIRTH:
        --   M.locals  every species alive round you while no door is open
        --   ev.before every enemy alive the moment your door opened
        --   born      appeared AFTER that and (right at the door, or near
        --             you and not one of the island's own species)
        -- Moved far by the event (the Yeti's room, a ride): what already
        -- stands there on arrival is that place's own. Pure rule below.
        local function bornRule(dMe, dDoor, isLocal, settling)
            if settling then return false end
            if dDoor <= 80 then return true end
            return dMe <= 500 and not isLocal
        end
        M.locals, M.born = {}, setmetatable({}, { __mode = "k" })
        local function eventWatch(r, now)
            local ev = M.ev
            if not ev then
                if now - (M.localsAt or 0) > 1 then
                    M.localsAt = now
                    for _, e in ipairs(liveEnemies(nil)) do
                        if (e.root.Position - r.Position).Magnitude < 1500 then M.locals[e.name] = true end
                    end
                end
                return
            end
            if not ev.pos then
                -- Opened this instant: everyone alive now was here before it.
                ev.pos, ev.door = r.Position, r.Position
                for _, e in ipairs(liveEnemies(nil)) do ev.before[e.model] = true end
            end
            if (r.Position - ev.pos).Magnitude > 1000 then
                ev.pos, ev.door, ev.settle = r.Position, r.Position, now + 1.5
            end
            local busy = M.door ~= nil
            for _, e in ipairs(liveEnemies(nil)) do
                if M.born[e.model] then
                    busy = true
                elseif not ev.before[e.model] then
                    if ev.settle and now < ev.settle then
                        ev.before[e.model] = true
                    elseif bornRule((e.root.Position - r.Position).Magnitude, (e.root.Position - ev.door).Magnitude,
                        M.locals[e.name] == true, false) then
                        M.born[e.model] = true
                        busy = true
                        if not ev.said[e.name] then
                            ev.said[e.name] = true
                            local at = {}
                            pcall(function()
                                for k, v in pairs(e.model:GetAttributes()) do table.insert(at, k .. "=" .. tostring(v)) end
                            end)
                            print(string.format("[NexusStella] halloween: your door sent %s - fought  (its marks: %s)", e.name,
                                (#at > 0) and table.concat(at, ", ") or "none"))
                        end
                    end
                end
            end
            if busy then ev.busy = now end
            -- Over: no door event, nothing of it alive, for 25 s.
            if now - ev.busy > 25 then M.ev = nil end
        end
        -- In the boss's domain: only while you are really there.
        local function inDomain(r)
            local d = M.domain
            return d ~= nil and (d.at == nil or (r.Position - d.at).Magnitude < 2500)
        end
        local function isMine(e)
            local ok, who = pcall(function() return e.model:GetAttribute("LocalEnemy") end)
            if ok and who == player.Name then return true end
            if M.born[e.model] then return true end
            if pumpkinName(e.name) then return true end
            local low = string.lower(e.name)
            if string.find(low, "hell rider", 1, true) or string.find(low, "hellrider", 1, true) then return true end
            local _, r = parts()
            return r ~= nil and inDomain(r)
        end
        local function mineBuild()
            local _, r = parts()
            if not r then return {}, nil, false end
            local reach = M.domain and 1500 or 600
            local best, bd = nil, reach
            for _, e in ipairs(liveEnemies(nil)) do
                if isMine(e) then
                    local d = (e.root.Position - r.Position).Magnitude
                    if d < bd then best, bd = e, d end
                end
            end
            if best then return { best }, best.root.Position, true end
            return {}, nil, false
        end
        M.mineBuild = mineBuild

        -- ---------- the game's word on the doors ----------
        local listening = false
        local function listen()
            if listening then return end
            local ev = remotes()
            if not ev then return end
            listening = true
            local conn
            conn = ev.OnClientEvent:Connect(function(kind, inst, who, data)
                if _G.BFF ~= P then conn:Disconnect() return end
                local mineNow = P.running and huntOn()
                if kind == "DoorOpened" then
                    local evName = type(data) == "table" and data.Event or nil
                    if who == player then
                        local k = eventKind(evName)
                        M.door = { inst = inst, event = evName, kind = k, at = os.clock() }
                        -- What it sends is known by its birth (eventWatch).
                        M.ev = { before = setmetatable({}, { __mode = "k" }), said = {}, busy = os.clock() }
                        if k == "treat" then M.tally.treats += 1
                        elseif k == "boss" then M.tally.bosses += 1
                        else M.tally.tricks += 1 end
                        print(string.format("[NexusStella] halloween: door opened - %s (%s)", tostring(evName), k))
                    end
                    if eventKind(evName) == "boss" then M.portalDoor, M.portalAt, M.portalEvent = inst, os.clock(), evName end
                elseif kind == "EventFinished" then
                    if M.door and M.door.inst == inst then M.door.done = true end
                elseif kind == "BossTeleportSound" then
                    -- A boss portal took SOMEONE. You are in its domain only if
                    -- you are moved far within the next seconds (the step checks).
                    local _, rs = parts()
                    M.bossSound = { at = os.clock(), from = rs and rs.Position or nil }
                    -- Which boss door (the "Boss Fight" door = the Werewolf, a
                    -- hellfire door = the Hell Rider), and the game's own
                    -- marks for them in this server - for a boss-only hunt.
                    local tags = ""
                    pcall(function()
                        local cs = game:GetService("CollectionService")
                        tags = string.format("  ·  tagged WerewolfBossDoor %d, HellfireBossDoor %d",
                            #cs:GetTagged("WerewolfBossDoor"), #cs:GetTagged("HellfireBossDoor"))
                    end)
                    print("[NexusStella] halloween: through the portal - the boss's domain (door event: "
                        .. tostring(M.portalEvent or "?") .. ")" .. tags)
                elseif kind == "PromptEventTeleport" then
                    if mineNow and CFG.HalloweenDoors ~= false then
                        M.tpTried[os.date("!%Y%m%d%H")] = true
                        task.delay(1, function() pcall(function() ev:FireServer("AcceptEventTeleport") end) end)
                        print("[NexusStella] halloween: the Harvest Moon - the game's teleport to the doors accepted")
                    end
                elseif kind == "PromptEventReturn" then
                    if mineNow and CFG.HalloweenReturn ~= false then
                        task.delay(1, function() pcall(function() ev:FireServer("AcceptTeleportReturn") end) end)
                        print("[NexusStella] halloween: the moon is over - the game's teleport back accepted")
                    end
                end
            end)
        end

        -- ---------- the probe ----------
        local STRONG = { "pumpkin", "lantern", "spook", "hallow", "hellfire", "hell rider", "hellrider", "jack" }
        local WEAK = { "gacha", "zioles", "witch", "potion", "trick", "treat", "harvest", "candy", "token", "door", "moon" }
        local function words(low, list)
            for _, w in ipairs(list) do
                if string.find(low, w, 1, true) then return true end
            end
            return false
        end
        -- The event's scripts: bytecode (getscriptbytecode) and, when the
        -- executor has one, its decompile. PUMPKIN-named scripts first (build
        -- .3's 80 all went to HalloweenLocal's door events and PumpkinHuntView
        -- was left out), then the strong names, then the weak; 150 at most.
        M.decompileWhy = "not tried"
        local function dumpScripts()
            if not (writefile and getscriptbytecode) then return 0 end
            pcall(function() if makefolder and not (isfolder and isfolder(DUMP)) then makefolder(DUMP) end end)
            local roots = { player:FindFirstChild("PlayerScripts"), RS, game:GetService("ReplicatedFirst"),
                player:FindFirstChild("PlayerGui") }
            local n, done = 0, {}
            for pass = 1, 3 do
                for i = 1, 4 do
                    local root = roots[i]
                    if root then
                        for _, s in ipairs(root:GetDescendants()) do
                            if n >= 150 then break end
                            if (s:IsA("LocalScript") or s:IsA("ModuleScript")) and not done[s] then
                                local full = fullName(s)
                                local low = string.lower(full)
                                local want = (pass == 1 and string.find(string.lower(s.Name), "pumpkin", 1, true) ~= nil)
                                    or (pass == 2 and words(low, STRONG))
                                    or (pass == 3 and words(string.lower(s.Name), WEAK))
                                if want then
                                    done[s] = true
                                    local okB, bc = pcall(getscriptbytecode, s)
                                    if okB and type(bc) == "string" and #bc > 0 then
                                        local file = DUMP .. "/" .. string.sub((string.gsub(full, "[^%w%-%._]", "_")), 1, 150)
                                        pcall(writefile, file .. ".luac", bc)
                                        if decompile then
                                            local okD, src = pcall(decompile, s)
                                            if okD and type(src) == "string" and #src > 0 then
                                                pcall(writefile, file .. ".lua", src)
                                                M.decompileWhy = "works"
                                            elseif M.decompileWhy ~= "works" then
                                                M.decompileWhy = okD and ("gave a " .. type(src)) or ("error: " .. string.sub(tostring(src), 1, 120))
                                            end
                                        else
                                            M.decompileWhy = "this executor has no decompile"
                                        end
                                        n += 1
                                    end
                                end
                            end
                        end
                    end
                end
            end
            return n
        end

        local function probe(why)
            local L = { string.format("[NexusStella] Halloween probe  ·  %s  ·  build %s  ·  %s  ·  place %s",
                why, tostring(P.build), os.date("!%Y-%m-%d %H:%M:%SZ"), tostring(game.PlaceId)), "" }
            local function add(s) table.insert(L, s) end
            local function attrs(i)
                local t = {}
                pcall(function()
                    for k, v in pairs(i:GetAttributes()) do table.insert(t, k .. "=" .. tostring(v)) end
                end)
                return table.concat(t, ", ")
            end
            local function kids(i)
                local t = {}
                pcall(function()
                    for j, c in ipairs(i:GetChildren()) do
                        if j > 14 then table.insert(t, "...") break end
                        table.insert(t, c.Name .. ":" .. c.ClassName)
                    end
                end)
                return table.concat(t, " ")
            end
            local function tagsOf(i)
                local ok, t = pcall(function() return i:GetTags() end)
                return ok and table.concat(t, ",") or "?"
            end
            local function describe(i)
                local p = i:IsA("BasePart") and i or bodyOf(i)
                add(string.format("  %s  [%s]  tags {%s}", fullName(i), i.ClassName, tagsOf(i)))
                if p then
                    add(string.format("      part %s  size %.1f,%.1f,%.1f  at %.0f,%.0f,%.0f  colour %.2f,%.2f,%.2f  transp %.2f  anchored %s",
                        p.Name, p.Size.X, p.Size.Y, p.Size.Z, p.Position.X, p.Position.Y, p.Position.Z,
                        p.Color.R, p.Color.G, p.Color.B, p.Transparency, tostring(p.Anchored)))
                end
                add("      attrs " .. attrs(i) .. (p and p ~= i and ("  ·  part attrs " .. attrs(p)) or ""))
                add("      children " .. kids(i))
            end
            add("workspace attrs: " .. attrs(workspace))
            add("moon up: " .. tostring(moonUp()) .. "  ·  sea " .. tostring(mySea()))
            add("")
            local CS = game:GetService("CollectionService")
            local okA, all = pcall(function() return CS:GetAllTags() end)
            if okA and type(all) == "table" then
                add("TAGS that sound like the event (count):")
                for _, tg in ipairs(all) do
                    local low = string.lower(tg)
                    if words(low, STRONG) or words(low, WEAK) or string.find(low, "m1hit", 1, true) or string.find(low, "break", 1, true) then
                        local okC, items = pcall(function() return CS:GetTagged(tg) end)
                        add(string.format("  %s  %d", tg, okC and #items or -1))
                    end
                end
                add("ALL TAGS: " .. table.concat(all, ", "))
            end
            add("")
            local okM, tagged = pcall(function() return CS:GetTagged("M1HitRegistry") end)
            add(string.format("M1HitRegistry: %d", okM and #tagged or -1))
            for j, p in ipairs(okM and tagged or {}) do
                if j > 30 then add("  ...") break end
                describe(p)
                if p.Parent and p.Parent ~= workspace then add("      parent " .. fullName(p.Parent) .. "  [" .. p.Parent.ClassName .. "]  attrs " .. attrs(p.Parent)) end
            end
            add("")
            local list = pumpkins()
            local by, total, has = M.census()
            local st = {}
            for k2, v2 in pairs(by) do table.insert(st, k2 .. " " .. v2) end
            local rares = 0
            for _, pk in ipairs(list) do if pk.rare then rares += 1 end end
            add(string.format("PUMPKINHUNT: %s  ·  %d pumpkins  ·  states: %s  ·  to smash now: %d (rare %d)",
                has and "found" or "NOT in this server", total, table.concat(st, ", "), #list, rares))
            for j, pk in ipairs(list) do
                if j > 30 then add("  ...") break end
                add(string.format("  kind %s  tagged %s  rare %s  prompt %s  detector %s", pk.kind, tostring(pk.tagged),
                    tostring(pk.rare), tostring(pk.prompt ~= nil), tostring(pk.detector ~= nil)))
                describe(pk.root)
            end
            add("")
            add("ENEMIES (name  ·  LocalEnemy  ·  attrs):")
            local ef = workspace:FindFirstChild("Enemies")
            for j, m in ipairs(ef and ef:GetChildren() or {}) do
                if j > 60 then add("  ...") break end
                add(string.format("  %s  ·  %s  ·  %s", m.Name, tostring(m:GetAttribute("LocalEnemy")), attrs(m)))
            end
            add("")
            local dl = doorList()
            add(string.format("DOORS loaded: %d", #dl))
            for j, d in ipairs(dl) do
                if j > 20 then break end
                add(string.format("  %s  at %.0f,%.0f,%.0f  open %s  cool %.0f (server now %.0f)  prompt %s  ·  %s",
                    fullName(d.inst), d.pos.X, d.pos.Y, d.pos.Z, tostring(d.open), d.cool, serverNow(),
                    tostring(d.enabled), attrs(d.inst)))
            end
            add("")
            local rem = RS:FindFirstChild("Remotes")
            local rl = {}
            for _, x in ipairs(rem and rem:GetChildren() or {}) do
                local low = string.lower(x.Name)
                if words(low, STRONG) or words(low, WEAK) then table.insert(rl, x.Name .. ":" .. x.ClassName) end
            end
            add("REMOTES (event-sounding): " .. table.concat(rl, "  "))
            local net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
            local nl = {}
            for _, x in ipairs(net and net:GetChildren() or {}) do
                local low = string.lower(x.Name)
                if words(low, STRONG) or words(low, WEAK) then table.insert(nl, x.Name) end
            end
            add("NET (event-sounding): " .. table.concat(nl, "  "))
            local gw = nil
            pcall(function() gw = RS.Controllers.UI.GachaWindow.Controllers end)
            local gl = {}
            for _, x in ipairs(gw and gw:GetChildren() or {}) do table.insert(gl, x.Name) end
            add("GACHA controllers: " .. table.concat(gl, "  "))
            local ids = resolveIds()
            add("ITEM IDS: " .. (ids and table.concat(ids.all, "  |  ") or "RawSource not readable"))
            local counts = readTokens()
            local cl = {}
            for k2, v2 in pairs(counts or {}) do table.insert(cl, k2 .. " " .. tostring(v2)) end
            add("rewards now: " .. (counts and table.concat(cl, "  ·  ") or "not readable"))
            local ps = player:FindFirstChild("PlayerScripts")
            local sl = {}
            for _, x in ipairs(ps and ps:GetChildren() or {}) do table.insert(sl, x.Name) end
            add("PLAYERSCRIPTS: " .. table.concat(sl, "  "))
            add("")
            add(string.format("SCRIPTS dumped to workspace/%s: %d  (getscriptbytecode %s, decompile: %s)",
                DUMP, M.dumped, tostring(getscriptbytecode ~= nil), tostring(M.decompileWhy)))
            if writefile then pcall(writefile, "NexusStella/halloween_probe.txt", table.concat(L, "\n")) end
            print(string.format("[NexusStella] halloween: probe (%s) - %d pumpkins, %d doors, %d tagged M1HitRegistry - workspace/bff_halloween_probe.txt",
                why, #list, #dl, okM and #tagged or -1))
        end
        M.probe = probe

        -- ---------- the recorder ----------
        -- WATCH ONLY (user, 2026-10-31: "if I turn off the Halloween mode and
        -- I attack, will it record?"). Its own switch; it runs with the farm
        -- stopped and touches nothing in the game - it writes down what the
        -- game does while YOU smash: each pumpkin's attributes (old -> new),
        -- its parts and its M1HitRegistry tags going, enemies appearing (with
        -- LocalEnemy, how far), the item counts the game pushes (named), the
        -- event's remote messages, things appearing near you, the game's
        -- notices; each line with the tool in your hand. The pumpkin scripts
        -- are dumped once. -> workspace/bff_halloween_watch.txt, every 3 s.
        local W: { [string]: any } = { on = false, lines = {}, conns = {}, t0 = 0, n = 0, seen = {} }
        M.watch = W
        local function attrsOf(i)
            local t = {}
            pcall(function()
                for k2, v2 in pairs(i:GetAttributes()) do
                    if k2 ~= "RBX_ReimportId" then table.insert(t, k2 .. "=" .. tostring(v2)) end
                end
            end)
            return table.concat(t, ", ")
        end
        local function myPos()
            local _, r = parts()
            return r and r.Position
        end
        local function wlog(text)
            local held = heldTool()
            table.insert(W.lines, string.format("%8.2f  %s  [%s]", os.clock() - W.t0, text, held and held.Name or "no tool"))
            if #W.lines > 4000 then table.remove(W.lines, 1) end
            W.n += 1
            W.last = text
        end
        local function flush()
            if not writefile then return end
            local head = string.format("[NexusStella] Halloween recorder  ·  build %s  ·  started %s  ·  place %s",
                tostring(P.build), tostring(W.started), tostring(game.PlaceId))
            pcall(writefile, "NexusStella/halloween_watch.txt", table.concat({ head,
                "seconds since start  ·  what  ·  [the tool in your hand]", "", table.concat(W.lines, "\n") }, "\n"))
        end
        local function pid(m)
            W.ids = W.ids or setmetatable({}, { __mode = "k" })
            if not W.ids[m] then
                W.nextId = (W.nextId or 0) + 1
                W.ids[m] = W.nextId
            end
            return W.ids[m]
        end
        local function tellPumpkin(m)
            local b = bodyOf(m)
            local at, mine = b and b.Position, myPos()
            return string.format("pumpkin #%d %s at %s, %s studs from you", pid(m), variant(b and b.Name or "?"),
                at and string.format("%.0f,%.0f,%.0f", at.X, at.Y, at.Z) or "?",
                (at and mine) and string.format("%.0f", (at - mine).Magnitude) or "?")
        end
        local function guard(fn)
            return function(...)
                if _G.BFF ~= P then W.stop() return end
                local ok, err = pcall(fn, ...)
                if not ok then wlog("recorder error: " .. tostring(err)) end
            end
        end
        local function hold(c) table.insert(W.conns, c) end
        local function watchPumpkin(m)
            if not m:IsA("Model") then return end
            local old = m:GetAttributes()
            hold(m.AttributeChanged:Connect(guard(function(a)
                local v = m:GetAttribute(a)
                wlog(string.format("%s: %s %s -> %s", tellPumpkin(m), a, tostring(old[a]), tostring(v)))
                old[a] = v
            end)))
            hold(m.DescendantRemoving:Connect(guard(function(d)
                if d:IsA("BasePart") then wlog(tellPumpkin(m) .. ": part gone " .. d.Name) end
            end)))
        end
        function W.start()
            if W.on then return end
            W.on, W.t0, W.lines, W.n, W.seen = true, os.clock(), {}, 0, {}
            W.started = os.date("!%Y-%m-%d %H:%M:%SZ")
            pcall(resolveIds)
            local folder = workspace:FindFirstChild("PumpkinHunt")
            local by, total, has = M.census()
            local st = {}
            for k2, v2 in pairs(by) do table.insert(st, k2 .. " " .. v2) end
            wlog(string.format("start  ·  PumpkinHunt %s  ·  %d pumpkins  ·  states %s", has and "found" or "NOT here",
                total, table.concat(st, ", ")))
            if folder then
                for _, m in ipairs(folder:GetChildren()) do watchPumpkin(m) end
                hold(folder.ChildAdded:Connect(guard(function(m)
                    wlog("new in PumpkinHunt: " .. (m:IsA("Model") and (tellPumpkin(m) .. "  ·  " .. attrsOf(m))
                        or (m.Name .. " [" .. m.ClassName .. "]")))
                    watchPumpkin(m)
                end)))
                hold(folder.ChildRemoved:Connect(guard(function(m)
                    wlog(string.format("left PumpkinHunt: %s #%s", m.Name, tostring(W.ids and W.ids[m])))
                end)))
                local CS = game:GetService("CollectionService")
                hold(CS:GetInstanceRemovedSignal("M1HitRegistry"):Connect(guard(function(p)
                    if p:IsDescendantOf(folder) then
                        local m = p:FindFirstAncestorOfClass("Model")
                        wlog("tag M1HitRegistry off " .. p.Name .. (m and (" of " .. tellPumpkin(m)) or ""))
                    end
                end)))
            end
            local ef = workspace:FindFirstChild("Enemies")
            if ef then
                hold(ef.ChildAdded:Connect(guard(function(e)
                    task.wait(0.1)
                    local root = e:FindFirstChild("HumanoidRootPart")
                    local mine = myPos()
                    local d = (root and mine) and (root.Position - mine).Magnitude or nil
                    if d and d > 400 then return end
                    wlog(string.format("enemy appeared: %s  ·  LocalEnemy %s  ·  %s studs from you  ·  %s", e.Name,
                        tostring(e:GetAttribute("LocalEnemy")), d and string.format("%.0f", d) or "?", attrsOf(e)))
                end)))
            end
            local ev = remotes()
            if ev then
                hold(ev.OnClientEvent:Connect(guard(function(...)
                    local t = {}
                    for i = 1, select("#", ...) do
                        local x = select(i, ...)
                        t[i] = (typeof(x) == "Instance") and fullName(x) or tostring(x)
                    end
                    wlog("HalloweenEvent: " .. table.concat(t, " | "))
                end)))
            end
            local re = netRemote("RE", "OnItemValueChanged")
            if re then
                hold(re.OnClientEvent:Connect(guard(function(items)
                    if type(items) ~= "table" then return end
                    for _, it in pairs(items) do
                        if type(it) == "table" and it.Key == "Quantity" then
                            local nm = M.ids and M.ids.names[tonumber(it.ItemId)] or "?"
                            wlog(string.format("item: %s (%s) = %s", tostring(nm), tostring(it.ItemId), tostring(it.Value)))
                        end
                    end
                end)))
            end
            -- Appearing near you: the first 5 of each name (a fight's effects are many).
            hold(workspace.ChildAdded:Connect(guard(function(c)
                task.wait()
                local mine = myPos()
                local okP, at = pcall(function() return c:IsA("BasePart") and c.Position or c:GetPivot().Position end)
                if okP and at and mine and (at - mine).Magnitude < 60 then
                    W.seen[c.Name] = (W.seen[c.Name] or 0) + 1
                    if W.seen[c.Name] <= 5 then
                        wlog(string.format("appeared near you: %s [%s] %.0f studs  ·  %s", c.Name, c.ClassName,
                            (at - mine).Magnitude, attrsOf(c)))
                    end
                end
            end)))
            local pg = player:FindFirstChild("PlayerGui")
            local nf = pg and pg:FindFirstChild("Notifications")
            if nf then
                hold(nf.DescendantAdded:Connect(guard(function(d)
                    if d:IsA("TextLabel") then
                        task.wait(0.05)
                        if d.Text ~= "" then wlog("notice: " .. d.Text) end
                    end
                end)))
            end
            if not W.dumped then
                W.dumped = true
                task.spawn(function()
                    M.dumped = dumpScripts()
                    wlog(string.format("scripts dumped: %d to workspace/%s (decompile: %s)", M.dumped, DUMP,
                        tostring(M.decompileWhy)))
                end)
            end
            local function every3()
                if W.on and _G.BFF == P then
                    flush()
                    task.delay(3, every3)
                end
            end
            task.delay(3, every3)
            print("[NexusStella] halloween: RECORDING - smash pumpkins by hand; workspace/bff_halloween_watch.txt")
        end
        function W.stop()
            if not W.on then return end
            W.on = false
            for _, c in ipairs(W.conns) do pcall(function() c:Disconnect() end) end
            table.clear(W.conns)
            wlog("stop")
            flush()
            print(string.format("[NexusStella] halloween: recording stopped - %d lines in workspace/bff_halloween_watch.txt", W.n))
        end
        -- Left on (saved settings, a hop): on again once the world is there.
        task.delay(8, function()
            if CFG.HalloweenWatch and _G.BFF == P then pcall(W.start) end
        end)

        -- ---------- the smash ----------
        local function meleeTool()
            -- FIGHT WITH: the smash takes a fighting style - the mode's pick if it is one.
            local fw = (P :: any).fightWeapon()
            if fw and toolType(findTool(fw)) == "Melee" then return fw end
            local pick = CFG.M1Weapon or ""
            local first = nil
            for _, t in ipairs(toolNames()) do
                if toolType(t) == "Melee" then
                    if t.Name == pick then return t.Name end
                    first = first or t.Name
                end
            end
            return first
        end
        -- Still there to smash: in the folder, Idle, a tagged part you can see.
        -- A RARE one: its state is not believed (the pile may turn into the
        -- Pumpkin Snowman out of the same model) - hit while a part is tagged.
        local function alive(c)
            local m = c.root
            if not (m.Parent and m:IsDescendantOf(workspace)) then return false end
            if not c.rare and not idle(m:GetAttribute("PumpkinState")) then return false end
            if c.tagged then
                for _, p in ipairs(c.hits) do
                    if visible(p) and hasTag(p) then return true end
                end
                return false
            end
            return visible(c.part)
        end
        -- What can show a hit landed: the attributes on it, a health.
        local function snap(c)
            local t = {}
            pcall(function()
                for key, v in pairs(c.root:GetAttributes()) do t["r." .. key] = v end
                if c.part ~= c.root then
                    for key, v in pairs(c.part:GetAttributes()) do t["p." .. key] = v end
                end
                local hum = c.root:FindFirstChildWhichIsA("Humanoid", true)
                if hum then t.hp = hum.Health end
            end)
            return t
        end
        local function changed(a, b)
            for key, v in pairs(a) do if b[key] ~= v then return true end end
            for key in pairs(b) do if a[key] == nil then return true end end
            return false
        end
        local function anyMine()
            local list = mineBuild()
            return #list > 0
        end
        local function holdPrompt(pr, myEpoch)
            local d = tonumber(pr.HoldDuration) or 0
            if not pcall(function() pr:InputHoldBegin() end) then
                if fireproximityprompt then pcall(fireproximityprompt, pr) end
                return
            end
            local th = os.clock()
            while os.clock() - th < d + 0.25 and not stale(myEpoch) do task.wait(0.05) end
            pcall(function() pr:InputHoldEnd() end)
        end
        local function fireWay(way, c, myEpoch)
            if way == "prompt" and c.prompt then
                holdPrompt(c.prompt, myEpoch)
            elseif way == "detector" and c.detector then
                if fireclickdetector then pcall(fireclickdetector, c.detector) end
            elseif way == "remote" then
                local ra, rh = netRemote("RE", "RegisterAttack"), netRemote("RE", "RegisterHit")
                if ra then pcall(function() ra:FireServer(0) end) end
                if rh then
                    local hits = (#c.hits > 0) and c.hits or { c.part }
                    for _, p in ipairs(hits) do pcall(function() rh:FireServer(p) end) end
                end
            else
                pressM1()
            end
            stats.m1 += 1
        end

        -- Beside it, facing it, a melee in hand; each way PER_WAY smashes;
        -- broke = gone / untagged / invisible. Something of mine shows up =
        -- back to the step (it is fought first).
        local function smash(c, myEpoch)
            local _, r = parts()
            if not r then return end
            local at = c.pos
            local out = Vector3.new(r.Position.X - at.X, 0, r.Position.Z - at.Z)
            if out.Magnitude < 1 then out = Vector3.new(1, 0, 0) end
            local stand = at + out.Unit * 4 + Vector3.new(0, 1.5, 0)
            if (r.Position - stand).Magnitude > 6 then
                releasePile()
                setState("FLY")
                M.note = string.format("to a %spumpkin (%s), %.0f studs", c.rare and "RARE " or "", c.kind, (r.Position - at).Magnitude)
                if c.rare then
                    print(string.format("[NexusStella] halloween: a RARE pumpkin (the seed one) at %.0f,%.0f,%.0f - %.0f studs - going",
                        at.X, at.Y, at.Z, (r.Position - at).Magnitude))
                end
                say(M.note)
                flyTo(stand, { face = at })
                if stale(myEpoch) or not alive(c) then return end
            end
            lockAt(stand, at)
            setState("PUMPKIN")
            local melee = meleeTool()
            if melee then equip(melee) end
            local order = wayOrder(c, M.way)
            local k = M.kinds[c.kind] or { tries = 0, broke = 0 }
            M.kinds[c.kind] = k
            -- A way the pumpkin REACTS to (an attribute or a health moved)
            -- is kept on it far longer: it may just take many hits.
            local base = snap(c)
            for _, way in ipairs(order) do
                local budget, n = PER_WAY, 0
                while n < budget do
                    n += 1
                    if stale(myEpoch) or not huntOn() then return end
                    -- Out of Idle: a hit (back to Idle in a moment) or the end.
                    local gone = not alive(c)
                    if gone then
                        local st = c.root:GetAttribute("PumpkinState")
                        local t0 = os.clock()
                        while os.clock() - t0 < 2 and not alive(c) and not stale(myEpoch) do task.wait(0.1) end
                        gone = not alive(c)
                        if not gone then
                            print(string.format("[NexusStella] halloween: a pumpkin went %s and back to Idle - kept on it", tostring(st)))
                            if budget == PER_WAY then budget = PER_WAY * 6 end
                        end
                        c.endState = st
                    end
                    if gone then
                        k.broke += 1
                        M.tally.pumpkins += 1
                        M.skip[c.root] = os.clock() + 20
                        if M.way ~= way then
                            M.way = way
                            saved.way = way
                            save()
                        end
                        if c.rare then M.tally.rare = (M.tally.rare or 0) + 1 end
                        M.note = string.format("%spumpkin smashed (%s, %s -> %s)  ·  %d this session", c.rare and "RARE " or "",
                            c.kind, way, tostring(c.endState), M.tally.pumpkins)
                        print("[NexusStella] halloween: " .. M.note)
                        if not M.probedHit then
                            M.probedHit = true
                            task.spawn(probe, "after the first smash")
                        end
                        return
                    end
                    if healthPct() < (CFG.EscapeBelow or 0.35) or anyMine() then return end
                    lockAt(stand, at)
                    local held = heldTool()
                    if melee and (not held or held.Name ~= melee) then equip(melee) end
                    M.note = string.format("smashing a pumpkin (%s)  ·  %s  ·  %d smashed%s", c.kind, way,
                        M.tally.pumpkins, budget > PER_WAY and "  ·  it takes the hits" or "")
                    say(M.note)
                    fireWay(way, c, myEpoch)
                    task.wait(SWING)
                    if budget == PER_WAY and changed(base, snap(c)) then
                        budget = PER_WAY * 6
                        print(string.format("[NexusStella] halloween: a pumpkin (%s) reacts to %s - kept on it", c.kind, way))
                    end
                end
            end
            k.tries += 1
            M.skip[c.root] = os.clock() + 180
            M.note = string.format("a pumpkin (%s) stood through every way - left 3 min", c.kind)
            print("[NexusStella] halloween: " .. M.note)
            say(M.note)
        end

        -- ---------- the doors ----------
        local function knock(d, myEpoch)
            local _, r = parts()
            if not r then return end
            local out = Vector3.new(r.Position.X - d.pos.X, 0, r.Position.Z - d.pos.Z)
            if out.Magnitude < 1 then out = Vector3.new(0, 0, 1) end
            local stand = d.pos + out.Unit * 4 + Vector3.new(0, 1, 0)
            if (r.Position - stand).Magnitude > 5 then
                releasePile()
                setState("FLY")
                M.note = "to a Halloween door"
                say(M.note)
                flyTo(stand, { face = d.pos })
                if stale(myEpoch) then return end
            end
            lockAt(stand, d.pos)
            setState("DOOR")
            M.note = "knocking - trick or treat"
            say(M.note)
            M.door = nil
            if d.prompt then holdPrompt(d.prompt, myEpoch) end
            -- The game's own handler asks the server 1.2 s after the knock.
            local t0 = os.clock()
            while os.clock() - t0 < 3.5 and not M.door and not stale(myEpoch) do task.wait(0.1) end
            if not M.door and not stale(myEpoch) then
                local _, fn = remotes()
                if fn then task.spawn(function() pcall(function() fn:InvokeServer(d.inst) end) end) end
                t0 = os.clock()
                while os.clock() - t0 < 3 and not M.door and not stale(myEpoch) do task.wait(0.1) end
            end
            if M.door then
                M.tally.doors += 1
            else
                M.doorSkip[d.inst] = os.clock() + 30
                M.note = "nobody home at that door - the next one"
                say(M.note)
            end
        end

        -- The hellfire door's portal ("comm", put in front of the door by
        -- the game's client): walked into.
        local function portal()
            local d = M.portalDoor
            if not (d and d.Parent) or os.clock() - (M.portalAt or 0) > 90 then return nil end
            local dp = d:FindFirstChild("Part") or d:FindFirstChild("Proximity")
            local near, best = nil, 60
            for _, c in ipairs(workspace:GetChildren()) do
                if c.Name == "comm" and c:IsA("BasePart") then
                    local dist = dp and (c.Position - dp.Position).Magnitude or 0
                    if dist < best then near, best = c.Position, dist end
                end
            end
            -- No portal part seen (the 2026 door may draw it another way):
            -- the door itself - the server judges where you stand.
            return near or (dp and dp:IsA("BasePart") and dp.Position) or nil
        end

        -- A DOOR'S CONVERSATION (user, 2026-11-13: "you have to tap or select
        -- an option to continue or end the conversation, otherwise you cannot
        -- go on to another"; his pick: SAFE - finish fast). Every door event
        -- (the dump of 2026-11-07: Fruit Dealer, Tarot, Free Roll, Zer0, parlus
        -- ...) talks through the game's one DialogueController and waits on it:
        -- a line holds the event until tapped or timed out, a choice until
        -- picked. So that one window is driven, as a player's taps:
        --   a line        DialogueController.advance()
        --   a choice      the SAFE option, DialogueController.select(option):
        --                 the one that takes the sure thing and ends it
        --                 ("Just the candy, please", "Nevermind", "can you
        --                 spare any?") - never robbing, rolling, playing,
        --                 teleporting or paying ("Give me those fruits!",
        --                 "One free roll!", "Offer some Candy Corn").
        -- The game's own event script then goes on by itself (its remotes,
        -- its reward). talkPick is pure: labels -> the index to pick.
        local TALK_AVOID = { "give me", "roll", "focus", "play", "teleport", "offer", "give to", "rob", "grab",
            "fight", "accept", "bet", "gamble", "more" }
        local TALK_SAFE = { "candy", "nevermind", "never mind", "spare", "trick or treat", "ignore", "sure",
            "leave", "no thanks", "done", "decline", "bye", "just" }
        local function talkPick(labels)
            local best, bs = nil, -math.huge
            for i, l in ipairs(labels) do
                local low, s = string.lower(tostring(l)), 0
                for _, w in ipairs(TALK_SAFE) do
                    if string.find(low, w, 1, true) then s += 1 break end
                end
                for _, w in ipairs(TALK_AVOID) do
                    if string.find(low, w, 1, true) then s -= 2 break end
                end
                if s > bs then best, bs = i, s end
            end
            return best
        end
        -- One look at the window. true = it tapped or picked.
        local function talk()
            if CFG.HalloweenTalk == false then return false end
            local ok, did = pcall(function()
                local DC = M.dc or require(RS:FindFirstChild("DialogueController"))
                M.dc = DC
                if not DC.Active then return false end
                local dlg = DC.getActiveDialogue()
                local cur = dlg and dlg:getCurrent()
                if not cur then return false end
                local now = os.clock()
                -- Each page shown a moment first (the game's scripts start
                -- their timers on it), then at a tapping pace.
                if M.talkPage ~= cur then M.talkPage, M.talkSeen = cur, now end
                if now - M.talkSeen < 0.7 or now - (M.talkAt or 0) < 0.5 then return false end
                M.talkAt = now
                local opts = cur._options or {}
                if #opts == 0 then
                    DC.advance()
                    return true
                end
                local labels, open = {}, {}
                for _, o in ipairs(opts) do
                    if not o._locked then
                        table.insert(open, o)
                        -- The game keeps an option's text as { text } (in game 2026-11-13:
                        -- the labels printed as "table: 0x..." and the pick was blind).
                        local t = o._text
                        if type(t) == "table" then t = t[1] end
                        table.insert(labels, tostring(t or ""))
                    end
                end
                local i = talkPick(labels)
                if not i then return false end
                M.tally.talks = (M.tally.talks or 0) + 1
                print(string.format("[NexusStella] halloween: door talk - picked \"%s\"  (of: %s)", labels[i], table.concat(labels, " | ")))
                DC.select(open[i])
                return true
            end)
            if not ok and not M.talkErr then
                M.talkErr = true
                print("[NexusStella] halloween: door talk - cannot drive the game's dialogue here (" .. tostring(did)
                    .. ") - its own timeouts end it")
            end
            return ok and did == true
        end

        -- THE GHOST THAT STOLE YOUR TREAT (user, 2026-11-14: "the cloud runs
        -- around, you hit it 3 times, it bursts and gives lots of candies - my
        -- character stays stuck, does not chase it"). The Ghost Chase door
        -- (dumped Events.Tricks.Ghost_Chase): the ghost is drawn by YOUR client
        -- in workspace.GhostChase (nothing to touch or tag - the server judges
        -- your swings against where it knows the ghost is), the door counts
        -- them in GhostHits (3 needed), then its candy lies in the door's
        -- GhostCandy_* attributes. So: beside the ghost every swing, a melee
        -- in hand, a real M1 and the attack remote. true = it chased.
        local function ghostAt()
            local f = workspace:FindFirstChild("GhostChase")
            local g = f and f:FindFirstChildWhichIsA("Model")
            if not g then return nil end
            local ok, p = pcall(function() return g:GetPivot().Position end)
            return ok and p or nil
        end
        local function ghostHits()
            local d = M.door
            local ok, n = pcall(function() return d.inst:GetAttribute("GhostHits") end)
            return ok and tonumber(n) or 0
        end
        local function chaseGhost(myEpoch)
            if CFG.HalloweenChase == false then return false end
            local at = ghostAt()
            local _, r = parts()
            if not (at and r) or (at - r.Position).Magnitude > 800 then return false end
            releasePile()
            setState("FIGHT")
            local h0 = ghostHits()
            M.ghost = M.ghost or { since = os.clock(), hits = h0 }
            M.note = string.format("the ghost that stole your treat - chasing  (%d of 3 hits)", h0)
            say(M.note)
            local melee = meleeTool()
            if melee then equip(melee) end
            local ra = netRemote("RE", "RegisterAttack")
            local t0 = os.clock()
            while os.clock() - t0 < 1.5 and not stale(myEpoch) and huntOn() do
                at = ghostAt()
                local _, r2 = parts()
                if not (at and r2) then break end
                local out = Vector3.new(r2.Position.X - at.X, 0, r2.Position.Z - at.Z)
                if out.Magnitude < 1 then out = Vector3.new(1, 0, 0) end
                local stand = at + out.Unit * 3 + Vector3.new(0, 1, 0)
                if (r2.Position - stand).Magnitude > 200 then
                    flyTo(stand, { face = at, portal = false })
                else
                    lockAt(stand, at)
                end
                task.wait(0.05)
                pressM1()
                if ra then pcall(function() ra:FireServer(0) end) end
                stats.m1 += 1
                task.wait(SWING)
            end
            local h1 = ghostHits()
            if h1 > M.ghost.hits then
                M.ghost.hits = h1
                print(string.format("[NexusStella] halloween: the ghost - hit %d of 3", h1))
            elseif not M.ghost.said and os.clock() - M.ghost.since > 15 then
                M.ghost.said = true
                print(string.format("[NexusStella] halloween: the ghost - 15 s of swings beside it and the door still counts %d hits"
                    .. " (GhostHits) - the swings are not what it counts", h1))
            end
            return true
        end

        -- THE CANDY ON THE FLOOR (user, 2026-11-14: "a magnet for the candies
        -- - the Great Pumpkin spreads 500 all over the place - or my character
        -- goes through all of them. Which is more possible?"). WALKED THROUGH:
        -- the game's own client claims a piece when YOU stand within 7 studs
        -- of it (CandySpillView: withinReach(you, piece.Rest, REACH.Pickup) ->
        -- "CandySpillClaim"; the ghost's: 6 studs) - so being there is certain,
        -- while a claim sent from afar is the server's to refuse. Where the
        -- pieces lie is in the open: folders tagged "HalloweenCandySpill"
        -- (attributes Candy_<n> / Chest_<..>, SpillOwner = whose) and your
        -- door's GhostCandy_<id>; a piece claimed = its attribute gone. The
        -- nearest first; one stood on 3 times and still there is left 30 s.
        -- candyOf is pure-ish: an instance's pieces -> { { key, pos } }.
        local CANDY_PRE = { "Candy_", "Chest_", "GhostCandy_" }
        local function candyOf(inst, out)
            local ok, attrs = pcall(function() return inst:GetAttributes() end)
            if not ok or type(attrs) ~= "table" then return out end
            for k, v in pairs(attrs) do
                for _, pre in ipairs(CANDY_PRE) do
                    if string.sub(k, 1, #pre) == pre then
                        local pos = (typeof(v) == "Vector3" and v) or (typeof(v) == "CFrame" and v.Position) or nil
                        if pos then
                            table.insert(out, { key = tostring(inst.Name) .. "/" .. k, pos = pos })
                        elseif not M.candyOdd then
                            M.candyOdd = true
                            print(string.format("[NexusStella] halloween: candy - %s is a %s (%s), not a place - cannot walk to it",
                                k, typeof(v), tostring(v)))
                        end
                    end
                end
            end
            return out
        end
        local function candySpots()
            local out = {}
            pcall(function()
                for _, f in ipairs(game:GetService("CollectionService"):GetTagged("HalloweenCandySpill")) do
                    local owner = f:GetAttribute("SpillOwner")
                    if owner == nil or owner == player.UserId then candyOf(f, out) end
                end
            end)
            if M.door and M.door.inst then candyOf(M.door.inst, out) end
            return out
        end
        M.candySkip, M.candyTries = {}, {}
        local function sweepCandy(myEpoch)
            if CFG.HalloweenCandy == false then return false end
            local _, r = parts()
            if not r then return false end
            local did, t0, n0 = false, os.clock(), nil
            while os.clock() - t0 < 1.5 and not stale(myEpoch) and huntOn() do
                local spots, now = candySpots(), os.clock()
                n0 = n0 or #spots
                local _, r2 = parts()
                if not r2 then break end
                local best, bd = nil, 800
                for _, s in ipairs(spots) do
                    if now >= (M.candySkip[s.key] or 0) then
                        local d = (s.pos - r2.Position).Magnitude
                        if d < bd then best, bd = s, d end
                    end
                end
                if not best then break end
                if not did then
                    did = true
                    releasePile()
                    setState("CANDY")
                    M.note = string.format("candy on the floor - %d pieces, walking through them", #spots)
                    say(M.note)
                end
                local stand = best.pos + Vector3.new(0, 2, 0)
                flyTo(stand, { portal = false, arrive = 2 })
                lockAt(stand)
                task.wait(0.15)                         -- the game's own client claims it (a frame is enough)
                M.candyTries[best.key] = (M.candyTries[best.key] or 0) + 1
                if M.candyTries[best.key] >= 3 then
                    M.candySkip[best.key], M.candyTries[best.key] = os.clock() + 30, nil
                end
            end
            if did then
                local left = #candySpots()
                local got = math.max(0, (n0 or 0) - left)
                M.tally.candy = (M.tally.candy or 0) + got
                if got > 0 then
                    print(string.format("[NexusStella] halloween: candy - %d pieces picked up, %d still lying", got, left))
                end
            end
            return did
        end

        -- ---------- one step ----------
        -- true = busy here; false = nothing here (M.why says why; the
        -- director takes the next server, or waits with hop off).
        function M.step(myEpoch)
            listen()
            if not M.probed then
                M.probed = true
                task.spawn(function()
                    task.wait(4)                        -- the world streams in first
                    M.dumped = dumpScripts()
                    probe("the first run")
                end)
            end
            local now = os.clock()
            if now - (M.tokensAt or 0) > 15 then
                M.tokensAt = now
                pcall(readTokens)
            end
            local _, r = parts()
            if not r then return true end

            -- 0. Whose enemies are whose (eventWatch), and the boss's domain
            -- only when the portal's sound was YOUR jump.
            eventWatch(r, now)
            if M.bossSound then
                local b = M.bossSound
                if b.from and (r.Position - b.from).Magnitude > 1000 then
                    M.domain = { since = now, seen = now, at = r.Position }
                    M.bossSound = nil
                elseif now - b.at > 8 then
                    M.bossSound = nil                   -- someone else's portal
                end
            end
            if M.domain and not inDomain(r) then
                M.domain = nil
                print("[NexusStella] halloween: back from the boss's domain")
            end

            -- 1. What came at me: fought first, where it stands.
            if #mineBuild() > 0 then
                activeName = "Halloween"
                M.note = M.domain and "the boss's domain - fighting" or "fighting what your door sent"
                say(M.note)
                local k0 = stats.kills
                fight({ name = "Halloween", build = mineBuild, breakIf = function() return not huntOn() end }, nil)
                M.tally.kills += math.max(0, stats.kills - k0)
                if M.domain then M.domain.seen = os.clock() end
                return true
            end
            -- 1b. The ghost that stole your treat: chased. 1c. Candy lying: walked through.
            if chaseGhost(myEpoch) then return true end
            M.ghost = nil
            if sweepCandy(myEpoch) then return true end
            if M.domain then
                if os.clock() - M.domain.seen > 25 then
                    M.domain = nil
                    print("[NexusStella] halloween: nothing left in the domain")
                else
                    M.note = "the Hell Rider's domain - waiting for it"
                    say(M.note)
                    setState("WAIT")
                    task.wait(0.25)
                    return true
                end
            end

            -- 2. A door's event running: the treat, the portal, or its end.
            local moon = moonUp()
            -- Its conversation tapped through (and for 20 s after its event
            -- was last seen: a closing line outlives the event).
            if M.door then M.doorSeen = now end
            if now - (M.doorSeen or -1e9) < 20 then talk() end
            if M.door then
                local d = M.door
                if d.done or not (d.inst and d.inst.Parent) or now - d.at > DOOR_MAX then
                    M.door = nil
                else
                    if not d.accepted and now - d.at > 2 and d.kind ~= "boss" then
                        d.accepted = true
                        local ev = remotes()
                        if ev then pcall(function() ev:FireServer("AcceptReward") end) end
                    end
                    M.note = string.format("door: %s (%s) - %.0fs", tostring(d.event), d.kind, now - d.at)
                    say(M.note)
                    if d.kind ~= "boss" then
                        setState("DOOR")
                        task.wait(0.25)
                        return true
                    end
                end
            end
            -- The Hell Rider's portal (anyone's hellfire door).
            if CFG.HalloweenBoss ~= false then
                local pt = portal()
                if pt then
                    releasePile()
                    setState("PORTAL")
                    M.note = "a hellfire door - into the Hell Rider's portal"
                    say(M.note)
                    if (r.Position - pt).Magnitude > 8 then flyTo(pt + Vector3.new(0, 1, 0)) end
                    if stale(myEpoch) then return true end
                    local from = r.Position
                    local t0 = os.clock()
                    while os.clock() - t0 < 5 and not M.domain and not stale(myEpoch) do
                        lockAt(pt)
                        task.wait(0.1)
                        -- Moved far in a blink = the game took you through.
                        local _, r2 = parts()
                        if r2 and (r2.Position - from).Magnitude > 1000 then
                            M.domain = { since = os.clock(), seen = os.clock(), at = r2.Position }
                            print("[NexusStella] halloween: taken through the portal (moved " .. math.floor((r2.Position - from).Magnitude) .. " studs)")
                        end
                    end
                    if not M.domain then M.portalAt = 0 end    -- it did not take: not again
                    return true
                end
            end

            -- 3. The Harvest Moon: the doors.
            if moon and CFG.HalloweenDoors ~= false then
                local list = doorList()
                for _, d in ipairs(list) do rememberDoor(d.pos) end
                local d = pickDoor(list, r.Position, now, serverNow())
                if d then
                    knock(d, myEpoch)
                    return true
                end
                if #list == 0 then
                    -- None here: the game's ride (once a moon), else a saved spot.
                    local hour = os.date("!%Y%m%d%H")
                    if not M.tpTried[hour] then
                        M.tpTried[hour] = true
                        local ev = remotes()
                        if ev then
                            M.note = "the Harvest Moon - asking the game for its teleport to the doors"
                            say(M.note)
                            pcall(function() ev:FireServer("AcceptEventTeleport") end)
                            task.wait(5)
                            return true
                        end
                    end
                    local best, bd = nil, math.huge
                    for _, p in ipairs(doorSpots()) do
                        local v = Vector3.new(p[1], p[2], p[3])
                        local dist = (v - r.Position).Magnitude
                        if dist < bd and dist > 200 then best, bd = v, dist end
                    end
                    if best then
                        releasePile()
                        setState("FLY")
                        M.note = "to where the doors were last moon"
                        say(M.note)
                        flyTo(best + Vector3.new(0, 20, 0))
                        task.wait(1)
                        return true
                    end
                else
                    -- Every door cooling: a pumpkin close by meanwhile, else wait.
                    local w = soonestCool(list, serverNow())
                    local c = CFG.HalloweenPumpkins ~= false and nearestPumpkin(pumpkins(), r.Position, 800)
                    if c then
                        smash(c, myEpoch)
                        return true
                    end
                    M.note = w and string.format("every door here cooling - the next in %.0fs", w) or "every door here is busy"
                    say(M.note)
                    setState("WAIT")
                    task.wait(0.5)
                    return true
                end
            end

            -- 4. The pumpkins.
            if CFG.HalloweenPumpkins ~= false then
                local c = nearestPumpkin(pumpkins(), r.Position)
                if c then
                    smash(c, myEpoch)
                    return true
                end
            end

            -- 5. None to smash. Every pumpkin in the server is in PumpkinHunt
            -- (none streamed away), so none here = none in this server.
            if moon and CFG.HalloweenDoors ~= false then
                M.note = "the Harvest Moon - no door and no pumpkin near - waiting"
                say(M.note)
                setState("WAIT")
                task.wait(0.5)
                return true
            end
            local by, total, has = M.census()
            M.why = (not has) and "no PumpkinHunt in this server"
                or (CFG.HalloweenRareOnly == true and CFG.HalloweenPumpkins ~= false)
                    and string.format("no rare pumpkin here (%d ordinary left alone)", tonumber(by.Idle) or 0)
                or string.format("every pumpkin here is smashed (%d)", total)
            if CFG.HalloweenTour == false then
                -- Stay: they come back.
                M.note = M.why .. " - waiting for them to come back"
                say(M.note)
                setState("WAIT")
                task.wait(1)
                return true
            end
            return false
        end

        M._t = {
            pumpkinName = pumpkinName, pickDoor = pickDoor, soonestCool = soonestCool,
            idle = idle, variant = variant, pickPumpkin = pickPumpkin, tokenIds = tokenIds, eventKind = eventKind, wayOrder = wayOrder,
            kindDropped = kindDropped, talkPick = talkPick, talk = talk, bornRule = bornRule, candyOf = candyOf,
            isMine = isMine, eventWatch = eventWatch,
        }
    end
    build()
end

-- =========================================================
-- SEA EVENTS
-- =========================================================
-- THE SEA EVENTS HUNT (HuntKind "seaevents", Third Sea; user, 2026-10-09).
-- The Prehistoric hunt's boat (bought at Tiki's back dealer, you at the
-- wheel, driven by its pivot) ALWAYS TRAVELS (user, 2026-10-12: "no staying
-- in one place circling ... keep travelling the way Prehistoric or Mirage
-- travel"): the same wheel, the same steering (Travel & boat: your keys, or
-- auto - west, the heading wandering, out to SeaSearchTo, SeaTurnBack left,
-- SeaLeg2 more), only where the Prehistoric hunt would hop it turns again
-- and sails on - round a triangle far out, every side of it Danger 6. Sea
-- events come to a boat that is near, moving or not (the wiki). What comes:
--   FOUGHT, each its own switch   Sea Beast, Rumbling Waters (three beasts),
--                                 Terrorshark, Piranha (Shark off by default)
--   FLED, always                  ship raids: the pirate brigades, the Fish
--                                 Boat and its crew, the haunted ships (user:
--                                 slow, and they break the boat)
--   THE LEVIATHAN                 its own switch: on = only the Leviathan
--                                 (LeviFight; user, 2026-10-09 - THE LEVIATHAN, below)
-- A fight: off the seat, the boat held BoatLift up (out of the waves), one
-- target at a time - the nearest, kept until it dies.
--   SEA BEAST   workspace.SeaBeasts, no Humanoid: its HP is a Health value,
--               the HealthBBG text or an attribute (the hubs read all three;
--               the first beast writes which to workspace/bff_beast_probe.txt).
--               Under the water = unhittable: wait over where it went, cast
--               nothing. Up: hover BeastHeight over the sea, every ready key
--               of every weapon you carry (SeaEvKeys) and the M1 between,
--               aimed AT it - the silent aim follows its body every frame.
--               HOW A MOVE LANDS (the decompiled client v4623, 2026-10-09):
--               a skill (and a fruit's M1) sends ReplicatedStorage.Mouse's
--               Hit - the game's own table, answered with the target while
--               casting (SILENT AIM); a gun reads the PlayerMouse (the hook
--               there); a move casting its own camera ray finds the root,
--               made 60 a side on your client (every public sea-event
--               script does), the camera 90 off so it is never inside it.
--               Transformed (a fruit's rig on you), the game refuses every
--               other weapon's key: only that fruit's moves are fired.
-- THE LOADOUT (user, 2026-10-09: points in fruit + melee - Kitsune, Dragon
-- Talon). Kitsune FORM first (V pressed for you, off the seat): its M1 tested
-- per class - Sea Beasts / Terrorshark-Piranha-Shark - credited by the
-- target's HP; it hurts them (2 hits) = form for that class; 20 s and 6 M1s
-- without = out of form, untransformed Kitsune + your fighting style (only
-- SeaEvWeapons' types). In form every fight is the HP-credited caster; out
-- of form a fish is the farm's own fight (Dragon Talon's remote-hit M1).
-- Re-tested every 5th target. The radio: auto / form always / never.
-- EVERY READY KEY, AT ONCE (user, 2026-10-09): pressed the moment the game
-- takes it (not Busy / stunned / another move Holding - its own gates), the
-- next one the frame this one's bar starts or the game goes busy with it (a
-- long move - Kitsune Z / X - starts its bar at its END), never into it; a refused press retried in 3 s;
-- V never on a transformation fruit, on for the rest; mastery-locked keys
-- skipped. THE WATER AS ROCK: every sea fight sets a floor (the sea's top + 4)
-- the lock never goes under, swimming off, a knockback / pull not adopted.
-- DODGING (a Terrorshark / Piranha / Shark): round it all the time, the
-- direction flipping, the aim held on it; up when it starts an attack (a new
-- animation that does not loop), charges at you or leaps.
--               Which key and whose M1 hurt it is LEARNED from its HP (the
--               vent caster, P.sea.ventCast, credited by HP); nothing lands
--               for 6 s = in close.
--   TERRORSHARK / PIRANHA / SHARK   Humanoid enemies: the farm's own fight,
--               where they swim, FishHeight over them, M1 AND every skill
--               whatever the Attack page says.
-- THE COUNT (user: the Spy's cooldown - 20 or more KILLED sea events after a
-- Frozen Dimension, the wiki). One event = one group: the same kind seen
-- within 20 s of each other (five piranhas = one event, the wiki; three
-- beasts = Rumbling Waters = one). Counted when every member is gone and at
-- least one was KILLED (its HP read 0, or gone at 10% or less) - under-counted
-- rather than over. Kept in workspace/bff_sea_events.json. The Spy is asked
-- (read only, CommF_ "InfoLeviathan" "1") at the start, after each count and
-- every 5 min: his word is the truth, the count a guide.
-- Never the next server. Only P.seaev leaves the block.
do
    local function build()
        local S = P.sea
        local SE: { [string]: any } = {
            note = "off", mode = "-", cur = nil, lockPart = nil, parkAt = nil, parkBoat = nil,
            members = {}, groups = {}, shift = 0, wrong = 0,
            count = { total = 0, kinds = {}, since = os.time(), log = {} },
            learn = {}, learnFish = {}, spy = nil, last = "-", fights = 0, flees = 0, seenNames = {},
        }
        P.seaev = SE
        local FILE, PROBE = "NexusStella/sea_events.json", "NexusStella/beast_probe.txt"
        local HS = game:GetService("HttpService")
        local UP = Vector3.new(0, 1, 0)
        local FISH = { Terrorshark = true, Piranha = true, Shark = true }
        local SHIP_WORDS = { "brigade", "fishboat", "fish boat", "fish crew", "ghost", "haunted" }
        local KEYS5 = { "Z", "X", "C", "V", "F" }
        local GROUP_GAP, DONE_WAIT = 20, 5     -- s: a group's members; quiet this long = over
        local RANGE = 1500                     -- studs: events near the boat

        -- ---------- the arithmetic (pure: tools/seaev_test.py) ----------
        local function flat(v) return Vector3.new(v.X, 0, v.Z) end

        -- "12,500/100,000" -> 12500, 100000.
        local function parseHP(t)
            if type(t) ~= "string" then return nil end
            local s = (string.gsub(t, "[,%s]", ""))
            local a, b = string.match(s, "([%d%.]+)/([%d%.]+)")
            return tonumber(a), tonumber(b)
        end

        -- What a name in workspace.Enemies is to this hunt.
        local function kindOf(name)
            if type(name) ~= "string" then return nil end
            if string.find(string.lower(name), "terrorshark", 1, true) then return "Terrorshark" end
            if string.find(name, "Piranha", 1, true) then return "Piranha" end
            local low = string.lower(name)
            for _, w in ipairs(SHIP_WORDS) do
                if string.find(low, w, 1, true) then return "ship" end
            end
            if name == "Shark" then return "Shark" end
            return nil
        end

        -- Three beasts or more = Rumbling Waters (the wiki: "composed of three").
        local function beastKind(size) return (size >= 3) and "Rumbling Waters" or "Sea Beast" end
        local function groupLabel(g) return (g.base == "beast") and beastKind(g.size) or g.base end

        -- A member joins the newest open group of its kind that saw one alive
        -- within GROUP_GAP s; else a new group.
        local function joinGroup(groups, base, now)
            for i = #groups, 1, -1 do
                local g = groups[i]
                if g.base == base and not g.closed and now - g.lastSeen <= GROUP_GAP then return g end
            end
            local g = { base = base, size = 0, killed = 0, lastSeen = now, closed = false }
            table.insert(groups, g)
            return g
        end

        -- A member no longer alive: "killed" (its HP read 0, or it went at 10%
        -- or less - a beast sinks the moment it dies, before the 0 is read)
        -- or "lost" (went with HP left, or HP never read); nil = alive.
        local function verdict(hpZero, gone, frac)
            if hpZero then return "killed" end
            if gone then return (frac ~= nil and frac <= 0.1) and "killed" or "lost" end
            return nil
        end

        -- Over when nothing of it has lived for DONE_WAIT s: "count" with a
        -- kill, else "lost"; nil = still on.
        local function groupOver(g, alive, now)
            if alive > 0 then
                g.lastSeen = now
                return nil
            end
            if now - g.lastSeen < DONE_WAIT then return nil end
            return (g.killed > 0) and "count" or "lost"
        end

        local function fleeDir(pos, threat)
            local d = flat(pos - threat)
            if d.Magnitude < 1 then return Vector3.new(1, 0, 0) end
            return d.Unit
        end

        -- Clear of a ship raid (inside twice fleeTo, not fleeing): the boat
        -- goes on, never toward it. nil = the way it faces does not close on
        -- the ship (the wheel's own steering, untouched); one that does loses
        -- the part that closes - along the ship's side; straight at it =
        -- square to it.
        local function clearDir(look, pos, threat)
            local away, f = flat(pos - threat), flat(look)
            if away.Magnitude < 1 or f.Magnitude < 0.1 then return nil end
            away, f = away.Unit, f.Unit
            local closing = -f:Dot(away)
            if closing <= 0 then return nil end
            local side = f + away * closing
            if side.Magnitude < 0.05 then return Vector3.new(-away.Z, 0, away.X) end
            return side.Unit
        end

        -- The wheel with the nearest threat `d` studs off: "flee" inside
        -- fleeTo (fleeTo + 300 once fleeing, so it does not flicker); a ship
        -- still within twice that = "clear" (going on, never toward it);
        -- else "travel". Never stopped (user, 2026-10-12).
        local function wheelMode(d, kind, fleeing, fleeTo)
            if d == nil then return "travel" end
            if d < fleeTo or (fleeing and d < fleeTo + 300) then return "flee" end
            if kind == "ship" and d < fleeTo * 2 then return "clear" end
            return "travel"
        end

        -- THE TRAVEL'S LEGS (auto steering): the Prehistoric search's own legs
        -- (P.sea's searchLeg - out to `to` m, `back` deg left, `leg2` m more),
        -- but never the next server: where it would hop, `back` deg left again
        -- and `leg2` m more, again and again (1,000 m a side at least - sail
        -- on 0 is the Prehistoric hunt's "hop at the turn"). With 120 deg the
        -- sides close into a triangle far out.
        local function travelLeg(st, meters, odoM, to, back, leg2)
            local side = math.max(tonumber(leg2) or 0, 1000)
            local l = S.searchLeg(st, meters, odoM, to, back, side)
            if l ~= "hop" then return l end
            st.odo0, st.base = odoM, (st.base or 0) + back       -- (a hop is only ever on leg 2)
            return "turn"
        end

        -- The Spy's answer (read as one public hub reads it, 2026).
        local function spyText(code)
            if code == 1 then return "on cooldown - \"I don't know anything yet\"" end
            if code == 2 or code == 3 or code == 4 then
                return "past the cooldown - takes fragments (stage " .. (code - 1) .. ")"
            end
            if code == 5 then return "\"the Leviathan is out there\"" end
            return "answered " .. tostring(code)
        end

        -- ---------- what the game shows ----------
        local function huntOn() return CFG.Hunt and CFG.HuntKind == "seaevents" end
        SE.huntOn = huntOn
        -- A sea fight may run: the sea events hunt, or the Leviathan switch with one up.
        local function fightAllowed()
            return P.running and (huntOn() or (CFG.LeviFight == true and SE.levi ~= nil
                and (SE.levi.active == true or SE.levi.holdUntil ~= nil)))
        end

        -- The sea plane's middle (the surfaced test's reference, the hubs')
        -- and the water's top (a boat's water line; else the plane's top as
        -- walk on water sets it: Size.Y 112).
        local function seaRef()
            local map = workspace:FindFirstChild("Map")
            local p = map and map:FindFirstChild("WaterBase-Plane")
            return (p and p:IsA("BasePart")) and p.Position.Y or nil
        end
        local function surfaceY()
            if S.drive and S.drive.waterY then return S.drive.waterY end
            local y = seaRef()
            return y and (y + 56) or 0
        end
        -- The sea's TOP as the slab stands now (walk on water keeps it at the
        -- surface, Size.Y 112): what a sea fight never goes under.
        local function seaTop()
            local map = workspace:FindFirstChild("Map")
            local p = map and map:FindFirstChild("WaterBase-Plane")
            if p and p:IsA("BasePart") then
                local ok, sz = pcall(function() return p.Size end)
                if ok and sz then return p.Position.Y + sz.Y / 2 end
                return p.Position.Y + 56
            end
            return surfaceY()
        end

        local function beastRoot(m)
            local r = m:FindFirstChild("HumanoidRootPart")
            if r and r:IsA("BasePart") then return r end
            if m:IsA("Model") and m.PrimaryPart then return m.PrimaryPart end
            return m:FindFirstChildWhichIsA("BasePart", true)
        end

        -- A beast's HP: its Health value, its HealthBBG text, its attribute.
        local function beastHP(m)
            local hv = m:FindFirstChild("Health")
            if hv and hv:IsA("ValueBase") then
                local mx = m:FindFirstChild("MaxHealth")
                local max = (mx and mx:IsA("ValueBase")) and tonumber(mx.Value) or tonumber(m:GetAttribute("MaxHealth"))
                return tonumber(hv.Value), max, "its Health value"
            end
            local bbg = m:FindFirstChild("HealthBBG", true)
            if bbg then
                for _, d in ipairs(bbg:GetDescendants()) do
                    if d:IsA("TextLabel") then
                        local a, b = parseHP(d.Text)
                        if a then return a, b, "its HealthBBG text" end
                    end
                end
            end
            local a = tonumber(m:GetAttribute("Health"))
            if a then return a, tonumber(m:GetAttribute("MaxHealth")), "its Health attribute" end
            -- The Leviathan's parts carry a Humanoid (the game's SyncLeviathan
            -- animates them): its Health, the last resort.
            local hum = m:FindFirstChildOfClass("Humanoid")
            if hum then return tonumber(hum.Health), tonumber(hum.MaxHealth), "its Humanoid" end
            return nil, nil, "not found"
        end
        local function hpOf(m)
            local ok, hp = pcall(beastHP, m)
            return ok and hp or nil
        end

        local function beasts()
            local f = workspace:FindFirstChild("SeaBeasts")
            local out = {}
            for _, m in ipairs(f and f:GetChildren() or {}) do
                -- "SeaBeast1".. only: the Leviathan's parts live here too.
                if string.find(string.lower(tostring(m.Name)), "seabeast", 1, true) then
                    local root = beastRoot(m)
                    local ok, hp, max, src = pcall(beastHP, m)
                    if root and ok then
                        table.insert(out, { model = m, root = root, hp = hp, max = max, src = src, kind = "beast" })
                    end
                end
            end
            return out
        end

        -- Where the hunt is: your boat (it stays at sea when you die), else you.
        local function home()
            local b = S.myBoat()
            if b and b.Parent then
                local ok, cf = pcall(function() return b:GetPivot() end)
                if ok and cf then return cf.Position end
            end
            local _, r = parts()
            return r and r.Position or nil
        end
        local function near(pos, a, b, dist)
            return (a ~= nil and flat(pos - a).Magnitude <= dist) or (b ~= nil and flat(pos - b).Magnitude <= dist)
        end

        -- ---------- the probe ----------
        local function probeAdd(text)
            SE.probeText = (SE.probeText and (SE.probeText .. "\n") or "") .. text
            if writefile then pcall(writefile, PROBE, SE.probeText) end
        end
        local function probeBeast(x)
            if SE.probed then return end
            SE.probed = true
            local m = x.model
            local out = { "[sea beast] " .. os.date("!%Y-%m-%d %H:%M:%S") .. "Z  " .. m:GetFullName() .. " (" .. m.ClassName .. ")" }
            local ok, a = pcall(function() return m:GetAttributes() end)
            local t = {}
            if ok and type(a) == "table" then
                for k, v in pairs(a) do table.insert(t, tostring(k) .. "=" .. tostring(v)) end
            end
            table.insert(out, "attributes: " .. table.concat(t, ", "))
            local n = 0
            for _, d in ipairs(m:GetDescendants()) do
                if not d:IsA("BasePart") and n < 80 then
                    n += 1
                    local v = ""
                    pcall(function()
                        if d:IsA("ValueBase") then v = " = " .. tostring(d.Value)
                        elseif d:IsA("TextLabel") then v = " text '" .. tostring(d.Text) .. "'"
                        elseif d:IsA("Animation") then v = " " .. tostring(d.AnimationId) end
                    end)
                    table.insert(out, "  " .. d:GetFullName() .. " (" .. d.ClassName .. ")" .. v)
                end
            end
            local ref = seaRef()
            table.insert(out, string.format("read: HP %s / %s from %s  ·  root %s at Y %.0f  ·  sea plane Y %s",
                tostring(x.hp), tostring(x.max), tostring(x.src), x.root.Name, x.root.Position.Y, tostring(ref)))
            probeAdd(table.concat(out, "\n"))
            print("[NexusStella] seaev: first Sea Beast - HP from " .. tostring(x.src) .. " (all of it: workspace/" .. PROBE .. ")")
        end
        -- A name near the boat this hunt does not know: said once.
        local function newName(n, where)
            if SE.seenNames[n] then return end
            SE.seenNames[n] = true
            print("[NexusStella] seaev: near the boat, unknown here: " .. n .. " (" .. where .. ") - left alone")
            probeAdd("[new name] " .. n .. "  in " .. where)
        end

        -- ---------- the count ----------
        local function save()
            if not writefile then return end
            pcall(function()
                writefile(FILE, HS:JSONEncode({
                    total = SE.count.total, kinds = SE.count.kinds, since = SE.count.since,
                    log = SE.count.log, learn = SE.learn, learnFish = SE.learnFish,
                }))
            end)
        end
        local function load()
            if not (readfile and isfile) then return end
            local ok, d = pcall(function()
                if not isfile(FILE) then return nil end
                return HS:JSONDecode(readfile(FILE))
            end)
            if not (ok and type(d) == "table") then return end
            SE.count.total = math.max(0, math.floor(tonumber(d.total) or 0))
            SE.count.since = tonumber(d.since) or SE.count.since
            for k, v in pairs(type(d.kinds) == "table" and d.kinds or {}) do
                if type(k) == "string" and tonumber(v) then SE.count.kinds[k] = math.floor(tonumber(v)) end
            end
            for _, s in ipairs(type(d.log) == "table" and d.log or {}) do
                if type(s) == "string" and #SE.count.log < 8 then table.insert(SE.count.log, s) end
            end
            if P.learnClean then SE.learn, SE.learnFish = P.learnClean(d.learn), P.learnClean(d.learnFish) end
        end
        load()

        function SE.reset()
            SE.count = { total = 0, kinds = {}, since = os.time(), log = {} }
            SE.goalHit = false
            save()
            SE.last = "count reset to 0"
            print("[NexusStella] seaev: the count is back to 0")
        end

        local spyAsk
        local function addCount(label)
            local c = SE.count
            c.total += 1
            c.kinds[label] = (c.kinds[label] or 0) + 1
            table.insert(c.log, 1, string.format("%s %s", os.date("%H:%M"), label))
            while #c.log > 8 do table.remove(c.log) end
            save()
            local goal = math.max(1, math.floor(tonumber(CFG.SeaEvGoal) or 20))
            SE.last = string.format("%s done - counted (%d of %d)", label, c.total, goal)
            print("[NexusStella] seaev: " .. SE.last)
            if c.total == goal then
                SE.goalHit = true
                S.notify(goal .. " sea events - the Spy should take fragments again")
            end
            task.spawn(function() pcall(spyAsk) end)
        end

        function spyAsk()
            if SE.spyBusy then return end
            SE.spyBusy, SE.spyAt = true, os.clock()
            local cf = commF()
            local ok, res = pcall(function() return cf and cf:InvokeServer("InfoLeviathan", "1") end)
            SE.spyBusy = false
            local code = ok and tonumber(res) or nil
            local before = SE.spy and SE.spy.code
            -- "Past the cooldown at N" stays until he is on cooldown again.
            local overAt = (code ~= 1) and SE.spy and SE.spy.overAt or nil
            SE.spy = { code = code, at = os.clock(), overAt = overAt,
                text = ok and spyText(code) or ("not answered (" .. tostring(res) .. ")") }
            if before == 1 and code ~= nil and code ~= 1 then
                SE.spy.overAt = SE.count.total
                print(string.format("[NexusStella] seaev: the Spy is past his cooldown - at %d counted sea events", SE.count.total))
                S.notify("The Spy takes fragments again")
            end
        end
        SE.spyAsk = spyAsk

        -- ---------- the groups, every step ----------
        local function remember(x, now)
            local m = SE.members[x.model]
            if not m then
                local g = joinGroup(SE.groups, x.kind, now)
                g.size += 1
                m = { group = g, kind = x.kind, hum = x.hum }
                SE.members[x.model] = m
                print(string.format("[NexusStella] seaev: %s up (%s, %d in it)", (x.kind == "beast") and "a Sea Beast" or x.kind,
                    groupLabel(g), g.size))
                if x.kind == "beast" then probeBeast(x) end
            end
            m.group.lastSeen = now
            if x.hp then m.hp = x.hp end
            if x.max then m.max = x.max end
            return m
        end

        -- Everything near: { fights, threats }. Each entry { model, root, kind,
        -- pos, hum?, fight }. Members judged, groups closed and counted.
        local function scan(now)
            local h = home()
            local _, r = parts()
            local me = r and r.Position or nil
            local live, fights, threats, seen = {}, {}, {}, {}
            local function consider(x)
                live[x.model] = x
                x.member = remember(x, now)
                table.insert(seen, x)
            end
            for _, x in ipairs(beasts()) do
                if (x.hp == nil or x.hp > 0) and near(x.root.Position, h, me, RANGE) then consider(x) end
            end
            for _, e in ipairs(liveEnemies(nil)) do
                local k = kindOf(e.name)
                if FISH[k] and near(e.root.Position, h, me, RANGE) then
                    if not (P.randomSkip[e.model] and now < P.randomSkip[e.model]) then
                        consider({ model = e.model, root = e.root, hum = e.hum, name = e.name, kind = k })
                    end
                end
            end
            -- Named once every member is in: the third beast makes the first
            -- two Rumbling Waters too.
            for _, x in ipairs(seen) do
                x.label = groupLabel(x.member.group)
                x.pos = x.root.Position
                x.fight = (CFG.SeaEvFight or {})[x.label] == true
                table.insert(x.fight and fights or threats, x)
            end
            -- Ship raids, any shape (a boat model, its crew): always fled -
            -- seen out to twice FleeTo (kept away from, not only run from).
            local shipRange = math.max(RANGE, (tonumber(CFG.FleeTo) or 1500) * 2 + 300)
            local ef = workspace:FindFirstChild("Enemies")
            for _, m in ipairs(ef and ef:GetChildren() or {}) do
                local n = cleanName(m)
                local k = kindOf(n)
                local ok, cf = pcall(function() return m:GetPivot() end)
                local pos = ok and cf and cf.Position or nil
                if pos and k == "ship" and near(pos, h, me, shipRange) then
                    table.insert(threats, { model = m, kind = "ship", label = n, pos = pos })
                elseif pos and not k and near(pos, h, me, RANGE) then
                    newName(n, "workspace.Enemies")
                end
            end
            local sb = workspace:FindFirstChild("SeaBeasts")
            for _, m in ipairs(sb and sb:GetChildren() or {}) do
                if not string.find(string.lower(tostring(m.Name)), "seabeast", 1, true) then
                    newName(tostring(m.Name), "workspace.SeaBeasts")
                end
            end
            -- Judge the members: alive (near, HP left), killed, or lost.
            local alive = {}
            for model, m in pairs(SE.members) do
                local g = m.group
                if live[model] then
                    alive[g] = (alive[g] or 0) + 1
                elseif not m.out then
                    local gone = model.Parent == nil
                    local hpZero
                    if m.hum then
                        hpZero = m.hum.Health <= 0
                    else
                        -- Read even when gone: its last value is still on it.
                        local hp = hpOf(model)
                        if hp then m.hp = hp end
                        hpZero = hp ~= nil and hp <= 0
                    end
                    -- Alive but left far behind (the boat fled): out of this event.
                    local far = not gone and not hpZero
                    local frac = (m.hp and m.max and m.max > 0) and (m.hp / m.max) or nil
                    local v = verdict(hpZero, gone or far, frac)
                    if v then
                        m.out = v
                        if v == "killed" then g.killed += 1 end
                    end
                end
            end
            for i = #SE.groups, 1, -1 do
                local g = SE.groups[i]
                if not g.closed then
                    local over = groupOver(g, alive[g] or 0, now)
                    if over then
                        g.closed = true
                        for model, m in pairs(SE.members) do
                            if m.group == g then SE.members[model] = nil end
                        end
                        if over == "count" then
                            addCount(groupLabel(g))
                        else
                            SE.last = groupLabel(g) .. " gone without a kill - not counted"
                            print("[NexusStella] seaev: " .. SE.last)
                        end
                    end
                end
            end
            while #SE.groups > 30 do table.remove(SE.groups, 1) end
            return fights, threats
        end

        -- ---------- the boat ----------
        -- Off the seat; the boat held BoatLift up while you fight.
        local function leaveBoat()
            S.stopDrive()
            local b = S.boat or S.myBoat()
            local lift = tonumber(CFG.BoatLift) or 0
            if b and b.Parent and lift > 0 and SE.parkBoat ~= b then
                local p = b:GetPivot().Position
                local wy = (S.drive and S.drive.waterY) or p.Y
                SE.parkBoat, SE.parkSeat, SE.parkAt = b, S.seatOf(b), Vector3.new(p.X, wy + lift, p.Z)
            end
        end

        -- The boat's water line: its own height, unless it is plainly held up.
        local function waterLine(b)
            local y = b:GetPivot().Position.Y
            local ref = seaRef()
            if ref and y > ref + 56 + 60 then return ref + 56 end
            return y
        end

        -- At the wheel: bought, flown to, sat in. true = driving.
        local function board(myEpoch)
            local b = S.myBoat()
            if not b then
                b = S.buyBoat(myEpoch)
                if not b then
                    SE.buyFails = (SE.buyFails or 0) + 1
                    if SE.buyFails >= 3 then
                        SE.note = "could not buy a boat 3 times (" .. tostring(S.boatNote) .. ") - hunt stopped"
                        P.setHunt(false)
                    end
                    task.wait(1)
                    return false
                end
            end
            SE.buyFails = 0
            local seat = S.seatOf(b)
            if not seat then
                SE.note = b.Name .. " has no VehicleSeat"
                task.wait(1)
                return false
            end
            S.boat, S.seat = b, seat
            if S.drive.boat ~= b then S.drive.boat, S.drive.waterY = b, nil end
            local _, r, h = parts()
            if not (h and h.SeatPart == seat) then
                S.driving = false
                if r and (r.Position - seat.Position).Magnitude > 30 then
                    flying = false
                    S.boatNote = "to your boat"
                    setState("FLY")
                    say(S.boatNote)
                    flyTo(seat.Position + UP * 6, { portal = false })
                    if stale(myEpoch) then return false end
                end
                if not S.sit(seat, myEpoch) then
                    S.boatNote = "could not sit in " .. b.Name .. " - trying again"
                    task.wait(0.5)
                    return false
                end
                for _, d in ipairs(b:GetDescendants()) do
                    if d:IsA("BasePart") then pcall(function() d.CanCollide = false end) end
                end
                S.boatNote = "at the wheel of " .. b.Name
            end
            if not S.driving then
                SE.parkBoat, SE.parkSeat, SE.parkAt = nil, nil, nil     -- the wheel puts it back on the water
                S.drive.waterY = S.drive.waterY or waterLine(b)
                -- As the Prehistoric hunt starts its wheel: the boat goes (your
                -- W / S still start and stop it), a fresh heading picked.
                S.drive.wobbleAt, S.drive.cruise = 0, true
                flying = true
                S.driving, S.everDriven = true, true
            end
            return true
        end

        -- The wheel asks every frame (P.sea's driveTick): away from a ship
        -- raid, or clear of it; nil = the Travel & boat steering as it is
        -- (your keys, or auto) - the Prehistoric and Mirage hunts' own wheel.
        function SE.steer(pos, look)
            if not (P.running and huntOn()) then return nil end
            local fast = math.clamp(tonumber(CFG.SeaSpeed) or 300, 100, 350)
            if SE.mode == "flee" and SE.threatPos then
                return { dir = fleeDir(pos, SE.threatPos), speed = fast }
            end
            if SE.mode == "clear" and SE.threatPos then
                local dir = clearDir(look, pos, SE.threatPos)
                if dir then return { dir = dir, speed = fast } end
            end
            return nil
        end
        S.steerFn = SE.steer

        -- THE TRAVEL, one step (every 0.25 s at the wheel): the meters, the
        -- auto legs (never ending), the line for the panel.
        local function travel(bp)
            local d = S.drive
            local spm = math.max(tonumber(CFG.SeaStudsPerM) or 10, 1)
            local meters = flat(bp - S.TIKI).Magnitude / spm
            local manual = CFG.SeaSteer == "manual"
            SE.danger = S.dangerNow()
            -- Near Tiki again (a new boat): a fresh run, as the Prehistoric hunt.
            if meters < 2000 then d.leg, d.base, d.odo0, d.turns = 1, 0, nil, 0 end
            local where = ""
            if not manual then
                local to = tonumber(CFG.SeaSearchTo) or 17000
                local back, leg2 = tonumber(CFG.SeaTurnBack) or 120, tonumber(CFG.SeaLeg2) or 7000
                local side = math.max(leg2, 1000)
                if travelLeg(d, meters, (d.odo or 0) / spm, to, back, leg2) == "turn" then
                    d.turns = (d.turns or 0) + 1
                    d.want, d.wobbleAt = 0, os.clock() + 20
                    print(string.format("[NexusStella] seaev: %d m from Tiki - %d deg left, %d m more (turn %d)",
                        math.floor(meters), back, side, d.turns))
                end
                where = (d.leg == 2)
                    and string.format("  ·  turn %d: %d of %d m", d.turns or 1,
                        math.floor((d.odo or 0) / spm - (d.odo0 or 0)), side)
                    or string.format(" (of %d)", to)
            end
            return string.format("%s  ·  %d m from Tiki%s  ·  danger %s",
                manual and ("YOU STEER: A/D turn, W go, S stop" .. ((d.cruise == false) and "  (stopped)" or ""))
                    or "travelling",
                math.floor(meters), where, tostring(SE.danger or "?"))
        end

        -- Every frame: the boat held up while you fight; the aim on the
        -- target's body while a move is fired.
        do
            local conn
            conn = RunService.Heartbeat:Connect(function()
                if _G.BFF ~= P then conn:Disconnect() return end
                local b, at = SE.parkBoat, SE.parkAt
                if b and at and P.running and not S.driving and b.Parent then
                    pcall(function()
                        local pv = b:GetPivot()
                        b:PivotTo(CFrame.new(at) * (pv - pv.Position))
                        local seat = SE.parkSeat
                        if seat then
                            seat.AssemblyLinearVelocity = Vector3.zero
                            seat.AssemblyAngularVelocity = Vector3.zero
                        end
                    end)
                end
                -- THE FIGHT'S FRAME (declared below, with the fights): round the
                -- target dodging, the aim held on it the whole fight.
                if SE.fightTick then pcall(SE.fightTick) end
                local lp = SE.lockPart
                if lp and lp.Parent and P.running and os.clock() < aimUntil then
                    P.aimAt, P.aimPart = lp.Position, lp
                end
                -- The hunt off (or the farm stopped) mid-fight: nothing of it stays
                -- - the grown box, the far camera, the lock, the water's floor.
                if not fightAllowed() and (SE.grown or SE.lockPart or SE.camSet or SE.ev or P.floorY) then
                    if SE.fightOff then SE.fightOff() end   -- (declared below, with the fights)
                    SE.camSet = nil
                end
                SE.camSet = P.camDistance ~= nil or nil
            end)
        end

        -- ---------- the fights ----------
        -- TRANSFORMED (the game's own rule, MovesetClientRunner v4623): with a
        -- fruit's rig on the character, every other weapon's key is REFUSED -
        -- only that fruit's moves fire. Fired anyway, they would be learned as
        -- "never hurt it". Rig -> the tool names it allows (Lua patterns).
        local RIGS = {
            Kitsune = "Kitsune", Dragon = "%-Dragon", GasRig = "Gas%-Gas", HydraRig = "Venom",
            TigerRig = "Tiger", YetiRig = "Yeti", Mammoth = "Mammoth%-Mammoth", TRex = "T%-Rex", Phoenix = "Phoenix",
        }
        -- A rig whose fruit you do not carry is not that fruit's form
        -- (2026-10-12, auto V4: a race's own model named like a rig must not
        -- lock every weapon out).
        local function carriesFruit(pat)
            for _, t in ipairs(toolNames()) do
                if string.find(t.Name, pat) then return true end
            end
            return false
        end
        local function formOf()
            local ch = player.Character
            if not ch then return nil end
            for rig, pat in pairs(RIGS) do
                if ch:FindFirstChild(rig) and carriesFruit(pat) then return pat, rig end
            end
            return nil
        end
        local function toolOk(name)
            local pat = formOf()
            return pat == nil or string.find(name, pat) ~= nil
        end

        -- THE HITBOX (every public sea-event script, 2024-26): the target's
        -- HumanoidRootPart made 60 studs a side on YOUR client, see-through,
        -- no collisions - a ray cast from the camera at it (the game's own
        -- aim, for moves that cast their own) and the game's local hit checks
        -- find it; put back when the fight leaves it. Only a part named
        -- HumanoidRootPart: anything else may be the body you see.
        local GROW = Vector3.new(60, 60, 60)
        local function shrink()
            local g = SE.grown
            SE.grown = nil
            if not (g and g.part) then return end
            pcall(function()
                g.part.Size, g.part.CanCollide, g.part.Transparency = g.size, g.collide, g.transp
            end)
        end
        local function grow(root)
            if SE.grown and SE.grown.part == root then return end
            shrink()
            if not (root and root.Name == "HumanoidRootPart") then return end
            local ok = pcall(function()
                local s = root.Size
                SE.grown = { part = root, size = s, collide = root.CanCollide, transp = root.Transparency }
                -- Never smaller: a side already over 60 (the Leviathan's) keeps its length.
                root.Size = Vector3.new(math.max(s.X, GROW.X), math.max(s.Y, GROW.Y), math.max(s.Z, GROW.Z))
                root.CanCollide, root.Transparency = false, 1
            end)
            if not ok then SE.grown = nil end
        end
        SE.shrink = shrink

        -- ---------- EVERY READY KEY (user, 2026-10-09) ----------
        -- "Anything not in cooldown, pressed immediately - Kitsune all but V
        -- (V transforms), Dragon Talon all." A key fires when: its switch is on
        -- (SeaEvKeys), it is not V on a transformation fruit, and the weapon's
        -- mastery has unlocked it (its skill frame's Level against the tool's
        -- Level - what the public hubs read; unreadable = allowed).
        local function transformFruit(name)
            local t = findTool(name)
            if not (t and toolType(t) == "Blox Fruit") then return false end
            for _, pat in pairs(RIGS) do
                if string.find(name, pat) then return true end
            end
            return false
        end
        local function unlocked(name, k)
            local ok, res = pcall(function()
                local kf = player.PlayerGui.Main.Skills[name][k]
                local lv = kf:FindFirstChild("Level")
                if not lv then return true end
                local txt = (lv.ContentText ~= nil and lv.ContentText ~= "") and lv.ContentText or lv.Text or ""
                local req = tonumber(string.match(tostring(txt), "%d+"))
                if not req then return true end
                local t = findTool(name)
                local lvl = t and t:FindFirstChild("Level")
                local cur = (lvl and lvl:IsA("ValueBase")) and tonumber(lvl.Value) or (t and tonumber(t:GetAttribute("Level")))
                if not cur then return true end
                return cur >= req
            end)
            return (not ok) or res ~= false
        end
        local function keyOk(name, k)
            if (CFG.SeaEvKeys or {})[k] ~= true then return false end
            if k == "V" and transformFruit(name) then return false end
            return unlocked(name, k)
        end
        -- RACE V4 uses the same rules on land (P.race.weapons).
        SE.formOf, SE.transformFruit, SE.unlocked = formOf, transformFruit, unlocked

        -- ---------- THE WATER AS ROCK, AND DODGING (user, 2026-10-09) ----------
        -- A sea fight sets P.floorY (the sea's top + 4): the lock never goes
        -- under it - noclip lets you through the slab, and a fish's own height
        -- once took you under with it when it dived. P.keepLock: a knockback /
        -- a pull (under 500 studs) is not adopted - back to the lock. The
        -- Humanoid's Swimming state off. Round every sea target (SeaDodge): a
        -- circle at the ATTACKER'S OWN speed and distance (user, 2026-10-12 -
        -- a Sea Beast / a Terrorshark: BeastDodge* / SharkDodge*, 350 studs/s,
        -- 40-60 off; a Piranha / Shark and the Leviathan: DodgeRadius at
        -- DodgeSpeed), the direction flipping every 1.2-3 s, the aim held on
        -- it; DodgeUp for DodgeTime the moment it starts an attack (a new
        -- animation that does not loop - its wind-up), charges at you (over 60
        -- studs/s toward you) or leaps (its root over the sea + 10, rising).
        local function dodgeOpts(e)
            local o = { r = tonumber(CFG.DodgeRadius) or 30, speed = tonumber(CFG.DodgeSpeed) or 50,
                h = e.h or tonumber(CFG.FishHeight) or 30, up = tonumber(CFG.DodgeUp) or 40, top = seaTop() }
            if e.prof == "beast" then
                o.speed, o.r, o.rMax = tonumber(CFG.BeastDodgeSpeed) or 350, tonumber(CFG.BeastDodgeMin) or 40,
                    tonumber(CFG.BeastDodgeMax) or 60
            elseif e.prof == "shark" then
                o.speed, o.r, o.rMax = tonumber(CFG.SharkDodgeSpeed) or 350, tonumber(CFG.SharkDodgeMin) or 40,
                    tonumber(CFG.SharkDodgeMax) or 60
            end
            return o
        end
        -- Whose circle (fightOn): the Leviathan keeps its own; a Sea Beast; a
        -- Terrorshark; the other fish.
        local function dodgeProf(cls, kind, levi)
            if levi then return "levi" end
            if cls == "beast" then return "beast" end
            return (kind == "Terrorshark") and "shark" or "fish"
        end
        -- Pure (tools/seaev_test.py): the spot this frame. e = the circle's
        -- state. o.r .. o.rMax: the band its distance is kept in - a new one
        -- at random at each flip, gone to at half the speed (no jump).
        local function evadeSpot(e, tp, now, rnd, o)
            local dt = math.clamp(now - (e.lastT or now), 0, 0.1)
            e.lastT = now
            local lo = math.max(math.min(o.r, o.rMax or o.r), 5)
            local hi = math.max(o.r, o.rMax or o.r, lo)
            if now >= (e.flipAt or 0) then
                e.dir = -(e.dir or -1)
                e.flipAt = now + 1.2 + rnd() * 1.8
                if hi > lo then e.rWant = lo + rnd() * (hi - lo) end
            end
            local want = math.clamp(e.rWant or lo, lo, hi)
            local rNow = math.clamp(e.rNow or want, lo, hi)
            local step = o.speed * 0.5 * dt
            e.rNow = rNow + math.clamp(want - rNow, -step, step)
            local r = e.rNow
            e.angle = (e.angle or 0) + e.dir * (o.speed / r) * dt
            local up = (now < (e.dodgeUntil or 0)) and o.up or 0
            local y = math.max(tp.Y, o.top) + o.h + up
            return Vector3.new(tp.X + math.cos(e.angle) * r, y, tp.Z + math.sin(e.angle) * r)
        end
        -- Pure (tools/seaev_test.py): the spot pushed out of each danger's
        -- reach, SIDEWAYS - a ball (an area: its middle c, radius r) or a line
        -- (a beam: from o along dir, half-width w; ahead of o only). Never
        -- down (the water) or up (up does not leave the Leviathan's red area).
        local CLEAR = 15
        local function clearOf(spot, list, margin)
            for _ = 1, 2 do
                for _, d in ipairs(list) do
                    if d.kind == "ball" then
                        local off = Vector3.new(spot.X - d.c.X, 0, spot.Z - d.c.Z)
                        local need = d.r + margin
                        if off.Magnitude < need then
                            local u = (off.Magnitude > 0.5) and off.Unit or Vector3.new(1, 0, 0)
                            spot = Vector3.new(d.c.X + u.X * need, spot.Y, d.c.Z + u.Z * need)
                        end
                    elseif d.kind == "line" then
                        local rel = spot - d.o
                        local t = rel:Dot(d.dir)
                        local perp = rel - d.dir * t
                        local need = d.w + margin
                        if t > 0 and perp.Magnitude < need then
                            local f = Vector3.new(d.dir.X, 0, d.dir.Z)
                            local side = (f.Magnitude > 0.05) and Vector3.new(-f.Z, 0, f.X).Unit or Vector3.new(1, 0, 0)
                            local ps = perp:Dot(side)
                            local q = perp - side * ps
                            local s = math.sqrt(math.max(need * need - q:Dot(q), 0))
                            if ps < 0 then s = -s end
                            spot = spot + side * (s - ps)
                        end
                    end
                end
            end
            return spot
        end
        -- Pure (tools/seaev_test.py): the spot no nearer than `lo` (flat) to
        -- tp - pushed straight out from it, its height kept.
        local function keepOff(spot, tp, lo)
            local off = Vector3.new(spot.X - tp.X, 0, spot.Z - tp.Z)
            if off.Magnitude >= lo then return spot end
            local u = (off.Magnitude > 0.5) and off.Unit or Vector3.new(1, 0, 0)
            return Vector3.new(tp.X + u.X * lo, spot.Y, tp.Z + u.Z * lo)
        end
        local function tracksOf(model)
            local anim = model:FindFirstChildWhichIsA("Animator", true)
            if not anim then return {} end
            local ok, list = pcall(function() return anim:GetPlayingAnimationTracks() end)
            return (ok and type(list) == "table") and list or {}
        end
        -- e.watch: every model to watch (the Leviathan: all its parts - its
        -- head roars while you hit a segment); else the target's.
        local function markPlaying(e)
            for _, m in ipairs(e.watch or { e.model }) do
                for _, t in ipairs(tracksOf(m)) do e.seen[t] = true end
            end
        end
        local animSaid = {}
        -- Is it about to hit? -> why, or nil.
        local function attackWatch(e, me, now, top)
            local tp = e.root.Position
            local vel = Vector3.zero
            pcall(function() vel = e.root.AssemblyLinearVelocity or Vector3.zero end)
            local why = nil
            for _, m in ipairs(e.watch or { e.model }) do
                for _, t in ipairs(tracksOf(m)) do
                    if not e.seen[t] then
                        e.seen[t] = true
                        local looped = true
                        pcall(function() looped = t.Looped end)
                        if not looped then
                            local id = "?"
                            pcall(function() id = tostring(t.Animation.AnimationId) end)
                            why = why or ("attack " .. id)
                            if not animSaid[id] then
                                animSaid[id] = true
                                print("[NexusStella] seaev: " .. tostring(e.name) .. " attack animation " .. id .. " - dodged up")
                            end
                        end
                    end
                end
            end
            local fv = flat(vel)
            if not why and me and fv.Magnitude > 60 then
                local to = flat(me - tp)
                if to.Magnitude > 1 and fv.Unit:Dot(to.Unit) > 0.6 then why = "charge" end
            end
            if not why and top and tp.Y > top + 10 and vel.Y > 20 then why = "leap" end
            return why
        end

        -- The circle, as the "now" line says it: "  ·  round it 40-60 studs at 350/s".
        local function circleText(e)
            if not e then return "" end
            local o = dodgeOpts(e)
            local lo, hi = math.min(o.r, o.rMax or o.r), math.max(o.r, o.rMax or o.r)
            return string.format("  ·  round it %s studs at %d/s",
                (hi > lo) and (math.floor(lo) .. "-" .. math.floor(hi)) or tostring(math.floor(lo)), math.floor(o.speed))
        end

        -- RUMBLING WATERS (three beasts at once; user, 2026-10-12): the circle
        -- round one is pushed out of the others' reach (a ball of
        -- BeastDodgeMin round each) - never round one beast through another.
        -- Pure (tools/seaev_test.py); lists = scan's fights and threats.
        local function beastBalls(x, lists)
            local out, r = {}, tonumber(CFG.BeastDodgeMin) or 40
            for _, list in ipairs(lists) do
                for _, y in ipairs(list) do
                    local root = y.root
                    if y.kind == "beast" and y.model ~= x.model and root and root.Parent then
                        table.insert(out, { kind = "ball", c = root.Position, r = r })
                    end
                end
            end
            return out
        end

        local function fightOff()
            shrink()
            SE.lockPart, SE.ev = nil, nil
            P.camDistance, P.floorY, P.keepLock = nil, nil, nil
            if SE.swimHum then
                local h = SE.swimHum
                SE.swimHum = nil
                pcall(function() h:SetStateEnabled(Enum.HumanoidStateType.Swimming, true) end)
            end
        end
        SE.fightOff = fightOff
        -- A sea fight on target x: its hitbox, the camera off it, the water a
        -- floor, knockback refused, no swimming, the aim on it; the circle -
        -- round a fish, and round a Sea Beast too (user, 2026-10-12: it used
        -- to hover still, 90 over it, and take its hits).
        local function fightOn(x, cls, opts)
            grow(x.root)
            P.camDistance = 90
            P.floorY = seaTop() + 4
            P.keepLock = true
            SE.lockPart = x.root
            local _, _, h = parts()
            if h and SE.swimHum ~= h then
                if pcall(function() h:SetStateEnabled(Enum.HumanoidStateType.Swimming, false) end) then SE.swimHum = h end
            end
            if (cls == "fish" or cls == "beast" or (opts and opts.dodge)) and CFG.SeaDodge then
                if not (SE.ev and SE.ev.root == x.root) then
                    local prof = dodgeProf(cls, x.kind, opts and opts.dodge)
                    SE.ev = { root = x.root, model = x.model, name = x.label or x.kind, angle = math.random() * 2 * math.pi,
                        dir = 1, flipAt = 0, dodgeUntil = 0, seen = setmetatable({}, { __mode = "k" }), prof = prof,
                        h = opts and opts.height or ((prof == "beast") and (tonumber(CFG.BeastHeight) or 90)) or nil,
                        watch = opts and opts.watch or nil, dangers = opts and opts.dangers or nil }
                    markPlaying(SE.ev)       -- what plays already is not an attack starting now
                elseif opts then
                    SE.ev.watch, SE.ev.dangers = opts.watch, opts.dangers     -- a respawned segment watched too
                end
            else
                SE.ev = nil
            end
        end
        -- Every frame of a fight (the heartbeat above): the aim held on the
        -- target; round a fish, up when it attacks.
        function SE.fightTick()
            if not fightAllowed() or S.driving then return end
            local now = os.clock()
            local lp = SE.lockPart
            if lp and lp.Parent then aimUntil = math.max(aimUntil, now + 0.25) end
            local e = SE.ev
            if not (e and e.root and e.root.Parent and CFG.SeaDodge) then return end
            local _, r = parts()
            if now - (e.watchAt or 0) >= 0.05 then
                e.watchAt = now
                local why = attackWatch(e, r and r.Position or nil, now, seaTop())
                if why then
                    e.dodgeUntil = now + (tonumber(CFG.DodgeTime) or 1)
                    e.dir = -(e.dir or 1)
                    SE.dodges = (SE.dodges or 0) + 1
                    SE.lastDodge = why
                end
            end
            local o = dodgeOpts(e)
            local spot = evadeSpot(e, e.root.Position, now, math.random, o)
            -- Out of the reach of what is coming (the Leviathan's red area, its
            -- beam...; Rumbling Waters' other beasts).
            if e.dangers then
                local ok, list = pcall(e.dangers)
                if ok and type(list) == "table" and #list > 0 then
                    local s2 = clearOf(spot, list, CLEAR)
                    if (s2 - spot).Magnitude > 0.5 then SE.lastClear = now end
                    spot = s2
                end
            end
            -- A Sea Beast's band first (the user's 40-60): a push out of another
            -- beast's reach never takes you nearer the one you fight than its Min.
            if e.prof == "beast" then spot = keepOff(spot, e.root.Position, math.min(o.r, o.rMax or o.r)) end
            lockAt(spot, e.root.Position)
        end

        -- ---------- THE SEA CASTER ----------
        -- Every call fires the first READY key of the sea's weapons - the one
        -- in hand first - the moment the game takes it (canCast: not Busy, not
        -- stunned, no move Holding), and returns the frame its bar starts
        -- cooling. Nothing ready: an aimed M1 with the weapon whose M1 hurts it.
        -- Credited by the target's HP over the next second WITHOUT waiting
        -- (v.pend); an M1 counts for the form's test only when no key went off
        -- beside it (solo). A key the game would not take twice: 3 s off.
        local refused = {}
        local function credit(v, now)
            local resolved, hp = {}, v.hp()
            for i = #v.pend, 1, -1 do
                local p = v.pend[i]
                local hit = hp ~= nil and p.hp0 ~= nil and hp < p.hp0 - 0.5
                if hit or now - p.t > (p.m1 and 0.6 or 1.2) then
                    table.remove(v.pend, i)
                    local L = v.learn[p.key] or { casts = 0, closed = 0 }
                    v.learn[p.key] = L
                    L.casts += 1
                    if hit then L.closed += 1 end
                    table.insert(resolved, { key = p.key, hit = hit, m1 = p.m1, solo = p.solo })
                end
            end
            return resolved
        end
        local function seaCast(v)
            v.pend = v.pend or {}
            local now = os.clock()
            local resolved = credit(v, now)
            local held = heldTool()
            local tools = {}
            for _, t in ipairs(toolNames()) do
                if v.toolOk(t.Name) then
                    if held and t.Name == held.Name then table.insert(tools, 1, t) else table.insert(tools, t) end
                end
            end
            local function aimed()
                RunService.Heartbeat:Wait()
                local at = P.aimAt or v.pos
                pcall(aimSwapIn, at, at)
            end
            for _, t in ipairs(tools) do
                for _, k in ipairs(KEYS5) do
                    local rk = t.Name .. " " .. k
                    local rf = refused[rk]
                    if v.keyOk(t.Name, k) and not (rf and now < rf.untilT) and skillReady(t.Name, k) then
                        if not equip(t.Name) then break end
                        if barReady(t.Name, k) ~= false then
                            -- The move before still playing: wait for it (up to 3 s).
                            local tw = os.clock()
                            while os.clock() - tw < 3 and not canCast() do RunService.Heartbeat:Wait() end
                            if not canCast() then return nil, resolved end
                            local hp0 = v.hp()
                            local w = (CFG.Weapons or {})[t.Name]
                            local hold = (w and w.hold and w.hold[k]) or 0.05
                            aimUntil = math.max(aimUntil, os.clock() + hold + 1)
                            holdKey(KEYCODE[k], hold, aimed)
                            cdOf(t.Name, k).lastCast = os.clock()
                            stats.casts += 1
                            -- Started = its bar cooling OR the game went busy with it
                            -- (a long move - Kitsune Z / X - starts its bar at the END).
                            local tf, started = os.clock(), false
                            repeat
                                RunService.Heartbeat:Wait()
                                if not canCast() then started = true end
                            until started or barReady(t.Name, k) == false or os.clock() - tf > 0.4
                            if started or barReady(t.Name, k) ~= true then
                                refused[rk] = nil
                                for _, p in ipairs(v.pend) do
                                    if p.m1 then p.solo = false end
                                end
                                local key = rk .. (v.suffix or "")
                                table.insert(v.pend, { key = key, hp0 = hp0, t = os.clock(), m1 = false })
                                for _, x in ipairs(credit(v, os.clock())) do table.insert(resolved, x) end
                                return key, resolved
                            end
                            local n = ((rf and rf.n) or 0) + 1
                            refused[rk] = { n = n, untilT = os.clock() + ((n >= 2) and 3 or 0) }
                        end
                    end
                end
            end
            -- No key ready. NO M1 out of Kitsune form (user, 2026-10-09: an
            -- untransformed M1 does nothing to a sea event - never, not even to
            -- test): wait a moment for the next key. In form, Kitsune's M1.
            if not (v.m1Ok and v.m1Ok()) then
                task.wait(0.05)
                for _, x in ipairs(credit(v, os.clock())) do table.insert(resolved, x) end
                return nil, resolved
            end
            local m1 = v.m1Tool and v.m1Tool()
            if m1 then equip(m1) end
            local h2 = heldTool()
            local key = "M1 " .. (h2 and h2.Name or "(empty hand)") .. (v.suffix or "")
            local solo = true
            for _, p in ipairs(v.pend) do
                if not p.m1 then solo = false end
            end
            local hp0 = v.hp()
            local cam = workspace.CurrentCamera
            if cam then
                aimUntil = math.max(aimUntil, os.clock() + 1)
                aimPixel = cam.ViewportSize * 0.5
                aimed()
                pressM1()
                aimPixel = nil
            end
            table.insert(v.pend, { key = key, hp0 = hp0, t = os.clock(), m1 = true, solo = solo })
            task.wait(math.max(CFG.M1Every or 0.06, 0.03))
            for _, x in ipairs(credit(v, os.clock())) do table.insert(resolved, x) end
            return key, resolved
        end
        SE.caster = seaCast

        -- THE WEAPONS AT SEA (user, 2026-10-09: points in fruit + melee): out
        -- of form, only SeaEvWeapons' types; in a form, its own moves (the
        -- game's rule, above) whatever the types say.
        local function typeOk(name)
            local t = findTool(name)
            local ty = t and toolType(t)
            -- RACE V4 (user, 2026-10-12): every weapon while transformed.
            local race = (P :: any).race
            if ty ~= nil and race and race.allNow() then
                return ty == "Melee" or ty == "Blox Fruit" or ty == "Sword" or ty == "Gun"
            end
            return ty ~= nil and (CFG.SeaEvWeapons or {})[ty] == true
        end
        local function seaOk(name)
            if not toolOk(name) then return false end
            -- FIGHT WITH: the mode's one weapon, and no other (the form's own
            -- rule above still holds).
            local fw = (P :: any).fightWeapon()
            if fw then return name == fw end
            if formOf() then return true end
            return typeOk(name)
        end
        local function noRotate()
            local w = CFG.SeaEvWeapons or {}
            return not (w.Sword or w.Gun)
        end

        -- ---------- KITSUNE FORM FIRST (user, 2026-10-09) ----------
        -- "If transformed Kitsune's M1 lands on the sea beast / Terrorshark,
        -- good; if not, untransformed Kitsune + Dragon Talon." Per CLASS of
        -- target - "beast" (immune to most M1s, the wiki) and "fish"
        -- (Terrorshark / Piranha / Shark, Humanoids) - one test each: fought in
        -- form, its M1 credited by the target's HP. Re-tested every 5th target.
        local CLASS_NAME = { beast = "Sea Beasts", fish = "Terrorshark / Piranha / Shark" }
        SE.form = { beast = { hits = 0, casts = 0, up = 0, since = 0 }, fish = { hits = 0, casts = 0, up = 0, since = 0 } }
        local function kitsune()
            for _, t in ipairs(toolNames()) do
                if toolType(t) == "Blox Fruit" and string.find(t.Name, "Kitsune", 1, true) then return t.Name end
            end
            return nil
        end
        local function inForm() return select(2, formOf()) == "Kitsune" end
        SE.inForm, SE.kitsune = inForm, kitsune

        -- The verdict (pure): its M1 hurt it twice = "form"; SeaEvTrial s in
        -- form with 6 M1s or more and fewer hits = "base"; else nil (testing).
        local function verdictOf(f, trialSecs)
            if f.hits >= 2 then return "form" end
            if f.up >= trialSecs and f.casts >= 6 then return "base" end
            return nil
        end
        -- In form for this class? (Kitsune carried, the radio, the verdict.)
        local function formWanted(cls)
            local mode = CFG.SeaEvForm or "auto"
            if mode == "base" or not kitsune() then return false end
            -- FIGHT WITH names another weapon: no Kitsune form (it takes only its own moves).
            local fw = (P :: any).fightWeapon()
            if fw and fw ~= kitsune() then return false end
            if mode == "form" then return true end
            return SE.form[cls].verdict ~= "base"
        end
        -- A new target of this class: one more since the verdict; the 5th = test again.
        local function newTarget(cls)
            local f = SE.form[cls]
            if not f.verdict then return end
            f.since += 1
            if f.since >= 5 then
                SE.form[cls] = { hits = 0, casts = 0, up = 0, since = 0 }
                print("[NexusStella] seaev: 5 " .. CLASS_NAME[cls] .. " since the Kitsune form's verdict - testing it again")
            end
        end

        -- Into / out of the form: Kitsune in hand, V. Seated, the game refuses
        -- every skill - off the seat first (the caller). V's bar cooling = not
        -- now (the fight goes on as it is). The rig not there / not gone in
        -- 2.5 s, 3 times running = left alone a minute (V may not undo it - a
        -- form then ends by itself; meanwhile only its moves are fired).
        local function setForm(want, myEpoch)
            if inForm() == want then return true end
            if os.clock() < (SE.formRetryAt or 0) then return false end
            local k = kitsune()
            if not k then return false end
            if not equip(k) then return false end
            if barReady(k, "V") == false then
                SE.formNote = want and "Kitsune V cooling - fighting out of form meanwhile" or "Kitsune V cooling"
                SE.formRetryAt = os.clock() + 1
                return false
            end
            holdKey(KEYCODE.V, 0.05)
            cdOf(k, "V").lastCast = os.clock()
            local t0 = os.clock()
            while os.clock() - t0 < 2.5 and not stale(myEpoch) do
                if inForm() == want then
                    SE.formFails = 0
                    SE.formNote = want and "Kitsune FORM" or "out of form"
                    print("[NexusStella] seaev: " .. (want and "into Kitsune form" or "out of Kitsune form"))
                    return true
                end
                task.wait(0.1)
            end
            SE.formFails = (SE.formFails or 0) + 1
            SE.formRetryAt = os.clock() + ((SE.formFails >= 3) and 60 or 3)
            SE.formNote = string.format("V did not %s (%d)%s", want and "transform" or "untransform", SE.formFails,
                (SE.formFails >= 3) and " - left alone a minute" or "")
            print("[NexusStella] seaev: " .. SE.formNote)
            if SE.formFails >= 3 then SE.formFails = 0 end
            return false
        end
        SE.setForm = setForm

        -- Whose M1 hurts it: learned ("M1 <weapon>"[" (form)"]); untried ones
        -- fruit first (Kitsune's M1 hits beasts - the wiki), then melee.
        -- Only weapons the sea fight takes (seaOk); in form, the fruit's own.
        local M1_RANK = { ["Blox Fruit"] = 1, Melee = 2, Gun = 3, Sword = 4 }
        local function bestM1(learn, suffix)
            learn = learn or SE.learn
            local best, bs, br = nil, -1, 99
            for _, t in ipairs(toolNames()) do
                if not seaOk(t.Name) then continue end
                local s = S.keyScore("M1 " .. t.Name .. (suffix or ""), learn)
                local rk = M1_RANK[toolType(t)] or 9
                if s > bs or (s == bs and rk < br) then best, bs, br = t.Name, s, rk end
            end
            return best
        end

        -- Where to hang. A beast: BeastHeight over the water, 50 to your side;
        -- close: 25 over, 20 off. A fish: FishHeight over it, 15 off; close:
        -- 8 over, 8 off. Close = nothing landed for 6 s.
        local function hangSpot(rp, from, close, sea, cls, hOwn)
            local side = flat(from - rp)
            side = (side.Magnitude > 1) and side.Unit or Vector3.new(1, 0, 0)
            if cls == "fish" then
                local h = close and 8 or (tonumber(CFG.FishHeight) or 30)
                return Vector3.new(rp.X, math.max(rp.Y, sea) + h, rp.Z) + side * (close and 8 or 15)
            end
            local h = close and 25 or (hOwn or tonumber(CFG.BeastHeight) or 90)
            return Vector3.new(rp.X, math.max(sea, rp.Y) + h, rp.Z) + side * (close and 20 or 50)
        end

        -- THE CASTER FIGHT: a beast (always), a fish in Kitsune form. Every
        -- move aimed at it, credited by its HP (a fish's Humanoid, a beast's
        -- value), learned per class and per form; the form's M1 counted for
        -- the test.
        -- opts (the Leviathan): noBoat - only off the seat, never a boat parked;
        -- height - its own; dodge - round it; onCast(key, hp before, hp after).
        local function fightBeast(x, myEpoch, cls, formNow, opts)
            cls = cls or "beast"
            if formNow == nil then formNow = inForm() end
            if pileCur then releasePile() end
            if opts and opts.noBoat then S.stopDrive() else leaveBoat() end
            if SE.cur ~= x.model then
                SE.cur, SE.fightStart, SE.lastHurt, SE.closeOn = x.model, os.clock(), nil, false
                SE.fights += 1
            end
            activeName = x.label
            setState("FIGHT")
            fightOn(x, cls, opts)       -- the hitbox, the camera off it, the water a floor, the aim, the circle
            local function hpNow()
                if x.hum then return x.hum.Health end
                return hpOf(x.model)
            end
            local ref, sea = seaRef(), surfaceY()
            local rp = x.root.Position
            local _, r = parts()
            if not r then return end
            -- Under the water: it cannot be seen or hurt (the wiki). Wait over
            -- it; the no-damage clock waits too (not a miss of ours).
            if cls == "beast" and ref and math.abs(rp.Y - ref) > 175 then
                SE.lockPart = nil
                SE.lastHurt = os.clock()
                local over = Vector3.new(rp.X, sea + 200, rp.Z)
                if SE.ev then SE.ev.h = 200 end       -- the circle goes on, 200 over the water
                SE.note = x.label .. " under the water - waiting over it"
                say(SE.note)
                if (r.Position - over).Magnitude > (CFG.InstantHop or 150) then flyTo(over, { portal = false }) else lockAt(over, rp) end
                task.wait(0.3)
                return
            end
            -- Nothing landed for 6 s from up there: in close, for this target.
            if not SE.closeOn and os.clock() - (SE.lastHurt or SE.fightStart) > 6 then
                SE.closeOn = true
                print("[NexusStella] seaev: nothing hurt " .. x.label .. " for 6 s - in close")
            end
            local close = SE.closeOn
            local hOwn = opts and opts.height or nil
            -- Round it at its own height (the Leviathan's, BeastHeight over a
            -- Sea Beast); nothing landed for 6 s = 25 over it.
            if SE.ev and (hOwn or cls == "beast") then
                SE.ev.h = close and 25 or (hOwn or tonumber(CFG.BeastHeight) or 90)
            end
            local spot = hangSpot(rp, r.Position, close, sea, cls, hOwn)
            if (r.Position - spot).Magnitude > (CFG.InstantHop or 150) then
                flyTo(spot, { face = rp, portal = false })
                if stale(myEpoch) then return end
            end
            lockAt(spot, rp)
            SE.lockPart = x.root
            local learn = (cls == "fish") and SE.learnFish or SE.learn
            local suffix = formNow and " (form)" or nil
            local v = { pos = rp, part = x.root, model = x.model, learn = learn, suffix = suffix,
                keys = KEYS5, keyOn = CFG.SeaEvKeys or {}, m1Watch = 0.5, toolOk = seaOk, noRotate = noRotate,
                keyOk = keyOk, hp = hpNow }
            v.m1Tool = function() return bestM1(learn, suffix) end
            v.m1Ok = function() return inForm() end        -- M1 only in Kitsune form
            v.alive = function()
                local hp = hpNow()
                return x.model.Parent ~= nil and not (hp and hp <= 0)
            end
            v.mark = function() v.hp0 = hpNow() end
            v.dropped = function()
                local hp = v.hp0 and hpNow()
                return hp ~= nil and hp < v.hp0 - 0.5
            end
            local f = SE.form[cls]
            local testing = formNow and (CFG.SeaEvForm or "auto") == "auto" and not f.verdict
            local t0 = os.clock()
            while os.clock() - t0 < 1.5 and fightAllowed() and not stale(myEpoch) and v.alive() do
                local _, r2 = parts()
                if not r2 then break end
                v.pos = x.root.Position
                -- Round a fish, the heartbeat moves you (dodging); else hang here.
                if not SE.ev then lockAt(hangSpot(v.pos, r2.Position, close, sea, cls, hOwn), v.pos) end
                local tc = os.clock()
                local hpb = hpNow()
                local key, resolved = SE.caster(v)
                if opts and opts.onCast then opts.onCast(key, hpb, hpNow()) end
                local landed = false
                for _, rr in ipairs(resolved or {}) do
                    if rr.hit then landed = true end
                    if testing and rr.m1 and rr.solo then
                        f.casts += 1
                        if rr.hit then f.hits += 1 end
                    end
                end
                if landed then SE.lastHurt = os.clock() end
                SE.lastKey = tostring(key or "every key cooling") .. (landed and " - hurt it" or "")
                if testing then f.up += os.clock() - tc end
                -- Its last HP, for the count: a beast sinks the moment it dies.
                local mm = SE.members[x.model]
                if mm and not x.hum then mm.hp = hpOf(x.model) or mm.hp end
            end
            -- The test's verdict for this class.
            if testing then
                local vd = verdictOf(f, tonumber(CFG.SeaEvTrial) or 20)
                if vd then
                    f.verdict, f.since = vd, 0
                    local line = string.format("Kitsune form's M1 %s %s (%d of %d M1s, %.0f s) - %s",
                        (vd == "form") and "HURTS" or "does NOT hurt", CLASS_NAME[cls], f.hits, f.casts, f.up,
                        (vd == "form") and "staying in form for them" or "untransformed Kitsune + your fighting style for them")
                    SE.last = line
                    print("[NexusStella] seaev: " .. line)
                    if vd == "base" then setForm(false, myEpoch) end
                end
            end
            local hp = hpNow()
            local _, rig = formOf()
            SE.note = string.format("%s  ·  HP %s%s  ·  %s%s  ·  last: %s%s", x.label,
                hp and tostring(math.floor(hp)) or "?", (x.max and x.max > 0) and (" / " .. math.floor(x.max)) or "",
                close and "IN CLOSE (nothing landed for 6 s)"
                    or (math.floor(tonumber((cls == "fish") and CFG.FishHeight or CFG.BeastHeight) or 90) .. " up"),
                circleText(SE.ev), tostring(SE.lastKey or "-"),
                rig and ("  ·  " .. rig .. " FORM" .. (testing and string.format(" (testing its M1: %d of %d)", f.hits, f.casts) or ""))
                    or "")
            say(SE.note)
        end

        -- Terrorshark / Piranha / Shark out of form: the farm's own fight, in
        -- place - every skill of the sea's weapons, NO M1 (user, 2026-10-09).
        local FISH_CUR
        FISH_CUR = {
            name = "sea event",
            allKeys = function() return CFG.SeaEvKeys or {} end,
            height = function() return tonumber(CFG.FishHeight) or 30 end,
            toolOk = function(name) return seaOk(name) end,
            keyOk = function(name, k) return keyOk(name, k) end,
            noRotate = function() return noRotate() end,
            fastCast = true,             -- every key the instant the game takes it (castSkill)
            noM1 = function() return not inForm() end,     -- no M1 out of Kitsune form (attackTick)
            -- Where you are: round it, dodging (the heartbeat writes the same spot).
            pose = function()
                local e = SE.ev
                if not (e and CFG.SeaDodge and e.root and e.root.Parent) then return nil end
                return evadeSpot(e, e.root.Position, os.clock(), math.random, dodgeOpts(e))
            end,
            -- The M1: your fighting style first, then the fruit, a sword, a gun
            -- - of the weapons the sea fight takes.
            m1Weapon = function()
                local best, br = nil, 99
                local rank = { Melee = 1, ["Blox Fruit"] = 2, Sword = 3, Gun = 4 }
                for _, t in ipairs(toolNames()) do
                    local rk = rank[toolType(t)] or 9
                    if seaOk(t.Name) and rk < br then best, br = t.Name, rk end
                end
                return best
            end,
            build = function()
                local now = os.clock()
                local h = home()
                local _, r = parts()
                local me = r and r.Position or nil
                local best, bd = nil, math.huge
                for _, e in ipairs(liveEnemies(nil)) do
                    local k = kindOf(e.name)
                    local on = (CFG.SeaEvFight or {})[k] == true
                    if on and FISH[k] and near(e.root.Position, h, me, RANGE)
                        and not (P.randomSkip[e.model] and now < P.randomSkip[e.model]) then
                        if e.model == SE.cur then
                            fightOn({ root = e.root, model = e.model, label = k, kind = k }, "fish")
                            return { e }, e.root.Position, true
                        end
                        local d = me and (e.root.Position - me).Magnitude or 0
                        if d < bd then best, bd = e, d end
                    end
                end
                if not best then return {}, nil, false end
                SE.cur = best.model
                local bk = kindOf(best.name)
                remember({ model = best.model, root = best.root, hum = best.hum, kind = bk }, now)
                fightOn({ root = best.root, model = best.model, label = bk, kind = bk }, "fish")
                return { best }, best.root.Position, true
            end,
            -- Into Kitsune form meanwhile (the test, or its verdict): the caster takes over.
            breakIf = function() return not (P.running and huntOn()) or inForm() end,
        }
        SE.FISH_CUR = FISH_CUR

        local function fightFish(x, myEpoch)
            leaveBoat()
            fightOn(x, "fish")
            if SE.cur ~= x.model then
                SE.cur = x.model
                SE.fights += 1
            end
            activeName = x.label
            SE.note = x.label .. "  ·  every skill, no M1, " .. math.floor(tonumber(CFG.FishHeight) or 30) .. " up"
                .. circleText(SE.ev)
            say(SE.note)
            local why = fight(FISH_CUR, FISH)
            if why == "empty" then releasePile() end
        end

        -- The fight's target: the one being fought while it lives, else the nearest.
        local function pick(fights, from)
            for _, x in ipairs(fights) do
                if x.model == SE.cur then return x end
            end
            local best, bd = nil, math.huge
            for _, x in ipairs(fights) do
                local d = from and (x.pos - from).Magnitude or 0
                if d < bd then best, bd = x, d end
            end
            return best
        end

        -- ---------- THE HUNT, one step (always true: it never hops) ----------
        function SE.step(myEpoch)
            local E = P.elite
            local sea = mySea()
            if sea and sea ~= 3 then
                SE.note = "sea events are hunted in the Third Sea only - hunt stopped"
                P.setHunt(false)
                E.note = SE.note
                say(SE.note)
                return true
            end
            local now = os.clock()
            if now - (SE.spyAt or -1000) > 300 then task.spawn(function() pcall(spyAsk) end) end
            local fights, threats = scan(now)
            if SE.goalHit and CFG.SeaEvStopAtGoal then
                SE.goalHit = false
                SE.note = string.format("GOAL: %d sea events - the hunt stopped (go to the Spy)", SE.count.total)
                print("[NexusStella] seaev: " .. SE.note)
                E.note = SE.note
                say(SE.note)
                P.setHunt(false)
                task.defer(function() pcall((P :: any).stop) end)
                return true
            end
            local _, r = parts()
            local x = pick(fights, r and r.Position or nil)
            if x then
                SE.mode = "fight"
                local cls = (x.kind == "beast") and "beast" or "fish"
                if x.model ~= SE.cur then newTarget(cls) end
                -- Off the seat (seated, the game refuses every skill), then the
                -- form this class wants (KITSUNE FORM FIRST).
                leaveBoat()
                local want = formWanted(cls)
                if want ~= inForm() then setForm(want, myEpoch) end
                local formNow = inForm()
                local opts = (cls == "beast") and { dangers = function() return beastBalls(x, { fights, threats }) end } or nil
                if cls == "beast" or formNow then fightBeast(x, myEpoch, cls, formNow, opts) else fightFish(x, myEpoch) end
                E.note = SE.note
                return true
            end
            -- Nothing to fight: back at the wheel - out of the form first (it
            -- drains, and a fox does not sit).
            SE.cur = nil
            fightOff()
            if pileCur then releasePile() end
            if inForm() then setForm(false, myEpoch) end
            if not board(myEpoch) then
                E.note = SE.note
                return true
            end
            local b = S.boat
            local bp = b:GetPivot().Position
            -- A ship raid (or what you switched off) near: away from it.
            local threat, td = nil, math.huge
            for _, t in ipairs(threats) do
                local d = flat(t.pos - bp).Magnitude
                if d < td then threat, td = t, d end
            end
            local fleeTo = tonumber(CFG.FleeTo) or 1500
            local fleeing = SE.mode == "flee"
            local wm = wheelMode(threat and td or nil, threat and threat.kind, fleeing, fleeTo)
            if wm == "flee" then
                if not fleeing then
                    SE.flees += 1
                    print(string.format("[NexusStella] seaev: %s %d studs off - sailing away", tostring(threat.label), math.floor(td)))
                end
                SE.mode, SE.threatPos = "flee", threat.pos
                SE.note = string.format("AWAY from %s  ·  %d of %d studs", tostring(threat.label), math.floor(td), fleeTo)
            else
                -- Travelling (a ship within twice FleeTo: going on, never toward it).
                SE.mode, SE.threatPos = wm, (wm == "clear") and threat.pos or nil
                SE.note = travel(bp)
                if wm == "clear" then
                    SE.note = string.format("clear of %s  ·  %d studs  ·  never toward it  ·  %s",
                        tostring(threat.label), math.floor(td), SE.note)
                end
            end
            S.hp, S.maxHp = S.boatHP(b)
            E.note = SE.note
            say(SE.note)
            setState("SAIL")
            task.wait(0.25)
            return true
        end

        -- The learned keys, kept with the count (every 15 s when one was added).
        if writefile then
            task.spawn(function()
                local saved = -1
                while _G.BFF == nil or _G.BFF == P do
                    task.wait(15)
                    local n = 0
                    for _, L in pairs(SE.learn) do n += (tonumber(L.casts) or 0) end
                    for _, L in pairs(SE.learnFish) do n += (tonumber(L.casts) or 0) end
                    if n ~= saved then
                        saved = n
                        save()
                    end
                end
            end)
        end

        -- ---------- THE LEVIATHAN (user, 2026-10-09; CFG.LeviFight) ----------
        -- Its own switch. ON = only the Leviathan (switched on inside the
        -- Frozen Dimension; nothing else runs). Its parts in workspace.SeaBeasts
        -- - "Leviathan" (the head), "Leviathan Segment"s, "Leviathan Tail" (the
        -- hubs, 2026; each with a Humanoid + Animator - the game's own
        -- SyncLeviathan) - fought like a Sea Beast: every ready key aimed at
        -- it, no M1 out of Kitsune form, the water a floor, round it, a dive
        -- waited out. Only a part whose HealthEnabled is true takes damage;
        -- none has the attribute at all = every part taken. THE HEAD LAST
        -- (user): never while a segment / the tail takes damage - they
        -- respawn (the wiki): back to them first.
        -- THE REWARD needs at least 8% of the damage on EACH segment (the
        -- wiki): yours is its HP drop while your keys land (other players'
        -- hits in that moment count too - so the goal is LeviShare, 15%), then
        -- the next segment; every one reached = the nearest until it dies.
        -- ITS ATTACKS (the game's own effects - below): out of each one's reach.
        -- ITS HEART (Map.FrozenHeart): the character is YOURS - the Beast
        -- Hunter's harpoon, tow it to Tiki (dying loses it). KILLED (the head's
        -- HP 0, or gone at 10% or less): the Spy's cooldown starts (each
        -- Frozen Dimension resets his count - the wiki) - the sea event count
        -- back to 0, the kill kept. Nothing of it up: yours (hands off) until
        -- it shows; gone mid-fight: held over the water 20 s first. No boat is
        -- ever touched (a group may be riding yours).
        local LEVI = { ["Leviathan"] = "head", ["Leviathan Segment"] = "segment", ["Leviathan Tail"] = "tail" }
        local LV: { [string]: any } = { active = false, hands = false, waiting = false, note = "-", kills = 0,
            share = setmetatable({}, { __mode = "k" }), maxSeen = setmetatable({}, { __mode = "k" }), lastKeyAt = 0,
            dangers = {}, dangerSaid = {}, now = {} }
        SE.levi = LV

        local function leviRoot(m)
            for _, n in ipairs({ "HumanoidRootPart", "Head" }) do
                local p = m:FindFirstChild(n)
                if p and p:IsA("BasePart") then return p end
            end
            if m:IsA("Model") and m.PrimaryPart then return m.PrimaryPart end
            return m:FindFirstChildWhichIsA("BasePart", true)
        end

        local function leviParts()
            local f = workspace:FindFirstChild("SeaBeasts")
            local out, anyAttr = {}, false
            for _, m in ipairs(f and f:GetChildren() or {}) do
                local kind = LEVI[tostring(m.Name)]
                local root = kind and leviRoot(m)
                if root then
                    local ok, hp, max = pcall(beastHP, m)
                    local attr = m:GetAttribute("HealthEnabled")
                    if attr ~= nil then anyAttr = true end
                    hp, max = ok and hp or nil, ok and max or nil
                    if hp then LV.maxSeen[m] = math.max(LV.maxSeen[m] or 0, hp) end
                    table.insert(out, { model = m, root = root, kind = kind, hp = hp, max = max, maxSeen = LV.maxSeen[m],
                        attr = attr, pos = root.Position, label = "Leviathan " .. kind })
                end
            end
            for _, x in ipairs(out) do x.enabled = (x.attr == true) or not anyAttr end
            return out
        end

        -- THE PART TO HIT (pure: tools/seaev_test.py). Alive and taking damage
        -- only; THE HEAD only when no segment / tail is. One still short of
        -- your share (a segment / the tail - the head has no rule) before the
        -- rest: the one being hit while it is short, else the nearest short
        -- one; every share reached = the one being hit, else the nearest.
        local function leviPick(list, cur, share, goal, from)
            local ok, body = {}, false
            for _, x in ipairs(list) do
                if x.enabled and (x.hp == nil or x.hp > 0) then
                    table.insert(ok, x)
                    if x.kind ~= "head" then body = true end
                end
            end
            if body then
                local b = {}
                for _, x in ipairs(ok) do
                    if x.kind ~= "head" then table.insert(b, x) end
                end
                ok = b
            end
            if #ok == 0 then return nil end
            local function short(x)
                local m = x.max or x.maxSeen
                return x.kind ~= "head" and m ~= nil and m > 0 and (share[x.model] or 0) < goal * m
            end
            local anyShort = false
            for _, x in ipairs(ok) do
                if short(x) then anyShort = true end
            end
            for _, x in ipairs(ok) do
                if x.model == cur and (short(x) or not anyShort) then return x end
            end
            local best, bd = nil, math.huge
            for _, x in ipairs(ok) do
                if short(x) or not anyShort then
                    local d = from and (x.pos - from).Magnitude or 0
                    if d < bd then best, bd = x, d end
                end
            end
            return best
        end

        local function leviDown()
            LV.downSaid = true
            LV.kills += 1
            local c = SE.count
            local was = c.total
            local lev = (c.kinds.Leviathan or 0) + 1
            SE.count = { total = 0, kinds = { Leviathan = lev }, since = os.time(),
                log = { string.format("%s Leviathan down - count reset (was %d)", os.date("%H:%M"), was) } }
            SE.goalHit = false
            save()
            SE.last = string.format("THE LEVIATHAN IS DOWN - the Spy's cooldown starts: the count is back to 0 (was %d)", was)
            print("[NexusStella] levi: " .. SE.last)
            S.notify("Leviathan down! Sea event count reset to 0")
        end

        -- Its head: down when its HP reads 0, or it went at 10% or less (it sinks).
        local function leviTrack(list)
            local head = nil
            for _, x in ipairs(list) do
                if x.kind == "head" then head = x end
            end
            if head then
                LV.head = head.model
                LV.headHp = head.hp or LV.headHp
                LV.headMax = head.max or head.maxSeen or LV.headMax
                if head.hp ~= nil and head.hp <= 0 and not LV.downSaid then leviDown() end
            elseif LV.head then
                local frac = (LV.headHp and LV.headMax and LV.headMax > 0) and (LV.headHp / LV.headMax) or nil
                if not LV.downSaid and verdict(false, true, frac) == "killed" then leviDown() end
                LV.head = nil
            end
        end

        local function probeLevi(list)
            if LV.probed then return end
            LV.probed = true
            local out = { "[leviathan] " .. os.date("!%Y-%m-%d %H:%M:%S") .. "Z  " .. #list .. " parts" }
            for _, x in ipairs(list) do
                local m = x.model
                local t = {}
                local ok, a = pcall(function() return m:GetAttributes() end)
                if ok and type(a) == "table" then
                    for k, val in pairs(a) do table.insert(t, tostring(k) .. "=" .. tostring(val)) end
                end
                local okh, hp, max, src = pcall(beastHP, m)
                table.insert(out, string.format("%s (%s): HP %s / %s from %s  ·  root %s at Y %.0f  ·  attributes: %s",
                    tostring(m.Name), tostring(m.ClassName), tostring(okh and hp), tostring(okh and max), tostring(okh and src),
                    tostring(x.root.Name), x.root.Position.Y, table.concat(t, ", ")))
                local n = 0
                for _, d in ipairs(m:GetChildren()) do
                    if n < 25 then
                        n += 1
                        table.insert(out, "    " .. tostring(d.Name) .. " (" .. tostring(d.ClassName) .. ")")
                    end
                end
            end
            local map = workspace:FindFirstChild("Map")
            table.insert(out, "Map.FrozenHeart now: " .. tostring(map ~= nil and map:FindFirstChild("FrozenHeart") ~= nil))
            probeAdd(table.concat(out, "\n"))
            print("[NexusStella] levi: its parts written to workspace/" .. PROBE)
        end

        -- ITS ATTACKS - the game's own client effects (the decompiled client
        -- v4623: EffectContainer/Leviathan, IceSpear), each an object it puts
        -- in workspace._WorldOrigin:
        --   Bubble       Sub-Zero Annihilation's red area (the tail): it
        --                flashes ~5 s, then the swipe launches ice in it. Up
        --                does not save you (the wiki: skycamping fails) - out
        --                of it, sideways; kept 7 s (it goes before the swipe).
        --   MouthCharge  the Freeze Blast's wind-up on its mouth: the beam
        --                leaves along its look.   BeamModel  the beam itself.
        --   IcyTornado   Snowstorm of Death's tornadoes (they move).
        --   IceSpear     the roar's spears: at where you were, 240 studs/s -
        --                up, now (DodgeUp).
        local DANGER_LIFE = { Bubble = 7, MouthCharge = 8, BeamModel = 8, IcyTornado = 15 }
        local DANGER_NAME = { Bubble = "the tail's red area", MouthCharge = "its beam charging", BeamModel = "its beam",
            IcyTornado = "a tornado" }
        local function partOf(i)
            if i:IsA("BasePart") then return i end
            if i:IsA("Model") then return i.PrimaryPart or i:FindFirstChildWhichIsA("BasePart", true) end
            return nil
        end
        local function sizeOf(i)
            if i:IsA("Model") then
                local ok, s = pcall(function() return i:GetExtentsSize() end)
                if ok and s then return s end
            end
            local p = partOf(i)
            if not p then return nil end
            local s = p.Size
            local m = p:FindFirstChildOfClass("SpecialMesh")
            if m and m.Scale then s = Vector3.new(s.X * m.Scale.X, s.Y * m.Scale.Y, s.Z * m.Scale.Z) end
            return s
        end
        -- One attack's reach now -> its shape (nil = not readable yet), over.
        local function dangerShape(d, now)
            if now - d.born > (DANGER_LIFE[d.name] or 8) then return nil, true end
            if d.inst.Parent == nil then
                if d.name ~= "Bubble" then return nil, true end   -- the swipe comes after its Bubble goes
                return d.last, false
            end
            local ok, shape = pcall(function()
                if d.name == "MouthCharge" then
                    local c = d.inst.CFrame
                    return { kind = "line", o = c.Position, dir = c.LookVector, w = 20, name = d.name }
                end
                if d.name == "BeamModel" then
                    -- Its end keeps the beam's own CFrame (the game lerps it out along it).
                    local e = d.inst:FindFirstChild("BeamEnd") or partOf(d.inst)
                    local root = d.inst:FindFirstChild("BeamRoot")
                    local dir = e.CFrame.LookVector
                    return { kind = "line", o = root and root.Position or (e.Position - dir * 2000), dir = dir, w = 20,
                        name = d.name }
                end
                local s = sizeOf(d.inst)
                local pos = d.inst:IsA("Model") and d.inst:GetPivot().Position or partOf(d.inst).Position
                local r = 0
                if s then
                    r = (d.name == "IcyTornado") and math.max(s.X, s.Z) / 2 or math.max(s.X, s.Y, s.Z) / 2
                end
                return { kind = "ball", c = pos, r = math.max(r, (d.name == "Bubble") and 60 or 15), name = d.name }
            end)
            if ok and shape then d.last = shape end
            return d.last, false
        end
        -- Every attack's reach now (the circle steps out of each - SE.fightTick).
        local function leviDangers()
            local now, out, keep, names = os.clock(), {}, {}, {}
            for _, d in ipairs(LV.dangers) do
                local s, over = dangerShape(d, now)
                if not over then
                    table.insert(keep, d)
                    if s then
                        table.insert(out, s)
                        table.insert(names, DANGER_NAME[d.name] or d.name)
                    end
                end
            end
            LV.dangers, LV.now = keep, names
            return out
        end
        -- Each kind once to the probe file: its real size and place (to correct the reach above).
        local function dangerProbe(i)
            local s = sizeOf(i)
            local p = partOf(i)
            local _, r = parts()
            probeAdd(string.format("[leviathan attack] %s (%s)  ·  size %s  ·  at %s  ·  %s studs from you  ·  SpecialMesh %s",
                tostring(i.Name), tostring(i.ClassName), s and string.format("%.0f x %.0f x %.0f", s.X, s.Y, s.Z) or "?",
                p and string.format("%.0f, %.0f, %.0f", p.Position.X, p.Position.Y, p.Position.Z) or "?",
                (p and r) and tostring(math.floor((p.Position - r.Position).Magnitude)) or "?",
                tostring(p ~= nil and p:FindFirstChildOfClass("SpecialMesh") ~= nil)))
        end
        local function dangerSeen(i)
            local name = tostring(i.Name)
            if name == "IceSpear" then
                local e = SE.ev
                local p = partOf(i)
                local _, r = parts()
                if e and p and r and (p.Position - r.Position).Magnitude < 400 then
                    e.dodgeUntil = os.clock() + (tonumber(CFG.DodgeTime) or 1)
                    e.dir = -(e.dir or 1)
                    SE.dodges = (SE.dodges or 0) + 1
                    SE.lastDodge = "its ice spear"
                end
                return
            end
            if not DANGER_LIFE[name] then return end
            table.insert(LV.dangers, { name = name, inst = i, born = os.clock() })
            if not LV.dangerSaid[name] then
                LV.dangerSaid[name] = true
                print("[NexusStella] levi: " .. DANGER_NAME[name] .. " (" .. name .. ") - out of its reach")
                task.spawn(function()
                    task.wait(0.2)           -- the game sets its place just after
                    pcall(dangerProbe, i)
                end)
            end
        end
        local function leviWatchOff()
            local c = LV.watchConn
            LV.watchConn = nil
            if c then pcall(function() c:Disconnect() end) end
            LV.dangers, LV.now = {}, {}
        end
        local function leviWatchOn()
            if LV.watchConn then return end
            local wo = workspace:FindFirstChild("_WorldOrigin")
            if not wo then return end
            LV.dangers = {}
            for _, c in ipairs(wo:GetChildren()) do pcall(dangerSeen, c) end
            LV.watchConn = wo.ChildAdded:Connect(function(i)
                if _G.BFF ~= P then leviWatchOff() return end     -- a new copy loaded / unloaded
                pcall(dangerSeen, i)
            end)
        end

        -- The character to you (its heart; nothing of it up) / back to the fight.
        local function yours()
            if P.handsOff then return end
            if pileCur then releasePile() end
            P.handsOff, flying = true, false
            pcall(restoreBody)
            pcall(releaseCamera)
        end
        local function farmDrives()
            if not P.handsOff then return end
            local _, rh = parts()
            if rh then
                lastWritten = rh.Position
                lockAt(rh.Position)
            end
            P.handsOff = false
        end
        -- The switch off: nothing of it stays.
        local function leviRelease()
            if LV.hands or LV.waiting then
                LV.hands, LV.waiting = false, false
                farmDrives()
            end
            if LV.active or LV.holdUntil then
                LV.active, LV.holdUntil = false, nil
                fightOff()
            end
            leviWatchOff()
        end

        -- One step. true = the Leviathan has the character - its fight, its
        -- heart, or waiting for it (the switch on = nothing else runs);
        -- false = the switch is off: the other modes run.
        function SE.leviStep()
            local myEpoch = epoch
            if not CFG.LeviFight then
                leviRelease()
                return false
            end
            local map = workspace:FindFirstChild("Map")
            local heart = map and map:FindFirstChild("FrozenHeart")
            if heart then
                if not LV.hands then
                    LV.hands, LV.active, LV.holdUntil, LV.waiting = true, false, nil, false
                    fightOff()
                    leviWatchOff()
                    LV.note = "THE LEVIATHAN'S HEART - the character is YOURS: the Beast Hunter's harpoon "
                        .. "(its seat at the bow, M1), tow it to Tiki Outpost - dying loses it"
                    print("[NexusStella] levi: " .. LV.note)
                    S.notify("Leviathan heart - yours! Harpoon it, tow it to Tiki")
                end
                yours()
                say(LV.note)
                setState("LEVI")
                task.wait(0.3)
                return true
            end
            if LV.hands then
                LV.hands = false
                print("[NexusStella] levi: the heart is gone")
            end
            local list = leviParts()
            leviTrack(list)
            local _, r = parts()
            if #list == 0 then
                if LV.active then
                    -- Gone mid-fight (dead before its heart shows, a phase, it
                    -- left): held over the water a while - never dropped in it.
                    LV.active = false
                    fightOff()
                    if r then
                        LV.holdUntil = os.clock() + 20
                        LV.holdAt = Vector3.new(r.Position.X, math.max(r.Position.Y, seaTop() + 20), r.Position.Z)
                    end
                    LV.note = "the Leviathan is gone (under / away) - holding over the water, 20 s"
                    print("[NexusStella] levi: " .. LV.note)
                end
                if LV.holdUntil and os.clock() < LV.holdUntil then
                    P.floorY, P.keepLock = seaTop() + 4, true
                    lockAt(clearOf(LV.holdAt, leviDangers(), CLEAR))
                    say(LV.note)
                    setState("LEVI")
                    task.wait(0.3)
                    return true
                end
                if LV.holdUntil then
                    LV.holdUntil = nil
                    fightOff()
                end
                leviWatchOff()
                -- Nothing of it here: the switch keeps the character for it -
                -- yours (hands off) until it shows; nothing else runs.
                if not LV.waiting then
                    LV.waiting = true
                    LV.note = "Leviathan fight ON - waiting for it: the character is yours until it shows "
                        .. "(nothing else runs; the switch off = the farm)"
                    print("[NexusStella] levi: " .. LV.note)
                end
                yours()
                say(LV.note)
                setState("LEVI")
                task.wait(0.3)
                return true
            end
            -- It is up: the fight has the character.
            LV.holdUntil, LV.waiting = nil, false
            farmDrives()
            leviWatchOn()
            if not LV.active then
                LV.active, LV.downSaid, LV.cur = true, false, nil
                LV.share = setmetatable({}, { __mode = "k" })
                print(string.format("[NexusStella] levi: THE LEVIATHAN - %d parts up", #list))
                S.notify("Leviathan up - fighting it")
                probeLevi(list)
            end
            if not r then return true end
            local goal = math.clamp(tonumber(CFG.LeviShare) or 15, 1, 100) / 100
            local h = tonumber(CFG.LeviHeight) or 75
            -- Every part watched for an attack starting (its head roars while
            -- you hit a segment); its attacks' reach kept out of.
            local models = {}
            for _, p in ipairs(list) do table.insert(models, p.model) end
            local x = leviPick(list, LV.cur, LV.share, goal, r.Position)
            if not x then
                -- Nothing of it takes damage right now (a phase change): round
                -- the nearest part, waiting.
                LV.cur = nil
                local any, bd = list[1], math.huge
                for _, p in ipairs(list) do
                    local d = (p.pos - r.Position).Magnitude
                    if d < bd then any, bd = p, d end
                end
                S.stopDrive()
                fightOn(any, "beast", { dodge = true, height = h, watch = models, dangers = leviDangers })
                SE.lockPart = nil
                local rp = any.root.Position
                lockAt(Vector3.new(rp.X, math.max(rp.Y, seaTop()) + h, rp.Z), rp)
                LV.note = "the Leviathan - no part takes damage right now (HealthEnabled off) - round it, waiting"
                say(LV.note)
                setState("LEVI")
                task.wait(0.3)
                return true
            end
            if LV.cur ~= x.model then
                LV.cur = x.model
                print(string.format("[NexusStella] levi: on the %s (HP %s)", x.label, x.hp and tostring(math.floor(x.hp)) or "?"))
            end
            S.stopDrive()                  -- seated, the game refuses every skill (never a boat parked)
            local want = formWanted("beast")
            if want ~= inForm() then setForm(want, myEpoch) end
            fightBeast(x, myEpoch, "beast", inForm(), { noBoat = true, dodge = true, height = h, watch = models,
                dangers = leviDangers,
                onCast = function(key, hpb, hpa)
                    if key then LV.lastKeyAt = os.clock() end
                    if hpb and hpa and hpa < hpb and os.clock() - (LV.lastKeyAt or 0) < 1.2 then
                        LV.share[x.model] = (LV.share[x.model] or 0) + (hpb - hpa)
                    end
                end })
            local m = x.max or x.maxSeen
            LV.note = string.format("LEVIATHAN  ·  %s  ·  HP %s%s  ·  your share %s", x.label,
                x.hp and tostring(math.floor(x.hp)) or "?", m and (" / " .. math.floor(m)) or "",
                m and string.format("%.1f%% (the next part at %d%%)", (LV.share[x.model] or 0) / m * 100, math.floor(goal * 100 + 0.5))
                    or "not readable")
            say(LV.note)
            setState("LEVI")
            return true
        end

        -- For the tests.
        SE._t = {
            parseHP = parseHP, kindOf = kindOf, beastKind = beastKind, groupLabel = groupLabel,
            joinGroup = joinGroup, verdict = verdict, groupOver = groupOver, clearDir = clearDir,
            fleeDir = fleeDir, wheelMode = wheelMode, travelLeg = travelLeg, travel = travel, spyText = spyText, beastHP = beastHP,
            scan = scan, pick = pick, bestM1 = bestM1, hangSpot = hangSpot, fightBeast = fightBeast,
            board = board, leaveBoat = leaveBoat, grow = grow, shrink = shrink, toolOk = toolOk, formOf = formOf,
            seaOk = seaOk, typeOk = typeOk, verdictOf = verdictOf, formWanted = formWanted, setForm = setForm,
            newTarget = newTarget, fightFish = fightFish, evadeSpot = evadeSpot, attackWatch = attackWatch,
            dodgeOpts = dodgeOpts, dodgeProf = dodgeProf, beastBalls = beastBalls, circleText = circleText, keepOff = keepOff,
            keyOk = keyOk, transformFruit = transformFruit, unlocked = unlocked, seaCast = seaCast,
            fightOn = fightOn, fightOff = fightOff, seaTop = seaTop,
            leviParts = leviParts, leviPick = leviPick, leviTrack = leviTrack,
            clearOf = clearOf, dangerShape = dangerShape, leviDangers = leviDangers, leviWatchOn = leviWatchOn,
        }
    end
    build()
end

-- =========================================================
-- SERVER NEWS
-- =========================================================
-- The strip under the panel's title: what THIS server is doing, read from
-- what the game sends every client, at whatever moment you join -- nothing
-- is counted from the server's start (user, 2026-10-04).
--   MOON       Lighting attribute "MoonPhase", 1-8, 5 = the full moon (the
--              public hubs 2024-26), and "IsBlueMoon". The moon decal when the
--              attribute is missing: Roblox's asset list names the game's
--              eight moon1..moon8, moon5 the full one.
--   DAY/NIGHT  Lighting.ClockTime; night is 18:00 -> 05:00. The phase turns at
--              noon, so a day carries the number of the night it leads into:
--              night 4, (noon) day 5, night 5 = the full moon.
--   MINUTES    how fast that clock runs is MEASURED, day and night apart, and
--              so are the hour the phase turns and the order it turns in --
--              kept in bff_sky.json, so the next server starts knowing them.
--              Until measured: a game hour a minute (what makes the wiki's
--              "first full moon 54 min after a server starts" come out).
--   ISLANDS    Mirage, Prehistoric, Kitsune, the Frozen Dimension, where the
--              hubs find them: workspace.Map and _WorldOrigin.Locations. Age =
--              since this client saw one come; one already up when you joined
--              has no known age, and says so.
--   BOSSES     the elites and the raid bosses through bossUp (loaded, or
--              parked in ReplicatedStorage). Cake Prince's count is the game's
--              own answer to "CakePrinceSpawner" -- asked, never summoned --
--              once a minute while the strip is on screen.
-- Read once a second from load, panel open or not. Only P.news leaves the
-- block (the main chunk is at Luau's 200-register limit).
do
    local function build()
        -- Typed open: its fields come as the news is read.
        local N: { [string]: any } = { isles = {}, bosses = {}, fruits = {}, events = {},
            castle = { up = false, n = 0 } }
        P.news = N
        local Lighting    = game:GetService("Lighting")
        local HttpService = game:GetService("HttpService")
        local SKY_FILE    = "NexusStella/sky.json"
        local DUSK, DAWN  = 18, 5
        local FULL        = 5
        local HOUR_A_MIN  = 1 / 60           -- game hours a real second, until measured
        local MOON_DECAL  = {
            ["9709135895"] = 1, ["9709139597"] = 2, ["9709143733"] = 3, ["9709149052"] = 4,
            ["9709149431"] = 5, ["9709149680"] = 6, ["9709150086"] = 7, ["9709150401"] = 8,
        }
        local BLUE_DECAL  = "15493317929"
        local PHASE = { "no moon", "crescent", "half moon", "gibbous", "full moon",
            "gibbous, waning", "half moon, waning", "crescent, waning" }
        -- always = said every lap even when not up (the two you look for).
        local ISLES = {
            { key = "mirage", title = "MIRAGE ISLAND", map = "MysticIsland", loc = "Mirage Island",
                life = 900, always = true, why = "Advanced Fruit Dealer, Blue Gear at night" },
            { key = "prehistoric", title = "PREHISTORIC ISLAND", map = "PrehistoricIsland",
                always = true, why = "volcano, Dragon Egg, bones" },
            { key = "kitsune", title = "KITSUNE ISLAND", map = "KitsuneIsland", loc = "Kitsune Island",
                life = 900, why = "Azure Embers, the shrine" },
            { key = "frozen", title = "FROZEN DIMENSION", map = "FrozenDimension", loc = "Frozen Dimension",
                why = "Leviathan" },
        }
        -- Darkbeard (Second Sea, the Dark Arena) since 2026-11-25: a boss
        -- the user fights, so it is news and has its card.
        local RAID = { "Dough King", "Cake Prince", "rip_indra True Form", "Soul Reaper", "Darkbeard" }
        for _, d in ipairs(ISLES) do N.isles[d.key] = { up = false } end

        -- YOUR TICKS (user, 2026-11-07: "If I select one only about fruit, it
        -- gonna show only about the fruits"). Is this headline or event's key
        -- ticked? Most keys are their own topic; a boss is an elite or a raid
        -- boss, Cake Prince's count a raid boss. A topic the file has no word
        -- on is shown.
        local IS_RAID = {}
        for _, n in ipairs(RAID) do IS_RAID[n] = true end
        function N.wants(key)
            local boss = string.match(key, "^boss:(.+)$")
            local topic = (boss and (IS_RAID[boss] and "raid" or "elite"))
                or ((key == "cake") and "raid") or key
            return CFG.NewsShow[topic] ~= false
        end

        -- What was learned about the clock and the moon (bff_sky.json).
        local cal: { [string]: any } = { flipAt = 12, succ = {}, flips = 0 }
        N.cal = cal

        local function clockText(c)
            local m = math.floor(c * 60 + 0.5) % 1440
            return string.format("%02d:%02d", m // 60, m % 60)
        end
        -- m:ss under an hour, then 1h 05m (the chip)
        local function dur(s)
            s = math.max(0, math.floor(s + 0.5))
            if s >= 3600 then return string.format("%dh %02dm", s // 3600, (s % 3600) // 60) end
            return string.format("%d:%02d", s // 60, s % 60)
        end
        -- Whole minutes (the crawl: a number changing every second would
        -- make the text after it twitch).
        local function mins(s)
            local m = math.floor(math.max(0, s) / 60 + 0.5)
            if m < 1 then return "under a minute" end
            if m >= 60 then return string.format("%d h %02d min", m // 60, m % 60) end
            return m .. " min"
        end
        N.dur, N.mins, N.clockText = dur, mins, clockText

        local function saveCal()
            if not writefile then return end
            local succ = {}
            for a, b in pairs(cal.succ) do succ[tostring(a)] = b end
            local ok, s = pcall(function()
                return HttpService:JSONEncode({ rateDay = cal.rateDay, rateNight = cal.rateNight,
                    flipAt = cal.flipAt, succ = succ, flips = cal.flips })
            end)
            if ok then pcall(writefile, SKY_FILE, s) end
        end
        local function loadCal()
            if not readfile then return end
            local ok, s = pcall(readfile, SKY_FILE)
            if not ok or type(s) ~= "string" then return end
            local ok2, d = pcall(function() return HttpService:JSONDecode(s) end)
            if not ok2 or type(d) ~= "table" then return end
            local function rate(v)
                v = tonumber(v)
                return (v and v > 0 and v <= 0.2) and v or nil
            end
            cal.rateDay, cal.rateNight = rate(d.rateDay), rate(d.rateNight)
            local f = tonumber(d.flipAt)
            if f and f >= DAWN and f <= DUSK then cal.flipAt = f end
            cal.flips = tonumber(d.flips) or 0
            if type(d.succ) == "table" then
                for a, b in pairs(d.succ) do
                    a, b = tonumber(a), tonumber(b)
                    if a and b and a >= 1 and a <= 8 and b >= 1 and b <= 8 and a ~= b then cal.succ[a] = b end
                end
            end
        end
        N.save = saveCal
        loadCal()

        -- THE SKY ---------------------------------------------------------
        local function isNight(c) return c >= DUSK or c < DAWN end
        local function untilClock(c, h)
            local d = h - c
            if d <= 0 then d += 24 end
            return d
        end
        -- One side measured: the other uses it too, before the default.
        local function rateAt(night)
            return (night and cal.rateNight or cal.rateDay) or cal.rateNight or HOUR_A_MIN
        end
        -- Real seconds for `hours` of game time from clock c, day and night
        -- each at its own speed.
        local function realSpan(c, hours)
            local sec, guard = 0, 0
            while hours > 1e-9 and guard < 64 do
                guard += 1
                local night = isNight(c)
                local step = math.min(hours, untilClock(c, night and DAWN or DUSK))
                sec += step / rateAt(night)
                c = (c + step) % 24
                hours -= step
            end
            return sec
        end
        local function succOf(p) return cal.succ[p] or (p % 8 + 1) end
        local function nightsToFull(p)
            local k = 0
            while p ~= FULL do
                p = succOf(p)
                k += 1
                if k > 8 then return nil end
            end
            return k
        end

        -- The sky at clock c with the server's phase p (nil = not readable).
        --   night   it is night now
        --   no      the number to show: this night's, or the night this day
        --           leads into (before the turn, the next phase)
        --   full    a full moon is up now
        --   edge    real seconds to the next dusk (day) or dawn (night)
        --   nights  0 = the full moon is up / rises tonight, 1 = next night ...
        --   toFull  real seconds until it rises (0 = up)
        local function skyAt(c, p)
            local s = { clock = c, phase = p, night = isNight(c) }
            s.edge = realSpan(c, untilClock(c, s.night and DAWN or DUSK))
            if not p then return s end
            if s.night then
                s.no = p
            else
                s.no = (c >= cal.flipAt) and p or succOf(p)
            end
            s.full = s.night and s.no == FULL
            if s.full then
                s.nights, s.toFull = 0, 0
                return s
            end
            local k = nightsToFull(s.night and succOf(s.no) or s.no)
            if k then
                s.nights = k + (s.night and 1 or 0)
                s.toFull = realSpan(c, untilClock(c, DUSK) + 24 * k)
            end
            return s
        end
        N.skyAt = skyAt

        -- The server's phase: its attribute, else the moon decal shown.
        local function moonRead()
            local raw = Lighting:GetAttribute("MoonPhase")
            local blue = Lighting:GetAttribute("IsBlueMoon") == true
            local n = tonumber(raw)
            if n and n >= 1 and n <= 8 and n % 1 == 0 then return n, blue, "server" end
            local sky = Lighting:FindFirstChild("Sky") or Lighting:FindFirstChild("FantasySky")
                or Lighting:FindFirstChildOfClass("Sky")
            local id = sky and string.match(tostring(sky.MoonTextureId), "(%d+)%D*$")
            if id == BLUE_DECAL then return FULL, true, "decal" end
            if id and MOON_DECAL[id] then return MOON_DECAL[id], blue, "decal" end
            return nil, blue, (raw ~= nil) and ("MoonPhase = " .. tostring(raw)) or "nothing"
        end
        N.moonRead = moonRead

        -- The clock's speed: 20 s samples, each counted for the part of the
        -- day it lies in. A jump, a stop or a long gap (loading) is no speed.
        local lastC, lastT
        local function feedClock(c, t)
            if not lastC then lastC, lastT = c, t return end
            local dt = t - lastT
            if dt < 20 then return end
            local dc = c - lastC
            if dc < -12 then dc += 24 end
            local mid = (lastC + dc / 2) % 24
            lastC, lastT = c, t
            if dt > 120 or dc <= 0 then return end
            local r = dc / dt
            if r > 0.2 then return end
            local key = isNight(mid) and "rateNight" or "rateDay"
            cal[key] = cal[key] and (cal[key] * 0.6 + r * 0.4) or r
            N.samples = (N.samples or 0) + 1
            if N.samples == 3 or N.samples % 30 == 0 then
                print(string.format("[NexusStella] sky: the clock runs %.2f game hours a minute by day, %.2f by night",
                    rateAt(false) * 60, rateAt(true) * 60))
                saveCal()
            end
        end

        -- A turn of the moon seen while here: what it turned to, at what hour.
        local lastPhase
        local function feedPhase(p, c)
            if p and lastPhase and p ~= lastPhase then
                cal.succ[lastPhase] = p
                cal.flips += 1
                local inDay = c >= DAWN and c <= DUSK
                if inDay then cal.flipAt = math.floor(c * 10 + 0.5) / 10 end
                print(string.format("[NexusStella] sky: the moon turned %d -> %d at %s%s%s", lastPhase, p, clockText(c),
                    (p == lastPhase % 8 + 1) and "" or " (not the next number)",
                    inDay and "" or " (at night: night numbers may be off)"))
                saveCal()
            end
            if p then lastPhase = p end
        end

        -- ISLANDS, BOSSES, FRUITS ----------------------------------------
        local function isleFind(d)
            local map = workspace:FindFirstChild("Map")
            local m = (map and map:FindFirstChild(d.map)) or workspace:FindFirstChild(d.map)
            if m then return m end
            if not d.loc then return nil end
            local wo = workspace:FindFirstChild("_WorldOrigin")
            local locs = wo and wo:FindFirstChild("Locations")
            return locs and locs:FindFirstChild(d.loc) or nil
        end
        local function posOf(inst)
            local ok, pos = pcall(function()
                if inst:IsA("BasePart") then return inst.Position end
                return inst:GetPivot().Position
            end)
            return ok and pos or nil
        end
        -- One island from one look: came (at the join = age unknown), or
        -- left (how long it lasted, when its start was seen).
        local function isleFeed(st, there, now, atJoin)
            if there and not st.up then
                st.up, st.since, st.atJoin, st.goneAt, st.lasted = true, now, atJoin, nil, nil
                return "up"
            elseif not there and st.up then
                st.up, st.goneAt = false, now
                st.lasted = (not st.atJoin) and (now - st.since) or nil
                return "gone"
            end
            return nil
        end

        local function breaking(key, text, now)
            table.insert(N.events, { key = key, text = text, at = now })
            if #N.events > 16 then table.remove(N.events, 1) end
            if N.wants(key) then N.breakAt = now end     -- unticked: no BREAKING, the crawl goes on
            print("[NexusStella] news: " .. text)
        end
        N.breaking = breaking                            -- your trades (TRADES) say theirs too

        -- The game's answer to "CakePrinceSpawner", true (a question).
        local function cakeNote(r)
            if type(r) ~= "string" or r == "" then return nil end
            local n = tonumber(string.match(r, "%d+"))
            if n then return { left = n } end
            if string.find(string.lower(r), "portal", 1, true) then return { ready = true } end
            return nil
        end
        N.cakeNote = cakeNote

        local first, cakeAt = true, -1e9
        local fruitSeen = {}                             -- [P.fruitSpot] = true: said once
        -- One look at everything. Once a second, from load.
        function N.tick()
            local now = os.clock()
            local c = tonumber(Lighting.ClockTime) or 0
            local p, blue, src = moonRead()
            feedClock(c, now)
            feedPhase(p, c)
            local s = skyAt(c, p)
            s.blue, s.src = blue, src
            local was = N.sky
            if s.full and not (was and was.full) then
                breaking("moon", first and ((blue and "BLUE" or "FULL") .. " MOON IS UP") or "FULL MOON RISING", now)
            elseif s.blue and not (was and was.blue) and not first then
                breaking("moon", "BLUE MOON", now)
            end
            N.sky = s
            local sea = mySea()
            N.sea = sea
            if sea ~= 1 and sea ~= 2 then             -- the Third Sea, or a place id not known yet
                for _, d in ipairs(ISLES) do
                    local st = N.isles[d.key]
                    local inst = isleFind(d)
                    st.inst = inst
                    if isleFeed(st, inst ~= nil, now, first) == "up" then
                        breaking(d.key, d.title .. (first and " IS UP" or " SPAWNED"), now)
                        -- What the game put on it, once: a spawn time may be there.
                        pcall(function()
                            local list = {}
                            for k, v in pairs(inst:GetAttributes()) do table.insert(list, k .. "=" .. tostring(v)) end
                            print("[NexusStella] sky: " .. inst:GetFullName() .. " attributes: "
                                .. (#list > 0 and table.concat(list, ", ") or "none"))
                        end)
                    end
                end
                local found = {}
                local elites: { string } = (P :: any).ELITES or {}
                for _, list in ipairs({ elites, RAID }) do
                    for _, n in ipairs(list) do
                        local at, where = bossUp(n)
                        if at then
                            found[n] = (where == "here") and "near you" or "far off"
                            if not N.bosses[n] then breaking("boss:" .. n, string.upper(n) .. " IS UP", now) end
                        end
                    end
                end
                N.bosses = found
                -- THE CASTLE RAID (R4 F1): Random's own signal - living
                -- enemies within CASTLE_RAID_R of its raid centre, loaded
                -- or parked far off (the game parks far ones in
                -- ReplicatedStorage), rip_indra left out (castleRaidFeed).
                -- 2026-11-26: only the raid's own pirates (isCastleRaider) -
                -- the castle's NPCs and anything else in the circle were a
                -- false alarm in every server.
                local at = (P :: any).castleRaidAt
                if at then
                    local n, seen = 0, {}
                    local enemies = workspace:FindFirstChild("Enemies")
                    for _, folder in ipairs(enemies and { enemies, RS } or { RS }) do
                        for _, m in ipairs(folder:GetChildren()) do
                            if m:IsA("Model") then
                                local hrp = m:FindFirstChild("HumanoidRootPart")
                                local hum = m:FindFirstChildOfClass("Humanoid")
                                local nm = cleanName(m)
                                if hrp and hrp:IsA("BasePart") and hum and hum.Health > 0
                                    and isCastleRaider(nm, levelOf(nm))
                                    and (hrp.Position - at).Magnitude <= CASTLE_RAID_R then
                                    n += 1
                                    seen[nm] = (seen[nm] or 0) + 1
                                end
                            end
                        end
                    end
                    N.castle.n = n
                    if castleRaidFeed(N.castle, n, now) == "up" then
                        breaking("castle", "PIRATES ARE IN THE CASTLE", now)
                        -- Who made it news, once per raid (a wrong one shows here).
                        local words = {}
                        for k, cnt in pairs(seen) do table.insert(words, k .. " x" .. cnt) end
                        table.sort(words)
                        print("[NexusStella] castle raid: " .. n .. " pirates - " .. table.concat(words, ", "))
                    end
                end
                local g = N.shown
                if g and g.Parent and now - cakeAt > 60 then
                    cakeAt = now
                    task.spawn(function()
                        local cf = commF()
                        local ok, r = pcall(function() return cf and cf:InvokeServer("CakePrinceSpawner", true) end)
                        if ok then N.cake = cakeNote(r) end
                    end)
                end
            end
            -- What you carry teaches its look with no hunt on (it asks every 15 s).
            if P.looksFromBag then pcall(P.looksFromBag) end
            -- Every fruit lying here - the game's spawns too (P.groundFruit;
            -- 2026-10-12: only players' drops were ever seen). Something named
            -- a fruit that is NOT taken is written down once (P.fruitShape).
            -- Only the fruits you care about make news, dearest first
            -- (P.fruitNews, user 2026-11-08); each one once, by its spot.
            local fr = {}
            local cat = P.fruitCatalog or {}
            for _, ch in ipairs(workspace:GetChildren()) do
                local g = P.groundFruit(ch)
                if g then
                    local pos = g.handle.Position
                    table.insert(fr, { orig = g.orig, name = g.name, dropper = ch:GetAttribute("DroppedBy"),
                        isle = P.isleOf(pos), pos = pos, price = g.orig and cat[g.orig] or nil })
                    P.fruitShape(ch)
                elseif string.find(ch.Name, "Fruit", 1, true) and not Players:FindFirstChild(ch.Name) then
                    P.fruitShape(ch, "not read as a fruit")
                end
            end
            -- The game's prices, to tell a Mythical (asked at most every 5 min).
            if #fr > 0 and P.fruitPrice then task.spawn(P.fruitPrice) end
            local shown, hidden = P.fruitNews(fr, CFG.NewsFruitMin, P.fruitChoice, P.newsChoice)
            for _, f in ipairs(shown) do
                local spot = P.fruitSpot(f)
                if not fruitSeen[spot] then
                    fruitSeen[spot] = true
                    breaking("fruit", "FRUIT ON THE MAP: " .. P.fruitNewsWords(f), now)
                end
            end
            N.fruits, N.fruitsHidden = shown, hidden
            first = false
        end

        -- THE NEWS --------------------------------------------------------
        -- { key, tone, title, body, breaking }, most important first; what
        -- happened in the last minute leads.
        function N.headlines(now)
            now = now or os.clock()
            local out, s = {}, N.sky
            local function add(key, tone, title, body)
                if N.wants(key) then
                    table.insert(out, { key = key, tone = tone, title = title, body = body })
                end
            end
            -- Your trades first (TRADES, user 2026-11-08): left, and when they come back.
            local tr = (P :: any).trades
            if tr then
                local okT, h = pcall(tr.headline)
                if okT and h then add("trades", h.tone, h.title, h.body) end
            end
            -- The fruits you care about next, dearest first (user, 2026-11-08:
            -- "the important fruits I wanna know before"); the rest are not news.
            local fruits = N.fruits or {}
            if #fruits > 0 then
                local names = {}
                for i = 1, math.min(3, #fruits) do names[i] = P.fruitNewsWords(fruits[i]) end
                add("fruit", "up", "FRUIT ON THE MAP", table.concat(names, " · ")
                    .. ((#fruits > 3) and (" +" .. (#fruits - 3)) or ""))
            end
            if s then
                if not s.phase then
                    add("moon", "dim", s.night and "NIGHT" or "DAY", "moon phase not readable here ("
                        .. tostring(s.src) .. ") · " .. (s.night and "day in " or "night in ") .. mins(s.edge))
                elseif s.full then
                    add("moon", "full", s.blue and "BLUE MOON" or "FULL MOON", string.format(
                        "night %d/8 · %s left · race trials, Kitsune Island (Sea Danger 6), Skull Guitar",
                        s.no, mins(s.edge)))
                else
                    local when = "full moon: order not known"
                    if s.nights == 0 then when = "FULL MOON TONIGHT, rises in " .. mins(s.toFull)
                    elseif s.nights == 1 then when = "full moon NEXT NIGHT, in " .. mins(s.toFull)
                    elseif s.nights then when = string.format("full moon in %d nights, %s", s.nights, mins(s.toFull)) end
                    if s.night then
                        add("moon", "night", string.format("NIGHT %d/8", s.no),
                            string.format("%s · day in %s · %s", PHASE[s.no], mins(s.edge), when))
                    else
                        add("moon", (s.nights == 0) and "full" or "day", string.format("DAY %d/8", s.no),
                            string.format("tonight %s · night in %s · %s", PHASE[s.no], mins(s.edge), when))
                    end
                end
            end
            if N.sea ~= 1 and N.sea ~= 2 then
                local _, root = parts()
                local here = root and root.Position
                for _, d in ipairs(ISLES) do
                    local st = N.isles[d.key]
                    if st.up then
                        local bits = { st.atJoin and "already up when you joined" or ("came " .. mins(now - st.since) .. " ago") }
                        if d.life then
                            local left = d.life - (now - st.since)
                            table.insert(bits, st.atJoin and ("lives " .. mins(d.life) .. " at most")
                                or (left > 0 and ("gone within " .. mins(left)) or ("up longer than " .. mins(d.life))))
                        end
                        local pos = st.inst and posOf(st.inst)
                        if pos and here then
                            -- The island's MIDDLE (user, 2026-10-07, read it as
                            -- the dealer's distance): said so.
                            table.insert(bits, string.format("its middle %d studs away", math.floor((pos - here).Magnitude + 0.5)))
                        end
                        -- The dealer's own distance, when the client holds him.
                        local sea = (P :: any).sea
                        local dl = (d.key == "mirage" and here and sea and sea.findDealer)
                            and sea.findDealer(st.inst, nil, false) or nil
                        if dl then
                            table.insert(bits, string.format("Advanced Fruit Dealer %d studs away (his hunt takes you to him)",
                                math.floor((dl.cf.Position - here).Magnitude + 0.5)))
                        end
                        table.insert(bits, dl and "Blue Gear at night" or d.why)
                        add(d.key, "up", d.title .. " UP", table.concat(bits, " · "))
                    elseif st.goneAt and now - st.goneAt < 300 then
                        add(d.key, "dim", d.title .. " GONE", "left " .. mins(now - st.goneAt) .. " ago"
                            .. (st.lasted and (", after " .. mins(st.lasted)) or ""))
                    elseif d.always then
                        add(d.key, "dim", "NO " .. d.title, "")
                    elseif d.key == "kitsune" and s and (s.full or s.nights == 0) then
                        add(d.key, "dim", "NO KITSUNE ISLAND", s.full and "full moon up: a boat in Sea Danger 6 spawns it"
                            or "it comes only with the full moon - tonight")
                    end
                end
                local anyElite = false
                local elites: { string } = (P :: any).ELITES or {}
                for _, n in ipairs(elites) do
                    if N.bosses[n] then
                        anyElite = true
                        add("boss:" .. n, "up", "ELITE UP", n .. ", " .. N.bosses[n])
                    end
                end
                if not anyElite then add("elite", "dim", "NO ELITE", "Diablo, Deandre, Urban: none up") end
                for _, n in ipairs(RAID) do
                    if N.bosses[n] then add("boss:" .. n, "up", string.upper(n) .. " UP", N.bosses[n]) end
                end
                -- The pirate raid at the Castle on the Sea (R4 F1): after the bosses.
                local cs = N.castle
                if cs and cs.up then
                    add("castle", "up", "PIRATES IN THE CASTLE", (cs.n > 0)
                        and string.format("the raid at the Castle on the Sea · %d pirates", cs.n)
                        or "the raid at the Castle on the Sea · the next wave is coming")
                end
                local ck = N.cake
                if ck and not N.bosses["Cake Prince"] and not N.bosses["Dough King"] then
                    if ck.left then add("cake", "dim", "CAKE PRINCE", ck.left .. " kills to go")
                    elseif ck.ready then add("cake", "up", "CAKE PRINCE", "ready - the portal can open") end
                end
            end
            if #fruits == 0 then
                add("fruit", "dim", ((N.fruitsHidden or 0) > 0) and "NO FRUIT WORTH IT" or "NO FRUIT ON THE MAP", "")
            end
            add("server", "dim", "SERVER", string.format("%d/%d players · you joined %s ago",
                #Players:GetPlayers(), Players.MaxPlayers, mins(workspace.DistributedGameTime)))
            local hot = {}
            for _, e in ipairs(N.events) do
                if now - e.at < 60 then hot[e.key] = true end
            end
            local lead, rest = {}, {}
            for _, it in ipairs(out) do
                if hot[it.key] then
                    it.breaking = true
                    table.insert(lead, it)
                else
                    table.insert(rest, it)
                end
            end
            for _, it in ipairs(rest) do table.insert(lead, it) end
            return lead
        end

        -- The chip: word, time (m:ss), tone. BREAKING for 8 s after news,
        -- else the full moon's time left / the day's time to it, else the
        -- day or night number and the time to the next dusk or dawn. Moon
        -- unticked: none of that, the chip just says NEWS.
        function N.chip(now)
            now = now or os.clock()
            if N.breakAt and now - N.breakAt < 8 then return "BREAKING", "", "breaking" end
            if not N.wants("moon") then
                -- No moon on it: your trades, when they are ticked and known.
                local tr = (P :: any).trades
                if tr and N.wants("trades") then
                    local okT, w, t, tone = pcall(tr.chip)
                    if okT and w then return w, t, tone end
                end
                return "NEWS", "", "dim"
            end
            local s = N.sky
            if not s then return "SKY", "", "dim" end
            if s.full then return s.blue and "BLUE MOON" or "FULL MOON", dur(s.edge), "full" end
            if not s.night and s.nights == 0 then return "FULL IN", dur(s.edge), "full" end
            return (s.night and "NIGHT" or "DAY") .. (s.no and (" " .. s.no) or ""), dur(s.edge),
                s.night and "night" or "day"
        end
    end
    build()
end

