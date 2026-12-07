-- TARGETING
-- =========================================================
local nameCache = setmetatable({}, { __mode = "k" })
local function cleanName(model)
    local hit = nameCache[model]
    if hit then return hit end
    local n = (model.Name:gsub("%s*%b[]", ""):gsub("^%s+", ""):gsub("%s+$", ""))
    nameCache[model] = n
    return n
end

-- names: a set { [name] = true }, or nil for every enemy.
local function liveEnemies(names)
    local folder = workspace:FindFirstChild("Enemies")
    if not folder then return {} end
    local out = {}
    for _, m in ipairs(folder:GetChildren()) do
        if m:IsA("Model") then
            local hum  = m:FindFirstChildOfClass("Humanoid")
            local root = m:FindFirstChild("HumanoidRootPart")
            if hum and root and hum.Health > 0 then
                local n = cleanName(m)
                if (not names) or names[n] then
                    table.insert(out, { model = m, hum = hum, root = root, name = n })
                end
            end
        end
    end
    return out
end
P.liveEnemies = liveEnemies

function P.nearbyNames()
    local counts = {}
    for _, e in ipairs(liveEnemies(nil)) do
        counts[e.name] = (counts[e.name] or 0) + 1
    end
    return counts
end

-- =========================================================
-- WHERE A SPECIES IS
-- =========================================================
-- The level table's points are hints, and many were wrong -- Sky Bandit's was
-- its quest giver's island, 420 studs above the camp, which is why the farm
-- hung in the open sky with nothing to pull. farm_pro never trusted them: it
-- fights whatever of the species is loaded, wherever it stands, and only walks
-- toward the point when none are. Same here, and the game is asked before the
-- table, three ways:
--   1. workspace.Enemies                  the ones loaded near you, alive
--   2. workspace._WorldOrigin.EnemySpawns a part at every spawn point, named
--                                         after its enemy -- any distance
--   3. ReplicatedStorage                  where the game parks enemies too far
--                                         away to load, positions intact
local function speciesKey(n)
    n = string.gsub(n, "%s*%b[]", "")
    return string.lower((string.gsub(n, "[^%a]", "")))
end

-- The nearest loaded, living one of this species, anywhere.
local function nearestLoaded(name)
    local _, r = parts()
    if not r then return nil end
    local best, bd = nil, math.huge
    for _, e in ipairs(liveEnemies({ [name] = true })) do
        local d = (e.root.Position - r.Position).Magnitude
        if d < bd then best, bd = e, d end
    end
    return best, bd
end

-- Every point the game says this species spawns at or is parked at.
local function gamePoints(name)
    local key = speciesKey(name)
    local pts, src = {}, nil
    local wo = workspace:FindFirstChild("_WorldOrigin")
    local sp = wo and wo:FindFirstChild("EnemySpawns")
    if sp then
        for _, p in ipairs(sp:GetChildren()) do
            if p:IsA("BasePart") and speciesKey(p.Name) == key then
                table.insert(pts, p.Position)
            end
        end
        if #pts > 0 then src = "spawn points" end
    end
    if #pts == 0 then
        for _, m in ipairs(RS:GetChildren()) do
            if m:IsA("Model") and speciesKey(m.Name) == key then
                local hrp = m:FindFirstChild("HumanoidRootPart")
                if hrp then table.insert(pts, hrp.Position) end
            end
        end
        if #pts > 0 then src = "parked enemies" end
    end
    return pts, src
end

-- The centre of the biggest group of those points (a species can have more
-- than one camp); ties go to the one nearest you. Cached: spawn points do
-- not move.
-- IS A BOSS UP? Loaded near you: here. Alive but far from every player: the
-- game parks it in ReplicatedStorage (the public hubs look there for exactly
-- this). In neither: not spawned. The parked list is read once a second.
-- bossUp: the same, except a parked entry that did not turn up when you were
-- standing on it is not believed for a minute (P.bossStale).
local bossWhere, bossUp
P.bossStale, P.bossMiss = {}, {}
do
    local parkedAt, parked = 0, {}
    function bossWhere(name)
        local e = nearestLoaded(name)
        if e then return e.root.Position, "here" end
        if os.clock() - parkedAt > 1 then
            parkedAt, parked = os.clock(), {}
            for _, m in ipairs(RS:GetChildren()) do
                if m:IsA("Model") then
                    local hum = m:FindFirstChildOfClass("Humanoid")
                    local hrp = m:FindFirstChild("HumanoidRootPart")
                    if hrp and (not hum or hum.Health > 0) then parked[speciesKey(m.Name)] = hrp.Position end
                end
            end
        end
        local p = parked[speciesKey(name)]
        if p then return p, "parked" end
        return nil, nil
    end
    function bossUp(name)
        local at, where = bossWhere(name)
        if where == "parked" and os.clock() < (P.bossStale[name] or 0) then return nil, nil end
        return at, where
    end
end
P.bossWhere = bossWhere

local campCache = {}
P.campNotes = {}
local function campOf(name, fallback)
    local c = campCache[name]
    if c and os.clock() - c.at < 30 then return c.pos, c.src end
    local pts, src = gamePoints(name)
    local pos
    if #pts > 0 then
        local _, r = parts()
        local here = r and r.Position
        local best, bestN, bestD = nil, -1, math.huge
        for _, a in ipairs(pts) do
            local n = 0
            for _, b in ipairs(pts) do
                if (a - b).Magnitude <= 250 then n += 1 end
            end
            local d = here and (a - here).Magnitude or 0
            if n > bestN or (n == bestN and d < bestD) then best, bestN, bestD = a, n, d end
        end
        local sum, n = Vector3.zero, 0
        for _, b in ipairs(pts) do
            if (b - best).Magnitude <= 250 then sum += b n += 1 end
        end
        pos = sum / n
        P.campNotes[name] = string.format("%s: %d %s (the game's own)", name, #pts, src)
    elseif fallback then
        pos, src = fallback, "table"
        P.campNotes[name] = name .. ": from the table (the game gave no spawn points)"
    else
        P.campNotes[name] = name .. ": nowhere known"
    end
    campCache[name] = { pos = pos, src = src, at = os.clock() }
    return pos, src
end
P.campOf = campOf

-- =========================================================
-- MAGNET
-- =========================================================
-- A client can only move an NPC whose physics it owns. SimulationRadius
-- raised to the maximum makes the server hand ownership of the NPCs round you
-- to you. Then every frame each pile member is written to its slot on a ring
-- round the pile centre, its velocity zeroed, and any force the game put on it
-- (knockback) removed -- so a hit that should throw it moves it nowhere.
--
-- The centre is the middle of where they SPAWNED. farm_pro measured that an
-- NPC dragged out of its own area arrives and takes no damage; the middle of
-- the camp's spawns is inside every one's area.
local homePos    = setmetatable({}, { __mode = "k" })   -- first place each was seen
local putBack    = setmetatable({}, { __mode = "k" })   -- model -> left alone until
local lastDest   = setmetatable({}, { __mode = "k" })
local pileJoin   = setmetatable({}, { __mode = "k" })   -- model -> { at, hp, act }
local pile       = {}
local pileCentre = nil
local pileSide   = nil       -- which side of the pile "close" stands on
local pileActive = false
local attacking  = false     -- hits are being thrown at the pile right now
local probing    = false     -- an M1 way is being tried; no put-backs meanwhile
local actions    = 0         -- every M1 and every cast, for the put-back clock
local simAt      = 0
P.pileHeld, P.pileOwned = 0, 0
-- model -> when the magnet's last write on it was still where it was put (it
-- is ours, held) - the volcano event reads which golems are really held.
P.heldAt = setmetatable({}, { __mode = "k" })
P.simNote = sethiddenproperty and "SimulationRadius: settable" or "SimulationRadius: this executor cannot set it"

local homeOf, campFor, middleOf, pullLimit
P.leash = {}             -- species -> { ok = farthest pull that still took damage, bad = nearest that did not }
do
    -- Every spawn spot seen, per species (8 studs apart): the camp's middle can
    -- be found even when the game gives no spawn points, and it does not move
    -- when one of them dies.
    local seenHomes = {}
    local function noteHome(name, h)
        local l = seenHomes[name]
        if not l then l = {} seenHomes[name] = l end
        for _, p in ipairs(l) do
            if (p - h).Magnitude < 8 then return end
        end
        if #l < 80 then table.insert(l, h) end
    end

    function homeOf(e)
        local h = homePos[e.model]
        if not h then
            h = e.root.Position
            homePos[e.model] = h
            if e.name then noteHome(e.name, h) end
        end
        return h
    end

    -- THE CAMP'S MIDDLE. Spawn points linked when under CAMP_LINK apart are one
    -- camp. Its middle is the centre of the smallest circle round them (flat),
    -- at half their height span: the spot where the farthest pull is shortest --
    -- the best chance that every one of them is still inside its own area.
    local CAMP_LINK = 400

    local function circle2(a, b)
        local cx, cz = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
        return cx, cz, math.sqrt((a[1] - cx) ^ 2 + (a[2] - cz) ^ 2)
    end

    local function circle3(a, b, c)
        local bx, bz = b[1] - a[1], b[2] - a[2]
        local cx, cz = c[1] - a[1], c[2] - a[2]
        local d = 2 * (bx * cz - bz * cx)
        if math.abs(d) < 1e-9 then
            -- In a line: the widest pair holds the third.
            local best = { circle2(a, b) }
            for _, pr in ipairs({ { a, c }, { b, c } }) do
                local x, z, r = circle2(pr[1], pr[2])
                if r > best[3] then best = { x, z, r } end
            end
            return best[1], best[2], best[3]
        end
        local b2, c2 = bx * bx + bz * bz, cx * cx + cz * cz
        local ux = (cz * b2 - bz * c2) / d
        local uz = (bx * c2 - cx * b2) / d
        return a[1] + ux, a[2] + uz, math.sqrt(ux * ux + uz * uz)
    end

    -- Smallest circle round flat points { {x, z}, ... } (Welzl, incremental).
    local function enclosingCircle(pts)
        local cx, cz, r = pts[1][1], pts[1][2], 0
        local function inside(p)
            return (p[1] - cx) ^ 2 + (p[2] - cz) ^ 2 <= r * r + 1e-3
        end
        for i = 2, #pts do
            if not inside(pts[i]) then
                cx, cz, r = pts[i][1], pts[i][2], 0
                for j = 1, i - 1 do
                    if not inside(pts[j]) then
                        cx, cz, r = circle2(pts[i], pts[j])
                        for k = 1, j - 1 do
                            if not inside(pts[k]) then
                                cx, cz, r = circle3(pts[i], pts[j], pts[k])
                            end
                        end
                    end
                end
            end
        end
        return cx, cz, r
    end

    -- The middle of any set of points (the smallest circle round them, flat,
    -- at half their height span), and the farthest pull from it.
    function middleOf(pts)
        local flat, lo, hi = {}, math.huge, -math.huge
        for _, p in ipairs(pts) do
            table.insert(flat, { p.X, p.Z })
            lo, hi = math.min(lo, p.Y), math.max(hi, p.Y)
        end
        local cx, cz, rad = enclosingCircle(flat)
        local half = (hi - lo) / 2
        return Vector3.new(cx, lo + half, cz), math.sqrt(rad * rad + half * half)
    end

    local function campsFrom(pts)
        local n, taken, camps = #pts, {}, {}
        for i = 1, n do
            if not taken[i] then
                taken[i] = true
                local members, queue = {}, { i }
                while #queue > 0 do
                    local a = table.remove(queue)
                    table.insert(members, pts[a])
                    for b = 1, n do
                        if not taken[b] and (pts[a] - pts[b]).Magnitude <= CAMP_LINK then
                            taken[b] = true
                            table.insert(queue, b)
                        end
                    end
                end
                local centre, reach = middleOf(members)
                table.insert(camps, { pts = members, centre = centre, reach = reach })
            end
        end
        return camps
    end

    local ptsCache, campsCache = {}, {}
    local function gamePointsCached(name)
        local c = ptsCache[name]
        if c and os.clock() - c.at < 30 then return c.pts end
        local pts = gamePoints(name)
        ptsCache[name] = { pts = pts, at = os.clock() }
        return pts
    end

    local function campsCached(key, pts)
        local c = campsCache[key]
        if c and c.n == #pts and os.clock() - c.at < 30 then return c.camps end
        local camps = campsFrom(pts)
        campsCache[key] = { n = #pts, at = os.clock(), camps = camps }
        return camps
    end

    local function nearestCamp(camps, near)
        local best, bd = nil, math.huge
        for _, c in ipairs(camps) do
            for _, p in ipairs(c.pts) do
                local d = (p - near).Magnitude
                if d < bd then best, bd = c, d end
            end
        end
        return best, bd
    end

    -- The camp that `near` (a spawn spot) belongs to: the game's spawn points
    -- first, the spots seen here if the game's are not near it.
    function campFor(name, near)
        local g = gamePointsCached(name)
        if #g > 0 then
            local c, d = nearestCamp(campsCached(name .. "|game", g), near)
            if c and d <= CAMP_LINK then return c end
        end
        local seen = seenHomes[name]
        if seen and #seen > 0 then
            return (nearestCamp(campsCached(name .. "|seen", seen), near))
        end
        return nil
    end
    P.pileReach = nil

    -- How far one of this kind can be pulled from its spawn: your "Pull at
    -- most", or less when this farm saw one stop taking damage nearer than
    -- that (checkPutBack writes P.leash).
    function pullLimit(name)
        local lim = CFG.MaxPull or 300
        local l = P.leash[name]
        if CFG.LearnLeash and l and l.bad then lim = math.min(lim, l.bad - 15) end
        return math.max(lim, 30)
    end
end

local function isPutBack(model)
    local u = putBack[model]
    if not u then return false end
    if os.clock() > u then putBack[model] = nil return false end
    return true
end

local pileFor                -- declared here, set by buildPile's caller
local pileCur, pileNames     -- what the pile is being kept for (set by the fight)
local pileWatch  = {}        -- model -> Humanoid of every one that was in the pile
local pileScanAt = 0

-- THE PILE HOLDS. While one pulled into the pile being hit is alive, the pile
-- stays where it is and keeps every living member; new ones are only added to
-- it. The centre used to be worked out again ten times a second from whichever
-- member stood nearest it -- on the ring that is any of them -- so in a camp
-- piled one side at a time it jumped, and every living member whose spawn was
-- now past the limit was let go mid-fight: the scatter (user, 2026-09-30). A
-- new centre is chosen only once the pile is empty.
-- Splits `list` into the ones already in the `name` pile (in the pile's own
-- order) and the rest. held = nil: no pile to hold, choose afresh.
local function splitHeld(list, name)
    if not (CFG.Magnet and name and pileCentre and pileFor == name and #pile > 0) then
        return nil, list
    end
    local byModel = {}
    for _, e in ipairs(list) do byModel[e.model] = e end
    local held, taken = {}, {}
    for _, o in ipairs(pile) do
        local e = byModel[o.model]
        if e and not taken[e.model] then
            taken[e.model] = true
            table.insert(held, e)
        end
    end
    if #held == 0 then return nil, list end
    local fresh = {}
    for _, e in ipairs(list) do
        if not taken[e.model] then table.insert(fresh, e) end
    end
    return held, fresh
end
local function releasePile()
    releaseCamera()          -- the view must not stay on a pile being left
    pileActive, attacking = false, false
    pile, pileCentre, pileSide, pileFor = {}, nil, nil, nil
    pileCur, pileNames = nil, nil
    P.pileReach, P.pileInPlace, P.inPlaceTarget, P.forceClose = nil, false, nil, false
    P.pileHeld, P.pileOwned = 0, 0
end

-- Who goes in the pile, and where its centre is.
-- farm_pro's rule: every LOADED one of the species counts, wherever it stands.
-- PullAll (default): every one of them goes in, however far, and the pile
-- sits at the middle of the camp (campFor). Off: only the ones that spawned
-- within GrabRadius of the anchor, piled at the middle of their spawns.
-- The anchor -- the one nearest the pile already standing, else nearest you --
-- says which camp. The table point plays no part here.
-- cur = { name, spot }; names = every species on the circuit.
local function buildPile(cur, names)
    local _, r = parts()
    if not r then return {}, nil end
    local from = r.Position
    local quest, others = {}, {}
    for _, e in ipairs(liveEnemies(names)) do
        if not isPutBack(e.model) then
            if e.name == cur.name then
                table.insert(quest, e)
            elseif CFG.PullOthers then
                table.insert(others, e)
            end
        end
    end
    if #quest == 0 then return {}, nil end

    if pileFor == cur.name and pileCentre then from = pileCentre end
    local anchor, ad = nil, math.huge
    for _, e in ipairs(quest) do
        local d = (e.root.Position - from).Magnitude
        if d < ad then anchor, ad = e, d end
    end

    if not CFG.Magnet then
        -- No magnet: fight the nearest one where it stands.
        return { anchor }, anchor.root.Position
    end

    local cap = math.max(1, math.floor(CFG.GrabMax or 12))
    -- Other picked species that spawned in this camp, while there is room.
    local function withOthers(group, centre)
        for _, e in ipairs(others) do
            if #group >= cap then break end
            if (homeOf(e) - centre).Magnitude <= (CFG.OthersRadius or 100) then
                table.insert(group, e)
            end
        end
        return group, centre
    end

    local held, fresh = splitHeld(quest, cur.name)
    if held then
        -- The pile holds: a new one joins if it spawned within the limit of it.
        local limit = CFG.PullAll and pullLimit(cur.name) or (CFG.GrabRadius or 300)
        table.sort(fresh, function(a, b)
            return (homeOf(a) - pileCentre).Magnitude < (homeOf(b) - pileCentre).Magnitude
        end)
        for _, e in ipairs(fresh) do
            if #held >= cap then break end
            if (homeOf(e) - pileCentre).Magnitude <= limit then table.insert(held, e) end
        end
        return withOthers(held, pileCentre)
    end

    local home = homeOf(anchor)
    local group = {}
    for _, e in ipairs(quest) do
        if CFG.PullAll or (homeOf(e) - home).Magnitude <= (CFG.GrabRadius or 300) then
            table.insert(group, e)
        end
    end
    table.sort(group, function(a, b)
        return (homeOf(a) - home).Magnitude < (homeOf(b) - home).Magnitude
    end)

    local centre
    local camp = CFG.PullAll and campFor(cur.name, home) or nil
    if camp then
        local limit = pullLimit(cur.name)
        if camp.reach <= limit then
            -- The whole camp fits: one pile at its middle.
            centre, P.pileReach, P.pileSplit = camp.centre, camp.reach, nil
        else
            -- One pile in the middle would drag some past the limit. The side
            -- the anchor is on -- its camp's spawn points within the limit of
            -- it -- now; the far side when this one is empty (the anchor is
            -- then over there). Every point of the side is within the limit of
            -- the anchor, so its middle is too: the anchor always fits.
            local side = {}
            for _, p in ipairs(camp.pts) do
                if (p - home).Magnitude <= limit then table.insert(side, p) end
            end
            if #side == 0 then side = { home } end
            centre, P.pileReach = middleOf(side)
            P.pileSplit = string.format("camp %.0f studs across - one side at a time (pull at most %.0f)",
                camp.reach * 2, limit)
        end
        -- Only the ones whose spawn is within the limit of the pile.
        local keep = {}
        for _, e in ipairs(group) do
            if (homeOf(e) - centre).Magnitude <= limit then table.insert(keep, e) end
        end
        if #keep == 0 then keep = { anchor } end
        group = keep
        while #group > cap do table.remove(group) end
    else
        while #group > cap do table.remove(group) end
        local sum = Vector3.zero
        for _, e in ipairs(group) do sum += homeOf(e) end
        centre = sum / #group
        P.pileReach, P.pileSplit = nil, nil
    end
    return withOthers(group, centre)
end

-- RANDOM MODE's pile -- and RAID MODE's (buildRaidPile, below, is this with
-- the raid island as the centre). Every living enemy, any kind, within the
-- radius of `around` (random: P.randomAt, the Castle on the Sea raid area
-- there, else you).
--   pile   : the nearest free one picks the spot; only the ones whose spawn is
--            within THEIR OWN kind's pull limit of it are pulled -- a far or
--            diagonal one is its own pile, in turn. So everyone pulled is
--            pulled only as far as it can be and still take damage.
--   in place: one that was pulled and took no damage (put back) is not left
--            alone: once no free one is left it is fought where it stands
--            (third return value true = do not move it).
P.randomAt, P.randomNote, P.randomSkip, P.randomCant = nil, "random mode: starting", {}, 0
-- pullAll: no pull limit at all (raid mode: raid enemies roam the whole
-- island to reach you - the user saw no leash there, 2026-09-28).
local function buildRandomPile(around, radius, pullAll)
    local _, r = parts()
    if not r then return {}, nil, false end
    if not around then
        around = P.randomAt or r.Position
        radius = CFG.RandomRadius or 750
        if P.randomAt then radius = math.max(radius, 800) end   -- the raid area is 750 round its centre
    end
    local now = os.clock()
    local free, solo = {}, {}
    for _, e in ipairs(liveEnemies(nil)) do
        if (e.root.Position - around).Magnitude <= radius and not (P.randomSkip[e.model] and now < P.randomSkip[e.model]) then
            if isPutBack(e.model) then table.insert(solo, e) else table.insert(free, e) end
        end
    end
    local from = pileCentre or r.Position
    local function nearest(list)
        local best, bd = nil, math.huge
        for _, e in ipairs(list) do
            local d = (e.root.Position - from).Magnitude
            if d < bd then best, bd = e, d end
        end
        return best
    end
    -- THE BOSS THAT FLIES IN RANDOM (user, 2026-12-01: "random is anyone who
    -- is close gets the attack first ... if it is the Tyrant of the Skies,
    -- random will work on him"). The nearest is still the one tagged; a
    -- BOSS_HOLD one is never pulled into a ring (the server flies him: a pull
    -- is a ghost, no damage, put back, skipped - Random went to the normal
    -- mobs). Tagged = fought where he is (held by holdOne while ours, else
    -- followed), and KEPT until he dies or leaves the radius: he moves, and
    -- the nearest must not flip between him and a mob every tenth of a second.
    for _, e in ipairs(free) do
        if e.model == P.inPlaceTarget and BOSS_HOLD[e.name] then return { e }, e.root.Position, true end
    end
    local pullable = {}
    for _, e in ipairs(free) do
        if not BOSS_HOLD[e.name] then table.insert(pullable, e) end
    end
    if #free > 0 then
        local anchor = nearest(free)
        if BOSS_HOLD[anchor.name] then return { anchor }, anchor.root.Position, true end
        free = pullable
        if not CFG.Magnet then return { anchor }, anchor.root.Position, true end
        local cap = math.max(1, math.floor(CFG.GrabMax or 12))
        -- The pile holds (buildPile): a new one joins within its own pull
        -- limit of it; raid mode, any distance.
        local held, fresh = splitHeld(free, pileCur and pileCur.name)
        if held then
            table.sort(fresh, function(a, b)
                return (homeOf(a) - pileCentre).Magnitude < (homeOf(b) - pileCentre).Magnitude
            end)
            for _, e in ipairs(fresh) do
                if #held >= cap then break end
                if pullAll or (homeOf(e) - pileCentre).Magnitude <= pullLimit(e.name) then
                    table.insert(held, e)
                end
            end
            return held, pileCentre, false
        end
        local home = homeOf(anchor)
        local lim = pullAll and math.huge or pullLimit(anchor.name)
        local pts = {}
        for _, e in ipairs(free) do
            local h = homeOf(e)
            if (h - home).Magnitude <= lim then table.insert(pts, h) end
        end
        local centre, reach = middleOf(pts)
        local list = {}
        for _, e in ipairs(free) do
            if pullAll or (homeOf(e) - centre).Magnitude <= pullLimit(e.name) then table.insert(list, e) end
        end
        if #list == 0 then list = { anchor } end
        table.sort(list, function(a, b)
            return (homeOf(a) - centre).Magnitude < (homeOf(b) - centre).Magnitude
        end)
        while #list > cap do table.remove(list) end
        P.pileReach = reach
        return list, centre, false
    end
    if #solo > 0 then
        local e = nearest(solo)
        return { e }, e.root.Position, true
    end
    return {}, nil, false
end

-- RAID MODE's pile: random mode's rules round the newest raid island
-- (P.raidAt; round you if only the timer says raid), within RaidRadius - every one
-- pulled (raid enemies have no leash). One that takes no damage when pulled
-- is no longer put back and LEFT OUT: that left the wave stuck with it alive
-- while the farm waited over the island (2026-09-28, "2 of 5 never hurt").
-- It is fought where it stands once the free ones are dead.
P.raidAt, P.raidNote, P.raidFocus = nil, "raid mode: starting", nil
local function buildRaidPile()
    local _, r = parts()
    if not r then return {}, nil, false end
    -- THE STUCK FIGHT (RAID MODE's watch): the one taken as THE target is
    -- fought where it stands, wherever it is, until it dies.
    local f = P.raidFocus
    if f then
        for _, e in ipairs(liveEnemies(nil)) do
            if e.model == f then return { e }, e.root.Position, true end
        end
        P.raidFocus = nil
    end
    return buildRandomPile(P.raidAt or r.Position, CFG.RaidRadius or 450, true)
end

-- ONE AT A TIME, WHERE IT STANDS: the nearest living one of `names` (a set),
-- never pulled.
--   ELITE HUNT: its one elite. A pulled one that took no damage would be put
--     back and left alone for thirty seconds -- on the one target the hunt is for.
--   FIRE FLOWER HUNT (user, 2026-10-04): no magnet there - a pile hangs in the
--     air, and the flower comes up where the enemy dies.
-- Kept until it dies: this runs ten times a second, and two equally near must
-- not take turns. skip: model -> until when it is left alone (no damage).
local function buildNearestPile(names, skip)
    local _, r = parts()
    if not r then return {}, nil end
    local now = os.clock()
    local best, bd = nil, math.huge
    for _, e in ipairs(liveEnemies(names)) do
        if not (skip and skip[e.model] and now < skip[e.model]) then
            if e.model == P.inPlaceTarget then return { e }, e.root.Position end
            local d = (e.root.Position - r.Position).Magnitude
            if d < bd then best, bd = e, d end
        end
    end
    if not best then return {}, nil end
    return { best }, best.root.Position
end

-- Look again who is loaded: a new spawn joins the pile within a tenth of a
-- second. Called from the fight AND from the frame loop below, because the
-- fight is busy for most of a second on every cast and every M1 probe.
local function refreshPile()
    if not pileCur then return end
    pileScanAt = os.clock()
    local list, centre
    if pileCur.random or pileCur.raid then
        local inPlace
        if pileCur.raid then
            list, centre, inPlace = buildRaidPile()
        else
            list, centre, inPlace = buildRandomPile()
        end
        -- A new in-place target starts from the height you set again.
        local model = inPlace and list[1] and list[1].model or nil
        if model ~= P.inPlaceTarget then P.forceClose = false end
        P.pileInPlace = inPlace
        P.inPlaceTarget = model
    elseif pileCur.build then
        -- A pile its own section builds (the Lava Golems: SEA HUNT).
        local inPlace
        list, centre, inPlace = pileCur.build()
        local model = inPlace and list[1] and list[1].model or nil
        if model ~= P.inPlaceTarget then P.forceClose = false end
        P.pileInPlace = inPlace and true or false
        P.inPlaceTarget = model
    elseif pileCur.elite or pileCur.flower then
        if pileCur.elite then
            list, centre = buildNearestPile({ [pileCur.name] = true })
        else
            list, centre = buildNearestPile(pileNames, P.randomSkip)
        end
        local model = list[1] and list[1].model or nil
        if model ~= P.inPlaceTarget then P.forceClose = false end
        P.pileInPlace = true
        P.inPlaceTarget = model
    else
        P.pileInPlace = false
        list, centre = buildPile(pileCur, pileNames)
    end
    pile = list
    if centre and (not pileCentre or pileFor ~= pileCur.name
        or (centre - pileCentre).Magnitude > 2) then
        pileCentre, pileFor = centre, pileCur.name
    end
    for _, e in ipairs(list) do
        pileWatch[e.model] = e.hum
        countedDead[e.model] = nil   -- alive: a death on record was an earlier life
    end
end

-- Every frame, after physics.
-- ITS OWN PLACE. Each one keeps its spot on the ring for as long as it is in
-- the pile: the lowest spot free when it joined, spots a golden angle apart
-- (any number spread round, a newcomer never lands on another). The spot used
-- to be its index in the pile list, so every death moved every other one
-- across the ring.
-- FROZEN while held, the way the public hubs freeze the ones they bring
-- (WalkSpeed 0, JumpPower 0, PlatformStand), and frozen again any frame it
-- is found unfrozen (the game may set its speed back): held only by this
-- write, one frame without it -- an ownership blip, a rebuild -- and it walked
-- off. They are the Humanoid's own fields on YOUR client: they stop only the
-- simulation you run for it, never the server's.
local magnetTick
do
    local GOLDEN = math.pi * (3 - math.sqrt(5))
    local slotOf = setmetatable({}, { __mode = "k" })

    -- THE BOSS THAT FLIES (BOSS_HOLD, pileCur.hold): one target, fought in
    -- place, but HELD where it was when the hold began - frozen like a pile
    -- member, its flight's movers removed. Only while it is ours: a write on
    -- one the server still flies moves it on your screen alone, and the farm
    -- would hang by that ghost, hitting nothing (the "stuck in the sky").
    -- HOLD_MISS frames in a row not where it was written = not ours: no
    -- write for HOLD_OFF s (ownership can come to you later, closer), and
    -- meanwhile FOLLOWED - the pile's centre is where it really is, this
    -- frame, and you are put by it (P.poseFollow) instead of every few
    -- tenths of a second when the fight's loop comes round.
    local HOLD_MISS, HOLD_OFF = 10, 15
    local holdSpot = setmetatable({}, { __mode = "k" })   -- model -> where it is held
    local holdMiss = setmetatable({}, { __mode = "k" })   -- model -> frames in a row not held
    local holdOff  = setmetatable({}, { __mode = "k" })   -- model -> no write until
    P.holdNote = nil
    local function holdOne(now)
        local e = pile[1]
        if not (e and e.model.Parent and e.hum.Health > 0) then return end
        if now - simAt > 1 then
            simAt = now
            if sethiddenproperty then
                pcall(sethiddenproperty, player, "SimulationRadius", math.huge)
            end
        end
        local m = e.model
        local prev = lastDest[m]
        if prev then
            if (e.root.Position - prev).Magnitude < 4 then
                holdMiss[m] = 0
                P.heldAt[m] = now
                P.pileOwned = 1
            else
                holdMiss[m] = (holdMiss[m] or 0) + 1
                if holdMiss[m] >= HOLD_MISS then
                    holdOff[m], holdMiss[m], lastDest[m], holdSpot[m] = now + HOLD_OFF, 0, nil, nil
                    P.pileOwned = 0
                    P.holdNote = string.format("%s: not ours to hold - followed (the hold is tried again in %ds)",
                        tostring(e.name or "?"), HOLD_OFF)
                    print("[NexusStella] boss: " .. P.holdNote)
                end
            end
        end
        if holdOff[m] and now < holdOff[m] then
            -- Not ours: where it really is, this frame.
            pileCentre = e.root.Position
            if P.poseFollow then pcall(P.poseFollow) end
            return
        end
        holdOff[m] = nil
        local at = holdSpot[m] or e.root.Position
        holdSpot[m] = at
        pcall(function()
            local hum = e.hum
            if hum.WalkSpeed ~= 0 or not hum.PlatformStand then
                hum.WalkSpeed, hum.JumpPower, hum.PlatformStand = 0, 0, true
            end
            e.root.CFrame = CFrame.new(at)
            e.root.AssemblyLinearVelocity  = Vector3.zero
            e.root.AssemblyAngularVelocity = Vector3.zero
            for _, d in ipairs(e.root:GetChildren()) do
                if d:IsA("BodyMover") or d:IsA("LinearVelocity") or d:IsA("VectorForce")
                    or d:IsA("AlignPosition") then
                    d:Destroy()
                end
            end
        end)
        lastDest[m] = at
        pileCentre = at
        P.pileHeld = 1
        P.holdNote = tostring(e.name or "?") .. ": held by the magnet"
    end

    -- Is THIS fight one that holds? The boss / elite hunt says so (pileCur.hold);
    -- Random and Raid tag a BOSS_HOLD one in place when he is the nearest.
    function P.holdFight()
        if pileCur and pileCur.hold then return true end
        local e = P.pileInPlace and pile[1]
        return (e and BOSS_HOLD[e.name]) and true or false
    end

    function magnetTick()
        if not (P.running and pileActive and CFG.Magnet and pileCentre) then return end
        local now = os.clock()
        if now - pileScanAt > 0.1 then refreshPile() end
        if P.pileInPlace then                              -- fought where it stands
            P.pileHeld = 0
            if P.holdFight() then holdOne(now) end
            return
        end
        if now - simAt > 1 then
            simAt = now
            if sethiddenproperty then
                pcall(sethiddenproperty, player, "SimulationRadius", math.huge)
            end
        end
        local live = {}
        for _, e in ipairs(pile) do
            if e.model.Parent and e.hum.Health > 0 then table.insert(live, e) end
        end
        -- Spots in use; a spot two claim (one came back to a spot since
        -- given away) goes to the first, the other gets a new one.
        local used = {}
        for _, e in ipairs(live) do
            local s = slotOf[e.model]
            if s and not used[s] then used[s] = true else slotOf[e.model] = nil end
        end
        local rad = (#live > 1) and (CFG.PileSpread or 3) or 0
        local held, owned = 0, 0
        for _, e in ipairs(live) do
            -- Owned = where we wrote it last frame is where it still is.
            local prev = lastDest[e.model]
            if prev and (e.root.Position - prev).Magnitude < 4 then
                owned += 1
                P.heldAt[e.model] = now
            end
            local s = slotOf[e.model]
            if not s then
                s = 1
                while used[s] do s += 1 end
                used[s], slotOf[e.model] = true, s
            end
            local a    = s * GOLDEN
            local dest = pileCentre + Vector3.new(math.cos(a) * rad, 0, math.sin(a) * rad)
            pcall(function()
                local hum = e.hum
                if hum.WalkSpeed ~= 0 or not hum.PlatformStand then
                    hum.WalkSpeed, hum.JumpPower, hum.PlatformStand = 0, 0, true
                end
                e.root.CFrame = CFrame.new(dest)
                e.root.AssemblyLinearVelocity  = Vector3.zero
                e.root.AssemblyAngularVelocity = Vector3.zero
                for _, d in ipairs(e.root:GetChildren()) do
                    if d:IsA("BodyMover") or d:IsA("LinearVelocity") or d:IsA("VectorForce") then
                        d:Destroy()
                    end
                end
            end)
            lastDest[e.model] = dest
            held += 1
        end
        P.pileHeld, P.pileOwned = held, owned
    end
end

-- WHY NO DAMAGE. The moment one stops taking damage, what was true then is
-- written down (Magnet page), so a guess becomes a reading:
--   NOT OURS   the magnet moves it only on your screen; the server has it
--              where the gap says, and judges your hit by THAT position
--   OUT OF REACH  the hit call does not name it at all
--   SHIELDED   a ForceField on it (spawn protection)
--   ours, in reach, no shield, no damage: the server refused the hit itself
--              (its place in the pile shows a cap on how many one hit takes)
P.noDamage = {}
-- Returns false when it was NOT OURS (moved only on your screen).
function P.noteNoDamage(e, how)
    local bits = {}
    local ours = true
    -- Only while it is being pulled: in place, lastDest is an old pull's.
    local dest = (not P.pileInPlace) and lastDest[e.model] or nil
    if dest then
        local gap = (e.root.Position - dest).Magnitude
        if gap > 4 then ours = false end
        table.insert(bits, (gap > 4) and string.format("NOT OURS (really %.0f from where it was put)", gap) or "held, ours")
    end
    if isnetworkowner then
        local ok, own = pcall(isnetworkowner, e.root)
        if ok then
            if not own then ours = false end
            table.insert(bits, own and "network owner you" or "network owner NOT you")
        end
    end
    local _, r = parts()
    if r then
        local reach = P.hitReach and P.hitReach() or (CFG.HitRange or 60)
        local d = (e.root.Position - r.Position).Magnitude
        table.insert(bits, string.format("%s (%.0f of %.0f)", (d <= reach) and "in reach" or "OUT OF REACH", d, reach))
    end
    local ok, ff = pcall(function() return e.model:FindFirstChildOfClass("ForceField") end)
    if ok and ff then table.insert(bits, "SHIELDED") end
    local idx
    for i, o in ipairs(pile) do if o == e then idx = i break end end
    table.insert(bits, string.format("pile %s of %d", tostring(idx or "?"), #pile))
    local h = homePos[e.model]
    if h and pileCentre and not P.pileInPlace then
        table.insert(bits, string.format("pulled %.0f", (h - pileCentre).Magnitude))
    end
    table.insert(P.noDamage, 1, tostring(e.name or "?") .. " - " .. how .. ": " .. table.concat(bits, ", "))
    while #P.noDamage > 6 do table.remove(P.noDamage) end
    return ours
end

-- Held, hit, and not losing HP: out of its area, or not ours to move.
local function checkPutBack()
    if not attacking or probing then return end
    local now = os.clock()
    -- FOUGHT IN PLACE (random and raid mode): never moved or put back. No damage from
    -- the height you set for 6 s: down close for it. None for 15 s even
    -- close: it cannot be hurt by this setup -- left for a minute, counted.
    if P.pileInPlace then
        local e = pile[1]
        if not e then return end
        local j = pileJoin[e.model]
        local focus = (P :: any).gunFocus
        if j and focus and e.root ~= focus and not (e.hum.Health < j.hp - 0.5) then
            -- A gun's shots are going at another one (THE GUN): not its turn.
            j.at, j.act = now, actions
        elseif not j then
            pileJoin[e.model] = { at = now, hp = e.hum.Health, act = actions }
        elseif e.hum.Health < j.hp - 0.5 then
            j.at, j.hp, j.act, j.hit = now, e.hum.Health, actions, true
        elseif now - j.at > 6 and actions - j.act >= 6 and not P.forceClose then
            P.noteNoDamage(e, "in place, from high")
            P.forceClose = true          -- poseTarget takes you close from the next frame
        elseif now - j.at > 15 and actions - j.act >= 15 then
            P.noteNoDamage(e, "in place, close")
            -- An elite is never skipped: it is the only one there is. The M1
            -- way found for it is doubted instead and looked for again (it may
            -- have been "found" while another player's hits took the HP off).
            -- Nor is a boss that flies (BOSS_HOLD): Random tagged him nearest.
            if not (pileCur and pileCur.elite) and not BOSS_HOLD[e.name] then
                P.randomSkip[e.model] = now + 60
                P.randomCant += 1
            elseif P.reprobe then
                P.reprobe()
            end
            pileJoin[e.model] = nil
        end
        return
    end
    if not CFG.Magnet then return end
    -- A GUN SHOOTS ONE ENEMY (THE GUN, P.gunFocus): the rest of the pile is
    -- waiting its turn, not failing to take damage. Their clock is held at
    -- now until it is their turn (or a skill hurts them); judging them put
    -- the whole pile back to its spawns, one by one, while the gun fired.
    local focus = (P :: any).gunFocus
    for _, e in ipairs(pile) do
        local j = pileJoin[e.model]
        if j and focus and e.root ~= focus and not (e.hum.Health < j.hp - 0.5) then
            j.at, j.act = now, actions
        elseif not j then
            pileJoin[e.model] = { at = now, hp = e.hum.Health, act = actions }
        elseif e.hum.Health < j.hp - 0.5 then
            j.at, j.hp, j.act, j.hit = now, e.hum.Health, actions, true
            -- Took damage this far from its spawn: that far is fine.
            local h = homePos[e.model]
            if h and pileCentre and e.name then
                local d = (h - pileCentre).Magnitude
                local l = P.leash[e.name] or {}
                P.leash[e.name] = l
                if not l.ok or d > l.ok then l.ok = d end
            end
        elseif now - j.at > (CFG.PutBackAfter or 3) and actions - j.act >= 6
            and pileCur and pileCur.keepHeld then
            -- A pile that must stay held (the Lava Golems: put back = back on
            -- the relic). Written down once, never let go.
            if not j.noted then
                j.noted = true
                P.noteNoDamage(e, "held, kept held")
            end
        elseif now - j.at > (CFG.PutBackAfter or 3) and actions - j.act >= 6 then
            -- Written down first: whether it was really ours decides below.
            local ours = P.noteNoDamage(e, "pulled")
            -- No damage. If one pulled from NEARER its spawn in this same pile
            -- did take damage, the distance is why: that is the limit for its
            -- kind. (Without that contrast it may just not be ours to move --
            -- and one that is NOT OURS teaches nothing about distance: the
            -- server has it elsewhere, it takes no damage however near.)
            local spawnAt = homePos[e.model]
            if CFG.LearnLeash and ours and spawnAt and pileCentre and e.name then
                local d = (spawnAt - pileCentre).Magnitude
                for _, o in ipairs(pile) do
                    local jo = pileJoin[o.model]
                    local ho = homePos[o.model]
                    if o ~= e and jo and jo.hit and ho and (ho - pileCentre).Magnitude < d - 10 then
                        local l = P.leash[e.name] or {}
                        P.leash[e.name] = l
                        if not l.bad or d < l.bad then l.bad = d end
                        break
                    end
                end
            end
            putBack[e.model] = now + 30
            pileJoin[e.model] = nil
            stats.putBack += 1
            local h = homePos[e.model]
            if h then pcall(function() e.root.CFrame = CFrame.new(h) end) end
        end
    end
end

-- Where skills are aimed: a body in the pile, not its middle. The ring leaves
-- the middle empty, and a line through empty air lands on whatever is behind
-- the pile instead -- the ground, or the sky over a floating camp.
local function aimPoint()
    -- A gun's one enemy (THE GUN) while it is being shot: its skills too.
    local g = (P :: any).gunFocus
    if g and g.Parent then return g.Position end
    for _, e in ipairs(pile) do
        if e.model.Parent and e.hum.Health > 0 then return e.root.Position end
    end
    return pileCentre
end

-- WHERE THE SILENT AIM POINTS: only while this script is firing (aimUntil) -
-- its own point (a vent) first, else the pile. nil = your mouse, untouched.
function P.aimTarget()
    if os.clock() >= aimUntil then return nil end
    local own = (P :: any).aimAt
    if own then return own end
    -- A gun reads the mouse on EVERY shot: its one enemy, whatever the
    -- skill aim switch says.
    local g = (P :: any).gunFocus
    if g and g.Parent then return g.Position end
    if CFG.AimSkills and pileCentre then return aimPoint() end
    return nil
end

-- =========================================================
-- WHERE YOU HANG
-- =========================================================
local wantPose = "safe"      -- "safe" (high) or "melee" (close beside)

local function poseTarget()
    if not pileCentre then return nil end
    -- A fight that places you itself (SEA EVENTS: round a Terrorshark, dodging).
    local own = pileCur and pileCur.pose and pileCur.pose() or nil
    if own then return own end
    -- Height is counted from the HIGHEST living enemy in the pile, not from
    -- the pile's centre: one the magnet does not own stands where it really
    -- is (up on the ledges at Port Town, say), and "60 over them" has to mean
    -- 60 over every one of them.
    local top = pileCentre.Y
    for _, e in ipairs(pile) do
        if e.model.Parent and e.hum.Health > 0 then top = math.max(top, e.root.Position.Y) end
    end
    local c = Vector3.new(pileCentre.X, top, pileCentre.Z)
    if not pileSide then
        local _, r = parts()
        local d = r and Vector3.new(r.Position.X - c.X, 0, r.Position.Z - c.Z) or Vector3.zero
        pileSide = (d.Magnitude > 0.5) and d.Unit or Vector3.new(1, 0, 0)
    end
    if CFG.HeightMode == "fixed" then
        return c + Vector3.new(0, CFG.HeightFixed or 12, 0) + pileSide * (CFG.SideFixed or 0)
    elseif wantPose == "melee" or P.forceClose then
        return c + Vector3.new(0, CFG.HeightMelee or 3, 0) + pileSide * (CFG.MeleeDistance or 5)
    end
    -- A fight's own height (SEA EVENTS: over a Terrorshark, out of its splash).
    local own = pileCur and pileCur.height and pileCur.height() or nil
    return c + Vector3.new(0, own or CFG.HeightSafe or 20, 0)
end

-- Put the lock where the pose says. Far away (back from an escape, a fresh
-- camp) is a flight, not a jump.
local function applyPose()
    local pos = poseTarget()
    if not pos then return end
    local _, r = parts()
    if r and (pos - r.Position).Magnitude > (CFG.InstantHop or 150) then
        local was = attacking
        attacking = false
        -- A boss that flies (BOSS_HOLD): the flight chases where it is now,
        -- not where it was at take-off.
        flyTo(pos, { face = pileCentre, chase = P.holdFight() and poseTarget or nil })
        attacking = was
        return
    end
    lockAt(pos, pileCentre)
end

-- FOLLOWED EVERY FRAME (the boss that flies, not ours to hold: holdOne).
-- The fight's loop puts you once a round, and a round with a cast in it is
-- most of a second - long enough for a flyer to be out of reach. Only the
-- short step: a gap over InstantHop is applyPose's chasing flight.
function P.poseFollow()
    if flying then return end
    local pos = poseTarget()
    local _, r = parts()
    if pos and r and (pos - r.Position).Magnitude <= (CFG.InstantHop or 150) then
        lockAt(pos, pileCentre)
    end
end

local function setPose(p)
    -- Never down to the close spot -- unless random mode found high does not
    -- hurt the one it is fighting in place (P.forceClose).
    if P.forceClose then p = "melee" elseif CFG.StayHigh then p = "safe" end
    if wantPose ~= p then
        wantPose = p
        applyPose()
        task.wait(0.06)
    end
end

-- =========================================================
