-- BODY: NOCLIP AND THE LOCK
-- =========================================================
-- Two per-frame jobs while the farm runs, and they are what make everything
-- else possible:
--   before physics : every part of the character stops colliding
--   after physics  : the body is written to the lock and its velocity zeroed
-- The Humanoid puts collisions back on some of its own parts every step and
-- gravity pulls every frame, so a single write is always undone; these run
-- every frame. With collisions off and nothing holding it, a body falls
-- through the map -- so the body is ALWAYS held: at the lock, or, if there is
-- no lock yet, wherever it is.
local lockCF      = nil
local flying      = false
local lastWritten = nil      -- where this script last put the body
local savedCollide = {}
local bodyChar, bodyList, bodyListAt = nil, {}, 0

local SUB_Y = -1000          -- below this = Submerged Island (the deep sea)

-- WATER IS ROCK, EVERY MODE (user, 2026-10-11, the Legendary Sword hunt at
-- Kingdom of Rose: "water should be solid on every mode when the script is
-- on - I will glide on the water, not penetrate it"). Noclip turns the
-- character's collisions off every frame, so the raised sea slab (WALK ON
-- WATER) cannot hold the body: a flight's straight line to a point under the
-- water - or a lock on one - went through the island and into the sea under
-- it (water damage, death). Only a sea fight had a floor (P.floorY). Now the
-- line is in the writes themselves: the body is never put lower than the
-- sea's top + 4 (the root over the feet) - the lock, every frame, a flight,
-- an instant hop. Only over the sea slab's own footprint, and not down in
-- the deep sea (Submerged Island has its own floor).
do
    local slab, slabAt = nil, -1e9
    -- The lowest the ROOT may be written at pos, or nil. The top as walk on
    -- water raises it (Size.Y 112 = the surface), read as the middle + 56 so
    -- it holds before the raise too.
    function P.waterLine(pos)
        if pos.Y < SUB_Y then return nil end
        local now = os.clock()
        if now - slabAt > 2 or not (slab and slab.Parent) then
            slabAt = now
            local map = workspace:FindFirstChild("Map")
            local p = map and map:FindFirstChild("WaterBase-Plane")
            slab = (p and p:IsA("BasePart")) and p or nil
        end
        if not slab then return nil end
        local ok, top = pcall(function()
            local lp = slab.CFrame:PointToObjectSpace(pos)
            local sz = slab.Size
            if math.abs(lp.X) > sz.X / 2 or math.abs(lp.Z) > sz.Z / 2 then return nil end
            return slab.Position.Y + math.max(sz.Y / 2, 56)
        end)
        if not ok or not top then return nil end
        return top + 4
    end
    -- The floor at pos: the water line, or a sea fight's own if higher.
    function P.floorAt(pos)
        local fy, wl = P.floorY, P.waterLine(pos)
        if wl and (not fy or wl > fy) then fy = wl end
        return fy
    end
end

local function charParts(char)
    local out = {}
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") then table.insert(out, d) end
    end
    return out
end

local function bodyStepped()
    if not P.running or P.handsOff then return end
    local char = player.Character
    if not char then return end
    if char ~= bodyChar or os.clock() - bodyListAt > 0.5 then
        bodyChar, bodyList, bodyListAt = char, charParts(char), os.clock()
    end
    for _, p in ipairs(bodyList) do
        if p.Parent then
            if savedCollide[p] == nil then savedCollide[p] = p.CanCollide end
            p.CanCollide = false
        end
    end
end

local function bodyHeartbeat()
    if not P.running or P.handsOff then return end
    local _, r, h = parts()
    if not r or not h then return end
    h.AutoRotate = false
    if not flying then
        -- SOMETHING ELSE MOVED THE BODY. A respawn, the submarine, the game's
        -- own teleport: the body is far from where this script last put it.
        -- Stay where the game put us instead of dragging the body back.
        -- P.keepLock (SEA EVENTS): a move under 500 studs is a knockback or a
        -- pull (a Terrorshark's) - not adopted, the body goes back; a respawn
        -- or a teleport is still followed.
        local moved = lastWritten and (r.Position - lastWritten).Magnitude or 0
        if moved > 50 and not (P.keepLock and moved < 500) then
            local rot = lockCF and (lockCF - lockCF.Position) or (r.CFrame - r.CFrame.Position)
            lockCF = CFrame.new(r.Position) * rot
        end
        if not lockCF then lockCF = r.CFrame end
        local fy = P.floorAt(lockCF.Position)
        if fy and lockCF.Position.Y < fy then lockCF = lockCF + Vector3.new(0, fy - lockCF.Position.Y, 0) end
        r.CFrame = lockCF
        lastWritten = lockCF.Position
    end
    r.AssemblyLinearVelocity  = Vector3.zero
    r.AssemblyAngularVelocity = Vector3.zero
end

local function restoreBody()
    for part, was in pairs(savedCollide) do
        if part.Parent then pcall(function() part.CanCollide = was end) end
    end
    table.clear(savedCollide)
    local _, _, h = parts()
    if h then pcall(function() h.AutoRotate = true end) end
end

-- NO CHAIRS (user, 2026-11-07: "anything that is totally automated, it should
-- not be able to sit"). A cafe chair catches a body that passes through it -
-- noclip stops collisions, not Touched - and its SeatWeld then holds the body:
-- on your screen the lock has you at the NPC, the chair has you where it
-- stands. No route round the chairs: getting up is the whole fix, every mode
-- gets it at once, and the cafe stays usable. Every frame a mode runs (never
-- idle, never PvP: P.start and P.pvpSet exclude each other), seated anywhere
-- but the wheel a sea hunt is at = out, the same frame.
-- NOT Humanoid state Seated off: the weld forms anyway (DevForum), and the
-- boats need the state. NOT Seat.Disabled: disabling an occupied seat can stop
-- the character sitting anywhere afterwards - the wheel included.
do
    local off = {}                      -- [seat] = times it caught you this run
    local toldSeat, toldAt = nil, -1e9

    -- The one way out of a seat: Space, as a player gets up, then the two
    -- writes the wheel has always used.
    function P.leaveSeat(h)
        local seat = h.SeatPart
        if not seat then return end
        pcall(function() h.Jump = true end)
        pcall(function() h.Sit = false end)
        for _, w in ipairs(seat:GetChildren()) do
            if w.Name == "SeatWeld" then pcall(function() w:Destroy() end) end
        end
    end

    function P.seatGuard()
        if not P.running then return end
        local _, _, h = parts()
        local seat = h and h.SeatPart
        if not seat then return end
        local S = P.sea
        if S and ((S.driving and seat == S.seat) or seat == S.boarding) then return end
        P.leaveSeat(h)
        -- The chair off on your client, so one you hover over cannot catch you
        -- every few seconds. Unproven alone: "caught 2" in the log = it does
        -- not stop the touch, and only the getting up above is doing the work.
        off[seat] = (off[seat] or 0) + 1
        pcall(function() seat.CanTouch = false end)
        local now = os.clock()
        if seat ~= toldSeat or now - toldAt > 5 then
            toldSeat, toldAt = seat, now
            local ok, where = pcall(function() return seat:GetFullName() end)
            print(string.format("[NexusStella] seat: got up from %s (caught %d)",
                ok and tostring(where) or tostring(seat.Name), off[seat]))
        end
    end

    -- One seat back, before the script itself sits in it (a boat's wheel).
    function P.seatOn(seat)
        if off[seat] then
            off[seat] = nil
            pcall(function() seat.CanTouch = true end)
        end
    end

    -- Stop: every chair works again - idle and PvP are yours.
    function P.seatsBack()
        for seat in pairs(off) do
            pcall(function() seat.CanTouch = true end)
        end
        table.clear(off)
    end
end

-- Hold at pos, turned (yaw only) to face lookAt if given.
local function lockAt(pos, lookAt)
    -- THE WATER AS ROCK (a sea fight 2026-10-09, every mode 2026-10-11).
    local fy = P.floorAt(pos)
    if fy and pos.Y < fy then pos = Vector3.new(pos.X, fy, pos.Z) end
    if lookAt then
        local flat = Vector3.new(lookAt.X, pos.Y, lookAt.Z)
        if (flat - pos).Magnitude > 0.5 then
            lockCF = CFrame.lookAt(pos, flat)
            return
        end
    end
    local rot = lockCF and (lockCF - lockCF.Position) or CFrame.identity
    lockCF = CFrame.new(pos) * rot
end

-- =========================================================
-- THE CAMERA, BORROWED FOR A CAST AND GIVEN BACK
-- =========================================================
local aimPixel = nil         -- a synthetic click's own point; nil = where the mouse is
local aimUntil = 0           -- the hidden aim is put in every frame until this time
local releaseCamera, aimCamera, aimSwapIn, hiddenAim
do
    local InputService = game:GetService("UserInputService")
    local camHeld  = false
    local camBack  = nil         -- which side of the pile the camera stands, fixed while borrowed
    function releaseCamera()
        camBack = nil
        if not camHeld then return end
        camHeld = false
        local cam = workspace.CurrentCamera
        if not cam then return end
        pcall(function()
            local _, _, hum = parts()
            if hum then cam.CameraSubject = hum end
            cam.CameraType = Enum.CameraType.Custom
        end)
    end
    P.releaseCamera = releaseCamera

    -- A skill fires down the line from the camera through the cursor. Instead of
    -- moving the cursor, the camera is turned so that line goes through the pile:
    -- the cursor can be anywhere, the pile is under it. Yaw and pitch only (no
    -- roll), solved exactly:
    --   d = the cursor's direction in the camera's own frame (it depends only on
    --       the cursor's pixel and the field of view, not on where the camera is)
    --   t = the direction from the camera to the pile
    --   find pitch th, yaw psi with  Ry(psi) * Rx(th) * d = t
    --   height first (yaw leaves it alone): d.Y cos th - d.Z sin th = t.Y
    --   then yaw turns the flat part of Rx(th)*d onto the flat part of t.
    local function rayAim(at, target, dl)
        local t = target - at
        if t.Magnitude < 0.01 or dl.Magnitude < 0.01 then return CFrame.new(at) end
        t, dl = t.Unit, dl.Unit
        local amp = math.sqrt(dl.Y * dl.Y + dl.Z * dl.Z)
        if amp < 1e-4 then return CFrame.lookAt(at, target) end
        local phi = math.atan2(dl.Z, dl.Y)
        local ac = math.acos(math.clamp(t.Y / amp, -1, 1))
        local function wrap(x) return (x + math.pi) % (2 * math.pi) - math.pi end
        local th1, th2 = wrap(ac - phi), wrap(-ac - phi)
        local th = (math.abs(th1) <= math.abs(th2)) and th1 or th2
        local z1 = dl.Y * math.sin(th) + dl.Z * math.cos(th)
        local psi = math.atan2(t.X, t.Z) - math.atan2(dl.X, z1)
        return CFrame.new(at) * CFrame.Angles(0, psi, 0) * CFrame.Angles(th, 0, 0)
    end

    -- Where the camera stands. Looking down at an angle e, the pile can only
    -- be put under the cursor without rolling the view if
    --   sin(e) <= sqrt(d.Y^2 + d.Z^2)
    -- -- a cursor near a side edge cannot be pointed steeply down. So the
    -- camera stands CamDistance from the pile, on `away`'s side, as high as
    -- CamPitch, and lower when the cursor is near a side edge: the solve is
    -- then always exact, wherever the cursor is.
    local function aimFrame(target, away, dl)
        local d = dl.Unit
        local amp = math.sqrt(d.Y * d.Y + d.Z * d.Z)
        local e = math.min(math.rad(CFG.CamPitch or 55), math.asin(math.min(amp, 1)) * 0.95)
        -- P.camDistance: a fight's own (SEA EVENTS: a beast is bigger than 30
        -- studs - a camera inside it casts its ray from inside, and misses it).
        local at = target + (away * math.cos(e) + Vector3.new(0, math.sin(e), 0)) * (P.camDistance or CFG.CamDistance or 30)
        return rayAim(at, target, d)
    end

    -- Turn the camera so the line through the cursor (or through aimPixel, for
    -- a synthetic click) lands on targetPos. Called every frame while the pile
    -- is being hit, and right before each cast. centre = the pile's middle.
    function aimCamera(targetPos, centre)
        local cam = workspace.CurrentCamera
        local _, r = parts()
        if not cam or not r then return end
        -- The camera stands on your side of the pile's MIDDLE (not of the body
        -- aimed at: that one sits on the ring, and when it dies the next one
        -- is on another side -- the view would jump). Straight above the
        -- middle: on the side it stood when it was borrowed -- never worked
        -- out from its CURRENT facing, which this turns every frame.
        local c = centre or targetPos
        local away = Vector3.new(r.Position.X - c.X, 0, r.Position.Z - c.Z)
        if away.Magnitude < 1 then
            if not camBack then
                local lv = cam.CFrame.LookVector
                local f = Vector3.new(-lv.X, 0, -lv.Z)
                camBack = (f.Magnitude > 0.1) and f.Unit or Vector3.new(0, 0, 1)
            end
            away = camBack
        end
        pcall(function()
            local px = aimPixel or InputService:GetMouseLocation()
            local ray = cam:ViewportPointToRay(px.X, px.Y)
            local dl = cam.CFrame:VectorToObjectSpace(ray.Direction)
            cam.CameraType = Enum.CameraType.Scriptable
            camHeld = true
            cam.CFrame = aimFrame(targetPos, away.Unit, dl)
        end)
    end

    -- THE HIDDEN AIM: your camera stays yours. One frame goes
    --   input (keys are read) -> camera update (render step "Camera") ->
    --   drawn -> physics -> Heartbeat -> the next frame's input
    -- Whatever the camera is between Heartbeat and the next camera update is
    -- never drawn -- yet a key sent then is read inside that window. So: just
    -- after the camera updates, your view is saved; at Heartbeat the aim goes
    -- in; just before the next camera update your view goes back. The camera
    -- script and your screen only ever see your own view; the key sees the aim.
    local savedCF, swapped = nil, false
    function aimSwapIn(targetPos, centre)
        local cam = workspace.CurrentCamera
        if not cam or not savedCF then return end
        local c = centre or targetPos
        local away = Vector3.new(savedCF.Position.X - c.X, 0, savedCF.Position.Z - c.Z)
        if away.Magnitude < 1 then away = Vector3.new(0, 0, 1) end
        pcall(function()
            local px = aimPixel or InputService:GetMouseLocation()
            local ray = cam:ViewportPointToRay(px.X, px.Y)
            local dl = cam.CFrame:VectorToObjectSpace(ray.Direction)
            cam.CFrame = aimFrame(targetPos, away.Unit, dl)
            swapped = true
        end)
    end

    -- Bound while the farm runs (on) and removed at stop (off).
    function hiddenAim(on)
        pcall(function() RunService:UnbindFromRenderStep("BFFAimOut") end)
        pcall(function() RunService:UnbindFromRenderStep("BFFAimSave") end)
        local cam = workspace.CurrentCamera
        if swapped and cam and savedCF then pcall(function() cam.CFrame = savedCF end) end
        swapped, savedCF = false, nil
        if not on then return end
        pcall(function()
            RunService:BindToRenderStep("BFFAimOut", Enum.RenderPriority.Camera.Value - 1, function()
                if not swapped then return end
                swapped = false
                local c = workspace.CurrentCamera
                if c and savedCF then c.CFrame = savedCF end
            end)
            RunService:BindToRenderStep("BFFAimSave", Enum.RenderPriority.Camera.Value + 1, function()
                local c = workspace.CurrentCamera
                if c and not swapped then savedCF = c.CFrame end
            end)
        end)
    end
end

-- =========================================================
-- TRAVEL
-- =========================================================
-- Short: one write. Long: a straight line at TravelSpeed, written every
-- frame, collisions off, so there is nothing in the way to go round. "Pulled
-- back" counts frames where the body was not where it was written -- that is
-- the server correcting you, and the sign the speed is too high.
local TIKI_SUB = Vector3.new(-16269, 23, 1371)        -- the Submarine Worker (SUB_Y: BODY)
P.lastFlight = "none yet"

local function flatFace(pos, dir)
    local flat = Vector3.new(dir.X, 0, dir.Z)
    if flat.Magnitude < 0.1 then
        local rot = lockCF and (lockCF - lockCF.Position) or CFrame.identity
        return CFrame.new(pos) * rot
    end
    return CFrame.lookAt(pos, pos + flat)
end

-- DOORS AND PADS, KNOWN BEFORE THEY ARE SEEN (user, 2026-11-13: "Floating
-- Turtle to the Haunted Castle it flies straight - it does not know the map";
-- "the Cursed Ship: it flies the far ocean, it should use the ship's door").
-- Two kinds of teleport in the game's own client (decompiled v4623):
--   pad   a Model tagged "BoatCastleTeleporter" (the Castle on the Sea <->
--         Tiki Outpost): stood in, the server asked "InitiateTeleport".
--   door  the older ones (PlayerScripts.AnimateEntrance): the Castle's
--         Mansion and Hydra portals, the Cursed Ship's door, Flamingo's room,
--         the Sky gate, the whirlpool. Touched, the client asks
--         CommF_("requestEntrance", <where the other side puts you>) and the
--         server ANSWERS with a Vector3 - the CLIENT then writes itself there.
--         (Until 2026-11-13 the answer was thrown away here and the script
--         waited to be moved: "the game did not move you", every time.)
-- Each link's two ends: at = where that end puts you (the spot the game
-- sends for the ride TO it - the coordinates the public hubs use), path =
-- its part under workspace.Map (stood in once it has streamed in), need =
-- what the game asks for it. A pad's out = where its ride ends.
P.ROUTE_SEEDS = {
    [1] = {
        { kind = "door", name = "the Sky gate",
            a = { at = Vector3.new(-4607.82275, 872.54248, -1667.55688), path = { "Sky", "Entrance" } },
            b = { at = Vector3.new(-7894.6176757813, 5547.1416015625, -380.29119873047), path = { "SkyArea2", "Exit" } } },
        { kind = "door", name = "the whirlpool",
            a = { at = Vector3.new(3864.6884765625, 6.7369503974915, -1926.2140197754), path = { "TeleportSpawn", "Entrance" } },
            b = { at = Vector3.new(61163.8515625, 11.6796875, 1819.7841796875), path = { "TeleportSpawn", "Exit" } } },
    },
    [2] = {
        { kind = "door", name = "the Cursed Ship's door", need = "level1000",
            a = { at = Vector3.new(-6508.5581054688, 89.034996032715, -132.83953857422), path = { "GhostShip", "Teleport" } },
            b = { at = Vector3.new(923.21252441406, 126.9760055542, 32852.83203125), path = { "GhostShipInterior", "Teleport" } } },
        { kind = "door", name = "Flamingo's door", need = "flamingo",
            a = { at = Vector3.new(-288.46, 306.13, 597.99), path = { "Dressrosa", "FlamingoEntrance" } },
            b = { at = Vector3.new(2284.912109375, 15.152034759521, 905.48291015625), path = { "Dressrosa", "FlamingoExit" } } },
    },
    [3] = {
        { kind = "door", name = "the Mansion portal", need = "indra",
            a = { at = Vector3.new(-5072.08984375, 314.5412902832, -3151.1098632812), path = { "Boat Castle", "MapTeleportA", "Hitbox" } },
            b = { at = Vector3.new(-12471.169921875, 374.94024658203, -7551.677734375), path = { "Turtle", "MapTeleportB", "Hitbox" } } },
        { kind = "door", name = "the Hydra portal", need = "indra",
            a = { at = Vector3.new(-5072.08984375, 314.5412902832, -3151.1098632812), path = { "Boat Castle", "MapTeleportB", "Hitbox" } },
            b = { at = Vector3.new(5661.5322265625, 1013.0907592773, -334.96499633789), path = { "Waterfall", "MapTeleportA", "Hitbox" } } },
        { kind = "pad", name = "MapTeleportC",
            a = { at = Vector3.new(-5097, 319, -3178), out = Vector3.new(-16813, 62, 305) },
            b = { at = Vector3.new(-16799, 84, 291), out = Vector3.new(-5085, 318, -3156) } },
    },
}

local flyTo       -- declared here: the submarine leg calls it recursively

-- Submerged Island is not on the sea, it is at the bottom of it, and the only
-- way in is the submarine at Tiki Outpost.
local function toSubmerged(myEpoch)
    say("to the submarine")
    flyTo(TIKI_SUB + Vector3.new(0, 3, 0))
    if stale(myEpoch) then return false end
    local rf = netRemote("RF", "SubmarineWorkerSpeak")
    if not rf then say("no submarine remote here") return false end
    say("taking the submarine down")
    pcall(function() rf:InvokeServer("TravelToSubmergedIsland") end)
    local t0 = os.clock()
    while os.clock() - t0 < 15 and not stale(myEpoch) do
        local _, r = parts()
        if r and r.Position.Y < SUB_Y then return true end
        task.wait(0.2)
    end
    return false
end

flyTo = function(goal, opts)
    opts = opts or {}
    local _, r = parts()
    if not r then return false end
    local myEpoch = epoch
    local arrive = opts.arrive or 3

    if goal.Y < SUB_Y and r.Position.Y > SUB_Y then
        if not toSubmerged(myEpoch) then return false end
        local _, r2 = parts()
        if not r2 then return false end
        r = r2
    end

    -- Water is rock (BODY): a goal under the water is reached ON it, and no
    -- frame of the way is written under it - a line from a body already in
    -- the water starts by coming up.
    local gy = P.waterLine(goal)
    if gy and goal.Y < gy then goal = Vector3.new(goal.X, gy, goal.Z) end

    local dist = (goal - r.Position).Magnitude
    -- A long way: the cheapest route first - the Home button, the pads and the
    -- doors of this sea (ROUTES).
    -- Every trip unless it says portal = false (the boat, the sea hunts,
    -- raids) or CFG.TravelRoutes is off; never inside a route's own legs
    -- (P.inRoute - the flight into a pad is part of the plan already).
    local route = opts.portal
    if route == nil then route = CFG.TravelRoutes ~= false end
    local PA: any = P
    if route and not PA.inRoute and dist > 1500 and goal.Y > SUB_Y and r.Position.Y > SUB_Y then
        local go = PA.routeGo
        local moved = false
        if go then
            PA.inRoute = true
            local ok, res = pcall(go, goal, myEpoch)
            PA.inRoute = false
            if ok then moved = res else print("[NexusStella] route: " .. tostring(res)) end
        end
        if moved then
            local _, r3 = parts()
            if not r3 then return false end
            r = r3
            dist = (goal - r.Position).Magnitude
        end
    end
    if dist <= arrive then
        lockAt(goal, opts.face)
        return true
    end
    if dist <= (CFG.InstantHop or 150) then
        stats.hops += 1
        local cf = flatFace(goal, goal - r.Position)
        r.CFrame = cf
        lastWritten = goal
        lockAt(goal, opts.face)
        return true
    end

    stats.flights += 1
    releaseCamera()          -- the view follows you on a flight
    flying = true
    local t0      = os.clock()
    local speed   = math.max(CFG.TravelSpeed or 330, 50)
    local budget  = dist / speed * 2 + 8
    local pulled  = 0
    local wrote   = r.Position
    local arrived = false
    while moveEnabled and not stale(myEpoch) do
        local dt = RunService.Heartbeat:Wait()
        local _, r2 = parts()
        if not r2 then break end
        local here = r2.Position
        if (here - wrote).Magnitude > 25 then pulled += 1 end
        -- opts.chase: a goal that moves (a boss that flies) - where it is now.
        if opts.chase then
            local okC, g = pcall(opts.chase)
            if okC and g then goal = g end
        end
        local d = goal - here
        local m = d.Magnitude
        if m <= arrive then arrived = true break end
        if os.clock() - t0 > budget then break end
        speed = math.max(CFG.TravelSpeed or 330, 50)
        local nextPos = here + d.Unit * math.min(m, speed * math.min(dt, 0.1))
        local ny = P.waterLine(nextPos)
        if ny and nextPos.Y < ny then nextPos = Vector3.new(nextPos.X, ny, nextPos.Z) end
        r2.CFrame = flatFace(nextPos, d)
        r2.AssemblyLinearVelocity = Vector3.zero
        wrote = nextPos
        lastWritten = nextPos
    end
    flying = false
    local _, rf = parts()
    local final = rf and rf.Position or goal
    lastWritten = final
    lockAt(arrived and goal or final, opts.face)
    stats.pulledBack += pulled
    P.lastFlight = string.format("%.0f studs in %.1fs%s%s", dist, os.clock() - t0,
        arrived and "" or "  (did not arrive)",
        pulled > 0 and string.format("  pulled back %dx - lower the speed", pulled) or "")

    -- Arrived before the island has: hold still until the enemies stream in.
    if arrived and opts.stream then
        local t1 = os.clock()
        while os.clock() - t1 < 3 and not stale(myEpoch) do
            local f = workspace:FindFirstChild("Enemies")
            local seen = false
            if f then
                for _, m in ipairs(f:GetChildren()) do
                    if string.find(m.Name, opts.stream, 1, true) then seen = true break end
                end
            end
            if seen then break end
            task.wait(0.1)
        end
    end
    return arrived
end
P.flyTo = function(pos) return flyTo(pos) end

-- =========================================================
-- ROUTES: THE HOME BUTTON AND THE PORTAL PADS (user, 2026-10-25)
-- =========================================================
-- "Find the shortest path - where the portals are, where they go, the Home
-- button." A long trip is a graph: START, GOAL, HOME (your Home Point) and
-- every portal pad - its entry (the Hitbox you stand in) and its exit (where
-- its partner puts you). Edges: fly (distance / CFG.TravelSpeed), a ride
-- (entry -> exit, ~2.5 s), the Home button (START -> HOME, ~6 s). The
-- cheapest path wins (P.routePlan, Dijkstra); a straight flight when nothing
-- saves 3 s. What the game does (decompiled client v4623):
--   HOME  the Home button = CommF_("TeleportToSpawn"). Your Home Point's name
--         is player.Data.SpawnPoint (the Set Home Point NPC - Pirates only),
--         its spawn a model in workspace._WorldOrigin.PlayerSpawns. Planned
--         only when that model is in THIS sea (another sea's Home would be a
--         server change). The NPC says "from any safe zone": a try that does
--         not move you from outside one is remembered, and Home is then
--         planned only from inside one.
--   PADS  Third Sea: Models tagged "BoatCastleTeleporter" - the Castle on
--         the Sea's three, one each at the Mansion, Hydra Island and Tiki
--         Outpost. The two ends of a pair share a Name; Hitbox = where you
--         stand, attribute Pivot = where you come out. Touched, the game's
--         client puts you at the partner's Pivot and asks the server (Net RF
--         BoatCastleTeleporters "InitiateTeleport", the pad); "GetInfo" says
--         isUnlocked (rip_indra / Tyrant of the Skies). Only standing in the
--   DOORS the older teleports of every sea (P.ROUTE_SEEDS): the Castle's
--         Mansion and Hydra portals, the Cursed Ship's door, the Sky gate...
--         Touched, the game's client asks CommF_("requestEntrance", <the
--         other side>) and writes ITSELF to the Vector3 the server answers.
--         Asked from where you stand first (CFG.TravelFar - no flight to
--         the door at all, if the server answers from there); else flown
--         into, touched, asked there.
-- EVERY verdict the game gave is dated, none is for ever (2026-11-13: one
-- "Home did nothing outside a safe zone" was kept for good - Home was never
-- planned again, Floating Turtle -> Haunted Castle flew straight): Home
-- outside a safe zone is tried again after 10 min, a far ask after 6 h, a
-- link that did not take you after 5 min.
-- A link far away is streamed out: every one is known from the start (the
-- seeds); where it really stands, where its ride really ended, your Home's
-- landing spot and the measured seconds are kept in workspace/bff_routes.json.

-- THE PLAN (pure). net = { home = { pos, secs } | nil, pads = { { id, name,
-- hit, out, secs, far, farSecs } } } - out = where its ride puts you; far =
-- a door the server lets you ask from where you stand (no flight to it).
-- -> the steps ({ kind = "home" } / { kind = "portal", pad = p, far = true |
-- nil }, in order), the plan's seconds, a straight flight's seconds. The
-- flight after the last step is the caller's.
function P.routePlan(from, goal, net, speed)
    speed = math.max(tonumber(speed) or 330, 50)
    local function fly(a, b) return (a - b).Magnitude / speed end
    local V = { { pos = from }, { pos = goal, goal = true } }
    if net.home then table.insert(V, { pos = net.home.pos, home = true }) end
    local fars = {}
    for _, p in ipairs(net.pads or {}) do
        if p.out then
            local exitV = { pos = p.out }
            table.insert(V, exitV)
            table.insert(V, { pos = p.hit, pad = p, exit = exitV })
            if p.far then table.insert(fars, { pad = p, exit = exitV }) end
        end
    end
    local index = {}
    for i, v in ipairs(V) do index[v] = i end
    local dist, prev, how, done = {}, {}, {}, {}
    for i in ipairs(V) do dist[i] = math.huge end
    dist[1] = 0
    while true do
        local u, best = nil, math.huge
        for i in ipairs(V) do
            if not done[i] and dist[i] < best then u, best = i, dist[i] end
        end
        if not u or u == 2 then break end
        done[u] = true
        local vu = V[u]
        local function relax(j, c, step)
            if not done[j] and dist[u] + c < dist[j] then
                dist[j], prev[j], how[j] = dist[u] + c, u, step
            end
        end
        -- Standing in a pad: its ride.
        if vu.pad then relax(index[vu.exit], vu.pad.secs or 2.5, { kind = "portal", pad = vu.pad }) end
        -- A far door: asked from wherever you are.
        for _, f in ipairs(fars) do
            relax(index[f.exit], f.pad.farSecs or 1.5, { kind = "portal", pad = f.pad, far = true })
        end
        for j, vj in ipairs(V) do
            if j ~= u then
                if vj.home then
                    if u == 1 then relax(j, net.home.secs or 6, { kind = "home" }) end
                elseif vj.pad or vj.goal then
                    relax(j, fly(vu.pos, vj.pos), nil)
                end
            end
        end
    end
    local steps, j = {}, 2
    while prev[j] do
        if how[j] then table.insert(steps, 1, how[j]) end
        j = prev[j]
    end
    return steps, dist[2], fly(from, goal)
end

do
    -- In a function of its own: the main chunk is at Luau's local limit.
    local function build()
        local HttpService = game:GetService("HttpService")
        local CS = game:GetService("CollectionService")
        local FILE = "NexusStella/routes.json"
        local HOME_OUT_SECS = 600     -- "Home did nothing outside a safe zone" is believed this long, then tried again
        local FAR_NO_SECS = 6 * 3600  -- "a door cannot be asked from afar" is believed this long (proven at a door)
        local R = {
            pads = {},          -- [id] = { name, kind, sea, hit, pivot, landed, ask, need, path }; .model while loaded
            homes = {},         -- ["<UserId>:<sea>:<Home Point>"] = where the Home button landed you
            homeSecs = 6, portalSecs = 2.5, farSecs = 1.5,
            homeOutside = nil,  -- Home from outside a safe zone worked once: true (said on the panel)
            homeOutNo = nil,    -- os.time() it last did NOT work from outside one (believed HOME_OUT_SECS)
            farYes = nil, farNo = nil,   -- os.time() a far ask last worked / was proven refused
            farBad = 0,         -- a far ask: not planned before this os.clock() (this server)
            farMiss = false,    -- a far ask failed in this server (a door ridden after it proves "no")
            bad = {},           -- [pad id] = os.clock() before which it is not planned
            homeBad = 0,        -- the Home button: not planned before this os.clock()
            locked = {},        -- [pad name] = true: not unlocked on this account (GetInfo)
            last = "no long trip yet",
        }
        P.route = R

        local function vec(t) return type(t) == "table" and Vector3.new(t[1] or 0, t[2] or 0, t[3] or 0) or nil end
        local function tab(v) return v and { math.floor(v.X + 0.5), math.floor(v.Y + 0.5), math.floor(v.Z + 0.5) } or nil end
        local function save()
            if not writefile then return end
            local pads, homes = {}, {}
            for id, p in pairs(R.pads) do
                pads[id] = { name = p.name, sea = p.sea, hit = tab(p.hit), pivot = tab(p.pivot), landed = tab(p.landed) }
            end
            for k, v in pairs(R.homes) do homes[k] = tab(v) end
            pcall(function()
                writefile(FILE, HttpService:JSONEncode({ v = 2, pads = pads, homes = homes,
                    homeSecs = R.homeSecs, portalSecs = R.portalSecs, farSecs = R.farSecs,
                    homeOutside = R.homeOutside == true or nil, homeOutNo = R.homeOutNo,
                    farYes = R.farYes, farNo = R.farNo }))
            end)
        end
        R.save = save
        pcall(function()
            local t = HttpService:JSONDecode(readfile(FILE))
            if type(t) ~= "table" then return end
            for id, p in pairs(type(t.pads) == "table" and t.pads or {}) do
                if type(p) == "table" and type(p.name) == "string" and vec(p.hit) then
                    local landed = vec(p.landed)
                    if landed and (landed - vec(p.hit)).Magnitude < 300 then landed = nil end   -- a ride to itself: not one
                    -- Before 2026-11-13 only the Third Sea's tagged pads were kept.
                    R.pads[id] = { name = p.name, kind = "pad", sea = tonumber(p.sea) or 3,
                        hit = vec(p.hit), pivot = vec(p.pivot), landed = landed }
                end
            end
            for k, v in pairs(type(t.homes) == "table" and t.homes or {}) do R.homes[k] = vec(v) end
            R.homeSecs = tonumber(t.homeSecs) or R.homeSecs
            R.portalSecs = tonumber(t.portalSecs) or R.portalSecs
            R.farSecs = tonumber(t.farSecs) or R.farSecs
            -- A kept "false" (the old file) was for ever: one bad try and Home
            -- was never planned outside a safe zone again. Only a dated one counts.
            if t.homeOutside == true then R.homeOutside = true end
            R.homeOutNo = tonumber(t.homeOutNo)
            R.farYes, R.farNo = tonumber(t.farYes), tonumber(t.farNo)
        end)

        -- THE SEEDS (P.ROUTE_SEEDS): every door and pad the game has, known
        -- before it streams in. One you have ridden or seen (the file) keeps
        -- what was measured; the seed gives its kind, what to ask, where its
        -- part is.
        local function seedEnd(sea, link, me, other)
            local found
            for _, p in pairs(R.pads) do
                if p.sea == sea and (p.name == link.name) and (p.hit - me.at).Magnitude < 150 then found = p end
            end
            if not found then
                found = { name = link.name, sea = sea, hit = me.at }
                R.pads[string.format("%s@%d,%d", link.name, math.floor(me.at.X), math.floor(me.at.Z))] = found
            end
            found.kind = link.kind
            found.need = link.need
            found.path = me.path
            if link.kind == "door" then
                found.ask = other.at
            elseif not found.landed then
                found.landed = me.out
            end
        end
        for sea, links in pairs(P.ROUTE_SEEDS or {}) do
            for _, link in ipairs(links) do
                seedEnd(sea, link, link.a, link.b)
                seedEnd(sea, link, link.b, link.a)
            end
        end

        -- A door's own part, once it has streamed in (workspace.Map.<path>).
        local function partAt(path)
            local at = workspace:FindFirstChild("Map")
            for _, n in ipairs(path or {}) do
                at = at and at:FindFirstChild(n)
            end
            if at and at:IsA("BasePart") then return at end
            return nil
        end

        -- Every pad loaded now, kept (a far one is streamed out); every door
        -- of this sea whose part is loaded: stood in where it really is.
        function R.scan()
            local sea = mySea()
            local changed, seen = false, {}
            local ok, list = pcall(function() return CS:GetTagged("BoatCastleTeleporter") end)
            for _, m in ipairs((ok and type(list) == "table") and list or {}) do
                local hb = m:IsA("Model") and m:FindFirstChild("Hitbox")
                if hb and hb:IsA("BasePart") then
                    local id, p
                    for id2, q in pairs(R.pads) do
                        if q.kind ~= "door" and q.name == m.Name and (q.sea or 3) == (sea or 3)
                            and (q.hit - hb.Position).Magnitude < 150 then
                            id, p = id2, q
                        end
                    end
                    if not p then
                        id = string.format("%s@%d,%d", m.Name, math.floor(hb.Position.X), math.floor(hb.Position.Z))
                        p = { name = m.Name, kind = "pad", sea = sea or 3, hit = hb.Position }
                        R.pads[id] = p
                        changed = true
                    end
                    if (p.hit - hb.Position).Magnitude > 1 then
                        p.hit = hb.Position
                        changed = true
                    end
                    p.model = m
                    seen[id] = true
                    local piv = m:GetAttribute("Pivot")
                    if typeof(piv) == "CFrame" and not (p.pivot and (p.pivot - piv.Position).Magnitude < 1) then
                        p.pivot = piv.Position
                        changed = true
                    end
                end
            end
            for id, p in pairs(R.pads) do
                if p.kind == "door" and p.sea == sea then
                    local okP, part = pcall(partAt, p.path)
                    part = okP and part or nil
                    p.model = part
                    if part then
                        seen[id] = true
                        if (p.hit - part.Position).Magnitude > 1 then
                            p.hit = part.Position
                            changed = true
                        end
                    end
                end
            end
            -- Not loaded now (streamed out, gone): kept, but not stood in.
            for id, p in pairs(R.pads) do
                if not seen[id] then p.model = nil end
            end
            if changed then save() end
        end

        -- Your Home Point: its name, and where the Home button puts you - only
        -- when its spawn is in this sea. -> pos, name (pos nil = no Home here).
        local function homeKey(name) return string.format("%s:%s:%s", tostring(player.UserId), tostring(mySea()), name) end
        function R.homeAt()
            local okN, name = pcall(function() return player.Data.SpawnPoint.Value end)
            if not (okN and type(name) == "string" and name ~= "") then return nil, nil end
            local pos
            pcall(function()
                local ps = workspace._WorldOrigin.PlayerSpawns
                for _, team in ipairs({ "Pirates", "Marines" }) do
                    local f = ps:FindFirstChild(team)
                    local m = f and f:FindFirstChild(name)
                    if m then
                        pos = m:GetPivot().Position
                        break
                    end
                end
            end)
            if not pos then return nil, name end          -- another sea's: never planned
            return R.homes[homeKey(name)] or pos, name
        end

        -- WHAT THE GAME ASKS FOR A DOOR (AnimateEntrance: GetUnlockables ->
        -- its table, your level): read every 5 min. -> true, false, or nil =
        -- not readable (tried anyway - the server judges).
        local unlocks = { at = -1e9, t = nil }
        function R.needOk(need)
            if not need then return true end
            if need == "level1000" then
                local lvl = playerLevel()
                if lvl and lvl > 0 then return lvl >= 1000 end
                return nil
            end
            if os.clock() - unlocks.at > 300 then
                unlocks.at = os.clock()
                local cf = commF()
                local ok, t = pcall(function() return cf and cf:InvokeServer("GetUnlockables") end)
                unlocks.t = (ok and type(t) == "table") and t or nil
            end
            local t = unlocks.t
            if not t then return nil end
            if need == "indra" then return t.DefeatedIndraTrueForm == true end
            if need == "flamingo" then return t.FlamingoAccess == true end
            return nil
        end

        -- A FAR ASK (CFG.TravelFar): the door's question from where you stand.
        -- Off, refused in this server (10 min), or proven refused at a door
        -- (6 h) = not planned.
        function R.farOn()
            if CFG.TravelFar == false then return false end
            if os.clock() < R.farBad then return false end
            if R.farNo and os.time() - R.farNo < FAR_NO_SECS then return false end
            return true
        end

        -- Why Home is not in the graph (nil = it is).
        function R.homeWhy(inSafe)
            if CFG.TravelHome == false then return "Home button off" end
            local hp, name = R.homeAt()
            if not name then return "no Home Point set" end
            if not hp then return "Home Point in another sea" end
            if os.clock() < R.homeBad then return "Home did nothing a moment ago" end
            if not inSafe and R.homeOutNo and os.time() - R.homeOutNo < HOME_OUT_SECS then
                return string.format("Home did nothing outside a safe zone %d min ago (tried again after %d)",
                    math.floor((os.time() - R.homeOutNo) / 60), HOME_OUT_SECS / 60)
            end
            return nil
        end

        -- The graph's edges as they stand, this sea's only: links not refused,
        -- not locked, whose ride's end is known (where it ended last time; a
        -- door: where it is asked to; a pad: its partner's Pivot, else the
        -- partner's own spot); the Home button when your Home is in this sea
        -- and allowed from here.
        function R.net(inSafe)
            local now = os.clock()
            local sea = mySea()
            local far = R.farOn()
            local net = { pads = {} }
            for id, p in pairs(R.pads) do
                if (p.sea or 3) == sea and not (R.bad[id] and now < R.bad[id]) and not R.locked[p.name]
                    and R.needOk(p.need) ~= false then
                    local out = p.landed
                    if not out and p.kind == "door" then out = p.ask end
                    if not out then
                        for id2, q in pairs(R.pads) do
                            if id2 ~= id and q.name == p.name and (q.sea or 3) == sea then out = q.pivot or q.hit end
                        end
                    end
                    if out then
                        table.insert(net.pads, { id = id, name = p.name, kind = p.kind, hit = p.hit, out = out,
                            secs = R.portalSecs, far = (p.kind == "door" and far) or nil, farSecs = R.farSecs })
                    end
                end
            end
            if not R.homeWhy(inSafe) then
                net.home = { pos = (R.homeAt()), secs = R.homeSecs }
            end
            return net
        end

        -- THE HOME BUTTON. -> true = you are at your Home. What the server
        -- answers is said (the next log tells why a Home did nothing).
        function R.goHome(myEpoch)
            local hp, name = R.homeAt()
            local _, r = parts()
            local cf = commF()
            if not (hp and name and r and cf) then return false end
            if (r.Position - hp).Magnitude < 300 then return true end
            local from, t0 = r.Position, os.clock()
            local inSafe = player:GetAttribute("InSafeZone") == true
            say("the Home button - to " .. name)
            local answered, ans = false, nil
            task.spawn(function()
                local ok, res = pcall(function() return cf:InvokeServer("TeleportToSpawn") end)
                if ok then ans = res else ans = "error: " .. tostring(res) end
                answered = true
            end)
            local limit = math.max(8, R.homeSecs + 3.5)
            while os.clock() - t0 < limit and not stale(myEpoch) do
                task.wait(0.2)
                local _, r2 = parts()
                if r2 and ((r2.Position - hp).Magnitude < 400 or (r2.Position - from).Magnitude > 1500) then
                    R.homeSecs = R.homeSecs * 0.7 + (os.clock() - t0) * 0.3
                    R.homes[homeKey(name)] = r2.Position
                    if not inSafe then R.homeOutside, R.homeOutNo = true, nil end
                    save()
                    print(string.format("[NexusStella] route: Home - at %s in %.1f s%s", name, os.clock() - t0,
                        inSafe and "" or " (from outside a safe zone)"))
                    return true
                end
            end
            if stale(myEpoch) then return false end
            R.homeBad = os.clock() + 120
            if not inSafe then
                R.homeOutNo = os.time()
                save()
            end
            print(string.format("[NexusStella] route: the Home button did not move you%s - the server answered %s",
                inSafe and "" or string.format(" (outside a safe zone - tried again in %d min)", HOME_OUT_SECS / 60),
                answered and (typeof(ans) .. " " .. tostring(ans)) or "nothing yet"))
            return false
        end

        -- Out of a ride: still where it put you 0.6 s later (a server that
        -- pulls you back = refused). -> where you are, or nil.
        local function held(at)
            if not at then return nil end
            task.wait(0.6)
            local _, r3 = parts()
            if r3 and (r3.Position - at).Magnitude < 200 then return r3.Position end
            return nil
        end

        -- A DOOR'S QUESTION (AnimateEntrance.requestEntrance): the server is
        -- asked for the other side; a Vector3 back = go there - the game's
        -- client writes it, so it is written here. -> where you are now (moved
        -- and held), or nil; and what the server said, in words.
        local function askDoor(L, myEpoch)
            local cf = commF()
            local _, r = parts()
            if not (cf and r and L.ask) then return nil, "no remote" end
            local from = r.Position
            local answered, ans = false, nil
            task.spawn(function()
                local ok, res = pcall(function() return cf:InvokeServer("requestEntrance", L.ask) end)
                if ok then ans = res else ans = "error: " .. tostring(res) end
                answered = true
            end)
            local t0 = os.clock()
            while not answered and os.clock() - t0 < 4 and not stale(myEpoch) do task.wait(0.1) end
            if stale(myEpoch) then return nil, "stopped" end
            local words = answered and (typeof(ans) .. " " .. tostring(ans)) or "nothing in 4 s"
            local _, r2 = parts()
            if not r2 then return nil, words end
            if typeof(ans) == "Vector3" then
                pcall(function() r2.CFrame = CFrame.new(ans) end)
                lockAt(ans)
            end
            task.wait(0.2)
            local _, r3 = parts()
            local moved = r3 and (r3.Position - from).Magnitude > 300 and r3.Position or nil
            return held(moved), words
        end

        -- THROUGH A LINK. far = the door asked from where you stand (the plan
        -- says so); else flown into it and touched there - the game's own
        -- handler takes it; nothing after 2.5 s = what that handler does, done
        -- here (a pad: out at the partner's Pivot, InitiateTeleport; a door:
        -- its question, the answer written). Kept only if you are still there
        -- 0.6 s later.
        function R.ride(p, myEpoch, far)
            local L = R.pads[p.id]
            if not L then return false end
            local t0 = os.clock()
            if far then
                local _, r0 = parts()
                local off = r0 and (r0.Position - L.hit).Magnitude or 0
                local at, words = askDoor(L, myEpoch)
                if at then
                    L.landed = at
                    R.farSecs = R.farSecs * 0.7 + (os.clock() - t0) * 0.3
                    R.farYes, R.farNo = os.time(), nil
                    save()
                    print(string.format("[NexusStella] route: %s asked from %.0f studs off - through in %.1f s (the server: %s)",
                        L.name, off, os.clock() - t0, words))
                    return true
                end
                if stale(myEpoch) then return false end
                R.farBad, R.farMiss = os.clock() + 600, true
                print(string.format("[NexusStella] route: %s asked from %.0f studs off - not taken (the server: %s) - to the door itself",
                    L.name, off, words))
                return false
            end
            flyTo(L.hit + Vector3.new(0, 2, 0))
            if stale(myEpoch) then return false end
            R.scan()
            local live = L.model
            if live and not live.Parent then live = nil end
            local hb = live
            if L.kind ~= "door" then
                hb = live and live:FindFirstChild("Hitbox")
                if not hb then
                    R.bad[p.id] = os.clock() + 600
                    return false
                end
                local rf0 = netRemote("RF", "BoatCastleTeleporters")
                if rf0 and R.locked[L.name] == nil then
                    local ok, info = pcall(function() return rf0:InvokeServer("GetInfo", L.name) end)
                    if ok and type(info) == "table" and info.isUnlocked == false then R.locked[L.name] = true end
                end
                if R.locked[L.name] then
                    print("[NexusStella] route: the " .. L.name .. " pad is not unlocked on this account")
                    return false
                end
            end
            local _, r = parts()
            if not r then return false end
            -- Away = from the link itself: a flight that fell short of it, then
            -- the lock's jump onto it, is not a ride (bff_routes.json had the
            -- Castle's pad "landing" on itself).
            local from = hb and hb.Position or L.hit
            local function away()
                local _, r2 = parts()
                return r2 and (r2.Position - from).Magnitude > 300 and r2.Position or nil
            end
            -- A door seen for the first time stands a little off its seed: into it.
            if hb and (r.Position - hb.Position).Magnitude > 6 then
                flyTo(hb.Position + Vector3.new(0, 2, 0))
                if stale(myEpoch) then return false end
            end
            lockAt(from)
            if firetouchinterest and hb then
                pcall(firetouchinterest, r, hb, 0)
                pcall(firetouchinterest, r, hb, 1)
            end
            t0 = os.clock()
            -- (no part found to touch = nothing to wait for: asked at once)
            while hb and os.clock() - t0 < 2.5 and not stale(myEpoch) and not away() do task.wait(0.1) end
            local at, words = nil, "its touch"
            if away() then
                at = held(away())
            elseif not stale(myEpoch) then
                if L.kind == "door" then
                    at, words = askDoor(L, myEpoch)
                else
                    local rf = netRemote("RF", "BoatCastleTeleporters")
                    if rf then
                        local out = p.out
                        pcall(function()
                            for id2, q in pairs(R.pads) do
                                local piv = id2 ~= p.id and q.name == L.name and q.model and q.model:GetAttribute("Pivot")
                                if typeof(piv) == "CFrame" then out = piv.Position end
                            end
                        end)
                        pcall(function()
                            r.CFrame = CFrame.new(out)
                            if rf:InvokeServer("InitiateTeleport", live) then r.CFrame = CFrame.new(out) end
                        end)
                        task.wait(0.5)
                        words = "InitiateTeleport"
                        at = held(away())
                    end
                end
            end
            if at then
                L.landed = at
                R.portalSecs = R.portalSecs * 0.7 + (os.clock() - t0) * 0.3
                -- A door that works AT the door after a far ask failed here:
                -- the far ask is refused, not the door (kept 6 h).
                if L.kind == "door" and R.farMiss then R.farNo, R.farMiss = os.time(), false end
                save()
                print(string.format("[NexusStella] route: through %s in %.1f s (%s)", L.name, os.clock() - t0, words))
                return true
            end
            if stale(myEpoch) then return false end
            R.bad[p.id] = os.clock() + 300
            print(string.format("[NexusStella] route: %s did not take you (%s%s) - left 5 min", L.name, words,
                (L.kind == "door" and not hb) and ", its part not found here" or ""))
            return false
        end

        local function stepWords(steps, secs, direct)
            local w = {}
            for _, s in ipairs(steps) do
                if s.kind == "home" then
                    table.insert(w, "Home")
                else
                    local isle = P.isleOf and P.isleOf(s.pad.out)
                    table.insert(w, s.pad.name .. ((s.pad.kind == "door") and "" or " pad")
                        .. (s.far and " (asked from here)" or "") .. (isle and (" to " .. isle) or ""))
                end
            end
            return string.format("%s, then fly  ·  ~%.0f s, straight %.0f s", table.concat(w, " -> "), secs, direct)
        end

        -- A LONG TRIP (every flyTo over 1500 unless portal = false): the
        -- cheapest route's teleports, in order - a step that fails is left out
        -- and the route planned again; a plan done is planned again from where
        -- it put you (the Castle's other links stream in there). Four plans at
        -- most. A straight flight says why (the next log tells what was
        -- missing). -> true = a teleport moved you (the flight goes on from
        -- there).
        function R.go(goal, myEpoch)
            local any = false
            for _ = 1, 4 do
                R.scan()
                local _, r = parts()
                if not r or stale(myEpoch) then return any end
                local inSafe = player:GetAttribute("InSafeZone") == true
                local net = R.net(inSafe)
                local steps, secs, direct = P.routePlan(r.Position, goal, net, CFG.TravelSpeed)
                if #steps == 0 or secs > direct - 3 then
                    if not any then
                        R.last = string.format("straight flight, %.0f s  (%d links known here%s)", direct, #net.pads,
                            net.home and ", Home in the plan" or (", " .. tostring(R.homeWhy(inSafe))))
                        print("[NexusStella] route: " .. R.last)
                    end
                    return any
                end
                R.last = stepWords(steps, secs, direct)
                say("route: " .. R.last)
                print("[NexusStella] route: " .. R.last)
                for _, s in ipairs(steps) do
                    if stale(myEpoch) then return any end
                    local ok
                    if s.kind == "home" then ok = R.goHome(myEpoch) else ok = R.ride(s.pad, myEpoch, s.far) end
                    if not ok then break end
                    any = true
                end
            end
            return any
        end
        P.routeGo = R.go

        -- The panel's line.
        function R.words()
            local n, known, sea = 0, 0, mySea()
            for _, p in pairs(R.pads) do
                if (p.sea or 3) == sea then
                    n += 1
                    if p.landed then known += 1 end
                end
            end
            local hp, name = R.homeAt()
            local inSafe = player:GetAttribute("InSafeZone") == true
            local why = name and hp and R.homeWhy(inSafe) or nil
            return string.format("route     %s\nhome      %s%s  ·  links here %d, %d ridden  ·  far ask %s",
                tostring(R.last),
                name and (name .. (hp and "" or " (another sea - not used here)")) or "no Home Point set",
                why and ("  ·  " .. why) or "", n, known,
                (CFG.TravelFar == false) and "off" or (R.farOn() and (R.farYes and "works" or "not tried yet") or "refused"))
        end
    end
    build()
end

-- =========================================================
