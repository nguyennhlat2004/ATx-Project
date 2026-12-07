-- ELITE HUNT AND THE SERVER HOP
-- =========================================================
-- Third Sea. The Elite Pirates -- Diablo, Deandre, Urban, and Tyrant of the
-- Skies while he is up -- are ONE per server, back 8 min 45 s after the last
-- one died (Fandom, 2026-09). Only the LAST hit gets the drops, God's Chalice
-- among them; the Elite Hunter's quest (the cat at the Castle on the Sea)
-- adds progress (Yama at 30), money and EXP, nothing to the drop.
--
-- UP: the game has it loaded (near a player) or parked in ReplicatedStorage
-- (far from every player) -- bossUp reads both -- or the Elite Hunter says so.
-- Neither, after a short look: another server. The list: the game's own
-- server browser (ReplicatedStorage.__ServerBrowser, what its Servers menu
-- calls: a page number gives { [JobId] = { Count, Region } }), the Roblox
-- server list if that one fails. The JOIN: always the game's ("teleport" +
-- JobId: its SERVER starts the teleport). The Third Sea takes only
-- server-started teleports (Roblox "Secure within universe" places): one
-- started here (TeleportToPlaceInstance) is refused with "Cannot teleport
-- without a valid teleport token" (in game, 2026-09-28).
--
-- A teleport ends this script. What it knew -- your settings, the servers
-- already looked at, the counts -- goes with you twice: in the reload queued
-- on the executor (queue_on_teleport) and in a file an autoexec loader reads.
--
-- THE CHALICE ENDS IT. Leaving the server, or dying, with it in your backpack
-- loses it. Once it is seen the hunt stops in that server for good: every hop
-- refuses, and the last look is right before the teleport call itself.
-- Only huntStep leaves the block as a local (the rest are on P): the main
-- chunk is at Luau's 200-local register limit.
local huntStep
do
    -- In a function of its own: registers are per function, and a do block
    -- would still count against the main chunk's.
    local function build()
        local ELITES    = { "Diablo", "Deandre", "Urban", "Tyrant of the Skies" }
        -- The server news says which one is up. Through `any`: the type
        -- checker would otherwise bend ELITES to fit P.
        (P :: any).ELITES = ELITES
        local ELITE_NPC = Vector3.new(-5418.9, 313.7, -2826.2)   -- the Elite Hunter (public hubs' spot)
        local CHALICE   = "God's Chalice"
        -- One file PER ACCOUNT: two accounts share the executor's folder, and
        -- one's settings (eating allowed, say) must never reach the other.
        local HOP_FILE  = "NexusStella/elite_hop_" .. tostring(player.UserId) .. ".json"
        local SOURCE_URL = "https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/NexusStella.lua"
        -- Where the Elite Hunter's words send you, when no model can be seen: over
        -- the middle of the island, from the camps in LEVELS round it.
        local ELITE_ISLES = {
            { "port town",       Vector3.new(0, 250, 5600) },
            { "hydra",           Vector3.new(5300, 800, 0) },
            { "great tree",      Vector3.new(3000, 400, -7000) },
            { "floating turtle", Vector3.new(-12000, 650, -8500) },
            { "tiki",            Vector3.new(-16500, 250, 700) },
        }

        -- What the Elite Hunter answered: "none" (nothing up), "up" (it named one or
        -- gave its quest), "unknown" (no answer, or words not known here).
        local function eliteReply(r)
            if type(r) ~= "string" or #r == 0 then return "unknown" end
            local s = string.lower(r)
            if string.find(s, "anything for you", 1, true) then return "none" end
            if string.find(s, "roaming", 1, true) or string.find(s, "last seen", 1, true) then return "up" end
            for _, n in ipairs(ELITES) do
                if string.find(s, string.lower(n), 1, true) then return "up" end
            end
            return "unknown"
        end

        -- The island its words name, and a point over it.
        local function eliteIsle(r)
            if type(r) ~= "string" then return nil, nil end
            local s = string.lower(r)
            for _, i in ipairs(ELITE_ISLES) do
                if string.find(s, i[1], 1, true) then return i[1], i[2] end
            end
            return nil, nil
        end

        -- One page of the game's server browser into rows. Returns how many.
        local function browserRows(res, out)
            if type(res) ~= "table" then return 0 end
            local n = 0
            for id, d in pairs(res) do
                if type(id) == "string" and type(d) == "table" then
                    n += 1
                    table.insert(out, {
                        id = id, count = d.Count or d.Players or d.count,
                        max = d.MaxPlayers or d.Max, region = d.Region,
                    })
                end
            end
            return n
        end

        -- The servers worth joining, best first: not this one, not full, not looked
        -- at in the last revisitSecs. "fewest": fewest players first (fewer hunters,
        -- the elite more likely still standing); "most": most players first (PvP,
        -- user 2026-10-23: "I always go into a server with one player");
        -- "random": any order. rand() breaks ties so two runs do not pile into
        -- the same server.
        local function pickServers(rows, here, visited, now, revisitSecs, order, rand)
            local out, seen = {}, {}
            for _, s in ipairs(rows) do
                local id = s.id
                if type(id) == "string" and id ~= here and not seen[id] then
                    seen[id] = true
                    local cnt = tonumber(s.count) or 0
                    local max = tonumber(s.max) or 12
                    local at = visited[id]
                    if cnt < max and not (type(at) == "number" and now - at < revisitSecs) then
                        table.insert(out, { id = id, count = cnt, region = s.region, key = rand() })
                    end
                end
            end
            if order == "random" then
                table.sort(out, function(a, b) return a.key < b.key end)
            elseif order == "most" then
                table.sort(out, function(a, b)
                    if a.count ~= b.count then return a.count > b.count end
                    return a.key < b.key
                end)
            else
                table.sort(out, function(a, b)
                    if a.count ~= b.count then return a.count < b.count end
                    return a.key < b.key
                end)
            end
            return out
        end

        -- Servers looked at more than keepSecs ago are forgotten.
        local function pruneVisited(visited, now, keepSecs)
            for id, at in pairs(visited) do
                if type(at) ~= "number" or now - at > keepSecs then visited[id] = nil end
            end
            return visited
        end

        -- PING (user, 2026-10-24: "the low-ping hop"). Roblox's server list has
        -- a ping per server, but that is the average of the players IN it, not
        -- yours there; the game's browser gives each server's Region. So your
        -- own ping is measured in every server you are in and kept per region:
        -- store = { [region] = { ms, ... } }, the last 5 kept.
        -- The middle of a list of numbers (nil = empty).
        local function middle(t)
            if type(t) ~= "table" or #t == 0 then return nil end
            local s = table.clone(t)
            table.sort(s)
            local n = #s
            if n % 2 == 1 then return s[(n + 1) // 2] end
            return (s[n // 2] + s[n // 2 + 1]) / 2
        end
        local function regionLearn(store, region, ms)
            if type(region) ~= "string" or region == "" or type(ms) ~= "number" or ms <= 0 then return end
            local t = store[region]
            if type(t) ~= "table" then
                t = {}
                store[region] = t
            end
            table.insert(t, math.floor(ms + 0.5))
            while #t > 5 do table.remove(t, 1) end
        end
        -- Your ping in a region: the middle of what was measured, nil = never.
        local function regionPing(store, region)
            if type(region) ~= "string" then return nil end
            return middle(store[region])
        end
        -- The PvP order (most players first, as given) in three groups: known
        -- fast for you (<= max ms), never measured, known slow - a busy server
        -- where you lag comes last, one never tried before it. Each candidate
        -- gets .ms (its region's ping, nil = not known).
        local function pingOrder(cands, store, max)
            local fast, unknown, slow = {}, {}, {}
            for _, c in ipairs(cands) do
                c.ms = regionPing(store, c.region)
                if c.ms == nil then
                    table.insert(unknown, c)
                elseif c.ms <= max then
                    table.insert(fast, c)
                else
                    table.insert(slow, c)
                end
            end
            for _, c in ipairs(unknown) do table.insert(fast, c) end
            for _, c in ipairs(slow) do table.insert(fast, c) end
            return fast
        end

        -- The fruit worth going for, of the ones lying in this server:
        -- { orig, price, dropper, dropperNear } -> the dearest that passes, or
        -- nil. A player's drop only if you allow them AND its dropper has
        -- walked off (one standing by it is a trade in progress). No price
        -- known counts as 0: it passes only when the minimum is 0 - except a
        -- SERVER SPAWN whose fruit cannot be read on the ground (orig nil)
        -- with unknownOk: it might be anything, so it is gone for, after
        -- every known one that passes (2026-10-12). choice (orig) = your mark
        -- on the fruit menu: "take" passes under the minimum, "skip" never
        -- passes; neither touches the drop rule above.
        local function pickFruit(list, minPrice, allowDrops, unknownOk, choice)
            local best, bestScore
            for _, f in ipairs(list) do
                local mark = (choice and f.orig) and choice(f.orig) or nil
                local ok = mark ~= "skip" and ((not f.dropper) or (allowDrops and not f.dropperNear))
                local mystery = unknownOk and not f.dropper and f.orig == nil
                if ok and (mystery or mark == "take" or (f.price or 0) >= (minPrice or 0)) then
                    local score = mystery and -1 or (f.price or 0)
                    if not best or score > bestScore then best, bestScore = f, score end
                end
            end
            return best
        end

        -- BERRIES. The game tags every berry bush "BerryBush"; a bush with
        -- berries on it carries their names as attribute values (read from the
        -- public hubs, 2026-04 and 2026-09-29).
        local BERRIES = {
            "Pink Pig Berry", "White Cloud Berry", "Red Cherry Berry", "Blue Icicle Berry",
            "Green Toad Berry", "Orange Berry", "Purple Jelly Berry", "Yellow Star Berry",
        }
        P.BERRIES = BERRIES
        local IS_BERRY = {}
        for _, n in ipairs(BERRIES) do IS_BERRY[n] = true end

        -- The berries a bush's attributes name, sorted.
        local function berryNames(attrs)
            local out = {}
            if type(attrs) ~= "table" then return out end
            for _, v in pairs(attrs) do
                if type(v) == "string" and IS_BERRY[v] then table.insert(out, v) end
            end
            table.sort(out)
            return out
        end

        -- The nearest bush { names, pos } holding a berry in `want`
        -- ([name] = true), or nil.
        local function pickBerry(list, want, here)
            local best, bd = nil, math.huge
            for _, b in ipairs(list) do
                local wanted = false
                for _, n in ipairs(b.names) do
                    if want and want[n] then wanted = true break end
                end
                if wanted then
                    local d = (b.pos - here).Magnitude
                    if d < bd then best, bd = b, d end
                end
            end
            return best
        end

        -- AURA RECIPES the Barista Cousin teaches (the Berries and Aura/Skins
        -- pages, 2026-09): Legendary first.
        local RECIPES = {
            "Winter Sky", "Snow White", "Pure Red",
            "Bright Yellow", "Slimy Green", "Orange Soda", "Yellow Sunshine", "Absolute Zero",
            "Plump Purple", "Green Lizard", "Blue Jeans", "Fiery Rose", "Heat Wave",
        }
        P.RECIPES = RECIPES

        -- What ("ColorsDealer", "2") answered, in words (the public hubs: 1 or
        -- 2 = done, 0 = cannot pay).
        local function buyWords(res)
            if res == 1 then return "learned" end
            if res == 2 then return "learned (or already yours)" end
            if res == 0 then return "not enough to pay" end
            return "the game said " .. tostring(res)
        end

        -- Everything the hunt knows. `tally` and `visited` survive the hop.
        local E = {
            visited = {},
            tally = { joins = 0, found = 0, kills = 0, chalices = 0, fruits = 0, joinSecs = 0, fails = 0, since = os.time() },
            used = false,            -- the hunt was on at some point in this server
            carried = nil,           -- how this server's copy got its state: "queued reload" / "file"
            queued = false,          -- the reload is queued once per server (each call would add a copy)
            hopping = false,
            chalice = false,         -- seen in this server: no hop here, ever
            safeAt = nil,
            -- A fruit too good to lose, no slot (keepHold): [orig] = true while
            -- held; where you wait; the next storage try.
            keepHeld = nil, keepAt = nil, keepTryAt = nil,
            keepWhere = nil, keepTried = nil,    -- the spot's name; [name] = true: the game said not a safe zone
            lookStart = nil, foundHere = false,
            asks = 0, askAt = -100, questAskAt = -100, reply = nil, replyText = nil,
            npcVisited = false, dropped = false, isleTried = false,
            missSince = nil, progress = nil, lastKill = nil, lastList = nil,
            listWhy = nil,           -- why the game's server list came up empty
            lastJoin = nil,          -- how the last join went, in words
            clientRefused = false,   -- this place refused a join started here: not tried again
            eliteDoneUntil = 0,      -- this server's elite is down: not looked for till then
            why = nil,               -- why the last "nothing here" said so
            fruitNote = "no fruit gone for yet", fruitSkip = setmetatable({}, { __mode = "k" }),
            berryNote = "no berry gone for yet", berrySkip = setmetatable({}, { __mode = "k" }),
            have = {},               -- berries you hold, from the inventory ([name] = count; read = true)
            offer = nil,             -- what the Barista Cousin teaches in this server, in words
            recipeNote = "no recipe gone for yet",
            flowerNote = "no Fire Flower yet",
            flowerHave = nil,        -- Fire Flowers you hold, from the inventory
            flowerSkip = setmetatable({}, { __mode = "k" }),    -- given up on (3 grabs)
            flowerTries = setmetatable({}, { __mode = "k" }),
            flowerFirstKill = nil, flowerKills0 = 0, flowerAtCamp = nil, flowerTurn = 0,
            keepAway = nil,          -- seconds this server stays off the list beyond the usual
            note = "hunt off",
        }
        P.elite = E

        local HttpService     = game:GetService("HttpService")
        local TeleportService = game:GetService("TeleportService")

        -- The chalice on you, while you want it kept (CFG.ChaliceGuard): off =
        -- never "held", so nothing stops for it and a hop takes you away from it.
        local function holdingChalice()
            if CFG.ChaliceGuard == false then return false end
            return findTool(CHALICE) ~= nil
        end
        P.holdingChalice = holdingChalice

        local function queueFn()
            local q = (syn and syn.queue_on_teleport) or queue_on_teleport or queueonteleport
                or (fluxus and fluxus.queue_on_teleport)
            return type(q) == "function" and q or nil
        end

        -- How the next server gets this script back, in words for the panel.
        function P.reloadWay()
            local q = queueFn() and "queue_on_teleport (your executor has it)"
                or "NO queue_on_teleport on this executor - put the README's loader in its autoexec folder"
            local f = writefile and "file: yes" or "file: this executor cannot write one"
            return q .. "  ·  " .. f
        end

        local function fileRead()
            if not readfile then return nil end
            local ok, s = pcall(readfile, HOP_FILE)
            return (ok and type(s) == "string") and s or nil
        end

        local function fileWrite(s)
            if not writefile or not s then return false end
            return (pcall(writefile, HOP_FILE, s))
        end

        -- YOUR PING HERE, measured: the game's own network stats every 2 s, the
        -- last 60 kept (2 minutes). This server's region: the one the hop that
        -- brought you here chose (takeCarry), or this server's row in a list
        -- read here (a list is only its first 150 servers - yours is rarely in
        -- it). The middle of your pings is kept for that region once a server:
        -- after a minute here, or at the hop out if sooner - in bff_ping.json
        -- (every account on this PC shares one network).
        local PING_FILE = "NexusStella/ping.json"
        E.pings, E.regionPings, E.region, E.pingKept = {}, {}, nil, false
        pcall(function()
            if readfile and isfile and isfile(PING_FILE) then
                local d = HttpService:JSONDecode(readfile(PING_FILE))
                if type(d) == "table" and type(d.regions) == "table" then E.regionPings = d.regions end
            end
        end)
        local function pingHere()
            return (#E.pings >= 5) and middle(E.pings) or nil
        end
        local function keepPing()
            local ms = pingHere()
            if E.pingKept or not (E.region and ms) then return end
            E.pingKept = true
            regionLearn(E.regionPings, E.region, ms)
            pcall(function()
                if writefile then writefile(PING_FILE, HttpService:JSONEncode({ regions = E.regionPings })) end
            end)
        end
        task.spawn(function()
            while _G.BFF == P do
                pcall(function()
                    local ms = game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
                    if type(ms) == "number" and ms > 0 and ms < 2000 then
                        table.insert(E.pings, ms)
                        if #E.pings > 60 then table.remove(E.pings, 1) end
                    end
                end)
                if #E.pings >= 30 then pcall(keepPing) end
                task.wait(2)
            end
        end)
        -- A list was read: this server's row names its region (when it is in
        -- the first 150), and your ping here is kept.
        function P.pingLearn(rows)
            for _, r in ipairs(rows) do
                if r.id == game.JobId and type(r.region) == "string" then
                    E.region = r.region
                    break
                end
            end
            keepPing()
        end
        function P.pingRank(cands)
            return pingOrder(cands, E.regionPings, CFG.PvpPingMax or 150)
        end
        function P.pingNote()
            local ms = pingHere()
            local known = {}
            for region in pairs(E.regionPings) do
                local p = regionPing(E.regionPings, region)
                if p then table.insert(known, { region, p }) end
            end
            table.sort(known, function(a, b) return a[2] < b[2] end)
            local max = CFG.PvpPingMax or 150
            local words = {}
            for i, k in ipairs(known) do
                if i > 6 then break end
                table.insert(words, string.format("%s %d%s", k[1], math.floor(k[2] + 0.5), (k[2] > max) and " (slow)" or ""))
            end
            return string.format("ping   here %s%s\nknown  %s",
                ms and string.format("%d ms", math.floor(ms + 0.5)) or "measuring",
                E.region and ("  ·  " .. E.region) or "",
                (#words > 0) and table.concat(words, "  ·  ")
                    or "none yet - each server you are in is measured, kept when you hop")
        end

        -- The state that goes to the next server. resume = the hunt starts there by
        -- itself. Only for 5 minutes: a hunt you left an hour ago is not resumed.
        -- to = the server being joined ({ id, region }): its region is taken
        -- on arrival if that is really the server you land in (your ping there
        -- is kept for it).
        local function carryState(resume, to)
            local cfg = {}
            for k, v in pairs(CFG) do cfg[k] = v end
            local t = {
                v = 1, build = P.build, userId = player.UserId, resume = resume and true or false,
                freshUntil = os.time() + 300, hopAt = os.time(), fromJob = game.JobId,
                visited = E.visited, tally = E.tally, cfg = cfg,
                toJob = to and to.id or nil, toRegion = to and to.region or nil,
            }
            local ok, s = pcall(function() return HttpService:JSONEncode(t) end)
            if not ok then
                -- Something in your settings will not go into JSON: the hunt
                -- still goes on over there, on that copy's defaults.
                t.cfg = nil
                ok, s = pcall(function() return HttpService:JSONEncode(t) end)
            end
            return ok and s or nil
        end

        local function queueReload(carry)
            if E.queued then return end
            local q = queueFn()
            if not q then return end
            local url = _G.BFF_SOURCE or SOURCE_URL
            -- Through the key gate the URL already has "?k=...", so the cache
            -- buster joins with "&" there; the raw URL keeps "?" (2026-11-20).
            local buster = string.find(url, "?", 1, true) and "&cb=" or "?cb="
            local code = "repeat task.wait() until game:IsLoaded()\n"
                .. (carry and string.format("_G.BFF_CARRY = %q\n", carry) or "")
            -- Owner test build loaded from the workspace (_G.BFF_LOCAL =
            -- "ff_r3.lua"): the hop reloads that same file, not the live
            -- URL, so an unpushed build survives a hop (2026-11-23).
            local localFile = _G.BFF_LOCAL
            if type(localFile) == "string" and localFile ~= "" then
                code = code .. string.format("_G.BFF_LOCAL = %q\n", localFile)
                    .. string.format("pcall(function() loadstring(readfile(%q))() end)\n", localFile)
            else
                code = code .. string.format(
                    "local ok_, s_ = pcall(function() return game:HttpGet(%q .. %q .. tostring(tick())) end)\n"
                    .. "task.wait()\nif ok_ and type(s_) == 'string' then local f_ = loadstring(s_); if f_ then f_() end end\n",
                    url, buster)
            end
            if pcall(q, code) then E.queued = true end
        end

        -- On load: state carried from the server before. The file (written at every
        -- teleport attempt) is newer than the queued copy (queued once), so it wins
        -- when both are there. Returns true when the hunt should start by itself.
        local function takeCarry()
            local queued = _G.BFF_CARRY
            _G.BFF_CARRY = nil
            local s, via = fileRead(), "file"
            local t
            if s then
                local ok, d = pcall(function() return HttpService:JSONDecode(s) end)
                if ok and type(d) == "table" then t = d end
            end
            if not t and type(queued) == "string" then
                local ok, d = pcall(function() return HttpService:JSONDecode(queued) end)
                if ok and type(d) == "table" then t, via = d, "queued reload" end
            end
            if not t then return false end
            -- Another account's state: nothing of it is taken.
            if t.userId ~= nil and t.userId ~= player.UserId then return false end
            -- This server's region: the one the hop chose, if it is this one.
            if t.toJob == game.JobId and type(t.toRegion) == "string" then E.region = t.toRegion end
            if type(t.visited) == "table" then E.visited = t.visited end
            if type(t.tally) == "table" then
                for k, v in pairs(t.tally) do
                    if type(v) == "number" then E.tally[k] = v end
                end
            end
            local fresh = tonumber(t.freshUntil) and os.time() <= t.freshUntil
            -- Written in THIS server: nothing hopped (a copy run again by hand).
            if not fresh or t.fromJob == game.JobId then return false end
            -- Settings only from a copy of THIS build: an older copy's would
            -- carry its old defaults through every hop after it (the far edge
            -- 8,000, M1 0.12...) and the update would look like it never came.
            if type(t.cfg) == "table" and t.build == P.build then
                for k, v in pairs(t.cfg) do
                    if CFG[k] ~= nil then CFG[k] = v end
                end
            elseif type(t.cfg) == "table" then
                print("[NexusStella] hop: settings from build " .. tostring(t.build or "old")
                    .. " not taken - this build's (" .. tostring(P.build) .. ") defaults")
            end
            if not t.resume then return false end
            -- Two loaders in one server (autoexec AND the queue): count the join once.
            if t.arrivedJob ~= game.JobId then
                E.tally.joins += 1
                local secs = os.time() - (tonumber(t.hopAt) or os.time())
                if secs >= 0 and secs < 300 then E.tally.joinSecs += secs end
                -- THE HOP JOURNAL: where the hop landed. Another server than
                -- the one it chose = that one dropped you, and this is the
                -- reconnect / rejoin (2026-12-02: "please reconnect").
                pcall(function()
                    if type(t.toJob) == "string" and t.toJob ~= game.JobId then
                        P.hopDiag("arrived ELSEWHERE", string.format(
                            "the hop chose %s - you are in %s: that server dropped you%s  ·  %d s after the hop  ·  %s",
                            t.toJob, game.JobId, t.arrivedJob and " after you got there" or "", secs, via))
                    else
                        P.hopDiag("arrived", string.format("%d s after the hop  ·  %s", secs, via))
                    end
                    P.hopTurnFree()
                end)
                t.arrivedJob = game.JobId
                t.tally = E.tally          -- with this join in it
                pcall(function() fileWrite(HttpService:JSONEncode(t)) end)
            end
            CFG.Hunt, CFG.RaidMode, CFG.RandomMode = true, false, false
            E.used, E.carried = true, via
            return true
        end
        P.takeCarry = takeCarry

        -- The next server's copy must not start by itself (you stopped it, or the
        -- chalice came in).
        local function carryOff()
            if E.used then fileWrite(carryState(false)) end
        end
        P.carryOff = carryOff

        local function notify(text)
            pcall(function()
                game:GetService("StarterGui"):SetCore("SendNotification", {
                    Title = "Fast Farm", Text = text, Duration = 30,
                })
            end)
        end

        -- THE CHALICE: the hunt is over in this server, for good -- not even
        -- turning it off and on hops again here. Marking it is safe from any
        -- thread (the panel's Hop now); the hover is the main loop's.
        local function markChalice()
            if E.chalice then return end
            E.chalice = true
            E.tally.chalices += 1
            carryOff()
            notify("God's Chalice! Elite hunt stopped - no server hop.")
            print("[NexusStella] God's Chalice - elite hunt stopped in this server, no hop.")
        end

        -- Up out of reach and held there; no hop, no fight. Stop gives you the
        -- character back.
        local function chaliceStop()
            markChalice()
            releasePile()
            local _, r = parts()
            if r and not E.safeAt then
                E.safeAt = r.Position + Vector3.new(0, 300, 0)
                flyTo(E.safeAt)
            end
            setState("CHALICE")
            E.note = holdingChalice()
                and "GOD'S CHALICE - hunt stopped, no hop in this server. Dying or leaving loses it."
                or "the chalice came in this server - the hunt stays stopped here (Stop to take over)"
            say(E.note)
        end

        -- Every server the game's browser lists, a page at a time, until a page adds
        -- nothing new.
        -- What a page came back as, in words: the shape tells a moved format
        -- from an empty one.
        local function shapeOf(res)
            if type(res) ~= "table" then return type(res) .. " " .. tostring(res) end
            local n, k1, v1 = 0, nil, nil
            for k, v in pairs(res) do
                n += 1
                if n == 1 then k1, v1 = k, v end
            end
            if n == 0 then return "an empty table" end
            return string.format("a table of %d, first %s %s -> %s", n, type(k1), tostring(k1), type(v1))
        end

        local function browserList(myEpoch)
            local sb = RS:FindFirstChild("__ServerBrowser")
            if not sb then
                E.listWhy = "the game's server browser (ReplicatedStorage.__ServerBrowser) is missing"
                return nil
            end
            E.listWhy = nil
            local out, seen = {}, {}
            for page = 1, 40 do
                if stale(myEpoch) then break end
                local rows = {}
                local ok, res = pcall(function() return sb:InvokeServer(page) end)
                if not ok or browserRows(res, rows) == 0 then
                    if page == 1 then
                        E.listWhy = ok and ("its page 1 gave " .. shapeOf(res))
                            or ("its page 1 failed: " .. tostring(res))
                    end
                    break
                end
                local new = 0
                for _, row in ipairs(rows) do
                    if not seen[row.id] then
                        seen[row.id] = true
                        new += 1
                        table.insert(out, row)
                    end
                end
                if new == 0 or #out >= 150 then break end
                say(string.format("hop: reading the server list  %d", #out))
            end
            return out
        end

        -- THE ROBLOX LIST, NOT GIVEN UP ON ONE ANSWER (2026-12-02, user: "server
        -- hopping is not working"). The game's own browser has answered page 1
        -- with an empty table since 2026-12-01 (a game update), so every hop
        -- reads this list - and the log showed "0 listed" round after round
        -- (Roblox's "too many requests" when two accounts hop together): one
        -- failed answer was the whole round. Now each page is asked up to 3
        -- times (2 s, 4 s apart); what the answer was is kept (E.robloxWhy);
        -- and a list read in the last 3 minutes is used when a fresh one
        -- cannot be had (the servers already joined are left out by
        -- pickServers either way).
        local function robloxList(myEpoch)
            local out, cursor = {}, ""
            E.robloxWhy = nil
            for _ = 1, 3 do
                if stale(myEpoch) then break end
                local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s",
                    game.PlaceId, (cursor ~= "") and ("&cursor=" .. cursor) or "")
                local data
                for try = 1, 3 do
                    local ok, body = pcall(function() return game:HttpGet(url) end)
                    task.wait()     -- never run on from HttpGet: the top of this file
                    if ok and type(body) == "string" then
                        local ok2, d = pcall(function() return HttpService:JSONDecode(body) end)
                        if ok2 and type(d) == "table" and type(d.data) == "table" then
                            data = d
                            break
                        end
                        local e = ok2 and type(d) == "table" and type(d.errors) == "table" and d.errors[1]
                        E.robloxWhy = (type(e) == "table" and e.message) and ("Roblox said " .. tostring(e.message))
                            or "an answer that is not a server list"
                    else
                        E.robloxWhy = "the call failed: " .. tostring(body)
                    end
                    if try == 3 or stale(myEpoch) then break end
                    task.wait(2 * try)
                end
                if not data then break end
                for _, s in ipairs(data.data) do
                    table.insert(out, { id = s.id, count = s.playing, max = s.maxPlayers })
                end
                cursor = data.nextPageCursor
                if type(cursor) ~= "string" or cursor == "" then break end
            end
            if #out > 0 then
                E.rowsCache = { at = os.clock(), rows = out }
            elseif E.rowsCache and os.clock() - E.rowsCache.at < 180 then
                E.robloxWhy = string.format("%s - the list read %d s ago used", tostring(E.robloxWhy or "no answer"),
                    math.floor(os.clock() - E.rowsCache.at))
                out = E.rowsCache.rows
            end
            return out
        end

        -- One join. Returns only if it did not happen (a teleport that works ends
        -- this script mid-wait). The game's server join whatever list the JobId
        -- came from; one started here only without it, and never again in this
        -- server once refused for want of a teleport token.
        -- gone (R4 F2): the hop's cancel test (Stop, a cancel) - asked right
        -- before the teleport call, so a hop cancelled while the list was
        -- read never asks for one.
        local function joinServer(id, myEpoch, gone)
            local function off() return stale(myEpoch) or (gone ~= nil and gone()) end
            local sb = RS:FindFirstChild("__ServerBrowser")
            local via = sb and "game" or "here"
            if not sb and E.clientRefused then
                E.lastJoin = "no way to join: the game's server join is missing, and this place refuses joins started here"
                return false
            end
            local failed, why, ret = false, nil, nil
            local c1, c2
            pcall(function()
                c1 = TeleportService.TeleportInitFailed:Connect(function(p, result, msg)
                    if p == player then
                        failed = true
                        why = tostring(msg or result)
                    end
                end)
            end)
            pcall(function()
                c2 = player.OnTeleport:Connect(function(st)
                    if st == Enum.TeleportState.Failed then failed = true end
                end)
            end)
            -- Its own thread: the game's server may take its time answering, and
            -- the wait below must still end.
            task.spawn(function()
                if off() then
                    failed, why = true, "stopped"
                    return
                end
                local ok, r = pcall(function()
                    if via == "game" then return sb:InvokeServer("teleport", id) end
                    TeleportService:TeleportToPlaceInstance(game.PlaceId, id, player)
                end)
                if ok then ret = r else
                    failed = true
                    why = "the call failed: " .. tostring(r)
                end
            end)
            local t0 = os.clock()
            while not failed and os.clock() - t0 < 15 and not off() do
                task.wait(0.25)
            end
            if c1 then pcall(function() c1:Disconnect() end) end
            if c2 then pcall(function() c2:Disconnect() end) end
            if not failed then
                why = off() and "stopped"
                    or ("no teleport within 15 s" .. ((ret ~= nil) and ("  (the game said " .. tostring(ret) .. ")") or ""))
            end
            why = tostring(why or "refused")
            if via == "here" and string.find(string.lower(why), "token", 1, true) then
                E.clientRefused = true
            end
            E.lastJoin = (via == "game" and "game's join: " or "join from here: ") .. why
            print("[NexusStella] hop: " .. E.lastJoin)
            return false
        end

        -- ONE ACCOUNT HOPS AT A TIME (2026-12-02, user: "with multiple accounts
        -- hopping it says disconnected, unknown error"). The logs: this PC has
        -- 7.3 GB, three clients keep Roblox at memory pressure level 3 all
        -- session, and the two drops of the day (08:03 and 08:05 UTC) were two
        -- accounts teleporting together - two new maps loading at once. A hop
        -- now takes the turn in a file every account shares (the executor's
        -- folder): another account's turn under HOP_TURN s old = wait for it
        -- (its arrival frees it sooner). P.hopTurnWait is pure for the tests.
        local HOP_TURN_FILE, HOP_TURN = "NexusStella/hop_turn.json", 45
        -- turn = the file's { uid, at, done }; -> seconds to wait (0 = go).
        function P.hopTurnWait(turn, uid, now)
            if type(turn) ~= "table" or turn.uid == nil or turn.uid == uid or turn.done then return 0 end
            local age = now - (tonumber(turn.at) or 0)
            if age < 0 or age >= HOP_TURN then return 0 end
            return HOP_TURN - age
        end
        local function turnRead()
            local ok, t = pcall(function()
                if not (isfile and isfile(HOP_TURN_FILE)) then return nil end
                return HttpService:JSONDecode(readfile(HOP_TURN_FILE))
            end)
            return ok and t or nil
        end
        local function turnWrite(done)
            pcall(function()
                if writefile then
                    writefile(HOP_TURN_FILE, HttpService:JSONEncode({ uid = player.UserId, at = os.time(), done = done }))
                end
            end)
        end
        P.hopTurnRead, P.hopTurnWrite = turnRead, turnWrite
        -- Arrived (takeCarry): our turn is over, the next account may go.
        function P.hopTurnFree()
            local t = turnRead()
            if type(t) == "table" and t.uid == player.UserId and not t.done then turnWrite(true) end
        end

        -- THE HOP JOURNAL (user: "diagnose every part that is going wrong").
        -- Every hop out, every arrival, every drop the next copy can see -
        -- with your memory then - in bff_hop_journal.json (all accounts, the
        -- last 80) and as a "[NexusStella] hopdiag:" line in the Roblox log.
        local JOURNAL = "NexusStella/hop_journal.json"
        function P.hopDiag(event, detail)
            local mb = nil
            pcall(function() mb = math.floor(game:GetService("Stats"):GetTotalMemoryUsageMb()) end)
            local line = string.format("%s  ·  %s%s", tostring(event), tostring(detail or ""),
                mb and string.format("  ·  memory %d MB", mb) or "")
            print("[NexusStella] hopdiag: " .. line)
            pcall(function()
                if not (readfile and writefile) then return end
                local list = {}
                if isfile and isfile(JOURNAL) then
                    local ok, d = pcall(function() return HttpService:JSONDecode(readfile(JOURNAL)) end)
                    if ok and type(d) == "table" then list = d end
                end
                table.insert(list, { t = os.time(), uid = player.UserId, job = game.JobId, place = game.PlaceId,
                    event = event, detail = detail, mb = mb })
                while #list > 80 do table.remove(list, 1) end
                writefile(JOURNAL, HttpService:JSONEncode(list))
            end)
        end

        -- THE HOP. Refused outright with the chalice; looked at again right before
        -- every teleport call. keepAway: seconds this server stays off the
        -- list beyond the usual (a Fire Flower came here: 5-15 min of none).
        local function hop(why, keepAway)
            if E.chalice or holdingChalice() then
                if holdingChalice() then markChalice() end
                E.note = "hop refused - the God's Chalice is in this server with you"
                say(E.note)
                return false
            end
            -- A FRUIT TOO GOOD TO LOSE (CFG.FruitKeepValue) that cannot be
            -- stored stays with you here: storage tried once more first, then
            -- not one teleport - by hand, PvP or hunt.
            if P.keepersLeft and not E.hopping then
                local keep = P.keepersLeft(true)
                if #keep > 0 then
                    E.note = "hop refused - " .. P.keepWords(keep) .. " cannot be stored and a hop loses it"
                    say(E.note)
                    return false
                end
            end
            if E.hopping then return false end
            E.hopping = true
            -- STOP CANCELS IT (R4 F2, owner: Stop still hopped). Two tokens:
            -- the farm's epoch (P.stop) and the hop's own (P.hopCancel - a
            -- hop by hand runs with the farm stopped, so the epoch alone
            -- cannot end it). gone() is asked before every step that leads
            -- to a teleport: the list, each join, right before the call.
            local myEpoch, myToken = epoch, E.hopToken
            local function gone() return stale(myEpoch) or E.hopToken ~= myToken end
            local function cancelled()
                -- P.hopCancel already said so and freed E.hopping (a new
                -- hop may be running by now: its flag is not ours to clear).
                if E.hopToken == myToken then
                    E.hopping = false
                    E.note = "hop stopped"
                end
                return false
            end
            releasePile()
            setState("HOP")
            -- A fruit in the backpack is lost on a hop: stored first (P.storeBeforeHop).
            if P.storeBeforeHop then pcall(P.storeBeforeHop) end
            if gone() then return cancelled() end
            local now = os.time()
            E.visited[game.JobId] = now + (tonumber(keepAway) or 0)
            pruneVisited(E.visited, now, 3600)
            for round = 1, 3 do
                say("hop: reading the server list  (" .. tostring(why) .. ")")
                local rows, via = browserList(myEpoch), "browser"
                if not rows or #rows == 0 then rows, via = robloxList(myEpoch), "roblox" end
                if P.pingLearn then pcall(P.pingLearn, rows or {}) end
                -- PvP on: the busiest servers, whatever the hunts' order says,
                -- in regions fast for you first (P.pingRank).
                local order = (CFG.Pvp and CFG.PvpHopBusy) and "most" or CFG.HopOrder
                local cands = pickServers(rows or {}, game.JobId, E.visited, os.time(),
                    (CFG.HopRevisit or 10) * 60, order, math.random)
                if order == "most" and P.pingRank then cands = P.pingRank(cands) end
                E.lastList = string.format("%d listed, %d worth joining  ·  %s", #(rows or {}), #cands,
                    via == "browser" and "the game's server browser"
                        or ("the Roblox server list" .. (E.robloxWhy and (" (" .. E.robloxWhy .. ")") or "")
                            .. "  ·  the game's browser: " .. tostring(E.listWhy or "empty")))
                print("[NexusStella] hop: " .. E.lastList)
                for i, s in ipairs(cands) do
                    if i > 5 or gone() then break end
                    if holdingChalice() then
                        E.hopping = false
                        markChalice()
                        return false
                    end
                    -- Another account mid-hop: its turn first.
                    local waited = 0
                    while not gone() do
                        local w = P.hopTurnWait(turnRead(), player.UserId, os.time())
                        if w <= 0 then break end
                        E.note = string.format("hop: another account is hopping - waiting for its turn  %ds", math.ceil(w))
                        say(E.note)
                        task.wait(1)
                        waited += 1
                    end
                    if gone() then break end
                    if waited > 0 then P.hopDiag("waited", waited .. " s for another account's hop") end
                    turnWrite(false)
                    P.hopDiag("hop out", string.format("%s  ·  to %s (%d players)  ·  %s", tostring(why),
                        tostring(s.id), tonumber(s.count) or -1, E.lastList or "?"))
                    E.visited[s.id] = os.time()
                    local carry = carryState(CFG.Hunt and P.running, s)
                    fileWrite(carry)
                    E.carryOut = true          -- a cancel writes resume = false over it
                    queueReload(carry)
                    E.note = string.format("hop: joining a server with %d players%s  (%s)", s.count,
                        s.region and ("  ·  " .. tostring(s.region) .. (s.ms and string.format(" ~%d ms", math.floor(s.ms + 0.5))
                            or " (your ping there not known yet)")) or "", tostring(why))
                    say(E.note)
                    joinServer(s.id, myEpoch, gone)
                    if gone() then break end
                    P.hopDiag("join refused", tostring(E.lastJoin))
                    turnWrite(true)
                    -- Still here: that one refused (full, gone, or teleports throttled).
                    E.tally.fails += 1
                    task.wait(1)
                end
                if gone() then return cancelled() end
                task.wait(3 * round)
                if gone() then return cancelled() end
            end
            E.hopping = false
            E.note = "hop failed three times - trying again shortly  (" .. tostring(E.lastJoin or E.lastList) .. ")"
            say(E.note)
            return false
        end

        -- CANCEL (R4 F2): every hop in flight gives up before its next
        -- teleport call - the list being read, the join being waited on, the
        -- retry rounds. A carry already written for the next server is
        -- written again with resume = false: a teleport the game's server
        -- had already started lands with the hunt stopped.
        -- keepCarry: a new copy of the script is replacing this one (P.stop
        -- "reload") - what was carried stays carried.
        function P.hopCancel(keepCarry)
            E.hopToken = (E.hopToken or 0) + 1
            local was = E.hopping
            E.hopping = false
            if E.carryOut and not keepCarry then
                E.carryOut = false
                pcall(function() fileWrite(carryState(false)) end)
            end
            if was then
                E.note = "hop stopped"
                say(E.note)
            end
            return was
        end
        function P.hopPending() return E.hopping == true end
        -- Why no hop can happen now (the Home button dims and says it), or
        -- nil. The chalice only: the fruit-too-good-to-lose check stores and
        -- unequips, so it runs on the tap (hop says why it refused).
        function P.hopBlocked()
            if E.chalice or holdingChalice() then return "the God's Chalice is with you" end
            return nil
        end

        function P.hopNow()
            task.spawn(function() hop("by hand") end)
        end

        -- Is one up? The first of the elites the game has loaded or parked.
        local function eliteUp()
            for _, n in ipairs(ELITES) do
                local at, where = bossUp(n)
                if at then return n, at, where end
            end
            return nil, nil, nil
        end

        -- The quest tracker's title (Main.Quest, what the public hubs read). Second
        -- value: it is an elite's.
        local function eliteQuestShown()
            local ok, txt = pcall(function()
                local q = player.PlayerGui.Main.Quest
                if not q.Visible then return nil end
                return q.Container.QuestTitle.Title.Text
            end)
            if not ok or type(txt) ~= "string" then return nil, false end
            for _, n in ipairs(ELITES) do
                if string.find(txt, n, 1, true) then return txt, true end
            end
            return txt, false
        end

        local function askHunter()
            local cf = commF()
            E.asks += 1
            E.askAt = os.clock()
            if not cf then E.reply, E.replyText = "unknown", "no CommF_ remote" return "unknown" end
            local ok, r = pcall(function() return cf:InvokeServer("EliteHunter") end)
            E.reply = eliteReply(ok and r or nil)
            E.replyText = ok and tostring(r) or "error"
            return E.reply
        end

        local function readProgress()
            local cf = commF()
            if not cf then return end
            local ok, r = pcall(function() return cf:InvokeServer("EliteHunter", "Progress") end)
            if ok and tonumber(r) then E.progress = tonumber(r) end
        end

        -- The elite's quest, while it is still up (it counts toward Yama only if held
        -- when it dies). Asked from where you stand; if that gets no answer at all,
        -- once per server from in front of the Elite Hunter.
        local function takeEliteQuest(myEpoch)
            local shown, isElite = eliteQuestShown()
            if isElite then return true end
            if os.clock() - E.questAskAt < 6 then return false end
            E.questAskAt = os.clock()
            if shown and not E.dropped then
                E.dropped = true
                local cf = commF()
                if cf then pcall(function() cf:InvokeServer("AbandonQuest") end) end
                task.wait(0.4)
            end
            local cls = askHunter()
            shown, isElite = eliteQuestShown()
            if isElite then return true end
            if cls == "unknown" and not E.npcVisited then
                E.npcVisited = true
                setState("FLY")
                say("to the Elite Hunter for the quest (asking from here got no answer)")
                flyTo(ELITE_NPC + Vector3.new(0, 3, 0))
                if stale(myEpoch) then return false end
                task.wait(0.5)
                askHunter()
                shown, isElite = eliteQuestShown()
                return isElite
            end
            return false
        end

        -- A fresh look in this server (arrival, or after the last one went down).
        local function lookAgain()
            E.lookStart, E.foundHere, E.asks, E.reply, E.replyText = os.clock(), false, 0, nil, nil
            E.swordFlown = false
            E.isleTried, E.missSince = false, nil
            -- The Fire Flower clock starts again at the next kill.
            E.flowerFirstKill, E.flowerKills0, E.flowerAtCamp = nil, stats.kills, nil
        end

        -- FRUITS ON THE GROUND (probed in game 2026-09-28): a Tool in
        -- workspace, seen map-wide, Name "X Fruit", attribute OriginalName
        -- "X-X"; a player's drop also carries DroppedBy / DroppedAt / ItemId.
        -- Prices: the game's own list (GetFruits gives every fruit with its
        -- price; OnSale marks today's stock), read every 5 minutes.
        -- Both dealers' lists (2026-10-24): a fruit only the Mirage dealer
        -- sells still gets a price; the dearer one counts. The list is also
        -- P.fruitCatalog - a spawn's mesh name is matched against it.
        local prices, pricesAt = P.fruitCatalog, -1e9
        local function priceOf(orig)
            if os.clock() - pricesAt > 300 then
                pricesAt = os.clock()
                local cf = commF()
                for _, mirage in ipairs({ false, true }) do
                    local ok, res = pcall(function() return cf and cf:InvokeServer("GetFruits", mirage) end)
                    if ok and type(res) == "table" then
                        for _, f in pairs(res) do
                            local p = type(f) == "table" and f.Name and tonumber(f.Price)
                            if p and p > (prices[f.Name] or 0) then prices[f.Name] = p end
                        end
                    end
                end
            end
            return orig and prices[orig] or nil
        end
        P.fruitPrice = priceOf

        -- Every fruit lying in this server (P.groundFruit: a Tool or a Model -
        -- the game's spawn too, not only a player's drop).
        -- Fruits you carry teach their look (they carry OriginalName), every 15 s.
        local bagAt = -1e9
        local function looksFromBag()
            if os.clock() - bagAt < 15 then return end
            bagAt = os.clock()
            for _, src in ipairs({ player:FindFirstChild("Backpack"), player.Character }) do
                for _, t in ipairs(src and src:GetChildren() or {}) do
                    local o = P.isPhysicalFruit(t) and t:GetAttribute("OriginalName")
                    if type(o) == "string" then P.looksTeach(t, o) end
                end
            end
        end
        P.looksFromBag = looksFromBag

        local function fruitsLying()
            local out, now = {}, os.clock()
            priceOf(nil)                    -- the list first: a spawn's mesh name is matched against it
            pcall(looksFromBag)
            for _, c in ipairs(workspace:GetChildren()) do
                local g = not (E.fruitSkip[c] and now < E.fruitSkip[c]) and P.groundFruit(c) or nil
                if g then
                    local h = g.handle
                    local dropper = c:GetAttribute("DroppedBy")
                    local near = false
                    if dropper then
                        for _, pl in ipairs(Players:GetPlayers()) do
                            local rr = pl ~= player and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
                            if rr and (rr.Position - h.Position).Magnitude < 30 then near = true break end
                        end
                    end
                    P.fruitShape(c)
                    table.insert(out, { tool = c, orig = g.orig, name = g.name, price = g.orig and priceOf(g.orig) or nil,
                        dropper = dropper, dropperNear = near, pos = h.Position, handle = h,
                        how = g.how, looks = g.looks, loading = g.loading, isle = P.isleOf(h.Position) })
                end
            end
            return out
        end
        P.fruitsLying = fruitsLying

        -- A fruit in words: "Dragon Fruit $3.5M at Hydra Island".
        local function fruitWords(f)
            local p = f.price
            local price = p and ((p >= 1e6) and string.format("$%.1fM", p / 1e6) or ("$" .. tostring(p)))
                or (f.orig and "$?" or (f.loading and "still loading" or "not named yet"))
            return string.format("%s %s%s", f.orig and f.name or "a spawn", price, f.isle and (" at " .. f.isle) or "")
        end
        P.fruitWords = fruitWords

        -- READY FIRST (user, 2026-11-08: "the moment I enter a server ... it
        -- went there ... I didn't load the game properly, so I was not able
        -- to pick the fruit" - "first it should check my fruits, then start
        -- doing"): in a fresh server the fruit hunt waits until the game is
        -- loaded, your character stands, your data is in (your level), and
        -- it has read what you have - the fruits you carry, your storage.
        -- 30 s at most, then it goes and says so. true = still waiting.
        function P.fruitWait()
            local e = E :: any                         -- its fields are new here
            if e.fruitReady then return false end
            local now = os.clock()
            e.fruitReadyFrom = e.fruitReadyFrom or now
            local waited = now - e.fruitReadyFrom
            local _, r = parts()
            local loaded = game:IsLoaded() and r ~= nil and (playerLevel() or 0) > 0
            if loaded then e.fruitLoadedAt = e.fruitLoadedAt or now end
            local stored, src
            if loaded and now >= (e.fruitInvAt or 0) then
                e.fruitInvAt = now + 2
                local sf = (P :: any).storedFruits
                if sf then stored, src = sf() end
                if stored then e.fruitStock, e.fruitStockDirty = stored, false end
            end
            -- An empty storage reads as nothing: 4 s loaded is enough then.
            local done = stored ~= nil or (loaded and now - e.fruitLoadedAt >= 4) or waited >= 30
            if not done then
                e.note = string.format("waiting for the game to load before any fruit  %.0fs  (%s)", waited,
                    loaded and "reading your fruits" or "game, character, your data")
                say(e.note)
                return true
            end
            e.fruitReady = true
            local total = 0
            for _, c in pairs(stored or {}) do total += tonumber(c) or 0 end
            e.fruitInv = { carried = P.carriedFruits(), stored = stored and total or nil }
            local cap, capFrom = P.fruitCapNow(stored)
            print(string.format("[NexusStella] fruit: ready after %.0fs%s - you carry %d fruit%s, your storage %s  ·  %s", waited,
                loaded and "" or " (NOT loaded - going anyway)", e.fruitInv.carried, (e.fruitInv.carried == 1) and "" or "s",
                stored and string.format("holds %d (%s)", total, tostring(src)) or "was not read",
                cap and string.format("%d of each fruit fit (%s)", cap, capFrom) or "its size per fruit not read"))
            return false
        end

        -- -> the fruit to go for; or nil, true = one here is still loading
        -- (nothing decided yet - P.fruitHold); or nil = none worth it.
        local function fruitWanted()
            if not (CFG.Hunt and CFG.HuntKind == "fruit") then return nil end
            local e = E :: any                         -- its fields are new here
            local list = fruitsLying()
            e.fruitSeen = e.fruitSeen or setmetatable({}, { __mode = "k" })
            local waitFor, secs = P.fruitHold(list, os.clock(), e.fruitSeen, CFG.FruitLoadWait)
            if waitFor then
                e.fruitHoldNote = string.format("a fruit%s is still loading - named before anything is decided  (%.0fs)",
                    waitFor.isle and (" at " .. waitFor.isle) or "", secs)
                return nil, true
            end
            -- Full of it = left where it lies (P.fruitFull). Only when a fruit
            -- is stored at once; your storage is read again after any store.
            local take, full = list, {}
            if CFG.FruitSkipFull ~= false and CFG.FruitStore then
                if (e.fruitStock == nil or e.fruitStockDirty) and os.clock() >= (e.fruitStockAt or 0) then
                    e.fruitStockAt = os.clock() + 5
                    local sf = (P :: any).storedFruits
                    local stock = sf and (sf())
                    if stock then e.fruitStock, e.fruitStockDirty = stock, false end
                end
                local cap = P.fruitCapNow(e.fruitStock)
                e.fullSaid = e.fullSaid or setmetatable({}, { __mode = "k" })
                take = {}
                for _, f in ipairs(list) do
                    local isFull, n = false, 0
                    if f.orig and not P.isKeeper(f.orig, CFG.FruitKeepValue) then
                        isFull, n = P.fruitFull(f.orig, e.fruitStock, cap, P.storedCount)
                    end
                    if isFull then
                        local w = string.format("%s: your storage is full of it (%d/%d)", P.fruitBase(f.orig), n, cap)
                        table.insert(full, w)
                        if not e.fullSaid[f.tool] then
                            e.fullSaid[f.tool] = true
                            print("[NexusStella] fruit: left where it lies - " .. w)
                        end
                    else
                        table.insert(take, f)
                    end
                end
            end
            local f = pickFruit(take, CFG.FruitMinPrice, CFG.FruitPlayerDrops, CFG.FruitUnknownSpawn, P.fruitChoice)
            if not f then
                -- Why it moves on, with what it left (a cheap one, one not named, one you are full of).
                local left = {}
                for i = 1, math.min(3, #take) do left[i] = fruitWords(take[i]) end
                for i = 1, math.min(2, #full) do table.insert(left, full[i]) end
                E.fruitWhy = "no fruit worth it here" .. ((#left > 0) and (" (" .. table.concat(left, "; ") .. ")") or "")
            end
            return f
        end
        P.fruitWanted = fruitWanted

        -- StoreFruit for a physical fruit you carry, by the name the game gave
        -- it. -> true + its name, or false + its name + why. The game's
        -- answers (its own Store dialogue, decompiled v4623): a number = your
        -- storage is full (that number = how many of EACH fruit it holds),
        -- nil / false = failed.
        -- PROVEN BY THE COUNT (user, 2026-11-08: a Tiger the history called
        -- stored was never in his storage - "stored" meant only that it left
        -- his backpack): -> ok (it left your backpack and hand), its name,
        -- why not, and the proof: "counted" (the game's own count of it in
        -- your storage went up: n1, was n0), "missing" (it left your hands
        -- and the count did NOT rise in 5 s - it vanished), "unread" (the
        -- count cannot be read here - not confirmed).
        local function storeTool(got, origHint)
            local bp = player:FindFirstChild("Backpack")
            local orig = got:GetAttribute("OriginalName")
            orig = (type(orig) == "string" and orig) or origHint or P.fruitOrig(got.Name) or got.Name
            local sf = (P :: any).storedFruits
            local n0 = sf and P.storedCount((sf()), orig)
            local cf = commF()
            local ok, res = pcall(function() return cf and cf:InvokeServer("StoreFruit", orig, got) end)
            E.fruitStockDirty = true                -- your storage is read again before the next fruit
            task.wait(0.6)
            if not (got.Parent == player.Character or got.Parent == bp) then
                local read, t0 = n0 ~= nil, os.clock()
                while sf do
                    local n1 = P.storedCount((sf()), orig)
                    if n1 then
                        read = true
                        -- No fruit stored at all reads as nothing: then 0 before.
                        if n1 > (n0 or 0) then return true, orig, nil, "counted", n1, n0 or 0 end
                    end
                    if os.clock() - t0 >= 5 then break end
                    task.wait(0.5)
                end
                return true, orig, read and "it left your hands but your storage count did not go up" or nil,
                    read and "missing" or "unread", nil, n0
            end
            if ok and type(res) == "number" then
                P.fruitCapSeen = res               -- the game's own number: how many of each it holds
                return false, orig, string.format("storage full - it holds %d of each fruit", res)
            end
            return false, orig, tostring(ok and res or "error")
        end

        -- BEFORE A HOP (user, 2026-10-12): a fruit carried in your backpack,
        -- not stored, is lost when you leave the server - every one is stored
        -- first (CFG.FruitStoreOnHop). Stored, the raid loop still trades
        -- them: it loads the cheapest one for a chip.
        function P.storeBeforeHop()
            if not CFG.FruitStoreOnHop then return end
            local _, _, hum = parts()
            if hum then pcall(function() hum:UnequipTools() end) end
            local bp = player:FindFirstChild("Backpack")
            for _, t in ipairs(bp and bp:GetChildren() or {}) do
                if P.isPhysicalFruit(t) then
                    local ok, orig, why, proof, n1 = storeTool(t, nil)
                    local words = (not ok) and (" (" .. tostring(why) .. ") - it goes with this server")
                        or (proof == "counted") and string.format(" before leaving - confirmed: your storage has %d", n1)
                        or (proof == "missing") and " - it left your backpack but your storage count did NOT go up: VANISHED"
                        or " before leaving - your storage count is not readable here: NOT confirmed"
                    print(string.format("[NexusStella] hop: %s %s%s", ok and "stored" or "could NOT store", tostring(orig), words))
                    P.fruitLogSet(orig, (not ok) and "lost" or (proof == "counted") and "hopstored"
                        or (proof == "missing") and "vanished" or "unconfirmed", { backpack = true, notstored = true })
                end
            end
        end

        -- A FRUIT TOO GOOD TO LOSE (CFG.FruitKeepValue, P.isKeeper): each one
        -- you carry - backpack or hand - and, with tryStore, tried in storage
        -- once more (a slot you freed counts). -> the ones still carried,
        -- { tool, orig, value }.
        local function keepersLeft(tryStore)
            local left = {}
            if (tonumber(CFG.FruitKeepValue) or 0) <= 0 then return left end
            local _, _, hum = parts()
            for _, src in ipairs({ player:FindFirstChild("Backpack"), player.Character }) do
                for _, t in ipairs(src and src:GetChildren() or {}) do
                    if P.isPhysicalFruit(t) then
                        local o = t:GetAttribute("OriginalName")
                        o = (type(o) == "string" and o) or P.fruitOrig(t.Name) or t.Name
                        if P.isKeeper(o, CFG.FruitKeepValue) then
                            if hum and t.Parent == player.Character then pcall(function() hum:UnequipTools() end) end
                            local stored, proof = false, nil
                            if tryStore then
                                local okS, _, _, pr = storeTool(t, o)
                                stored, proof = okS, pr
                            end
                            if stored then
                                local st = (proof == "counted") and "slot" or (proof == "missing") and "vanished" or "unconfirmed"
                                P.fruitLogSet(o, st, { held = true, notstored = true, backpack = true })
                                print("[NexusStella] fruit: " .. tostring(o) .. ((st == "slot") and " stored - a slot was free (confirmed by the count)"
                                    or (st == "vanished") and " left your backpack but your storage count did NOT go up: VANISHED"
                                    or " left your backpack for storage - the count is not readable here: NOT confirmed"))
                            else
                                table.insert(left, { tool = t, orig = o, value = P.tradeValue(o) })
                            end
                        end
                    end
                end
            end
            return left
        end
        P.keepersLeft = keepersLeft

        -- STORED AND CONFIRMED (user, 2026-10-31: "a Dragon fruit from the
        -- volcano event - store it properly and confirm it is totally in my
        -- inventory before the hop"). StoreFruit, then two proofs: the fruit
        -- left your backpack and hand, AND the game's own count of that fruit
        -- in your storage went up (P.storedFruits - getInventoryFruits, the
        -- item list). The count not readable = said, not claimed. -> true (it
        -- is no longer carried) / false (still with you), its name, words.
        local function storedCount(list, orig)
            if type(list) ~= "table" then return nil end
            local want, n = string.lower(P.fruitBase(orig)), 0
            for name, c in pairs(list) do
                if string.lower(P.fruitBase(P.fruitOrig(name) or name)) == want then n += (tonumber(c) or 0) end
            end
            return n
        end
        P.storedCount = storedCount
        function P.fruitSecure(t, from)
            local o = t:GetAttribute("OriginalName")
            o = (type(o) == "string" and o) or P.fruitOrig(t.Name) or t.Name
            local _, _, hum = parts()
            if hum and t.Parent == player.Character then
                pcall(function() hum:UnequipTools() end)
                task.wait(0.1)
            end
            local ok, orig, why, proof, n1, n0 = storeTool(t, o)
            local value = P.tradeValue(orig)
            local words
            if not ok then
                words = string.format("%s (%s) NOT stored - %s - it is still with you", orig, P.valueWords(value), tostring(why))
            elseif proof == "counted" then
                words = string.format("%s (%s) STORED - confirmed: your storage has %d (was %d)", orig, P.valueWords(value),
                    n1, n0)
            else
                words = string.format("%s (%s) left your backpack for storage - the storage count %s", orig,
                    P.valueWords(value), (proof == "missing") and "did not show it yet (5 s): VANISHED, not yours"
                    or "is not readable here: UNPROVEN")
            end
            print("[NexusStella] fruit: " .. words)
            P.fruitLogAdd({ orig = orig, value = value, server = E.tally.joins, from = from,
                state = (not ok) and "held" or (proof == "counted") and "stored" or (proof == "missing") and "vanished"
                    or "unconfirmed" })
            return ok, orig, words
        end
        -- "Control (120M), Dough (30M)".
        function P.keepWords(list)
            local w = {}
            for _, k in ipairs(list) do
                table.insert(w, string.format("%s (%s)", P.fruitBase(k.orig), P.valueWords(k.value)))
            end
            return table.concat(w, ", ")
        end

        -- Fly onto it, touch it, never left in your hand (a click with it
        -- held EATS it). Then (user, 2026-10-12: "collect the fruits in the
        -- backpack, don't store them - for raid chips") it STAYS IN YOUR
        -- BACKPACK, where the raid loop spends a carried fruit first; with
        -- CFG.FruitStore on it is stored instead (StoreFruit, the name the game
        -- gave it). Before a hop the backpack is stored (P.storeBeforeHop).
        -- Every physical fruit you carry, backpack and hand: the count a
        -- pickup must raise.
        function P.carriedFruits()
            local n = 0
            for _, src in ipairs({ player:FindFirstChild("Backpack"), player.Character }) do
                for _, t in ipairs(src and src:GetChildren() or {}) do
                    if P.isPhysicalFruit(t) then n += 1 end
                end
            end
            return n
        end

        -- PROVEN, NOT ASSUMED (user, 2026-11-08: "it should confirm properly
        -- that the fruit is inside the inventory ... then do the server hop"):
        -- what you carry is counted before; a pickup counts only when that
        -- fruit is still yours a second later and the count rose; a store
        -- only when your storage count rose (storeTool). It vanished = said
        -- and logged VANISHED, never picked. The pickup is tried for 20 s (a
        -- T-Rex he stood on could not be taken while the game still loaded).
        local function grabFruit(f, myEpoch)
            local h = f.handle or f.tool:FindFirstChild("Handle")
            if not (h and h.Parent) then E.fruitSkip[f.tool] = os.clock() + 30 return end
            local carried0 = P.carriedFruits()
            -- The world round it streamed in while you fly there.
            if workspace.StreamingEnabled then
                local at = h.Position
                task.spawn(function() pcall(function() player:RequestStreamAroundAsync(at, 3) end) end)
            end
            E.fruitNote = string.format("going for %s  (%s%s)", fruitWords(f),
                f.dropper and ("dropped by " .. tostring(f.dropper)) or "server spawn",
                (f.how == "mesh name" or f.how == "look learned") and (", named by its " .. f.how) or "")
            E.note = E.fruitNote
            say(E.fruitNote)
            releasePile()
            setState("FRUIT")
            -- The game's portals when they beat flying (user, 2026-10-24).
            flyTo(h.Position, { portal = CFG.FruitPortals })
            if stale(myEpoch) then return end
            -- NAMED NOW that you stand by it (it was not when you set off - an
            -- "unknown spawn"): one you do not take - under your limit, marked
            -- Skip, your storage full of it - is left there, not picked up.
            if not f.orig and f.tool.Parent == workspace then
                local g2 = P.groundFruit(f.tool)
                if g2 and g2.orig then
                    f.orig, f.name, f.how, f.looks = g2.orig, g2.name, g2.how, g2.looks
                    f.price = priceOf(g2.orig)
                    local isFull = CFG.FruitSkipFull ~= false and CFG.FruitStore
                        and not P.isKeeper(f.orig, CFG.FruitKeepValue)
                        and P.fruitFull(f.orig, (E :: any).fruitStock, (P.fruitCapNow((E :: any).fruitStock)), P.storedCount)
                    if isFull or not pickFruit({ f }, CFG.FruitMinPrice, CFG.FruitPlayerDrops, false, P.fruitChoice) then
                        E.fruitSkip[f.tool] = os.clock() + 600
                        E.fruitNote = string.format("the unknown spawn is %s - %s - left there", fruitWords(f),
                            isFull and "your storage is full of it" or "not one you take")
                        print("[NexusStella] fruit: " .. E.fruitNote)
                        E.note = E.fruitNote
                        say(E.fruitNote)
                        return
                    end
                    print("[NexusStella] fruit: the unknown spawn is " .. fruitWords(f) .. " - named once it had loaded")
                end
            end
            -- Its look as it is NOW, all of it (at first sight it may have had
            -- no mesh yet): what its true name teaches after the pickup.
            do
                local okL, now = pcall(P.fruitLooks, f.tool)
                if okL and type(now) == "table" and #now > #(f.looks or {}) then f.looks = now end
            end
            local bp = player:FindFirstChild("Backpack")
            local t0 = os.clock()
            -- Still lying = its Handle still in what lies on the ground (a
            -- spawn's Model may hold the Tool that comes to you).
            local function lying() return f.tool.Parent == workspace and h:IsDescendantOf(f.tool) end
            while os.clock() - t0 < 20 and not stale(myEpoch) and lying() do
                local _, r = parts()
                if r then
                    lockAt(h.Position)
                    if firetouchinterest then
                        pcall(firetouchinterest, r, h, 0)
                        pcall(firetouchinterest, r, h, 1)
                    end
                end
                task.wait(0.15)
            end
            -- The Tool that came to you (the one holding the Handle now).
            local got = h:FindFirstAncestorWhichIsA("Tool")
            local mine = got and player.Character and (got:IsDescendantOf(player.Character) or (bp and got:IsDescendantOf(bp)))
            if lying() then
                E.fruitSkip[f.tool] = os.clock() + 60
                E.fruitNote = f.name .. ": could not pick it up in 20 s - left for a minute"
                -- What stood in the way, for the next fix.
                pcall(function()
                    print(string.format("[NexusStella] fruit: could NOT pick up %s - its handle CanTouch=%s CanCollide=%s"
                        .. " Anchored=%s touch=%s, WaitForHandle=%s, you %d studs off", f.name, tostring(h.CanTouch),
                        tostring(h.CanCollide), tostring(h.Anchored), h:FindFirstChildWhichIsA("TouchTransmitter") and "yes" or "NO",
                        tostring(f.tool:GetAttribute("WaitForHandle")), math.floor(((select(2, parts()) or h).Position - h.Position).Magnitude)))
                end)
            elseif not mine then
                E.fruitNote = f.name .. ": someone else took it first"
            else
                local _, _, hum = parts()
                if hum and got.Parent == player.Character then
                    pcall(function() hum:UnequipTools() end)
                    task.wait(0.1)
                end
                -- Its name as the game gave it to you (a spawn read as unknown on the ground).
                local tag = got:GetAttribute("OriginalName")
                local orig = (type(tag) == "string" and tag) or f.orig or P.fruitOrig(got.Name) or got.Name
                -- Still yours a second later? (put away first: a click with it held eats it)
                task.wait(1)
                if not (got.Parent == player.Character or got.Parent == bp) then
                    E.fruitNote = orig .. ": picked up, then it VANISHED from your backpack within 1 s - not yours"
                    print("[NexusStella] fruit: " .. E.fruitNote)
                    P.fruitLogAdd({ orig = orig, value = P.tradeValue(orig), server = E.tally.joins,
                        from = f.dropper and "drop" or "spawn", isle = f.isle, state = "vanished" })
                    E.note = E.fruitNote
                    say(E.fruitNote)
                    return
                end
                if not f.orig then print("[NexusStella] fruit: the unknown spawn was " .. tostring(orig) .. " (" .. got.Name .. ")") end
                if type(tag) == "string" then
                    -- Its true name teaches the look it had on the ground.
                    if f.orig and f.orig ~= tag then
                        print(string.format("[NexusStella] fruit: read as %s (%s) on the ground, it was %s", f.orig, tostring(f.how), tag))
                    end
                    if P.looksLearn(P.FRUIT_LOOKS, f.looks, tag) then P.looksSave() end
                    P.looksTeach(got, tag)
                end
                local price = f.price or priceOf(orig)
                local value = P.tradeValue(orig)
                local priced = string.format("  (trade %s%s)", P.valueWords(value),
                    price and (", $" .. tostring(price)) or "")
                -- Too good to lose (CFG.FruitKeepValue): stored at once, raid chips or not.
                local keep = P.isKeeper(orig, CFG.FruitKeepValue)
                local st
                if not (CFG.FruitStore or keep) then
                    local n = P.carriedFruits()
                    if n > carried0 then
                        E.tally.fruits += 1
                        st = "backpack"
                        E.fruitNote = string.format("IN YOUR BACKPACK %s%s - confirmed: you carry %d fruits (was %d)"
                            .. " - not stored (for raid chips)", orig, priced, n, carried0)
                        notify("Fruit picked up: " .. orig)
                    else
                        st = "unconfirmed"
                        E.fruitNote = string.format("%s%s came to you, but you carry %d fruits as before - NOT confirmed",
                            orig, priced, n)
                    end
                else
                    local ok, _, why, proof, n1, n0 = storeTool(got, orig)
                    if ok and proof == "counted" then
                        E.tally.fruits += 1
                        st = "stored"
                        E.fruitNote = string.format("STORED %s%s - confirmed: your storage has %d (was %d)", orig, priced, n1, n0)
                        notify("Fruit stored: " .. orig)
                    elseif ok then
                        st = (proof == "missing") and "vanished" or "unconfirmed"
                        E.fruitNote = orig .. priced .. ((st == "vanished")
                            and " left your backpack for storage but your storage count did NOT go up: VANISHED"
                            or " left your backpack for storage - the count is not readable here: NOT confirmed")
                        if st == "vanished" then notify(P.fruitBase(orig) .. " VANISHED - not in your storage") end
                    elseif keep then
                        st = "held"
                        E.fruitNote = "NO SLOT for " .. orig .. priced .. " (" .. tostring(why)
                            .. ") - held in a safe zone, no hop until it leaves your backpack"
                        notify(P.fruitBase(orig) .. " cannot be stored - holding safe, no server hop")
                    else
                        st = "notstored"
                        E.fruitNote = orig .. " picked up but NOT stored (" .. tostring(why) .. ") - it is in your backpack"
                    end
                end
                -- Which server of the run: the hunt's join count.
                P.fruitLogAdd({ orig = orig, value = value, price = price, server = E.tally.joins,
                    from = f.dropper and "drop" or "spawn", isle = f.isle, state = st })
            end
            E.note = E.fruitNote
            say(E.fruitNote)
        end

        -- WHERE A HELD FRUIT WAITS (user, 2026-10-25: "the Home button takes me
        -- to the Castle on the Sea, a safe zone; inside the Mansion, the Castle
        -- and Tiki's front deck are safe zones"). Where you are, when the game
        -- says it is a safe zone (keepHold); else, in order: your Home Point (a
        -- spawn - the Home button gets you there, ROUTES), the Castle on the
        -- Sea, the Mansion (Third Sea). One the game says is NOT a safe zone
        -- once you are there (`tried`) is passed over; none left = 300 up where
        -- you are, the chalice's hover. -> the spot, its name.
        P.SAFE_SPOTS = {
            [3] = {
                { name = "the Castle on the Sea", pos = Vector3.new(-5072, 317, -3151) },
                { name = "the Mansion", pos = Vector3.new(-12471, 378, -7552) },
            },
        }
        function P.keepSpot(sea, here, home, tried)
            local list = {}
            if home then table.insert(list, { name = "your Home Point", pos = home }) end
            for _, s in ipairs(P.SAFE_SPOTS[sea] or {}) do table.insert(list, s) end
            for _, s in ipairs(list) do
                if not (tried and tried[s.name]) then return s.pos, s.name end
            end
            return (here or Vector3.new(0, 0, 0)) + Vector3.new(0, 300, 0), "300 up where you are"
        end

        -- HELD SAFE (CFG.FruitKeepValue): a fruit too good to lose that cannot
        -- be stored keeps you at P.keepSpot - no hop, no hunt - until it leaves
        -- your backpack (traded to your other account in this server, given
        -- away, stored by you) or you press Stop. Storage is tried again every
        -- 20 s. The game's own InSafeZone flag says whether the spot is a safe
        -- zone. Far from the spot (a respawn) = flown there again, never
        -- snapped. true = held this step.
        local function keepHold(myEpoch)
            local now = os.clock()
            local tryStore = now >= (E.keepTryAt or 0)
            if tryStore then E.keepTryAt = now + 20 end
            local left = keepersLeft(tryStore)
            if #left == 0 then
                if E.keepHeld then
                    for o in pairs(E.keepHeld) do P.fruitLogSet(o, "gone", { held = true }) end
                    E.keepHeld, E.keepAt = nil, nil
                    E.fruitNote = "no fruit held any more - the hunt goes on"
                    say(E.fruitNote)
                end
                return false
            end
            if not E.keepHeld then
                E.keepHeld = {}
                releasePile()
                notify(P.keepWords(left) .. " cannot be stored - held safe, no server hop")
            end
            for _, k in ipairs(left) do
                if not E.keepHeld[k.orig] then
                    E.keepHeld[k.orig] = true
                    -- Carried from before this hunt picked anything: an entry of its own.
                    if not P.fruitLogSet(k.orig, "held", { held = true, notstored = true, backpack = true }) then
                        P.fruitLogAdd({ orig = k.orig, value = k.value, server = E.tally.joins,
                            from = "carried", state = "held" })
                    end
                end
            end
            local _, r = parts()
            -- Already in a safe zone: held right here.
            if not E.keepAt and r and player:GetAttribute("InSafeZone") == true then
                E.keepAt, E.keepWhere = r.Position, "where you are"
            end
            if not E.keepAt then
                local home = P.route and (P.route.homeAt())
                E.keepAt, E.keepWhere = P.keepSpot(mySea(), r and r.Position, home, E.keepTried)
            end
            if r and (r.Position - E.keepAt).Magnitude > 60 then
                setState("FLY")
                say("to " .. tostring(E.keepWhere) .. " (a safe zone) with " .. P.keepWords(left))
                -- The cheapest way (ROUTES): the Home button, the pads, flying.
                flyTo(E.keepAt, { portal = true })
                if stale(myEpoch) then return true end
                -- There, and the game says this is NOT a safe zone: the next spot.
                local _, r2 = parts()
                if r2 and (r2.Position - E.keepAt).Magnitude <= 60 and player:GetAttribute("InSafeZone") == false then
                    E.keepTried = E.keepTried or {}
                    E.keepTried[E.keepWhere] = true
                    print("[NexusStella] fruit hold: " .. tostring(E.keepWhere) .. " is not a safe zone - the next spot")
                    E.keepAt = nil
                    return true
                end
            end
            lockAt(E.keepAt)
            setState("FRUIT HOLD")
            local safe = player:GetAttribute("InSafeZone")
            E.fruitNote = string.format("HOLDING %s at %s - no storage slot. %s. No hop until it leaves your "
                .. "backpack: trade it to your other account here, or store it.", P.keepWords(left),
                tostring(E.keepWhere or "a safe spot"),
                (safe == true and "In a safe zone") or (safe == false and "NOT in a safe zone") or "Safe zone not known")
            E.note = E.fruitNote
            say(E.fruitNote)
            task.wait(0.5)
            return true
        end

        -- BERRIES in this server: every tagged bush with one on it. The berry
        -- is a Model inside the bush; no Model = the bush's own spot.
        local CollectionService = game:GetService("CollectionService")
        local function berriesLying()
            local out, now = {}, os.clock()
            local ok, tagged = pcall(function() return CollectionService:GetTagged("BerryBush") end)
            if not ok or type(tagged) ~= "table" then return out end
            for _, bush in ipairs(tagged) do
                if not (E.berrySkip[bush] and now < E.berrySkip[bush]) then
                    local okA, attrs = pcall(function() return bush:GetAttributes() end)
                    local names = berryNames(okA and attrs or nil)
                    if #names > 0 then
                        local okP, pos = pcall(function()
                            local m = bush:FindFirstChildOfClass("Model")
                            return (m and m:GetPivot().Position) or bush.Parent:GetPivot().Position
                        end)
                        if okP and pos then table.insert(out, { bush = bush, names = names, pos = pos }) end
                    end
                end
            end
            return out
        end
        P.berriesLying = berriesLying

        -- How many of each berry you hold (the game's inventory list: Name,
        -- Count). Read by the hunt, never by the panel (a server call).
        local function berryCounts()
            local cf = commF()
            local ok, inv = pcall(function() return cf and cf:InvokeServer("getInventory") end)
            if not (ok and type(inv) == "table") then return E.have end
            local t = { read = true }
            for _, it in pairs(inv) do
                if type(it) == "table" and IS_BERRY[it.Name] then t[it.Name] = tonumber(it.Count) or 0 end
            end
            E.have = t
            return t
        end

        -- The nearest bush with a berry you switched on. One you hold 99 of
        -- (the most the game keeps) is not wanted.
        local function berryWanted()
            if not (CFG.Hunt and CFG.HuntKind == "berry") then return nil end
            local _, r = parts()
            if not r then return nil end
            local want = {}
            for n, on in pairs(CFG.BerryWant or {}) do
                if on and not (E.have.read and (E.have[n] or 0) >= 99) then want[n] = true end
            end
            return pickBerry(berriesLying(), want, r.Position)
        end
        P.berryWanted = berryWanted

        -- Hold a prompt the way a player does: InputHoldBegin, the prompt's own
        -- HoldDuration (and a little), InputHoldEnd. Berries and Fire Flowers.
        local function holdPrompt(pr, myEpoch)
            local d = tonumber(pr.HoldDuration) or 0
            if not pcall(function() pr:InputHoldBegin() end) then return end
            local th = os.clock()
            while os.clock() - th < d + 0.25 and not stale(myEpoch) do task.wait(0.05) end
            pcall(function() pr:InputHoldEnd() end)
        end

        -- Fly to the bush and HOLD each berry's prompt the way a player does
        -- (InputHoldBegin, the prompt's own HoldDuration, InputHoldEnd),
        -- standing at it, until the bush names none. NOT the executor's
        -- fireproximityprompt first: by the sUNC spec it triggers INSTANTLY,
        -- skipping the hold and the distance, and a game's server can refuse
        -- exactly that (2026-09-30: on Velocity about half the berries were
        -- never picked; Solara's version held). It stays the fallback, every
        -- third try. ~15 s while the berry is still there. Picked = your count
        -- went up; gone without that = someone else, or the count cannot be read.
        local function grabBerry(b, myEpoch)
            E.berryNote = "going for " .. table.concat(b.names, " + ")
            E.note = E.berryNote
            say(E.berryNote)
            releasePile()
            setState("BERRY")
            local had = {}
            for k, v in pairs(berryCounts()) do had[k] = v end
            flyTo(b.pos + Vector3.new(0, 3, 0))
            if stale(myEpoch) then return end
            local t0, tries, way, sawPrompt = os.clock(), 0, "hold", false
            while os.clock() - t0 < 15 and not stale(myEpoch) do
                local okA, attrs = pcall(function() return b.bush:GetAttributes() end)
                if not okA or #berryNames(attrs) == 0 then break end
                tries += 1
                -- hold, hold, the instant fire; again
                local useFire = fireproximityprompt and tries % 3 == 0
                way = useFire and "fireproximityprompt" or "hold"
                local prompts = {}
                pcall(function()
                    for _, d in ipairs(b.bush:GetDescendants()) do
                        if d:IsA("ProximityPrompt") then table.insert(prompts, d) end
                    end
                end)
                sawPrompt = sawPrompt or #prompts > 0
                for _, pr in ipairs(prompts) do
                    if stale(myEpoch) then break end
                    local at = b.pos
                    pcall(function()
                        local p = pr.Parent
                        if p:IsA("BasePart") then at = p.Position
                        elseif p:IsA("Attachment") then at = p.WorldPosition
                        elseif p:IsA("Model") then at = p:GetPivot().Position end
                    end)
                    lockAt(at + Vector3.new(0, 3, 0))
                    task.wait(0.1)
                    if useFire then pcall(fireproximityprompt, pr) else holdPrompt(pr, myEpoch) end
                end
                task.wait(0.3)
            end
            local okA, attrs = pcall(function() return b.bush:GetAttributes() end)
            local left = berryNames(okA and attrs or nil)
            local now = berryCounts()
            local got, n = {}, 0
            for _, name in ipairs(b.names) do
                local up = (now[name] or 0) - (had[name] or 0)
                if up > 0 and not table.find(got, name) then
                    table.insert(got, name)
                    n += up
                end
            end
            if n > 0 then
                E.tally.berries = (E.tally.berries or 0) + n
                E.berryNote = "PICKED " .. table.concat(got, " + ") .. "  (by " .. way .. ", try " .. tries .. ")"
                notify("Berry: " .. table.concat(got, " + "))
            elseif #left == 0 then
                E.berryNote = table.concat(b.names, " + ") .. ": gone from the bush, your count did not go up"
                    .. (now.read and "" or " (inventory not readable)")
            else
                E.berrySkip[b.bush] = os.clock() + 60
                E.berryNote = table.concat(left, " + ") .. ": could not pick in " .. tries
                    .. (tries == 1 and " try" or " tries")
                    .. (sawPrompt and "" or " (no prompt on the bush)") .. " - left for a minute"
            end
            E.note = E.berryNote
            say(E.berryNote)
            print("[NexusStella] berry: " .. E.berryNote)
        end

        -- AURA RECIPES: the Barista Cousin (Second and Third Sea) teaches ONE
        -- recipe per server. He comes 20 min after a server starts, stays 20,
        -- is gone 2, and again. Asking works from anywhere (the public hubs'
        -- own check): CommF_("ColorsDealer", "1") -> the recipe's name (and a
        -- rarity, 3 and up = Legendary) while he is there, anything else
        -- while he is not; ("ColorsDealer", "2") learns it.
        local function cousinOffer()
            local cf = commF()
            if not cf then return nil, nil end
            -- Not `cf and cf:InvokeServer(...)`: `and` keeps only the first
            -- value, and the rarity is the second.
            local ok, name, rarity = pcall(function() return cf:InvokeServer("ColorsDealer", "1") end)
            if ok and type(name) == "string" and name ~= "" then return name, tonumber(rarity) end
            return nil, nil
        end

        -- Where he stands, if the game has him loaded (or parked).
        local function cousinAt()
            local folders = { workspace:FindFirstChild("NPCs"), RS:FindFirstChild("NPCs") }
            for i = 1, 2 do
                local m = folders[i] and folders[i]:FindFirstChild("Barista Cousin")
                if m then
                    local ok, p = pcall(function() return m:GetPivot().Position end)
                    if ok and p then return p end
                end
            end
            return nil
        end

        -- true = busy with it here; false = nothing for it here (E.why says).
        -- Learned = its switch goes off and the hunt goes on for the others.
        -- Not learned = the hunt STOPS and says why: another server would not
        -- change fragments or Aura stage.
        local function recipeStep(myEpoch)
            local any = false
            for _, on in pairs(CFG.RecipeWant or {}) do
                if on then any = true break end
            end
            if not any then
                E.recipeNote = "every recipe you picked is learned - pick another"
                E.note = E.recipeNote
                P.stop("recipes done")
                return true
            end
            if mySea() == 1 then
                E.why = "no Barista Cousin in the First Sea"
                return false
            end
            local name, rarity = cousinOffer()
            E.offer = name and (name .. (((rarity or 0) >= 3) and "  (Legendary)" or "")) or "he is not here now"
            if not name then
                E.why = "the Barista Cousin is not here now"
                return false
            end
            if not CFG.RecipeWant[name] then
                E.why = "he teaches " .. name .. " here - not one you picked"
                return false
            end
            E.recipeNote = "he teaches " .. name .. " here - learning it"
            E.note = E.recipeNote
            say(E.note)
            setState("RECIPE")
            local cf = commF()
            local ok, res = pcall(function() return cf and cf:InvokeServer("ColorsDealer", "2") end)
            if not (ok and (res == 1 or res == 2)) then
                -- Not from here: from in front of him.
                local at = cousinAt()
                if at then
                    releasePile()
                    flyTo(at + Vector3.new(0, 3, 0))
                    if stale(myEpoch) then return true end
                    ok, res = pcall(function() return cf and cf:InvokeServer("ColorsDealer", "2") end)
                end
            end
            local words = ok and buyWords(res) or ("error: " .. tostring(res))
            if ok and (res == 1 or res == 2) then
                CFG.RecipeWant[name] = false
                E.tally.recipes = (E.tally.recipes or 0) + 1
                E.recipeNote = name .. ": " .. words
                notify("Aura recipe: " .. name)
            else
                E.recipeNote = name .. ": NOT learned - " .. words .. "  (Aura stage 5 and the price are needed)"
                print("[NexusStella] recipe: " .. E.recipeNote)
                E.note = E.recipeNote
                P.stop("recipe not learned")
                return true
            end
            E.note = E.recipeNote
            say(E.note)
            print("[NexusStella] recipe: " .. E.recipeNote)
            return true
        end
        P.cousinOffer = cousinOffer

        -- THE LEGENDARY SWORD DEALER (user, 2026-10-11: for True Triple
        -- Katana). Second Sea only; ONE of the three per visit, $2,000,000
        -- each. Renamed in Update 24: Shisui = Shizu, Saddi = Saishi, Wando =
        -- Oroshi - the game's own item table (v4623) has only the new names
        -- (Shizu 66, Saishi 69, Oroshi 70). TTK wants all three at 300
        -- mastery each (the wiki).
        -- His own dialogue (decompiled v4623) asks the server straight:
        -- CommF_("LegendarySwordDealer", "1") -> the sword's name while he is
        -- here, nothing while he is not; ("LegendarySwordDealer", "2") buys:
        -- 1 bought, 0 not enough money, 2 already yours, else gone. No Cafe
        -- Manager and no 10 minutes - that is the Manager's own rule (his "1"
        -- answers -1, "new to this island"). Asked from anywhere, as the
        -- public hubs do; not answered or refused from afar while his model
        -- is loaded = flown to him and asked again. Nothing for you = the
        -- next server.
        local SWORDS = { "Shizu", "Saishi", "Oroshi" }
        local SWORD_ALIAS = { Shisui = "Shizu", Saddi = "Saishi", Wando = "Oroshi" }
        -- The item id, and the id of its moves (both in the game's table).
        local SWORD_IDS = { Shizu = { 66, 1142 }, Saishi = { 69, 1145 }, Oroshi = { 70, 1146 } }
        local SWORD_PRICE = 2000000
        P.SWORDS = SWORDS

        local function swordOffer()
            local cf = commF()
            if not cf then return nil end
            local ok, name = pcall(function() return cf:InvokeServer("LegendarySwordDealer", "1") end)
            if ok and type(name) == "string" and name ~= "" then return SWORD_ALIAS[name] or name end
            return nil
        end

        -- Where he stands, if the game has him loaded (or parked), and
        -- whether that is in the world (workspace) - a copy parked in
        -- ReplicatedStorage is not where anyone stands.
        local function swordDealerAt()
            local folders = { workspace:FindFirstChild("NPCs"), RS:FindFirstChild("NPCs") }
            for i = 1, 2 do
                local m = folders[i] and folders[i]:FindFirstChild("Legendary Sword Dealer")
                if m then
                    local ok, p = pcall(function() return m:GetPivot().Position end)
                    if ok and p then return p, i == 1 end
                end
            end
            return nil
        end

        local function beli()
            local d = player:FindFirstChild("Data")
            local b = d and d:FindFirstChild("Beli")
            return b and tonumber(b.Value) or nil
        end

        local function swordWords(res)
            if res == 1 then return "bought" end
            if res == 2 then return "already yours" end
            if res == 0 then return "not enough money" end
            return "the game said " .. tostring(res) .. " (he left?)"
        end

        -- Which of the three are yours already: the game's item list (the
        -- reader the Volcanic Magnet check uses - any entry under the sword's
        -- ids; a count of 0 is not owning it), else the legacy list, plus
        -- what you carry. nil = nothing could be read.
        local function swordOf(name)
            local n = SWORD_ALIAS[name] or name
            return SWORD_IDS[n] and n or nil
        end
        local function swordsOwned()
            local out, read = {}, false
            local rf = netRemote("RF", "GetAllItemValues")
            local ok, list = false, nil
            if rf then ok, list = pcall(function() return rf:InvokeServer() end) end
            if ok and type(list) == "table" then
                read = true
                for _, it in pairs(list) do
                    if type(it) == "table" and not (it.Key == "Quantity" and (tonumber(it.Value) or 0) <= 0) then
                        local id = tonumber(it.ItemId)
                        for n, ids in pairs(SWORD_IDS) do
                            if id == ids[1] or id == ids[2] then out[n] = true end
                        end
                    end
                end
            else
                local cf = commF()
                local ok2, inv = pcall(function() return cf and cf:InvokeServer("getInventory") end)
                if ok2 and type(inv) == "table" then
                    read = true
                    for _, it in pairs(inv) do
                        local n = type(it) == "table" and swordOf(it.Name)
                        if n then out[n] = true end
                    end
                end
            end
            local srcs = { player:FindFirstChild("Backpack"), player.Character }
            for i = 1, 2 do
                for _, t in ipairs(srcs[i] and srcs[i]:GetChildren() or {}) do
                    local n = swordOf(t.Name)
                    if n then out[n], read = true, true end
                end
            end
            return read and out or nil
        end
        -- The Swords page reads the same two (R3 Task 4): YOURS tiles and the
        -- money box.
        P.swordsOwned, P.swordBeli, P.SWORD_PRICE = swordsOwned, beli, SWORD_PRICE

        -- true = busy with it here; false = nothing for you here (E.why).
        local function swordStep(myEpoch)
            if mySea() ~= 2 then
                E.swordNote = "the Legendary Sword Dealer is only in the Second Sea - go there, then switch it on"
                E.note = E.swordNote
                say(E.note)
                P.stop("not the Second Sea")
                return true
            end
            local _, r = parts()
            if not r then
                -- Fully in first: an answer before you have a character
                -- could be a "not here" that is not true.
                E.note = "waiting for your character"
                say(E.note)
                task.wait(0.25)
                return true
            end
            -- Yours already: switched off, once per hunt-on (and per server copy).
            if not E.swordChecked then
                E.swordChecked = true
                local own = swordsOwned()
                E.swordsOwned = own
                for n in pairs(own or {}) do
                    if CFG.SwordWant[n] then
                        CFG.SwordWant[n] = false
                        print("[NexusStella] sword: " .. n .. " is yours already - switched off")
                    end
                end
            end
            local any = false
            for _, n in ipairs(SWORDS) do
                if CFG.SwordWant[n] then any = true break end
            end
            if not any then
                E.swordNote = "all three are yours - now 300 mastery on each, then the Mysterious Man (True Triple Katana)"
                E.note = E.swordNote
                say(E.note)
                P.stop("swords done")
                return true
            end
            local b = beli()
            if b and b < SWORD_PRICE then
                E.swordNote = string.format("you have $%d - a sword is $2,000,000: the hunt waits until you have it", b)
                E.note = E.swordNote
                say(E.note)
                P.stop("not enough money")
                return true
            end
            local name = swordOffer()
            E.swordOffer = name or "he is not here now"
            if not name then
                -- His model loaded IN THE WORLD all the same: the server may
                -- want you near. Not a copy parked in ReplicatedStorage (user,
                -- 2026-10-11: every server it flew them under Kingdom of Rose,
                -- into the sea - he had said he was not here).
                local at, inWorld = swordDealerAt()
                if at and inWorld and not E.swordFlown then
                    E.swordFlown = true
                    releasePile()
                    print(string.format("[NexusStella] sword: no answer from here - flying to his model at (%.0f, %.0f, %.0f)",
                        at.X, at.Y, at.Z))
                    flyTo(at + Vector3.new(0, 3, 0))
                    if stale(myEpoch) then return true end
                    name = swordOffer()
                    E.swordOffer = name or "he stands here, but did not answer"
                end
                if not name then
                    E.why = "the Legendary Sword Dealer is not here now"
                    return false
                end
            end
            if not CFG.SwordWant[name] then
                E.why = "he sells " .. name .. " here - "
                    .. (SWORD_IDS[name] and "yours already, or switched off" or "not one of the three")
                return false
            end
            E.swordNote = "he sells " .. name .. " here - buying it"
            E.note = E.swordNote
            say(E.note)
            setState("SWORD")
            local cf = commF()
            local ok, res = pcall(function() return cf and cf:InvokeServer("LegendarySwordDealer", "2") end)
            if not (ok and (res == 1 or res == 2 or res == 0)) then
                -- Not from here: from in front of him.
                local at = swordDealerAt()
                if at then
                    releasePile()
                    flyTo(at + Vector3.new(0, 3, 0))
                    if stale(myEpoch) then return true end
                    ok, res = pcall(function() return cf and cf:InvokeServer("LegendarySwordDealer", "2") end)
                end
            end
            local words = ok and swordWords(res) or ("error: " .. tostring(res))
            if ok and (res == 1 or res == 2) then
                CFG.SwordWant[name] = false
                E.swordsOwned = E.swordsOwned or {}
                E.swordsOwned[name] = true
                if res == 1 then
                    E.tally.swords = (E.tally.swords or 0) + 1
                    notify("Legendary sword: " .. name)
                end
                E.swordNote = name .. ": " .. words
            elseif ok and res == 0 then
                E.swordNote = name .. ": NOT bought - not enough money ($2,000,000)"
                E.note = E.swordNote
                print("[NexusStella] sword: " .. E.swordNote)
                P.stop("not enough money")
                return true
            else
                -- He left as you asked, or refused even in front of him.
                E.swordNote = name .. ": not bought - " .. words
                E.why = E.swordNote
                print("[NexusStella] sword: " .. E.swordNote)
                return false
            end
            E.note = E.swordNote
            say(E.note)
            print("[NexusStella] sword: " .. E.swordNote)
            return true
        end
        P.swordOffer = swordOffer

        -- FIRE FLOWERS (Draco V2: the Dragon Wizard wants 5 and $1,000,000).
        -- While his V2 quest runs, any Third Sea kill can drop one (Fandom,
        -- 2026-10): it comes up from the ground a while after the kill, for
        -- YOU only, and has to be picked like a berry. Then that server gives
        -- none for 5-15 min; a new server, at once. Three public hubs (2026)
        -- agree where it lies: a Model in workspace.FireFlowers (PrimaryPart,
        -- or a MeshPart inside) with a ProximityPrompt in it. So: kill them one
        -- at a time where they stand, pick the flower the moment it lies
        -- there, next server. Forest + Mythological Pirates on Floating Turtle
        -- (the user's two came from there; the hubs farm Forest Pirates).
        local FLOWER_MOBS = { "Forest Pirate", "Mythological Pirate" }
        local FLOWER_SET = {}
        for _, n in ipairs(FLOWER_MOBS) do FLOWER_SET[n] = true end

        -- Every flower lying there, but the ones given up on: { model, pos }.
        local function flowersLying()
            local out = {}
            local folder = workspace:FindFirstChild("FireFlowers")
            if not folder then return out end
            for _, m in ipairs(folder:GetChildren()) do
                local part = m:IsA("BasePart") and m or nil
                if not part and m:IsA("Model") then
                    part = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
                end
                if part and not E.flowerSkip[m] then
                    table.insert(out, { model = m, pos = part.Position })
                end
            end
            return out
        end
        P.flowersLying = flowersLying

        -- How many you hold (the game's inventory list). nil = not readable.
        local function flowerCount()
            local cf = commF()
            local ok, inv = pcall(function() return cf and cf:InvokeServer("getInventory") end)
            if not (ok and type(inv) == "table") then return nil end
            local n = 0
            for _, it in pairs(inv) do
                if type(it) == "table" and it.Name == "Fire Flower" then n = tonumber(it.Count) or 0 end
            end
            E.flowerHave = n
            return n
        end

        -- Onto it, and hold its prompt like a player (holdPrompt, as the
        -- berries), the instant fireproximityprompt every third try; ~15 s.
        -- "picked" = your count went up (unreadable: it left the folder);
        -- "gone" = it went, the count did not; "stuck" = still there.
        local function grabFlower(f, myEpoch)
            releasePile()
            setState("FLOWER")
            E.flowerNote = "a Fire Flower is lying here - going for it"
            E.note = E.flowerNote
            say(E.note)
            local had = flowerCount()
            local over = f.pos + Vector3.new(0, 3, 0)
            flyTo(over)
            if stale(myEpoch) then return "stopped" end
            local t0, tries, way, sawPrompt = os.clock(), 0, "hold", false
            while os.clock() - t0 < 15 and f.model.Parent and not stale(myEpoch) do
                tries += 1
                local useFire = fireproximityprompt and tries % 3 == 0
                way = useFire and "fireproximityprompt" or "hold"
                local prompts = {}
                pcall(function()
                    for _, d in ipairs(f.model:GetDescendants()) do
                        if d:IsA("ProximityPrompt") then table.insert(prompts, d) end
                    end
                end)
                sawPrompt = sawPrompt or #prompts > 0
                lockAt(over)
                task.wait(0.1)
                for _, pr in ipairs(prompts) do
                    if stale(myEpoch) or not f.model.Parent then break end
                    if useFire then pcall(fireproximityprompt, pr) else holdPrompt(pr, myEpoch) end
                end
                task.wait(0.3)
            end
            if stale(myEpoch) then return "stopped" end
            local now = flowerCount()
            -- It flies to you before the inventory says so: a moment for that.
            local settle = os.clock()
            while had and now and now <= had and not f.model.Parent
                and os.clock() - settle < 2 and not stale(myEpoch) do
                task.wait(0.5)
                now = flowerCount()
            end
            local res
            if had and now then
                res = (now > had) and "picked" or (f.model.Parent and "stuck" or "gone")
            else
                res = f.model.Parent and "stuck" or "picked"
            end
            if res == "picked" then
                E.tally.flowers = (E.tally.flowers or 0) + 1
                E.flowerNote = string.format("PICKED a Fire Flower - you have %s  (by %s, try %d)",
                    now and tostring(now) or "?", way, tries)
                notify("Fire Flower: " .. (now and tostring(now) or "+1"))
            elseif res == "gone" then
                E.flowerNote = "the flower went, your count did not go up"
            else
                E.flowerNote = string.format("could not pick it in %d %s%s", tries,
                    tries == 1 and "try" or "tries", sawPrompt and "" or " (no prompt in it)")
            end
            E.note = E.flowerNote
            say(E.note)
            print("[NexusStella] flower: " .. E.flowerNote)
            return res
        end

        -- THE CLOCK (user, 2026-10-04): from the FIRST kill in this server,
        -- straight through (respawn waits count) - not from the join: flying
        -- in and loading do not count. 2.5 min = 50-60+ kills. Nothing died 3
        -- min after reaching the camp: leave anyway, or it would never start.
        -- Why to leave this server without a flower, or nil.
        local function flowerGiveUp()
            if not E.flowerFirstKill and stats.kills > (E.flowerKills0 or 0) then
                E.flowerFirstKill = os.clock()
            end
            local now = os.clock()
            if E.flowerFirstKill then
                local limit = (CFG.FlowerGiveUp or 2.5) * 60
                if now - E.flowerFirstKill >= limit then
                    return string.format("no Fire Flower %g min after the first kill", limit / 60)
                end
            elseif E.flowerAtCamp and now - E.flowerAtCamp >= 180 then
                return "nothing died here in 3 min"
            end
            return nil
        end

        -- The fight's reason to stop now: a flower lies there, or time is up.
        local function flowerBreak()
            return #flowersLying() > 0 or flowerGiveUp() ~= nil
        end

        -- No flower lying: the nearest Forest / Mythological Pirate, WHERE IT
        -- STANDS, one at a time (refreshPile: pileCur.flower). None loaded: to
        -- their camps in turn.
        local function flowerFarm(myEpoch)
            local any = false
            for _, n in ipairs(FLOWER_MOBS) do
                if nearestLoaded(n) then any = true break end
            end
            if not any then
                E.flowerTurn = (E.flowerTurn or 0) % #FLOWER_MOBS + 1
                local name = FLOWER_MOBS[E.flowerTurn]
                local row = rowOf(name)
                local dest = campOf(name, row and row[4])
                if not dest then
                    E.flowerNote = "cannot find where " .. name .. " lives"
                    say(E.flowerNote)
                    task.wait(1)
                    return
                end
                releasePile()
                setState("FLY")
                say("to the " .. name .. "s for Fire Flowers")
                flyTo(dest + Vector3.new(0, CFG.HeightSafe or 20, 0), { stream = name })
                -- The no-kill clock runs from the first arrival: camps that never
                -- load must not be flown between for ever.
                if not stale(myEpoch) then E.flowerAtCamp = E.flowerAtCamp or os.clock() end
                return
            end
            E.flowerAtCamp = E.flowerAtCamp or os.clock()
            activeName = "Fire Flowers"
            fight({ name = "Fire Flowers", flower = true, breakIf = flowerBreak }, FLOWER_SET)
        end

        -- true = busy here; false = leave this server (E.why says why). Hop
        -- off: never leaves - the next flower comes after the cooldown.
        local function flowerStep(myEpoch)
            local sea = mySea()
            if sea and sea ~= 3 then
                E.flowerNote = "Fire Flowers drop only in the Third Sea - hunt stopped"
                E.note = E.flowerNote
                say(E.note)
                P.stop("Fire Flowers: not the Third Sea")
                return true
            end
            local f = flowersLying()[1]
            if f then
                local res = grabFlower(f, myEpoch)
                if res == "stopped" then return true end
                if res == "stuck" then
                    local n = (E.flowerTries[f.model] or 0) + 1
                    E.flowerTries[f.model] = n
                    if n < 3 then return true end         -- again
                    E.flowerSkip[f.model] = true
                end
                -- A flower came here: none for 5-15 min.
                E.keepAway = 600
                E.why = (res == "picked") and "Fire Flower picked - none here for 5-15 min"
                    or "a Fire Flower came here - none for 5-15 min"
                if CFG.HuntHop then return false end
                E.flowerFirstKill, E.flowerKills0, E.flowerAtCamp = nil, stats.kills, nil
                return true
            end
            local why = flowerGiveUp()
            if why then
                if CFG.HuntHop then
                    E.why = why
                    return false
                end
                E.flowerFirstKill, E.flowerKills0, E.flowerAtCamp = nil, stats.kills, nil
            end
            flowerFarm(myEpoch)
            return true
        end

        -- One named boss: flown to (loaded, or where the game parked it),
        -- piled and fought. -> true once it is dead.
        local function fightNamed(name, at, where, myEpoch)
            activeName = name
            local e = nearestLoaded(name)
            local _, r = parts()
            if not r then return false end
            local target = e and e.root.Position or at
            local over = target + Vector3.new(0, CFG.HeightSafe or 20, 0)
            if (r.Position - over).Magnitude > 150 and not (pileCentre and pileFor == name) then
                releasePile()
                setState("FLY")
                say(string.format("flying to %s  (%s)", name, where == "parked" and "parked by the game" or "loaded"))
                flyTo(over, { stream = name })
                if stale(myEpoch) then return false end
                e = nearestLoaded(name)
            end
            if not e then
                -- Listed as up, not here. A parked entry that does not turn up in
                -- 10 s at its spot is not believed for a minute (bossUp's rule).
                E.missSince = E.missSince or os.clock()
                if os.clock() - E.missSince > 10 then
                    P.bossStale[name] = os.clock() + 60
                    E.missSince = nil
                end
                say(name .. " is listed as up but is not here yet")
                task.wait(0.3)
                return false
            end
            E.missSince = nil
            local model, hum = e.model, e.hum
            local why = fight({ name = name, elite = true, hold = BOSS_HOLD[name] or nil }, { [name] = true })
            if why ~= "empty" then return false end           -- hurt / 30 s sweep / a fruit: the next step
            return hum.Health <= 0 or model.Parent == nil      -- walked off / parked: look again
        end

        local function eliteFight(name, at, where, myEpoch)
            activeName = name
            if CFG.EliteQuest then takeEliteQuest(myEpoch) end
            if stale(myEpoch) then return end
            if not fightNamed(name, at, where, myEpoch) then return end
            E.tally.kills += 1
            releasePile()
            say(name .. " is down - looking for the chalice")
            local t0 = os.clock()
            while os.clock() - t0 < 4 and not stale(myEpoch) do
                if holdingChalice() then chaliceStop() return end
                task.wait(0.2)
            end
            pcall(readProgress)
            E.lastKill = name .. " down, no chalice"
            -- The next one here is 8 min 45 s away: not looked for till then.
            -- The director hops (or, hop off, waits) when nothing else is here.
            E.eliteDoneUntil = os.clock() + 480
            E.why = name .. " down, no chalice"
        end

        -- THE ELITE TARGET. true = busy with it this step; false = nothing to
        -- do about elites here (E.why says why).
        local function eliteLook(myEpoch)
            local sea = mySea()
            if sea and sea ~= 3 then
                E.why = "no elites outside the Third Sea"
                return false
            end
            if os.clock() < E.eliteDoneUntil then return false end

            local name, at, where = eliteUp()
            -- The Elite Hunter: once on arrival, then every 15 s while nothing is
            -- seen. Its word is the second opinion, and asking takes the quest.
            if E.asks == 0 or (not name and os.clock() - E.askAt > 15) then askHunter() end

            if name then
                if not E.foundHere then
                    E.foundHere = true
                    E.tally.found += 1
                end
                E.note = string.format("%s is up (%s)", name, where == "parked" and "parked by the game" or "loaded")
                eliteFight(name, at, where, myEpoch)
                return true
            end

            local waited = os.clock() - E.lookStart
            if E.reply == "up" then
                -- It names one nobody can see: over the island it names, and look.
                local isle, pos = eliteIsle(E.replyText)
                if pos and not E.isleTried then
                    E.isleTried = true
                    releasePile()
                    setState("FLY")
                    say("the Elite Hunter says " .. isle .. " - flying over it")
                    flyTo(pos)
                    return true
                end
                if waited < 45 then
                    E.note = string.format("the Elite Hunter says one is up - looking  %.0fs", waited)
                    say(E.note)
                    setState("LOOK")
                    task.wait(0.5)
                    return true
                end
            else
                local need = (E.reply == "none") and math.min(3, CFG.EliteLook or 8) or (CFG.EliteLook or 8)
                if waited < need then
                    E.note = string.format("looking for an elite  %.0fs  ·  Elite Hunter: %s", waited, E.reply or "asking")
                    say(E.note)
                    setState("LOOK")
                    task.wait(0.25)
                    return true
                end
            end
            E.why = (E.reply == "none") and "no elite up here" or "no elite seen here"
            return false
        end

        -- THE BOSS HUNT (CFG.HuntBoss, from a boss's live card). The boss
        -- fought where the game has it; down, or not up here any more = the
        -- hunt ends and the mode you had before the card comes back
        -- (P.bossBack, set by the card), else the farm stops. Never a hop:
        -- the next server is very unlikely to have the same boss up.
        -- THE CAKE LOAF MIRROR (user, 2026-11-26: "it should not go directly
        -- to where Dough King or Cake Prince spawns - it is far away high in
        -- the sky. It should use the mirror wall behind the building where
        -- Drip Mama stands - like the Cursed Captain: you go in the ship's
        -- door, not to his spot"). Their arena is a dimension; the way in is
        -- the mirror workspace.Map.CakeLoaf.BigMirror.Main, a TOUCH part (two
        -- public hubs, 2026: DevAurora's UseCakeMirror / its Dough King farm -
        -- firetouchinterest on it; in = the body moved 50+ studs within 2 s).
        -- The spot by the Cake Loaf where they wait for it to stream in:
        local CAKE_MIRROR_BOSS = { ["Cake Prince"] = true, ["Dough King"] = true }
        local CAKE_MIRROR_NEAR = Vector3.new(-2124, 69, -12401)
        local function cakeMirror()
            local ok, m = pcall(function() return workspace.Map.CakeLoaf.BigMirror.Main end)
            if ok and m and m:IsA("BasePart") then return m end
            return nil
        end
        -- -> true when the mirror moved you; else false and why.
        local function throughMirror(name, myEpoch)
            local m = cakeMirror()
            if not m then
                local _, r = parts()
                if r and (r.Position - CAKE_MIRROR_NEAR).Magnitude > 200 then
                    releasePile()
                    setState("FLY")
                    say("to the Cake Loaf mirror for " .. name)
                    flyTo(CAKE_MIRROR_NEAR + Vector3.new(0, CFG.HeightSafe or 20, 0))
                    if stale(myEpoch) then return false, "stopped" end
                end
                pcall(function() player:RequestStreamAroundAsync(CAKE_MIRROR_NEAR, 3) end)
                local t0 = os.clock()
                while not m and os.clock() - t0 < 10 and not stale(myEpoch) do
                    task.wait(0.25)
                    m = cakeMirror()
                end
                if not m then return false, "the Cake Loaf mirror did not load" end
            end
            releasePile()
            setState("FLY")
            say("into the Cake Loaf mirror for " .. name)
            -- Into the part itself (a touch), never a planned route.
            flyTo(m.Position, { portal = false })
            if stale(myEpoch) then return false, "stopped" end
            local _, r = parts()
            if not r then return false, "no character" end
            local from = r.Position
            if firetouchinterest then
                pcall(firetouchinterest, r, m, 0)
                task.wait()
                pcall(firetouchinterest, r, m, 1)
            end
            local t0 = os.clock()
            while os.clock() - t0 < 3 and not stale(myEpoch) do
                local _, r2 = parts()
                if r2 and (r2.Position - from).Magnitude > 50 then return true end
                task.wait(0.1)
            end
            return false, "the Cake Loaf mirror did not take you (not open?)"
        end

        local function bossDone(why)
            E.note = why
            E.mirrorFails = 0
            say(why)
            print("[NexusStella] boss: " .. why)
            local back = (P :: any).bossBack
            ;(P :: any).bossBack = nil
            P.setHunt(false)
            if back and (P :: any).setModeById then
                pcall((P :: any).setModeById, back, true)
                say(why .. " - back to " .. tostring(back))
            end
        end
        local function bossStep(myEpoch)
            local name = CFG.HuntBoss
            if type(name) ~= "string" or name == "" then
                bossDone("no boss picked")
                return true
            end
            local at, where = bossUp(name)
            if at then
                E.bossSeenAt = os.clock()
                E.note = string.format("%s is up (%s)", name, where == "parked" and "far off" or "near you")
                -- Cake Prince / Dough King far off = not in their dimension
                -- yet: through the mirror, never a flight to their spot.
                local _, me = parts()
                if CAKE_MIRROR_BOSS[name] and me and (me.Position - at).Magnitude > 1500 then
                    local ok, why = throughMirror(name, myEpoch)
                    if ok then
                        E.mirrorFails = 0
                        print("[NexusStella] boss: through the Cake Loaf mirror to " .. name)
                    elseif not stale(myEpoch) then
                        E.mirrorFails = (E.mirrorFails or 0) + 1
                        E.note = tostring(why) .. " (" .. E.mirrorFails .. "/3)"
                        say(E.note)
                        print("[NexusStella] boss: " .. E.note)
                        if E.mirrorFails >= 3 then bossDone(name .. ": " .. tostring(why)) end
                    end
                    return true
                end
                if fightNamed(name, at, where, myEpoch) then
                    releasePile()
                    bossDone(name .. " is down")
                end
                return true
            end
            -- Not seen: a few seconds for the world to arrive (a join, a
            -- flight), then it is gone (killed by others, or it left).
            local since = math.max(E.bossSeenAt or 0, E.lookStart or 0)
            if os.clock() - since < 8 then
                E.note = string.format("looking for %s  %.0fs", name, os.clock() - since)
                say(E.note)
                setState("LOOK")
                task.wait(0.25)
                return true
            end
            bossDone(name .. " is not up here any more")
            return true
        end

        -- THE DIRECTOR. Every step: the chalice stops everything; then ONLY
        -- the hunt you switched on (the user picks, nothing is ranked for
        -- them); nothing for it here = the next server (or, hop off, wait).
        function huntStep()
            local myEpoch = epoch
            if E.chalice or holdingChalice() then
                chaliceStop()
                task.wait(0.5)
                return
            end
            -- A fruit too good to lose with no slot for it: held safe, nothing else.
            if keepHold(myEpoch) then return end
            E.used = true
            local kind = CFG.HuntKind
            if not E.lookStart then
                lookAgain()
                if kind == "elite" then pcall(readProgress) end
                if kind == "berry" then pcall(berryCounts) end
                if kind == "flower" then pcall(flowerCount) end
            end

            -- ONLY the hunt you switched on.
            if kind == "fruit" then
                -- The game loaded and your fruits read first (P.fruitWait).
                if P.fruitWait() then
                    setState("LOOK")
                    task.wait(0.25)
                    return
                end
                local f, loading = fruitWanted()
                if f then
                    grabFruit(f, myEpoch)
                    return
                end
                -- A fruit here still loading: no hop, no flight, until it is named.
                if loading then
                    E.note = (E :: any).fruitHoldNote or "a fruit here is still loading"
                    say(E.note)
                    setState("LOOK")
                    task.wait(0.25)
                    return
                end
                E.why = E.fruitWhy or "no fruit worth it here"
            elseif kind == "berry" then
                local b = berryWanted()
                if b then
                    grabBerry(b, myEpoch)
                    return
                end
                E.why = "no berry you want here"
            elseif kind == "recipe" then
                if recipeStep(myEpoch) then return end
            elseif kind == "sword" then
                if swordStep(myEpoch) then return end
            elseif kind == "flower" then
                if flowerStep(myEpoch) then return end
            elseif kind == "ember" then
                -- BLAZE EMBERS: always busy (never hops) - EMBER HUNT.
                if (P :: any).ember.step(myEpoch) then return end
            elseif kind == "halloween" then
                -- PUMPKINS + DOORS: false = no pumpkin on any island here -
                -- HALLOWEEN HUNT; the next server.
                if (P :: any).halloween.step(myEpoch) then return end
                E.why = (P :: any).halloween.why or "no pumpkin here"
            elseif kind == "prehistoric" or kind == "mirage" or kind == "dealer"
                or kind == "mchest" or kind == "gear" or kind == "sail" then
                -- SEA HUNT: true while it sails (or holds the island); false
                -- = nothing came by the far edge, E.why says so. Sea travel
                -- ("sail"): always true.
                if (P :: any).sea.huntStep(myEpoch, kind) then return end
            elseif kind == "seaevents" then
                -- SEA EVENTS: always busy (never hops).
                if (P :: any).seaev.step(myEpoch) then return end
            elseif kind == "boss" then
                -- ONE BOSS (its live card): always busy, never hops.
                if bossStep(myEpoch) then return end
            elseif eliteLook(myEpoch) then
                return
            end

            -- Nothing worth doing here. A moment after a join first: the
            -- world is still arriving.
            local waited = os.clock() - E.lookStart
            -- The sword hunt's answer is the server's, not the world's: 1 s.
            if waited < ((kind == "sword") and 1 or 3) then
                E.note = string.format("looking  %.0fs", waited)
                say(E.note)
                setState("LOOK")
                task.wait(0.25)
                return
            end
            -- AUTO-TAP: a hunt tapped for you goes back to your mode, never hops.
            if (P :: any).autoBack and P.autoBackNow then
                P.autoBackNow(E.why or "nothing left here")
                return
            end
            if CFG.HuntHop then
                hop(E.why or "nothing worth doing here", E.keepAway)
                task.wait(2)          -- still here: the hop failed; do not hammer it
            else
                E.note = tostring(E.why or "nothing here") .. " - waiting (hop is off)"
                say(E.note)
                setState("WAIT")
                task.wait(1)
            end
        end

        -- The hunt switches. `kind` = which hunt ("elite" / "fruit" / "berry");
        -- one on turns the others off. Off: the next server's copy does not
        -- start by itself.
        function P.setHunt(x, kind)
            -- A hunt on a pack this key does not hold stays off (Plan 2 R1).
            local want = kind or CFG.HuntKind
            if x and want and P.packState(want) ~= "open" then
                say("locked on this key: " .. tostring(want) .. " - Key & packs")
                return
            end
            if kind then CFG.HuntKind = kind end
            P.handsOff = false           -- a hunt changed: the farm drives again
            CFG.Hunt = x and true or false
            -- The Prehistoric hunt's 21-min clock starts again with the switch.
            if x and (P :: any).sea then (P :: any).sea.sailStart = nil end
            -- A Mirage hunt switched on: its job from the start, on the same
            -- Mirage too (one done before would otherwise sit there, done).
            if x and (P :: any).sea and (P :: any).sea.mirage then (P :: any).sea.mirage.kind = nil end
            releasePile()
            if x then
                CFG.RaidMode, CFG.RandomMode = false, false
                E.used = true
                E.swordChecked = false       -- your swords read again
                lookAgain()
                E.note = tostring(CFG.HuntKind) .. " hunt on"
            else
                carryOff()
                -- The boat stops with the hunt; you stay in your seat.
                if (P :: any).sea then (P :: any).sea.driving = false end
                E.note = "hunt off"
            end
            say(E.note)
        end

        function P.enforcePacks() end -- Nexus Stella: all modes always open
    end
    build()
end

-- =========================================================
