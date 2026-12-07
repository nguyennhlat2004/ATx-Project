-- SEA HUNT
-- =========================================================
-- THE PREHISTORIC HUNT (Third Sea; HuntKind "prehistoric"). The island
-- spawns only round a boat in Sea Danger 6 (the wiki, 2026-09). So: a boat
-- bought at Tiki Outpost's BACK dealer -- CommF_("BuyBoat", "Beast Hunter")
-- answers 1 there (the user's probe, 2026-10-04) -- you put in its
-- VehicleSeat, and the boat moved west every frame at SeaSpeed: its pivot
-- written, its collisions off, the body lock let go (the seat holds you).
-- Sea events are driven through, not fought. Distance is counted from that
-- dealer, in the compass's meters (SeaStudsPerM). The island up (its
-- _WorldOrigin.Locations marker, or workspace.Map.PrehistoricIsland) = the
-- boat is left and you go onto the island: it despawns with nobody on it.
-- Nothing by SeaSearchTo = the next server.
--
-- THE MIRAGE HUNTS (HuntKind "mirage" / "dealer" / "mchest" / "gear"; user,
-- 2026-10-07: each its own hunt). The same boat and search until a Mirage is
-- up (Map.MysticIsland / Locations "Mirage Island"); one up already = no
-- boat. Then ONLY the hunt's job, and when it is done the character is
-- handed back to you (P.handsOff: no lock, no noclip, no keys), the farm
-- stops, you are left on the Mirage:
--   mirage   onto it
--   dealer   the Advanced Fruit Dealer, found wherever the client holds him
--            (workspace.NPCs, ReplicatedStorage.NPCs, the nil instances, the
--            island) - he stands at a random spot on it (the wiki) - else the
--            island searched until he streams in; you stand in front of his
--            face, his shop opened
--   mchest   every chest, nearest first
--   gear     MirageNeed judges the Mirage (it lives 15 min, the gear needs
--            night - off the server news' sky); your turn at the moon (climb,
--            face it, T). The Blue Gear -- the island's MeshPart 10153114969
--            (every hub 2024-26), hidden until the moon resonates -- is run
--            over the moment it shows ("run over it", the wiki). Not worth it:
--            sailed past.
--
-- THE VOLCANO EVENT (CFG.Volcano, its own switch, any mode). The public
-- hubs (2026-03 .. 2026-09) and the wiki agree on the island's insides:
--   Core.ActivationPrompt         the relic's ProximityPrompt: starts it
--   island attribute IsMinigameActive   the event is on
--   Core.VolcanoRocks             one Model per vent; LIVE when its VFXLayer
--                                 Specs / At0.Glow, an At1Beam, or its
--                                 volcanorock's red (185,53,56) says so
--   "Lava Golem"                  workspace.Enemies; one per vent closed, and
--                                 only their M1s hurt the relic
--   workspace.DinoBone, Core.SpawnedDragonEggs   the win's loot
-- THE RELIC FIRST (user's first run, 2026-10-04: lost on the relic's
-- health while vents were being closed and the golems stood on the relic).
--   GOLEMS   every one is held up in the air - GolemCage off the relic, away
--            from the volcano, GolemLift up - by its own frame holder, the
--            whole event, never put back. Held = cannot touch the relic.
--            One NOT held (just landed, or not ours to move) is the threat:
--            it goes first, fought where it stands. Held ones are killed
--            whenever no vent is open (the Attack page's weapons).
--   VENTS    closed by moves that break things (the wiki: destructible
--            physics; M1 only of Skull Guitar / Bazooka / Cannon / Gravity),
--            fired AT the vent through the silent aim - your mouse is not
--            read. Which key closes vents is LEARNED: one that closed one is
--            fired first, one that never did after 4 tries goes last.
--   METERS   the relic's health and the pressure, read where they can be
--            (a Humanoid or attributes on the relic / island, values, the
--            relic's own billboard, the screen's text) - the event's first
--            seconds write every candidate to workspace/bff_volcano_probe.txt.
--            Pressure over PressureMax with the relic over RelicMin = vents
--            before even a free golem.
-- Lava parts are taken off your client (the hubs do), the vents' own excepted.
-- Only P.sea leaves the block (the main chunk is at Luau's register limit).
do
    local function build()
        -- Typed open: its fields come as the hunt runs.
        local S: { [string]: any } = {
            driving = false, note = "off", boatNote = "no boat yet",
            meters = nil, danger = nil, hp = nil, maxHp = nil, ev = nil,
            tally = { found = 0, events = 0, vents = 0, golems = 0, bones = 0, eggs = 0, buys = 0,
                mirages = 0, gears = 0, chests = 0, dealers = 0 },
            mirage = nil,            -- the Mirage being handled: { seenAt, fits, why, landed, got, note }
        }
        P.sea = S
        local TIKI_DEALER = Vector3.new(-16928.9, 7.8, 434.6)   -- the back boat dealer (probe)
        local GOLEMS      = { ["Lava Golem"] = true }
        local VENT_KEYS   = { "Z", "X", "C", "V" }
        local TYPE_RANK   = { ["Blox Fruit"] = 1, Melee = 2, Sword = 3, Gun = 4 }
        -- Vents: shooting moves first (user: "a powerful shooting attack ...
        -- gun is better"); what really closes them is learned on top.
        local VENT_RANK   = { Gun = 1, ["Blox Fruit"] = 2, Sword = 3, Melee = 4 }
        local UP          = Vector3.new(0, 1, 0)

        -- ---------- the arithmetic (pure: tools/sea_test.py) ----------
        local function flat(v) return Vector3.new(v.X, 0, v.Z) end

        -- Meters from the Tiki dealer, the compass's unit.
        local function metersFrom(pos, studsPerM)
            return flat(pos - TIKI_DEALER).Magnitude / math.max(tonumber(studsPerM) or 10, 1)
        end

        -- West, turned `deg` degrees (positive = toward +Z).
        local function headingFor(deg)
            local a = math.rad(deg or 0)
            return Vector3.new(-math.cos(a), 0, math.sin(a))
        end

        -- The yaw a direction faces (CFrame.Angles(0, yaw, 0).LookVector = d),
        -- and the turn toward `want`, at most maxStep, the short way round.
        local function yawOf(d) return math.atan2(-d.X, -d.Z) end
        local function turnStep(cur, want, maxStep)
            local d = (want - cur + math.pi) % (2 * math.pi) - math.pi
            return math.clamp(d, -maxStep, maxStep)
        end

        -- AUTO STEERING, pure (tools/sea_test.py): the next heading (degrees
        -- off west) and how long until the turn after it. rnd() in [0,1).
        -- A third each: left, right, straight on; a turn of turnMax/2 ..
        -- turnMax; kept within +-limit (a turn past it goes the other way).
        local function nextHeading(cur, rnd, every, turnMax, limit)
            local pick = rnd()
            local amount = turnMax * (0.5 + 0.5 * rnd())
            local new = cur
            if pick < 1 / 3 then
                new = cur + amount
            elseif pick < 2 / 3 then
                new = cur - amount
            end
            if new > limit then new = cur - amount end
            if new < -limit then new = cur + amount end
            new = math.clamp(new, -limit, limit)
            return new, every * (1 + rnd())
        end

        -- THE WAY ROUND THE VOLCANO, pure (tools/sea_test.py): waypoints from
        -- `from` to `to` that never cross the disc of `radius` round `centre`
        -- (the crater's lava). The line keeps out of it: straight. Else round
        -- it at 1.25x the radius, the short way, a waypoint every 45 deg, at
        -- the higher of the two heights, then in to `to` along its own bearing
        -- (from outside, on its side - never over the middle). A short hop
        -- (under 30 studs) is straight.
        local function arcPath(from, to, centre, radius)
            if (to - from).Magnitude < 30 then return { to } end
            local a, b = flat(from - centre), flat(to - centre)
            local seg = flat(to - from)
            local t = 0
            if seg.Magnitude > 0.01 then
                t = math.clamp(-a:Dot(seg) / seg:Dot(seg), 0, 1)
            end
            if (a + seg * t).Magnitude >= radius then return { to } end
            local r = radius * 1.25
            local angA = math.atan2(a.Z, a.X)
            local angB = math.atan2(b.Z, b.X)
            if a.Magnitude < 1 then angA = angB end
            local d = (angB - angA + math.pi) % (2 * math.pi) - math.pi
            local steps = math.max(1, math.ceil(math.abs(d) / math.rad(45)))
            local y = math.max(from.Y, to.Y)
            local out = {}
            for i = 0, steps do
                local ang = angA + d * i / steps
                table.insert(out, Vector3.new(centre.X + math.cos(ang) * r, y, centre.Z + math.sin(ang) * r))
            end
            table.insert(out, to)
            return out
        end

        -- The island's edge on your side (only the far marker known): 1.6x
        -- the keep-out from its middle, toward you, 30 up.
        local function edgeOf(mk, from, radius)
            local dir = flat(from - mk)
            if dir.Magnitude < 1 then dir = Vector3.new(1, 0, 0) end
            return mk + dir.Unit * radius * 1.6 + UP * 30
        end

        -- THE SEARCH'S LEGS, pure (tools/sea_test.py). st = the drive (leg,
        -- odo0, base). Out to `to` m from Tiki ("out"); there: turn `back`
        -- degrees left ("turn" once, base += back) and sail `leg2` m more by
        -- the odometer ("back"); done = "hop". leg2 0 = "hop" at `to`.
        local function searchLeg(st, meters, odoM, to, back, leg2)
            if st.leg ~= 2 then
                if meters >= to then
                    if (leg2 or 0) <= 0 then return "hop" end
                    st.leg, st.odo0, st.base = 2, odoM, (st.base or 0) + back
                    return "turn"
                end
                return "out"
            end
            if odoM - (st.odo0 or odoM) >= leg2 then return "hop" end
            return "back"
        end

        -- Where the golems are held: `dist` off the relic, on the far side from
        -- the volcano (the beach side).
        local function cageSpot(relic, volcano, dist)
            local away = flat(relic - volcano)
            if away.Magnitude < 1 then away = Vector3.new(0, 0, 1) end
            return relic + away.Unit * dist
        end

        -- Where to stand for a vent: out from the volcano's middle, and up.
        local function standFor(vent, volcano, dist)
            local out = flat(vent - volcano)
            if out.Magnitude < 1 then out = Vector3.new(1, 0, 0) end
            return vent + out.Unit * dist + UP * 8
        end

        -- What the event needs now.
        local function phase(active, promptOn, lootLeft)
            if active then return "defend" end
            if lootLeft then return "loot" end
            if promptOn then return "start" end
            return "idle"
        end

        -- While it is on. o = { vent, free (a golem NOT held: it can reach the
        -- relic), held, relic %, pressure %, relicMin, pressureMax }.
        --   a free golem first - unless the pressure is over its limit while
        --   the relic is still healthy (or unread): then the vent
        --   a vent next; held golems when nothing else
        local function defendPick(o)
            local pressing = o.vent and o.pressure ~= nil and o.pressure >= (o.pressureMax or 70)
                and (o.relic == nil or o.relic >= (o.relicMin or 90))
            if o.free and not pressing then return "golem" end
            if o.vent then return "vent" end
            if o.free or o.held then return "golem" end
            return "wait"
        end

        -- A meter's percent from a value (0-1 = a fraction, 0-100 = percent,
        -- or out of `max`), or from text ("73%", "1460/2000").
        local function pctFrom(v, max)
            v = tonumber(v)
            if not v then return nil end
            local m = tonumber(max)
            if m and m > 0 then return v / m * 100 end
            if v >= 0 and v <= 1 then return v * 100 end
            if v >= 0 and v <= 100 then return v end
            return nil
        end
        local function pctText(t)
            if type(t) ~= "string" then return nil end
            local a, b = string.match(t, "([%d%.]+)%s*/%s*([%d%.]+)")
            local na, nb = tonumber(a), tonumber(b)
            if na and nb and nb > 0 then return na / nb * 100 end
            local p = string.match(t, "([%d%.]+)%s*%%")
            return p and tonumber(p) or nil
        end

        local function enabled(x)
            if not x then return false end
            local ok, v = pcall(function() return x.Enabled end)
            return ok and v == true
        end

        -- A vent is live: any of the four signs the public hubs read.
        local function ventLive(c)
            local vfx = c:FindFirstChild("VFXLayer")
            if vfx then
                if enabled(vfx:FindFirstChild("Specs")) then return true end
                local at0 = vfx:FindFirstChild("At0")
                if at0 and enabled(at0:FindFirstChild("Glow")) then return true end
            end
            if enabled(c:FindFirstChild("At1Beam", true)) then return true end
            local rock = c:FindFirstChild("volcanorock", true)
            if rock and rock:IsA("BasePart") then
                local col = rock.Color
                if math.abs(col.R * 255 - 185) < 1.5 and math.abs(col.G * 255 - 53) < 1.5
                    and math.abs(col.B * 255 - 56.5) < 1.5 then
                    return true
                end
            end
            return false
        end

        local function posOf(inst)
            if not inst then return nil end
            if inst:IsA("BasePart") then return inst.Position end
            local ok, cf = pcall(function() return inst:GetPivot() end)
            return ok and cf and cf.Position or nil
        end

        -- ---------- what the game shows ----------
        local function island()
            local map = workspace:FindFirstChild("Map")
            return (map and map:FindFirstChild("PrehistoricIsland")) or workspace:FindFirstChild("PrehistoricIsland")
        end
        local function marker()
            local wo = workspace:FindFirstChild("_WorldOrigin")
            local loc = wo and wo:FindFirstChild("Locations")
            return posOf(loc and loc:FindFirstChild("Prehistoric Island"))
        end
        local function core(isle) return isle and isle:FindFirstChild("Core") end
        local function mirageIsle()
            local map = workspace:FindFirstChild("Map")
            return (map and map:FindFirstChild("MysticIsland")) or workspace:FindFirstChild("MysticIsland")
        end
        local function mirageMarker()
            local wo = workspace:FindFirstChild("_WorldOrigin")
            local loc = wo and wo:FindFirstChild("Locations")
            return posOf(loc and loc:FindFirstChild("Mirage Island"))
        end

        -- THE BLUE GEAR: the island's MeshPart with the gear's mesh; second
        -- value true when found by that mesh. Else its child MeshPart named
        -- "Part" (two hubs find it so) - trusted only once seen hidden first.
        local GEAR_MESH = "10153114969"
        local function blueGear(isle)
            if not isle then return nil, false end
            local named = nil
            for _, c in ipairs(isle:GetChildren()) do
                if c:IsA("MeshPart") then
                    local ok, id = pcall(function() return tostring(c.MeshId) end)
                    if ok and string.find(id, GEAR_MESH, 1, true) then return c, true end
                    if c.Name == "Part" then named = named or c end
                end
            end
            return named, false
        end

        local function mmss(sec)
            sec = math.max(0, math.floor(sec or 0))
            return string.format("%d:%02d", sec // 60, sec % 60)
        end

        -- IS THIS MIRAGE WORTH STOPPING FOR? It lives `life` more seconds; the
        -- gear needs night (and the full moon, "full") with `margin` seconds to
        -- climb and resonate. sky = the server news' (night, edge = real
        -- seconds to the next dusk / dawn, full, nights = 0: the full moon
        -- rises tonight).
        local function mirageFits(need, sky, life, margin)
            if need == "any" then return true, "every Mirage is taken" end
            if not sky or sky.edge == nil then return true, "the sky is not read yet - taken" end
            if sky.night then
                if need == "full" and not sky.full then return false, "night, but not the full moon" end
                local usable = math.min(life, sky.edge)
                if usable >= margin then return true, "night now - " .. mmss(usable) .. " to use" end
                return false, "night ends in " .. mmss(sky.edge) .. " - too soon"
            end
            if need == "full" and sky.nights ~= 0 then return false, "tonight is not the full moon" end
            local spare = life - sky.edge
            if spare >= margin then
                return true, "night in " .. mmss(sky.edge) .. ", the Mirage lasts " .. mmss(spare) .. " into it"
            end
            return false, "night in " .. mmss(sky.edge) .. " - the Mirage is gone before (15 min at most)"
        end

        local function relicPos(isle)
            local rel = core(isle) and core(isle):FindFirstChild("PrehistoricRelic")
            return posOf(rel and (rel:FindFirstChild("Skull") or rel))
        end
        local function promptOf(isle)
            local c = core(isle)
            local ap = c and c:FindFirstChild("ActivationPrompt", true)
            local pp = ap and ap:FindFirstChildWhichIsA("ProximityPrompt", true)
            return pp, posOf(ap)
        end
        local function ventPos(c) return posOf(c:FindFirstChild("VFXLayer")) or posOf(c) end
        local function rocks(isle)
            local vr = core(isle) and core(isle):FindFirstChild("VolcanoRocks")
            return vr and vr:GetChildren() or {}
        end
        local function liveVents(isle)
            local out = {}
            for _, c in ipairs(rocks(isle)) do
                if ventLive(c) then
                    local p = ventPos(c)
                    local part = c:FindFirstChild("VFXLayer") or c:FindFirstChild("volcanorock", true)
                    if p then table.insert(out, { model = c, pos = p, part = part }) end
                end
            end
            return out
        end
        -- The volcano's middle: the average of its vents, live or not.
        local function volcanoCentre(isle)
            local sum, n = Vector3.new(0, 0, 0), 0
            for _, c in ipairs(rocks(isle)) do
                local p = ventPos(c)
                if p then sum += p n += 1 end
            end
            if n > 0 then return sum / n end
            return posOf(core(isle)) or posOf(isle)
        end

        -- A flight on / to the island that never crosses the crater.
        local function safeFly(to, isle, mk, myEpoch, opts)
            local _, r = parts()
            if not r then return false end
            local centre = (isle and volcanoCentre(isle)) or mk
            local wps = centre and arcPath(r.Position, to, centre, tonumber(CFG.VolcanoKeepOut) or 220) or { to }
            for i, wp in ipairs(wps) do
                -- The volcano's arc, from where you are: never a route (a Home
                -- jump would leave the arc behind).
                local o = { portal = false }
                for k, x in pairs((i == #wps) and opts or {}) do o[k] = x end
                flyTo(wp, o)
                if stale(myEpoch) then return false end
            end
            return true
        end
        S.safeFly = safeFly
        -- Where to wait on the island: 40 studs in front of the T-Rex skull,
        -- on the side away from the volcano, 15 up.
        local function frontOf(isle)
            local rel, c = relicPos(isle), volcanoCentre(isle)
            if not rel then return nil end
            if not c then return rel + UP * 15 end
            return cageSpot(rel, c, 40) + UP * 15
        end

        -- The compass's danger level 0-6 (its own label; the 0-600 attribute
        -- behind it otherwise).
        local function dangerNow()
            local ok, t = pcall(function() return player.PlayerGui.Main.Compass.Frame.DangerLevel.TextLabel.Text end)
            local n = ok and tonumber(t) or nil
            if n then return n end
            local a = tonumber(player:GetAttribute("DangerLevel"))
            return a and math.floor(a / 100) or nil
        end

        local function notify(text)
            pcall(function()
                game:GetService("StarterGui"):SetCore("SendNotification", {
                    Title = "Fast Farm", Text = text, Duration = 20,
                })
            end)
        end

        local function nearestOf(list, from, at)
            local best, bd = nil, math.huge
            for _, x in ipairs(list) do
                local d = (at(x) - from).Magnitude
                if d < bd then best, bd = x, d end
            end
            return best
        end

        -- Hold a prompt the way a player does; the executor's instant fire
        -- only when the hold did nothing.
        local function holdPrompt(pr, myEpoch)
            local d = tonumber(pr.HoldDuration) or 0
            if pcall(function() pr:InputHoldBegin() end) then
                local th = os.clock()
                while os.clock() - th < d + 0.25 and not stale(myEpoch) do task.wait(0.05) end
                pcall(function() pr:InputHoldEnd() end)
            end
            task.wait(0.4)
            if pr.Parent and pr.Enabled and fireproximityprompt then pcall(fireproximityprompt, pr) end
        end

        -- ---------- the boat ----------
        local function myBoat()
            local f = workspace:FindFirstChild("Boats")
            local any = nil
            for _, b in ipairs(f and f:GetChildren() or {}) do
                local o = b:FindFirstChild("Owner")
                local v = o and o.Value
                if v == player or tostring(v) == player.Name then
                    if b.Name == CFG.SeaBoat then return b end
                    any = any or b
                end
            end
            return any
        end
        S.myBoat = myBoat
        -- THE WHEEL. A Beast Hunter has TWO VehicleSeats (probe, 2026-10-04):
        -- Harpoon.Seat - the hook at the bow, it turns as it aims - and the
        -- boat's own VehicleSeat by the steering wheel. The first one found
        -- was the harpoon (user, the same day: "I am sitting on the hook").
        -- So: the boat's direct child "VehicleSeat"; else any VehicleSeat
        -- that is not part of a harpoon or a cannon.
        local function seatOf(b)
            local own = b:FindFirstChild("VehicleSeat")
            if own and own:IsA("VehicleSeat") then return own end
            for _, d in ipairs(b:GetDescendants()) do
                if d:IsA("VehicleSeat") then
                    local gun = false
                    local x = d.Parent
                    while x and x ~= b do
                        local n = string.lower(tostring(x.Name))
                        if string.find(n, "harpoon", 1, true) or string.find(n, "cannon", 1, true) then gun = true break end
                        x = x.Parent
                    end
                    if not gun then return d end
                end
            end
            return nil
        end
        -- The boat's HP: its "Humanoid" is an IntValue (probe), MaxHealth an attribute.
        local function boatHP(b)
            local h = b:FindFirstChild("Humanoid")
            local v = h and (h:IsA("Humanoid") and h.Health or h.Value)
            return tonumber(v), tonumber(b:GetAttribute("MaxHealth"))
        end

        local drive = { want = 0, wobbleAt = 0, waterY = nil, boat = nil, sitAt = 0, cruise = true,
            base = 0, leg = 1, odo = 0, odo0 = nil }      -- base: the leg's heading (deg off west); odo: studs sailed

        -- Your keys at the wheel (none while you type in chat): steer +1 =
        -- left (A / Left), -1 = right (D / Right); go = W / Up; stop = S / Down.
        local function keysDown()
            local out = { steer = 0, go = false, stop = false }
            pcall(function()
                local UIS = game:GetService("UserInputService")
                if UIS:GetFocusedTextBox() then return end
                local function down(a, b) return UIS:IsKeyDown(a) or UIS:IsKeyDown(b) end
                if down(Enum.KeyCode.A, Enum.KeyCode.Left) then out.steer += 1 end
                if down(Enum.KeyCode.D, Enum.KeyCode.Right) then out.steer -= 1 end
                out.go = down(Enum.KeyCode.W, Enum.KeyCode.Up)
                out.stop = down(Enum.KeyCode.S, Enum.KeyCode.Down)
            end)
            return out
        end

        -- Every frame at the wheel, at the water line the boat had. Auto: turn
        -- toward the heading (45 deg/s at most), move along it at SeaSpeed.
        -- Manual: your A / D turn the boat, it moves the way it faces, W / S
        -- start and stop it.
        local function driveTick(dt)
            if not (P.running and S.driving) then return end
            local b, seat = S.boat, S.seat
            if not (b and b.Parent and seat and seat.Parent) then
                S.driving = false
                return
            end
            local _, r, h = parts()
            if not (r and h) then return end
            if h.SeatPart ~= seat then
                -- Knocked off: back in the seat; the boat waits.
                if os.clock() - drive.sitAt > 0.5 then
                    drive.sitAt = os.clock()
                    pcall(function() r.CFrame = seat.CFrame + UP * 3 end)
                    pcall(function() seat:Sit(h) end)
                end
                return
            end
            local step = math.min(dt, 0.1)
            local speed = math.clamp(tonumber(CFG.SeaSpeed) or 300, 100, 350)
            local pv = b:GetPivot()
            local look = flat(seat.CFrame.LookVector)
            local turn, dir = 0, nil
            -- Steered by another hunt (SEA EVENTS: away from a ship raid, or
            -- clear of it): { dir, speed } every frame; nil = the steering below.
            local own = S.steerFn and S.steerFn(pv.Position, look)
            if own then
                dir, speed = own.dir, own.speed
                if look.Magnitude > 0.1 then
                    turn = turnStep(yawOf(look), yawOf(dir), math.rad(90) * step)
                end
            elseif CFG.SeaSteer == "manual" or (CFG.Hunt and CFG.HuntKind == "sail") then
                local k = keysDown()
                if k.go then drive.cruise = true elseif k.stop then drive.cruise = false end
                turn = k.steer * math.rad(tonumber(CFG.SeaTurnRate) or 60) * step
                if look.Magnitude > 0.1 then
                    local yaw = yawOf(look) + turn
                    dir = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
                else
                    dir = headingFor(0)
                end
                if not drive.cruise then speed = 0 end
            else
                local now = os.clock()
                if now >= drive.wobbleAt then
                    local wait
                    drive.want, wait = nextHeading(drive.want or 0, math.random,
                        tonumber(CFG.SeaTurnEvery) or 60, tonumber(CFG.SeaTurnMax) or 20, 45)
                    drive.wobbleAt = now + wait
                end
                dir = headingFor((drive.base or 0) + drive.want)
                drive.odo = (drive.odo or 0) + speed * step
                if look.Magnitude > 0.1 then
                    turn = turnStep(yawOf(look), yawOf(dir), math.rad(45) * step)
                end
            end
            local y = drive.waterY or pv.Position.Y
            local nextPos = Vector3.new(pv.Position.X, y, pv.Position.Z) + dir * speed * step
            b:PivotTo(CFrame.new(nextPos) * CFrame.Angles(0, turn, 0) * (pv - pv.Position))
            pcall(function()
                seat.AssemblyLinearVelocity = Vector3.zero
                seat.AssemblyAngularVelocity = Vector3.zero
            end)
        end
        do
            local conn
            conn = RunService.Heartbeat:Connect(function(dt)
                if _G.BFF ~= P then conn:Disconnect() return end
                if S.driving then pcall(driveTick, dt) end
            end)
        end

        -- Out of the seat, the body lock back on, where you are.
        local function stopDrive()
            local was = S.driving
            S.driving = false
            local _, r, h = parts()
            local sat = h and h.SeatPart ~= nil
            if sat then P.leaveSeat(h) end
            if was or sat then
                flying = false
                if r then
                    local at = r.Position + UP * 6
                    lastWritten = at
                    lockAt(at)
                end
            end
        end
        S.stopDrive = stopDrive

        local function sitDown(seat, myEpoch)
            local _, r, h = parts()
            if not (r and h) then return false end
            flying = true            -- the lock lets go: the seat holds you now
            for _ = 1, 3 do
                pcall(function() r.CFrame = seat.CFrame + UP * 3 end)
                pcall(function() seat:Sit(h) end)
                local t0 = os.clock()
                while os.clock() - t0 < 1.5 and not stale(myEpoch) do
                    if h.SeatPart == seat then return true end
                    task.wait(0.1)
                end
            end
            if h.SeatPart == seat then return true end
            flying = false
            lastWritten = r.Position
            lockAt(r.Position)
            return false
        end
        -- NO CHAIRS (BODY): the one seat the script asks for. Never yields
        -- between here and S.driving, so the guard sees one or the other.
        local function sit(seat, myEpoch)
            S.boarding = seat
            P.seatOn(seat)
            local ok = sitDown(seat, myEpoch)
            S.boarding = nil
            return ok
        end

        -- To the back dealer, and buy. The boat you asked for, then two others.
        local function buyBoat(myEpoch)
            S.boatNote = "to the Tiki Outpost boat dealer (the back one)"
            say(S.boatNote)
            setState("FLY")
            flyTo(TIKI_DEALER + UP * 4)
            if stale(myEpoch) then return nil end
            local cf = commF()
            if not cf then S.boatNote = "no CommF_ remote" return nil end
            local names, seen = {}, {}
            for _, n in ipairs({ CFG.SeaBoat or "Beast Hunter", "Beast Hunter", "Guardian", "Lantern" }) do
                if not seen[n] then seen[n] = true table.insert(names, n) end
            end
            for _, n in ipairs(names) do
                local ok, res = pcall(function() return cf:InvokeServer("BuyBoat", n) end)
                S.boatNote = string.format("BuyBoat \"%s\" -> %s", n, ok and tostring(res) or ("error " .. tostring(res)))
                print("[NexusStella] sea: " .. S.boatNote)
                local t0 = os.clock()
                while os.clock() - t0 < 5 and not stale(myEpoch) do
                    local b = myBoat()
                    if b then
                        S.tally.buys += 1
                        return b
                    end
                    task.wait(0.25)
                end
                if stale(myEpoch) then return nil end
            end
            return nil
        end
        -- The boat's parts, for the sea events hunt (SEA EVENTS, after the main loop).
        S.seatOf, S.sit, S.buyBoat, S.boatHP, S.dangerNow, S.notify, S.drive, S.TIKI, S.searchLeg =
            seatOf, sit, buyBoat, boatHP, dangerNow, notify, drive, TIKI_DEALER, searchLeg

        -- ---------- the Mirage ----------
        local MIRAGE_LIFE, GEAR_MARGIN = 900, 120

        -- The character back to you: no lock, no noclip, your collisions back.
        local function handsOff()
            if P.handsOff then return end
            stopDrive()
            releasePile()
            P.handsOff = true
            flying = false
            pcall(restoreBody)
            releaseCamera()
        end
        -- The farm drives again, from where you are now (not where it left you).
        local function handsOn()
            local _, r = parts()
            if r then
                lastWritten = r.Position
                lockAt(r.Position)
            end
            P.handsOff = false
        end

        -- Run over the gear: onto it, then a few small steps on it, until it
        -- goes (a found gear is not shown to you any more - the wiki).
        local function collectGear(g, m, myEpoch)
            handsOn()
            m.note = "THE BLUE GEAR IS UP - going for it"
            say(m.note)
            print("[NexusStella] mirage: the Blue Gear showed - going for it")
            flyTo(g.Position)
            local t0, i = os.clock(), 0
            while os.clock() - t0 < 4 and not stale(myEpoch) do
                if not g.Parent or (tonumber(g.Transparency) or 1) >= 1 then break end
                i += 1
                lockAt(g.Position + Vector3.new(((i % 3) - 1) * 1.5, (i % 2 == 0) and 1 or -1, 0))
                task.wait(0.15)
            end
            local got = not g.Parent or (tonumber(g.Transparency) or 1) >= 1
            local cf = commF()
            local okD, door = false, nil
            if cf then okD, door = pcall(function() return cf:InvokeServer("CheckTempleDoor") end) end
            if got then
                m.got = true
                S.tally.gears += 1
                m.note = "BLUE GEAR COLLECTED"
                    .. (okD and ("  (temple door: " .. tostring(door) .. ")") or "")
                print("[NexusStella] mirage: " .. m.note)
                notify("Blue Gear collected!")
                return
            end
            m.tries = (m.tries or 0) + 1
            m.note = (m.tries >= 3) and "the gear did not pick up 3 times - walk over it yourself"
                or "the gear is still there - trying again"
            print("[NexusStella] mirage: " .. m.note)
            handsOff()
        end

        -- ---------- the Mirage's chests ----------
        -- The hubs (2026) agree: Map.MysticIsland.Chests, and every chest the
        -- game tags "_ChestTagged"; a taken one has the attribute IsDisabled.
        -- Touch to take. Nearest first; one that will not go in 3 tries is left.
        S.chestSkip = setmetatable({}, { __mode = "k" })
        S.chestTries = setmetatable({}, { __mode = "k" })
        local function chestTaken(c)
            if not c.Parent then return true end
            local ok, off = pcall(function() return c:GetAttribute("IsDisabled") end)
            return ok and off == true
        end
        local function mirageChests(isle)
            local out, seen = {}, {}
            if not isle then return out end
            local function consider(c)
                if seen[c] or S.chestSkip[c] or chestTaken(c) then return end
                seen[c] = true
                local ok, p = pcall(function() return c:GetPivot().Position end)
                if ok and p then table.insert(out, { inst = c, pos = p }) end
            end
            local f = isle:FindFirstChild("Chests")
            for _, c in ipairs(f and f:GetChildren() or {}) do consider(c) end
            local ok, tagged = pcall(function() return game:GetService("CollectionService"):GetTagged("_ChestTagged") end)
            for _, c in ipairs((ok and type(tagged) == "table") and tagged or {}) do
                local okD, inIsle = pcall(function() return c:IsDescendantOf(isle) end)
                if okD and inIsle then consider(c) end
            end
            return out
        end
        S.mirageChests = mirageChests

        -- One chest. true = busy with them; false = none left.
        local function chestStep(isle, m, myEpoch)
            local list = mirageChests(isle)
            if #list == 0 then
                m.chestsDone = true
                print(string.format("[NexusStella] mirage: chests done - %d taken", m.chests))
                return false
            end
            if P.handsOff then handsOn() end
            local _, r = parts()
            local c = nearestOf(list, r and r.Position or list[1].pos, function(x) return x.pos end)
            m.note = string.format("Mirage chests  ·  %d taken  ·  %d left", m.chests, #list)
            S.note = m.note
            P.elite.note = S.note
            say(m.note)
            setState("CHEST")
            flyTo(c.pos + UP * 2)
            if stale(myEpoch) then return true end
            local t0 = os.clock()
            while not chestTaken(c.inst) and os.clock() - t0 < 2 and not stale(myEpoch) do
                lockAt(c.pos)
                task.wait(0.1)
            end
            if chestTaken(c.inst) then
                m.chests += 1
                S.tally.chests += 1
            else
                local n = (S.chestTries[c.inst] or 0) + 1
                S.chestTries[c.inst] = n
                if n >= 3 then S.chestSkip[c.inst] = true end
            end
            return true
        end

        -- ---------- the Advanced Fruit Dealer ----------
        -- He stands at a random spot on the Mirage (the wiki, 2026), so never a
        -- fixed point: his own root, read wherever the client holds him. The
        -- hubs (2024-26) look in workspace.NPCs (near you), ReplicatedStorage.
        -- NPCs (parked - its CFrame is still where he stands) and the nil
        -- instances; the island's own model last. A copy far off this Mirage is
        -- a stale one, not him. In front = along his own LookVector: his face.
        local DEALER, DEALER_RANGE, DEALER_FRONT = "Advanced Fruit Dealer", 2500, 5
        local function dealerCF(x)
            local root = x:FindFirstChild("HumanoidRootPart") or x:FindFirstChild("Head")
            if root and root:IsA("BasePart") then return root.CFrame end
            return x:GetPivot()
        end
        -- Where he is: { model, cf, from, off (studs from the Mirage's middle) };
        -- else nil, and the nearest copy found off this Mirage. deep = the nil
        -- instances and the island's model too (the hunt; the news reads only
        -- the two folders, once a second).
        local function findDealer(isle, mk, deep)
            local centre = (isle and posOf(isle)) or mk
            local found = {}
            local function add(x, from)
                if not x then return end
                local ok, cf = pcall(dealerCF, x)
                if ok and cf then table.insert(found, { model = x, cf = cf, from = from }) end
            end
            local wsN, rsN = workspace:FindFirstChild("NPCs"), RS:FindFirstChild("NPCs")
            add(wsN and wsN:FindFirstChild(DEALER), "workspace.NPCs")
            add(rsN and rsN:FindFirstChild(DEALER), "ReplicatedStorage.NPCs")
            if deep then
                if getnilinstances then
                    local ok, list = pcall(getnilinstances)
                    for _, x in ipairs((ok and type(list) == "table") and list or {}) do
                        local okN, n = pcall(function() return x.Name end)
                        if okN and n == DEALER then add(x, "the nil instances") end
                    end
                end
                add(isle and isle:FindFirstChild(DEALER, true), "the Mirage's model")
            end
            local far = nil
            for _, d in ipairs(found) do
                d.off = centre and flat(d.cf.Position - centre).Magnitude or 0
                if d.off <= DEALER_RANGE then return d, nil end
                if not far or d.off < far.off then far = d end
            end
            return nil, far
        end
        S.findDealer = findDealer

        -- Nowhere to be read: the island searched - two rings round its middle,
        -- at a third and two thirds of its half-width, 30 up (noclip: hills are
        -- nothing), so whatever brings him in by distance does.
        local function sweepPoints(isle, mk)
            local centre = (isle and posOf(isle)) or mk
            if not centre then return {} end
            local half = 300
            if isle then
                local ok, _, size = pcall(function() return isle:GetBoundingBox() end)
                if ok and size then half = math.clamp(math.max(size.X, size.Z) / 2, 150, 1200) end
            end
            local out = {}
            for _, f in ipairs({ 1 / 3, 2 / 3 }) do
                for i = 0, 7 do
                    local a = i * math.pi / 4
                    table.insert(out, centre + Vector3.new(math.cos(a) * half * f, 30, math.sin(a) * half * f))
                end
            end
            return out
        end

        -- In front of his face: `dist` out along his LookVector, at his root's
        -- height (your feet on his ground).
        local function frontOfDealer(cf, dist)
            local look = flat(cf.LookVector)
            if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
            return cf.Position + look.Unit * dist
        end

        -- Your view on him: from behind you, a little above, his head in the middle.
        local function viewDealer(stand, d)
            pcall(function()
                local cam = workspace.CurrentCamera
                local head = d.model:FindFirstChild("Head")
                local hp = (head and head:IsA("BasePart")) and head.Position or (d.cf.Position + UP * 1.5)
                local back = flat(stand - d.cf.Position)
                back = (back.Magnitude > 0.1) and back.Unit or Vector3.new(0, 0, 1)
                cam.CFrame = CFrame.lookAt(stand + back * 10 + UP * 4, hp)
            end)
        end

        -- One step. true = still at it (call again); false = done
        -- (m.dealerNote says how). Never a single look (2026-10-07: one miss
        -- made it "not found" for the whole Mirage): not read = the island
        -- searched, ring after ring, until he is.
        local function dealerStep(isle, mk, m, myEpoch)
            if P.handsOff then handsOn() end
            setState("DEALER")
            local d, far = findDealer(isle, mk, true)
            if not d then
                m.sweep = m.sweep or sweepPoints(isle, mk)
                m.looked = (m.looked or 0) + 1
                if m.looked == 1 then
                    print("[NexusStella] mirage: no Advanced Fruit Dealer in workspace.NPCs, ReplicatedStorage.NPCs, "
                        .. "the nil instances or the island" .. (far and string.format(
                            " (one in %s, %d studs off this Mirage - not him)", far.from, math.floor(far.off)) or "")
                        .. " - searching the island")
                end
                local n = #m.sweep
                m.note = string.format("looking for the Advanced Fruit Dealer - he stands at a random spot (%d/%d)",
                    ((m.looked - 1) % math.max(n, 1)) + 1, n)
                say(m.note)
                if n > 0 then flyTo(m.sweep[((m.looked - 1) % n) + 1]) else task.wait(0.5) end
                return true
            end
            local _, r = parts()
            local stand = frontOfDealer(d.cf, DEALER_FRONT)
            if not m.dealerFrom then
                m.dealerFrom = d.from
                print(string.format("[NexusStella] mirage: the Advanced Fruit Dealer is in %s - %d studs from you, %d from the Mirage's middle",
                    d.from, r and math.floor((r.Position - d.cf.Position).Magnitude) or -1, math.floor(d.off)))
            end
            m.note = "to the Advanced Fruit Dealer"
                .. (r and string.format(" - %d studs", math.floor((r.Position - stand).Magnitude)) or "")
            say(m.note)
            flyTo(stand, { face = d.cf.Position })
            if stale(myEpoch) then return true end
            -- Read again from beside him: a parked copy's spot against the live one.
            local d2 = findDealer(isle, mk, false) or d
            local stand2 = frontOfDealer(d2.cf, DEALER_FRONT)
            local _, r2 = parts()
            local moved = (stand2 - stand).Magnitude > 4
            local short = r2 ~= nil and (r2.Position - stand2).Magnitude > 8
            if moved or short then
                m.goes = (m.goes or 0) + 1
                if m.goes < 4 then return true end          -- not in front of him yet: again
                if short then
                    m.dealerNote = string.format("could not reach the Advanced Fruit Dealer - %d studs off (%s)",
                        math.floor((r2.Position - stand2).Magnitude), tostring(P.lastFlight or "no flight"))
                    print("[NexusStella] mirage: " .. m.dealerNote)
                    return false
                end
            end
            lockAt(stand2, d2.cf.Position)
            viewDealer(stand2, d2)
            local opened, err = pcall(function()
                require(player.PlayerGui.Main.UIController.FruitShop):Open("AdvancedFruitDealer")
            end)
            m.dealerSeen = true
            S.tally.dealers += 1
            m.dealerNote = "in front of the Advanced Fruit Dealer" .. (opened and " - his shop is open"
                or (" - talk to him (the shop did not open: " .. tostring(err) .. ")"))
            print("[NexusStella] mirage: " .. m.dealerNote)
            notify("Advanced Fruit Dealer" .. (opened and " - shop open" or " - in front of you"))
            return false
        end

        -- The hunt's job is done: the character is yours, the farm stops.
        local function mirageDone(m, what)
            m.done = true
            m.note = "MIRAGE DONE - " .. tostring(what) .. " - the farm stopped, you are on the Mirage"
            print("[NexusStella] mirage: " .. m.note)
            handsOff()
            P.setHunt(false)
            task.defer(function() pcall((P :: any).stop) end)
        end

        -- One step with a Mirage up. true = handled; false = not worth it
        -- (sailed past: the gear hunt's sky judge only). ONLY the hunt's job:
        --   mirage   onto it
        --   dealer   in front of him, his shop open (straight to him when he
        --            can be read already)
        --   mchest   the chests, nearest first
        --   gear     the gear if it already shows (it does not wait), else your
        --            turn at the moon while it is watched
        -- Another hunt on the same Mirage starts its own job (its age kept).
        local MIRAGE_HUNT = { mirage = true, dealer = true, mchest = true, gear = true }
        S.MIRAGE_HUNT = MIRAGE_HUNT
        local function mirageStep(isle, mk, myEpoch, kind)
            local m = S.mirage
            if not m or m.kind ~= kind then
                local seen = m and m.seenAt
                m = { seenAt = seen or os.clock(), tries = 0, chests = 0, kind = kind }
                S.mirage = m
                if not seen then S.tally.mirages += 1 end
                local news = (P :: any).news
                -- Only the gear needs night: every other hunt takes every Mirage.
                local need = (kind == "gear") and CFG.MirageNeed or "any"
                m.fits, m.why = mirageFits(need, news and news.sky, MIRAGE_LIFE, GEAR_MARGIN)
                print(string.format("[NexusStella] mirage: MIRAGE ISLAND (%s hunt) at %d m from Tiki - %s%s",
                    kind, math.floor(S.meters or 0), m.why, m.fits and "" or " - sailing on"))
                if not seen then
                    notify(m.fits and "Mirage Island is up!"
                        or ("Mirage Island - " .. m.why .. ": sailing on"))
                end
            end
            if not m.fits then return false end
            if m.done then
                say(m.note)
                task.wait(0.5)
                return true
            end
            if not m.landed then
                stopDrive()
                local at = mk or posOf(isle)
                if at and not (kind == "dealer" and findDealer(isle, mk, false)) then
                    setState("FLY")
                    say("onto the Mirage")
                    flyTo(at + UP * 20, { portal = false })
                    if stale(myEpoch) then return true end
                end
                m.landed = true
            end
            if kind == "mirage" then
                mirageDone(m, "you are on it")
                return true
            end
            if kind == "dealer" then
                if dealerStep(isle, mk, m, myEpoch) then return true end
                mirageDone(m, m.dealerNote)
                return true
            end
            if not isle then
                -- Only its marker so far: the island's model is still coming.
                m.waitIsle = m.waitIsle or os.clock()
                if os.clock() - m.waitIsle < 15 then
                    say("on the Mirage - its island still loading")
                    task.wait(0.5)
                    return true
                end
            end
            if kind == "mchest" then
                if not m.chestsDone and chestStep(isle, m, myEpoch) then return true end
                mirageDone(m, m.chests .. " chests taken")
                return true
            end
            -- THE BLUE GEAR.
            local g, byMesh = blueGear(isle)
            if not m.got and g then
                local hidden = (tonumber(g.Transparency) or 1) >= 1
                if hidden then m.sawHidden = true end
                if not hidden and (byMesh or m.sawHidden) and (m.tries or 0) < 3 then
                    collectGear(g, m, myEpoch)
                    if stale(myEpoch) then return true end
                end
            end
            if m.got then
                mirageDone(m, "Blue Gear collected")
                return true
            end
            -- Your turn at the moon; the gear is watched. P.moonTurn: the
            -- script sends no T meanwhile (RACE) - yours has to find V3 ready.
            P.moonTurn = os.clock()
            handsOff()
            local left = MIRAGE_LIFE - (os.clock() - m.seenAt)
            local news = (P :: any).news
            local sky = news and news.sky
            local skyText = (sky and sky.edge) and (sky.night and ("night, dawn in " .. mmss(sky.edge))
                or ("day, night in " .. mmss(sky.edge))) or "sky not read"
            if (m.tries or 0) < 3 then
                m.note = "MIRAGE UP - your turn: a high point, face the moon, T. The gear is picked the moment it shows"
            end
            S.note = string.format("%s  ·  %s  ·  Mirage ~%s left", m.note, skyText, mmss(left))
            P.elite.note = S.note
            say(S.note)
            setState("MIRAGE")
            task.wait(0.2)
            return true
        end

        -- HOME BY RESPAWN (user, 2026-10-10): the loot in and the stay over,
        -- the character reset - the game puts the new one at your spawn (Tiki
        -- Outpost, where the sail began), never a flight back. The rungs in
        -- order, the next only while the last left you alive (the ladder of
        -- the old teleport, its spawn-point trick left out): Health 0,
        -- BreakJoints, the Head off. No new character in RespawnWait s = the
        -- next server from where you stand. Once an island (ev.home); never
        -- with the God's Chalice on you (a death loses it); only with
        -- something picked.
        local RESPAWN = {
            { "Health 0", function(_, h) h.Health = 0 end },
            { "BreakJoints", function(c) c:BreakJoints() end },
            { "the Head off", function(c)
                local hd = c:FindFirstChild("Head")
                if hd then hd:Destroy() end
            end },
        }
        local function goHome(ev, myEpoch)
            if ev.home then return end
            ev.home = "skipped"
            local picked = ev.bones + ev.eggs + (ev.fruits or 0) + (ev.bonesUnread or 0) + (ev.eggUnread and 1 or 0)
            if not CFG.RespawnHome or picked == 0 then return end
            local chalice = (P :: any).holdingChalice
            if chalice and chalice() then
                print("[NexusStella] loot: NOT home by respawn - the God's Chalice is on you (a death loses it)")
                return
            end
            local old = player.Character
            local _, _, h = parts()
            if not (old and h) then return end
            if S.driving then stopDrive() end
            local limit = math.max(tonumber(CFG.RespawnWait) or 20, 1)
            ev.note = "home by respawn (your spawn - Tiki Outpost), then the next server"
            S.note = ev.note
            say(ev.note)
            setState("HOME")
            local t0, i, nextAt, tried = os.clock(), 0, os.clock(), {}
            while os.clock() - t0 < limit and not stale(myEpoch) do
                local c = player.Character
                if c and c ~= old then
                    local _, r = parts()
                    local t1 = os.clock()
                    while not r and os.clock() - t1 < 5 and not stale(myEpoch) do
                        task.wait(0.25)
                        _, r = parts()
                    end
                    flying = false              -- the body lock adopts where the game put you
                    ev.home = "done"
                    local m = r and metersFrom(r.Position, CFG.SeaStudsPerM)
                    local hv = S.have and S.have(S.LOOT, true)
                    print(string.format("[NexusStella] loot: home by respawn (%s) - %s from Tiki  ·  you have %s",
                        table.concat(tried, ", "), m and (math.floor(m) .. " m") or "?", S.lootText(hv)))
                    return
                end
                -- The next rung only while the last left you alive.
                if os.clock() >= nextAt and i < #RESPAWN and (i == 0 or (tonumber(h.Health) or 0) > 0) then
                    i += 1
                    table.insert(tried, RESPAWN[i][1])
                    pcall(RESPAWN[i][2], old, h)
                    nextAt = os.clock() + 1.5
                end
                task.wait(0.25)
            end
            ev.home = "failed"
            print(string.format("[NexusStella] loot: no respawn in %d s (tried: %s) - the next server from here",
                math.floor(limit), table.concat(tried, ", ")))
        end

        -- THE HUNT, one step. true = keep going here; false = the next server
        -- (E.why says why). kind: "prehistoric" (default), a Mirage hunt
        -- ("mirage" / "dealer" / "mchest" / "gear"), or "sail" - SEA TRAVEL
        -- (user, 2026-10-10: the boat at sea speed and nothing else - for the
        -- Leviathan; the Mirage / Prehistoric hunts fly you to a Mirage that
        -- is up, or to Hydra for the magnet): your keys at the wheel, no
        -- island, no clock, never the next server.
        function S.huntStep(myEpoch, kind)
            kind = kind or "prehistoric"
            local E = P.elite
            -- Sea travel never leaves the server: what sends a hunt on turns it off.
            local function sailOff(why)
                S.note = why .. " - Sea travel off"
                P.setHunt(false)
                E.note = S.note
                say(S.note)
                return true
            end
            local sea = mySea()
            if sea and sea ~= 3 then
                S.note = (MIRAGE_HUNT[kind] and "the Mirage" or (kind == "sail") and "Sea travel"
                    or "the Prehistoric Island") .. " is Third Sea only - hunt stopped"
                P.setHunt(false)
                E.note = S.note
                say(S.note)
                return true
            end
            if MIRAGE_HUNT[kind] then
                local mi, mmk = mirageIsle(), mirageMarker()
                if mi or mmk then
                    if mirageStep(mi, mmk, myEpoch, kind) then return true end
                elseif S.mirage then
                    -- Gone (15 min, or its spawner left): back to the boat.
                    if S.mirage.fits and not S.mirage.done then print("[NexusStella] mirage: the Mirage went") end
                    S.mirage = nil
                    if P.handsOff then handsOn() end
                end
            end
            -- The island is up: the hunt's job is done. Never leave it (it
            -- despawns with nobody on it); the Volcano switch does the event.
            local isle, mk = island(), marker()
            if kind == "prehistoric" and (isle or mk) then
                if S.driving then stopDrive() end
                local ev = S.ev
                if ev and ev.complete and (ev.stuck or (CFG.VolcanoAfter or "hop") == "hop") then
                    -- A fruit from the event (the egg's Dragon) or one too good to
                    -- lose: stored and confirmed first. Not stored = here, alive.
                    if S.secureFruits(ev) then
                        S.note = ev.note
                        E.note = S.note
                        say(S.note)
                        setState("FRUIT")
                        task.wait(0.5)
                        return true
                    end
                    goHome(ev, myEpoch)
                    if stale(myEpoch) then return true end
                    E.why = ev.stuck and "the volcano event would not start here (the game's bug) - the next server"
                        or string.format("volcano done (%d vents, %d bones, %d egg) - the next server",
                            ev.vents, ev.bones, ev.eggs)
                    return false
                end
                if not S.foundAt then
                    S.foundAt = os.clock()
                    S.tally.found += 1
                    print(string.format("[NexusStella] sea: PREHISTORIC ISLAND at %d m from Tiki", math.floor(S.meters or 0)))
                    notify("Prehistoric Island is up!")
                end
                -- Never the island's middle (the volcano): in front of the skull,
                -- or, not streamed yet, the island's edge on your side. Its
                -- lava off your client first (the hubs do).
                if isle and S.lavaOff then S.lavaOff(isle) end
                local _, rr = parts()
                local spot = (isle and frontOf(isle)) or (mk and rr and edgeOf(mk, rr.Position,
                    tonumber(CFG.VolcanoKeepOut) or 220)) or nil
                if spot and rr and (rr.Position - spot).Magnitude > 10 then
                    print(isle and "[NexusStella] sea: island up - to the front of the T-Rex skull (round the volcano)"
                        or "[NexusStella] sea: island up - to its edge on your side (never the volcano)")
                    safeFly(spot, isle, mk, myEpoch)
                end
                S.note = "PREHISTORIC ISLAND UP - holding on it"
                E.note = S.note
                say(S.note)
                setState("ISLAND")
                task.wait(0.5)
                return true
            end
            S.foundAt = nil
            -- What you have before the hunt (user, 2026-10-07: "check the
            -- inventory before"), once a server - the event says it again.
            if kind == "prehistoric" and not S.baseSaid and S.have then
                S.baseSaid = true
                S.lootBase = S.have(S.LOOT, true)
                print("[NexusStella] loot: before the hunt - you have " .. S.lootText(S.lootBase))
            end
            -- THE VOLCANIC MAGNET before the boat (P.magnet). Getting it is not
            -- counted in the 21 min: the clock starts at the sail.
            if kind == "prehistoric" and not S.sailStart then
                local g = (P :: any).magnet
                if g and g.step(myEpoch) then
                    S.note = "before the sail: " .. tostring(g.note)
                    E.note = S.note
                    if g.note ~= S.magnetSaid then
                        S.magnetSaid = g.note
                        print("[NexusStella] magnet: " .. tostring(g.note))
                    end
                    return true
                end
                if g then print("[NexusStella] magnet: " .. tostring(g.note) .. " - sailing") end
            end
            -- THE SERVER'S CLOCK: the Prehistoric hunt only (user, 2026-10-06 -
            -- not the Mirage hunt, not the farm), from its first step past the
            -- magnet; checked before any boat step - a stuck buy, seat or loop.
            if kind == "prehistoric" then S.sailStart = S.sailStart or os.clock() end
            local capS = (tonumber(CFG.SeaSearchMinutes) or 21) * 60
            if kind == "prehistoric" and capS > 0 and S.sailStart and os.clock() - S.sailStart >= capS then
                if S.driving then stopDrive() end
                S.everDriven = false
                E.why = string.format("no Prehistoric Island in %d min in this server", math.floor(capS / 60 + 0.5))
                return false
            end

            local b = myBoat()
            if not b then
                local _, rr = parts()
                local farOut = rr ~= nil and flat(rr.Position - TIKI_DEALER).Magnitude > 6000
                if S.everDriven and farOut then
                    -- Sunk far out: a new one is a long flight back - the
                    -- next server. Near Tiki: just buy another.
                    S.everDriven = false
                    if kind == "sail" then return sailOff("the boat was lost at sea") end
                    E.why = "the boat was lost at sea"
                    return false
                end
                b = buyBoat(myEpoch)
                if not b then
                    S.buyFails = (S.buyFails or 0) + 1
                    if S.buyFails >= 3 then
                        S.note = "could not buy a boat 3 times (" .. tostring(S.boatNote) .. ") - hunt stopped"
                        P.setHunt(false)
                        E.note = S.note
                        say(S.note)
                    end
                    task.wait(1)
                    return true
                end
                S.buyFails = 0
            end
            local seat = seatOf(b)
            if not seat then
                S.boatNote = b.Name .. " has no VehicleSeat"
                if kind == "sail" then return sailOff(S.boatNote) end
                E.why = S.boatNote
                return false
            end
            S.boat, S.seat = b, seat
            if drive.boat ~= b then
                drive.boat, drive.waterY = b, nil
            end

            local _, _, h = parts()
            if not (h and h.SeatPart == seat) then
                S.driving = false
                local _, r = parts()
                if r and (r.Position - seat.Position).Magnitude > 30 then
                    flying = false
                    S.boatNote = "to your boat"
                    setState("FLY")
                    say(S.boatNote)
                    flyTo(seat.Position + UP * 6, { portal = false })
                    if stale(myEpoch) then return true end
                end
                if not sit(seat, myEpoch) then
                    S.boatNote = "could not sit in " .. b.Name .. " - trying again"
                    say(S.boatNote)
                    task.wait(0.5)
                    return true
                end
                for _, d in ipairs(b:GetDescendants()) do
                    if d:IsA("BasePart") then pcall(function() d.CanCollide = false end) end
                end
                S.boatNote = "at the wheel of " .. b.Name
            end
            if not S.driving then
                drive.waterY = drive.waterY or b:GetPivot().Position.Y
                drive.wobbleAt = 0
                drive.cruise = true
                flying = true            -- seated already (a Stop and Start): the lock still lets go
                S.driving, S.everDriven = true, true
            end

            local pos = b:GetPivot().Position
            S.meters = metersFrom(pos, CFG.SeaStudsPerM)
            S.danger = dangerNow()
            S.hp, S.maxHp = boatHP(b)
            local to = tonumber(CFG.SeaSearchTo) or 17000
            local back, leg2 = tonumber(CFG.SeaTurnBack) or 120, tonumber(CFG.SeaLeg2) or 7000
            local spm = math.max(tonumber(CFG.SeaStudsPerM) or 10, 1)
            setState("SAIL")
            local manual = CFG.SeaSteer == "manual" or kind == "sail"
            -- Near Tiki again (a new boat): a fresh search.
            if S.meters < 2000 then drive.leg, drive.base, drive.odo0 = 1, 0, nil end
            local leg = manual and "manual" or searchLeg(drive, S.meters, (drive.odo or 0) / spm, to, back, leg2)
            if leg == "turn" then
                drive.want, drive.wobbleAt = 0, os.clock() + 20
                print(string.format("[NexusStella] sea: no island by %d m - %d deg left, %d m more", to, back, leg2))
            end
            local limitS = (kind == "prehistoric") and (tonumber(CFG.SeaSearchMinutes) or 21) * 60 or 0
            local atSea = os.clock() - (S.sailStart or os.clock())
            local clock = (limitS > 0) and string.format("  ·  %s of %s in this server", mmss(atSea), mmss(limitS)) or ""
            local where = manual and "" or ((drive.leg == 2)
                and string.format("  ·  turned back: %d of %d m", math.floor((drive.odo or 0) / spm - (drive.odo0 or 0)), leg2)
                or string.format(" (of %d)", to))
            S.note = string.format("%s  ·  %d m from Tiki%s%s  ·  danger %s%s",
                manual and ("YOU STEER: A/D turn, W go, S stop" .. (drive.cruise and "" or "  (stopped)")) or "sailing",
                math.floor(S.meters), where, clock, tostring(S.danger or "?"),
                S.hp and string.format("  ·  boat %d/%s HP", S.hp, tostring(S.maxHp or "?")) or "")
            E.note = S.note
            say(S.note)
            if leg == "hop" then
                stopDrive()
                S.everDriven = false
                drive.leg, drive.base, drive.odo0 = 1, 0, nil
                local what = MIRAGE_HUNT[kind] and "Mirage" or "Prehistoric Island"
                E.why = (leg2 > 0) and string.format("no %s by %d m, nor %d m after the turn", what, to, leg2)
                    or string.format("no %s by %d m", what, to)
                return false
            end
            task.wait(0.25)
            return true
        end

        -- ---------- the meters: the relic's health, the pressure ----------
        local WORDS = { relic = { "relic" }, pressure = { "pressure", "heat", "erupt" } }
        -- A numeric attribute whose name has one of `words` (not a max), out
        -- of a "max" attribute with the same word when there is one.
        local function attrPct(inst, words)
            if not inst then return nil end
            local ok, a = pcall(function() return inst:GetAttributes() end)
            if not ok or type(a) ~= "table" then return nil end
            for k, v in pairs(a) do
                local lk = string.lower(tostring(k))
                if type(v) == "number" and not string.find(lk, "max", 1, true) then
                    for _, w in ipairs(words) do
                        if string.find(lk, w, 1, true) then
                            local max = nil
                            for k2, v2 in pairs(a) do
                                local l2 = string.lower(tostring(k2))
                                if type(v2) == "number" and string.find(l2, "max", 1, true) then max = v2 end
                            end
                            local pc = pctFrom(v, max)
                            if pc then return pc, inst.Name .. " attribute " .. tostring(k) end
                        end
                    end
                end
            end
            return nil
        end
        -- Text on screen (or on the relic's billboard) naming the meter.
        local guiHit = {}
        local function guiPct(root, words, kind, skipGui)
            local hit = guiHit[kind]
            if hit and hit.Parent then
                local pc = pctText(hit.Text)
                if pc then return pc, "text " .. hit:GetFullName() end
            end
            if not root then return nil end
            for _, d in ipairs(root:GetDescendants()) do
                if (d:IsA("TextLabel") or d:IsA("TextButton")) and not (skipGui and d:IsDescendantOf(skipGui)) then
                    local lt = string.lower(tostring(d.Text) .. " " .. tostring(d.Name) .. " "
                        .. tostring(d.Parent and d.Parent.Name or ""))
                    for _, w in ipairs(words) do
                        if string.find(lt, w, 1, true) then
                            local pc = pctText(d.Text)
                            if pc then
                                guiHit[kind] = d
                                return pc, "text " .. d:GetFullName()
                            end
                        end
                    end
                end
            end
            return nil
        end
        local function relicMeter(isle)
            local c = core(isle)
            local rel = c and c:FindFirstChild("PrehistoricRelic")
            if rel then
                local h = rel:FindFirstChildWhichIsA("Humanoid", true)
                if h and tonumber(h.MaxHealth) and h.MaxHealth > 0 then
                    return h.Health / h.MaxHealth * 100, "the relic's Humanoid"
                end
            end
            for _, x in ipairs({ rel, c, isle }) do
                local pc, src = attrPct(x, WORDS.relic)
                if pc then return pc, src end
            end
            local pc, src = attrPct(rel, { "health", "hp" })
            if pc then return pc, src end
            for _, d in ipairs(rel and rel:GetDescendants() or {}) do
                if (d:IsA("NumberValue") or d:IsA("IntValue")) then
                    local ln = string.lower(d.Name)
                    if string.find(ln, "health", 1, true) or ln == "hp" then
                        local max = d.Parent and (d.Parent:FindFirstChild("MaxHealth") or d.Parent:FindFirstChild("Max"))
                        local p2 = pctFrom(d.Value, max and max.Value)
                        if p2 then return p2, "value " .. d:GetFullName() end
                    end
                end
            end
            pc, src = guiPct(rel, { "" }, "relicBoard")
            if pc then return pc, src end
            local okG, pg = pcall(function() return player.PlayerGui end)
            local mine = okG and pg and pg:FindFirstChild("BFFHUD") or nil
            return guiPct(okG and pg or nil, WORDS.relic, "relic", mine)
        end
        local function pressureMeter(isle)
            local c = core(isle)
            for _, x in ipairs({ isle, c }) do
                local pc, src = attrPct(x, WORDS.pressure)
                if pc then return pc, src end
            end
            for _, d in ipairs(c and c:GetChildren() or {}) do
                if (d:IsA("NumberValue") or d:IsA("IntValue")) and string.find(string.lower(d.Name), "pressure", 1, true) then
                    local pc = pctFrom(d.Value)
                    if pc then return pc, "value " .. d:GetFullName() end
                end
            end
            local okG, pg = pcall(function() return player.PlayerGui end)
            local mine = okG and pg and pg:FindFirstChild("BFFHUD") or nil
            return guiPct(okG and pg or nil, WORDS.pressure, "pressure", mine)
        end
        -- Read at most twice a second into ev (relicPct / pressurePct + where).
        local function readMeters(isle, ev)
            if os.clock() - (ev.metersAt or -1) < 0.5 then return end
            ev.metersAt = os.clock()
            local okR, r, rs = pcall(relicMeter, isle)
            local okP, pr, ps = pcall(pressureMeter, isle)
            ev.relicPct, ev.relicSrc = okR and r or nil, okR and rs or nil
            ev.pressurePct, ev.pressureSrc = okP and pr or nil, okP and ps or nil
            if ev.relicPct and ev.relicPct < (ev.relicLow or 101) then ev.relicLow = ev.relicPct end
        end

        -- Everything that could be the meters, to a file - once when the event
        -- starts and once 20 s in (the screen's bars may come late).
        local function dumpMeters(isle, ev, tag)
            local out = { "[volcano probe] " .. tag .. "  " .. os.date("!%Y-%m-%d %H:%M:%S") .. "Z" }
            local function attrs(x)
                local ok, a = pcall(function() return x:GetAttributes() end)
                local t = {}
                if ok and type(a) == "table" then
                    for k, v in pairs(a) do table.insert(t, tostring(k) .. "=" .. tostring(v)) end
                end
                return table.concat(t, ", ")
            end
            local c = core(isle)
            local rel = c and c:FindFirstChild("PrehistoricRelic")
            table.insert(out, "island attributes: " .. attrs(isle))
            if c then table.insert(out, "Core attributes: " .. attrs(c)) end
            if rel then
                table.insert(out, "relic attributes: " .. attrs(rel))
                for _, d in ipairs(rel:GetDescendants()) do
                    local v = ""
                    pcall(function()
                        if d:IsA("ValueBase") then v = " = " .. tostring(d.Value)
                        elseif d:IsA("Humanoid") then v = string.format(" = %s / %s", tostring(d.Health), tostring(d.MaxHealth))
                        elseif d:IsA("TextLabel") then v = " text '" .. tostring(d.Text) .. "'" end
                    end)
                    if not d:IsA("BasePart") then table.insert(out, "  relic " .. d:GetFullName() .. " (" .. d.ClassName .. ")" .. v) end
                end
            end
            for _, d in ipairs(c and c:GetChildren() or {}) do
                if d:IsA("ValueBase") then table.insert(out, "  core value " .. d.Name .. " = " .. tostring(d.Value)) end
            end
            local okG, pg = pcall(function() return player.PlayerGui end)
            if okG and pg then
                local mine = pg:FindFirstChild("BFFHUD")
                for _, d in ipairs(pg:GetDescendants()) do
                    if d:IsA("GuiObject") and not (mine and d:IsDescendantOf(mine)) then
                        local txt = (d:IsA("TextLabel") or d:IsA("TextButton")) and tostring(d.Text) or ""
                        local l = string.lower(d.Name .. " " .. txt)
                        for _, w in ipairs({ "relic", "pressure", "volcano", "heat", "erupt", "prehistoric", "timer" }) do
                            if string.find(l, w, 1, true) then
                                table.insert(out, string.format("  gui %s (%s) visible=%s text='%s' size=%s",
                                    d:GetFullName(), d.ClassName, tostring(d.Visible), txt, tostring(d.Size)))
                                break
                            end
                        end
                    end
                end
            end
            readMeters(isle, ev)
            table.insert(out, string.format("read: relic %s (%s)  ·  pressure %s (%s)",
                tostring(ev.relicPct), tostring(ev.relicSrc), tostring(ev.pressurePct), tostring(ev.pressureSrc)))
            local text = table.concat(out, "\n")
            S.probeText = (S.probeText and (S.probeText .. "\n\n") or "") .. text
            if writefile then pcall(writefile, "NexusStella/volcano_probe.txt", S.probeText) end
            print("[NexusStella] volcano: meters " .. tag .. " - relic " .. tostring(ev.relicSrc or "NOT FOUND")
                .. " · pressure " .. tostring(ev.pressureSrc or "NOT FOUND") .. "  (all candidates: workspace/bff_volcano_probe.txt)")
        end

        -- ---------- the golems ----------
        S.tried = setmetatable({}, { __mode = "k" })     -- model -> when holding it was first tried
        S.cageDest = setmetatable({}, { __mode = "k" })  -- model -> where the holder last put it

        -- Held = a write on it (the magnet's or the holder's) stuck, just now.
        local function golemHeld(e)
            local t = P.heldAt[e.model]
            return t ~= nil and os.clock() - t < 0.6
        end
        -- Not ours to move: tried for 1.5 s, never stuck.
        local function golemWild(e)
            local t = S.tried[e.model]
            return t ~= nil and os.clock() - t > 1.5 and not golemHeld(e)
        end

        -- The fight's pile: a golem that cannot be held first, where it stands
        -- (it is on the relic); else the held ones, at the cage.
        -- The event runs: its own switch, or the Prehistoric hunt (the loop).
        local function volcanoOn()
            return CFG.Volcano or (CFG.Hunt and CFG.HuntKind == "prehistoric")
        end
        S.volcanoOn = volcanoOn

        local function golemBuild()
            local now = os.clock()
            local all = liveEnemies(GOLEMS)
            local mine, wild = {}, {}
            for _, e in ipairs(all) do
                if S.seen then S.seen[e.model] = e.hum end
                if golemWild(e) then table.insert(wild, e) else table.insert(mine, e) end
            end
            local _, r = parts()
            local from = r and r.Position or Vector3.new(0, 0, 0)
            local cage = S.ev and S.ev.cage
            local function at(x) return x.root.Position end
            if not (CFG.Magnet and cage) then
                if #all == 0 then return {}, nil, false end
                local e = nearestOf(all, from, at)
                return { e }, e.root.Position, true
            end
            if #wild > 0 then
                local e = nearestOf(wild, from, at)
                return { e }, e.root.Position, true
            end
            if #mine > 0 then
                table.sort(mine, function(a, b)
                    return (a.root.Position - cage).Magnitude < (b.root.Position - cage).Magnitude
                end)
                local cap = math.max(1, math.floor(CFG.GrabMax or 30))
                while #mine > cap do table.remove(mine) end
                for _, e in ipairs(mine) do S.tried[e.model] = S.tried[e.model] or now end
                return mine, cage, false
            end
            return {}, nil, false
        end

        local function eventOn(isle) return isle ~= nil and isle:GetAttribute("IsMinigameActive") == true end

        -- What is live now, and what goes first.
        local function situation(isle, ev)
            local vents = liveVents(isle)
            local free, held = {}, {}
            for _, e in ipairs(liveEnemies(GOLEMS)) do
                if S.seen then S.seen[e.model] = e.hum end      -- counted when it dies
                if golemHeld(e) then table.insert(held, e) else table.insert(free, e) end
            end
            readMeters(isle, ev)
            local pick = defendPick({
                vent = #vents > 0, free = #free > 0, held = #held > 0,
                relic = ev.relicPct, pressure = ev.pressurePct,
                relicMin = tonumber(CFG.RelicMin) or 90, pressureMax = tonumber(CFG.PressureMax) or 70,
            })
            return pick, vents, free, held
        end

        local GOLEM_CUR = {
            name = "Lava Golem", build = golemBuild,
            keepHeld = true,             -- never put back: back = on the relic
            m1Weapon = function() return CFG.GolemWeapon end,   -- P.m1Of
            -- The fight ends the moment something else goes first (a vent
            -- while every golem is held), or the event or the switch ends.
            breakIf = function()
                if not (volcanoOn() and P.running) then return true end
                local isle = island()
                local ev = S.ev
                if not (eventOn(isle) and ev) then return true end
                return (situation(isle, ev)) ~= "golem"
            end,
        }
        S.GOLEM_CUR = GOLEM_CUR

        -- THE HOLDER: every frame of the event, every golem not in the fight's
        -- pile is put on its spot in the air over the cage, frozen there.
        -- A write that stuck since the last frame = held (P.heldAt).
        local GOLDEN = math.pi * (3 - math.sqrt(5))
        local function cageTick()
            local ev = S.ev
            if not (P.running and not P.handsOff and volcanoOn() and CFG.Magnet and ev and ev.cage and ev.active) then
                return
            end
            local now = os.clock()
            if now - (S.simAt or 0) > 1 then
                S.simAt = now
                if sethiddenproperty then pcall(sethiddenproperty, player, "SimulationRadius", math.huge) end
            end
            local inPile = {}
            if pileActive and pileCur == GOLEM_CUR then
                for _, e in ipairs(pile) do inPile[e.model] = true end
            end
            local i = 0
            for _, e in ipairs(liveEnemies(GOLEMS)) do
                if not inPile[e.model] then
                    i += 1
                    S.tried[e.model] = S.tried[e.model] or now
                    local prev = S.cageDest[e.model]
                    if prev and (e.root.Position - prev).Magnitude < 4 then P.heldAt[e.model] = now end
                    local a = i * GOLDEN
                    local dest = ev.cage + Vector3.new(math.cos(a) * 8, 0, math.sin(a) * 8)
                    pcall(function()
                        local hum = e.hum
                        if hum.WalkSpeed ~= 0 or not hum.PlatformStand then
                            hum.WalkSpeed, hum.JumpPower, hum.PlatformStand = 0, 0, true
                        end
                        e.root.CFrame = CFrame.new(dest)
                        e.root.AssemblyLinearVelocity = Vector3.zero
                        e.root.AssemblyAngularVelocity = Vector3.zero
                    end)
                    S.cageDest[e.model] = dest
                end
            end
            ev.caged = i
        end
        do
            local conn
            conn = RunService.Heartbeat:Connect(function()
                if _G.BFF ~= P then conn:Disconnect() return end
                pcall(cageTick)
            end)
        end

        local function letGolemsGo()
            if pileCur == GOLEM_CUR then releasePile() end
        end

        local function countGolems(ev)
            for m, hum in pairs(S.seen) do
                if hum.Health <= 0 then
                    S.seen[m] = nil
                    ev.golems += 1
                    S.tally.golems += 1
                elseif not m.Parent then
                    S.seen[m] = nil
                end
            end
        end

        -- ---------- the vents ----------
        -- The weapons you carry, fruit first, then melee, sword, gun.
        local function ventTools()
            local list = toolNames()
            table.sort(list, function(a, b)
                local ra, rb = VENT_RANK[toolType(a)] or 9, VENT_RANK[toolType(b)] or 9
                if ra ~= rb then return ra < rb end
                return a.Name < b.Name
            end)
            return list
        end

        -- WHICH KEY CLOSES VENTS, learned: key -> { casts, closed }. A cast
        -- whose vent goes out within 1.2 s closed it. Order: keys that closed
        -- one (best rate first), then untried, then tried < 4 times, then the
        -- ones that never did - still fired when nothing else is ready.
        S.learn = {}
        local function keyScore(key, learn)
            local L = (learn or S.learn)[key]
            if not L or L.casts == 0 then return 1 end
            if L.closed > 0 then return 2 + L.closed / L.casts end
            if L.casts < 4 then return 0.5 end
            return 0
        end
        S.keyScore = keyScore
        -- (S.castAt, below: the ember hunt breaks trees with it.)

        -- A skill whose bar did not start after the key is not one this weapon
        -- has (or not unlocked): left out for 30 s.
        local ventSkip = {}
        local function aimOn(v, secs)
            P.aimAt = v.pos
            P.aimPart = v.part
            aimUntil = os.clock() + secs
        end
        local function aimOff()
            aimUntil = 0
            P.aimAt, P.aimPart = nil, nil
        end
        -- Did the vent (or v.alive's thing: a tree) go within `secs`?
        local function watchClosed(v, secs)
            local function live()
                -- A sea beast (SEA EVENTS): its HP went down = the move landed.
                if v.dropped and v.dropped() then return false end
                if v.alive then return v.alive() end
                return ventLive(v.model)
            end
            local t0 = os.clock()
            repeat
                if not live() then return true end
                task.wait(0.1)
            until os.clock() - t0 >= secs
            return not live()
        end
        local function credit(key, closed, learn)
            learn = learn or S.learn
            local L = learn[key] or { casts = 0, closed = 0 }
            learn[key] = L
            L.casts += 1
            if closed then L.closed += 1 end
        end
        -- A sea beast (SEA EVENTS) brings its own: v.keys / v.keyOn (Z-F and
        -- its switches), v.mark (its HP before each action), v.dropped (went
        -- down since), v.m1Tool (whose M1 to swing), v.m1Watch (seconds).
        local function ventCast(v, rotated)
            local pos = v.pos
            local now = os.clock()
            local function aimIt()
                RunService.Heartbeat:Wait()
                -- P.aimAt: a moving target's live body (SEA EVENTS keeps it on it).
                local at = P.aimAt or pos
                pcall(aimSwapIn, at, at)
            end
            local cands = {}
            for ti, t in ipairs(ventTools()) do
                for ki, k in ipairs(v.keys or VENT_KEYS) do
                    -- v.toolOk: a transformed fruit takes only its own moves (SEA EVENTS).
                    if (v.keyOn or CFG.VentKeys or {})[k] and (not v.toolOk or v.toolOk(t.Name)) then
                        -- v.suffix: " (form)" - a transformed fruit's moves learned apart.
                        local key = t.Name .. " " .. k .. (v.suffix or "")
                        table.insert(cands, { tool = t, k = k, key = key, score = keyScore(key, v.learn), order = ti * 10 + ki })
                    end
                end
            end
            table.sort(cands, function(a, b)
                if a.score ~= b.score then return a.score > b.score end
                return a.order < b.order
            end)
            for _, c in ipairs(cands) do
                if now >= (ventSkip[c.key] or 0) and skillReady(c.tool.Name, c.k)
                    and equip(c.tool.Name) and barReady(c.tool.Name, c.k) ~= false then
                    local w = CFG.Weapons[c.tool.Name]
                    local hold = (w and w.hold and w.hold[c.k]) or 0.05
                    aimOn(v, hold + (CFG.CastWait or 0.45) + 1.5)
                    if v.mark then v.mark() end
                    holdKey(KEYCODE[c.k], hold, aimIt)
                    cdOf(c.tool.Name, c.k).lastCast = os.clock()
                    stats.casts += 1
                    task.wait(CFG.CastWait or 0.45)
                    local fired = barReady(c.tool.Name, c.k) ~= true
                    local closed = watchClosed(v, 0.75)
                    aimOff()
                    if not fired then ventSkip[c.key] = os.clock() + 30 end
                    credit(c.key, closed, v.learn)
                    if not v.learn then S.lastVent = c.key end
                    return c.key, closed
                end
            end
            -- Nothing ready: a rested sword / gun from your inventory, once.
            local rot = (P :: any).rotate
            -- (v.noRotate: a fight that takes no sword / gun - SEA EVENTS.)
            if not rotated and not (v.noRotate and v.noRotate()) and rot and rot(true) then return ventCast(v, true) end
            -- A thing only blasts break (v.noM1, the ember hunt's trees): no
            -- plain M1 - wait for a key. nil key = nothing was fired.
            if v.noM1 then
                task.wait(0.3)
                return nil, false
            end
            -- Still nothing: an aimed M1 with what is in hand (Skull Guitar,
            -- Bazooka, Cannon and Gravity close vents with M1 - the wiki). A
            -- sea beast: the weapon whose M1 hurt it (v.m1Tool) in hand first.
            local want = v.m1Tool and v.m1Tool()
            if want then equip(want) end
            local held = heldTool()
            local key = "M1 " .. (held and held.Name or "(empty hand)") .. (v.suffix or "")
            local cam = workspace.CurrentCamera
            if cam then
                aimOn(v, 1.2)
                if v.mark then v.mark() end
                aimPixel = cam.ViewportSize * 0.5
                aimIt()
                pressM1()
                aimPixel = nil
            end
            local closed = watchClosed(v, v.m1Watch or 0.3)
            aimOff()
            credit(key, closed, v.learn)
            if not v.learn then S.lastVent = key .. " (every key cooling)" end
            task.wait(0.05)
            return key, closed
        end
        S.ventCast = ventCast

        -- ---------- the gun M1 at the vents ----------
        -- Skull Guitar first (its M1 has Destructible Physics - the wiki;
        -- user: "the skull guitar M1 ... really useful"), then Bazooka, Cannon.
        local VENT_M1_GUNS = { "Skull Guitar", "Bazooka", "Cannon" }
        S.gunWay = {}        -- [gun] = "remote" | "click" | "both" (Skull Guitar: proven by its energy)
        S.gunProbe = {}
        local function carriedTool(name)
            for _, t in ipairs(toolNames()) do
                if t.Name == name then return t end
            end
            return nil
        end
        local function ventGun()
            for _, n in ipairs(VENT_M1_GUNS) do
                if carriedTool(n) then return n end
            end
            return nil
        end
        S.ventGun = ventGun
        -- Not carried: the first of them in your inventory, into your hands.
        local function loadVentGun()
            if ventGun() then return end
            local has, load = (P :: any).invHas, (P :: any).loadItem
            if not (has and load) then return end
            for _, n in ipairs(VENT_M1_GUNS) do
                if has(n) then
                    if load(n) then print("[NexusStella] volcano: " .. n .. " loaded from your inventory for the vents") end
                    return
                end
            end
        end
        local function energy()
            local ok, e = pcall(function()
                local ch = player.Character
                local v = ch and ch:FindFirstChild("Energy")
                return v and tonumber(v.Value)
            end)
            return ok and e or nil
        end
        -- The gun to use on this vent, or nil = the skills: switch off, none
        -- carried, energy low in the last 5 s, or 6 tries of it closed nothing.
        -- learn = whose table judges it (the trees keep their own).
        local function gunForVents(learn)
            if not CFG.VentGuitar then return nil end
            local g = ventGun()
            if not g then return nil end
            if os.clock() - (S.lowEnergyAt or -100) < 5 then return nil end
            local L = (learn or S.learn)[g .. " M1"]
            if L and L.casts >= 6 and L.closed == 0 then return nil end
            return g
        end

        -- Shots at the vent, stood still, for VentM1Time or until it goes.
        -- Skull Guitar: its tool's RemoteEvent ("TAP", the vent) - the public
        -- hubs' gun fast attack; the first shots are checked against its
        -- energy (20 a shot): spent = the remote fires; not = the aimed click
        -- from then on; energy not readable = both. Other guns: the aimed click
        -- (silent aim + the camera on the vent). true closed.
        local function gunM1(v, name)
            if not equip(name) then return name .. " M1", false end
            local tool = carriedTool(name)
            local re = nil
            if name == "Skull Guitar" and tool then
                local okR, r = pcall(function() return tool:FindFirstChild("RemoteEvent") end)
                re = okR and r or nil
            end
            local key = name .. " M1"
            local function aimIt()
                RunService.Heartbeat:Wait()
                pcall(aimSwapIn, v.pos, v.pos)
            end
            local t0, closed, low = os.clock(), false, false
            aimOn(v, (CFG.VentM1Time or 3) + 1)
            while os.clock() - t0 < (CFG.VentM1Time or 3) do
                local e0 = energy()
                if e0 and e0 < 20 then
                    S.lowEnergyAt = os.clock()
                    low = true
                    break
                end
                local way = S.gunWay[name] or (re and "probe" or "click")
                if re and way ~= "click" then
                    pcall(function() re:FireServer("TAP", v.pos) end)
                end
                if not re or way == "click" or way == "both" then
                    local cam = workspace.CurrentCamera
                    if cam then
                        aimPixel = cam.ViewportSize * 0.5
                        aimIt()
                        pressM1()
                        aimPixel = nil
                    end
                end
                stats.casts += 1
                task.wait(CFG.VentM1Every or 0.3)
                if re and way == "probe" then
                    local e1 = energy()
                    if not (e0 and e1) then
                        S.gunWay[name] = "both"
                    elseif e1 < e0 - 5 then
                        S.gunWay[name] = "remote"
                        print("[NexusStella] volcano: " .. name .. " M1 by its remote - it fires")
                    else
                        S.gunProbe[name] = (S.gunProbe[name] or 0) + 1
                        if S.gunProbe[name] >= 3 then
                            S.gunWay[name] = "click"
                            print("[NexusStella] volcano: " .. name .. "'s remote spent no energy in 3 shots - the aimed click")
                        end
                    end
                end
                if not (v.alive and v.alive() or (not v.alive and ventLive(v.model))) then
                    closed = true
                    break
                end
            end
            aimOff()
            credit(key, closed, v.learn)
            S.lastVent = low and (key .. " - energy low, the skills for a moment")
                or (key .. " (" .. tostring(S.gunWay[name] or "probing") .. ")")
            return key, closed
        end

        local function patchVent(ev, v, myEpoch)
            local stand = standFor(v.pos, ev.centre or v.pos, CFG.VentDistance or 12)
            ev.note = string.format("closing a vent  ·  %d closed  ·  %d golems down", ev.vents, ev.golems)
            say(ev.note)
            local _, r = parts()
            if not r then return end
            if (r.Position - stand).Magnitude > 4 then
                safeFly(stand, ev.isle, nil, myEpoch, { face = v.pos })
                if stale(myEpoch) then return end
            end
            lockAt(stand, v.pos)
            local key, closed
            local gun = gunForVents()
            if gun then key, closed = gunM1(v, gun) end
            if not closed and not gun then key, closed = ventCast(v) end
            if closed then
                ev.vents += 1
                S.tally.vents += 1
                print(string.format("[NexusStella] volcano: vent closed by %s  ·  %d this event", tostring(key), ev.vents))
            end
        end

        -- Lava on the volcano kills; the hubs take it off the client. The
        -- vents, the relic, the prompt, the eggs and the cave door stay.
        local function clearLava(isle)
            local c = core(isle)
            local il = c and c:FindFirstChild("InteriorLava")
            if il then pcall(function() il:Destroy() end) end
            local keep = {}
            for _, n in ipairs({ "VolcanoRocks", "PrehistoricRelic", "ActivationPrompt", "SpawnedDragonEggs" }) do
                local x = c and c:FindFirstChild(n)
                if x then table.insert(keep, x) end
            end
            local tt = isle:FindFirstChild("TrialTeleport")
            if tt then table.insert(keep, tt) end
            for _, d in ipairs(isle:GetDescendants()) do
                if d:IsA("BasePart") and string.find(string.lower(d.Name), "lava", 1, true) then
                    local kept = false
                    for _, k in ipairs(keep) do
                        if d:IsDescendantOf(k) then kept = true break end
                    end
                    if not kept then pcall(function() d:Destroy() end) end
                end
            end
        end

        -- The island's lava off your client, at most every 2 s - from the
        -- moment it streams in, not only once the event runs.
        function S.lavaOff(isle)
            if os.clock() - (S.lavaAt or 0) > 2 then
                S.lavaAt = os.clock()
                pcall(clearLava, isle)
            end
        end

        -- ---------- WHAT YOU HAVE: the game's own count ----------
        -- (user, 2026-10-07: bones and an egg "picked" never reached the
        -- inventory - the pick was judged by the bone VANISHING, the egg's
        -- prompt going.) A pick counts only when the game's count goes up.
        -- The game keeps your items in ItemReplicationService (decompile
        -- v4623, 2026-10-05): Net "RF/GetAllItemValues" answers every
        -- { Key, ItemId, Value } you own, "RE/OnItemValueChanged" pushes each
        -- change; a count is Key "Quantity". CommF_("getInventory") is the
        -- legacy path (on the user's client it answered nothing, even 3 min
        -- after a join - 2026-10-06 logs) - the fallback. Ids: the game's
        -- Economy.ItemId.RawSource. Bones and the egg are stored materials,
        -- straight into the inventory, never held (user, 2026-10-07: "same
        -- as Mirror Fractal") - the material ids only.
        local ITEM_IDS = {
            ["Dinosaur Bones"] = { 585 }, ["Dragon Egg"] = { 565 },
            ["Volcanic Magnet"] = { 550 }, ["Blaze Ember"] = { 587 }, ["Scrap Metal"] = { 566 },
        }
        local LOOT = { "Dinosaur Bones", "Dragon Egg" }
        local LOOT_FILE = "NexusStella/loot.json"
        S.LOOT = LOOT

        -- Pure (tools/sea_test.py): { [ItemId] = quantity } off the game's
        -- item-value list.
        local function qtyOf(list)
            local q = {}
            for _, it in pairs(list) do
                if type(it) == "table" and it.Key == "Quantity" then
                    local id = tonumber(it.ItemId)
                    if id then q[id] = (q[id] or 0) + (tonumber(it.Value) or 0) end
                end
            end
            return q
        end

        -- The game's push, kept: S.qty stays current between full reads.
        task.spawn(function()
            local re = netRemote("RE", "OnItemValueChanged")
            if not re then return end
            local conn
            conn = re.OnClientEvent:Connect(function(items)
                if _G.BFF ~= P then conn:Disconnect() return end
                if type(items) ~= "table" or not S.qty then return end
                for _, it in pairs(items) do
                    if type(it) == "table" and it.Key == "Quantity" then
                        local id = tonumber(it.ItemId)
                        if id then S.qty[id] = tonumber(it.Value) or 0 end
                    end
                end
            end)
        end)

        -- A full read from the server. false = could not (S.invWhy says why).
        local function readQty()
            S.qtyTry = os.clock()
            local rf = netRemote("RF", "GetAllItemValues")
            if not rf then
                S.invWhy = "no GetAllItemValues remote"
                return false
            end
            local ok, list = pcall(function() return rf:InvokeServer() end)
            if ok and type(list) == "table" then
                S.qty, S.qtyRead, S.invSrc = qtyOf(list), os.clock(), "the game's item list"
                return true
            end
            S.invWhy = "GetAllItemValues gave " .. (ok and ("a " .. type(list)) or ("an error: " .. tostring(list)))
            return false
        end
        -- The legacy list; nil when its last ask gave nothing.
        local function readLegacy()
            S.legacyTry = os.clock()
            local cf = commF()
            local ok, inv = pcall(function() return cf and cf:InvokeServer("getInventory") end)
            if not (ok and type(inv) == "table") then
                S.legacyInv = nil
                S.invWhy = tostring(S.invWhy) .. "  ·  getInventory gave "
                    .. (ok and ("a " .. type(inv)) or ("an error: " .. tostring(inv)))
                return
            end
            S.legacyInv, S.invSrc = inv, "getInventory (legacy)"
        end
        local function legacyCount(inv, names)
            local out = {}
            for _, n in ipairs(names) do out[n] = 0 end
            for _, it in pairs(inv) do
                if type(it) == "table" and out[it.Name] ~= nil then
                    out[it.Name] += tonumber(it.Count) or 1
                end
            end
            return out
        end

        -- { [name] = count } of `names`, or nil (unreadable - S.invWhy). fresh
        -- = asked of the server now; else the last full read, kept current by
        -- the game's pushes. Not fresh, the server is asked at most every 2 s
        -- (either list) - never a remote a frame.
        function S.have(names, fresh)
            local now = os.clock()
            if fresh or ((not S.qtyRead or now - S.qtyRead > 5) and now - (S.qtyTry or -99) >= 2) then
                readQty()
            end
            if S.qtyRead then
                local out = {}
                for _, n in ipairs(names) do
                    local sum = 0
                    for _, id in ipairs(ITEM_IDS[n] or {}) do sum += (S.qty[id] or 0) end
                    out[n] = sum
                end
                return out
            end
            if fresh or now - (S.legacyTry or -99) >= 2 then readLegacy() end
            return S.legacyInv and legacyCount(S.legacyInv, names) or nil
        end
        -- The count as last known - no call to the server (the panel).
        function S.peek(name)
            if not S.qtyRead then return nil end
            local sum = 0
            for _, id in ipairs(ITEM_IDS[name] or {}) do sum += (S.qty[id] or 0) end
            return sum
        end
        -- An item whose id is only known at run time (the Halloween hunt's
        -- Spooky Token, read off Economy.ItemId.RawSource): counted from now.
        function S.addIds(name, ids)
            if type(ids) == "table" and #ids > 0 then ITEM_IDS[name] = ids end
        end

        -- Waits up to `secs` for the game's count of `name` to go over
        -- `before` (giveUp() = stop early). -> the count now (nil =
        -- unreadable), and whether it went up.
        local function gained(name, before, secs, myEpoch, giveUp)
            local t0 = os.clock()
            while os.clock() - t0 < secs and not stale(myEpoch) do
                local h = S.have({ name }, false)
                local now = h and h[name]
                if before and now and now > before then return now, true end
                if giveUp and giveUp(os.clock() - t0) then break end
                task.wait(0.15)
            end
            local h = S.have({ name }, true)       -- once more, from the server itself
            local now = h and h[name]
            return now, (before ~= nil and now ~= nil and now > before)
        end

        -- ---------- a fruit from the event ----------
        -- (user, 2026-10-31): now and then the Dragon Egg's roll gives the
        -- Dragon FRUIT, a physical one, into your backpack - the Dragon Egg
        -- count does not move. The fruits you carry: { [tool] = true }.
        local function fruitsWithYou()
            local s = {}
            local holders = { player:FindFirstChild("Backpack"), player.Character }
            for i = 1, 2 do
                local h = holders[i]
                for _, t in ipairs(h and h:GetChildren() or {}) do
                    if P.isPhysicalFruit(t) then s[t] = true end
                end
            end
            return s
        end
        S.fruitsWithYou = fruitsWithYou
        local function newFruits(had)
            local out = {}
            for t in pairs(fruitsWithYou()) do
                if not had[t] then table.insert(out, t) end
            end
            return out
        end

        -- BEFORE THE RESPAWN AND THE HOP: every fruit that came during this
        -- island's event (not carried when it began), and every one too good
        -- to lose (CFG.FruitKeepValue), stored and confirmed (P.fruitSecure).
        -- One that cannot be stored: tried again every 20 s, and true = still
        -- with you - no respawn (a death with it), no hop (a hop loses it).
        function S.secureFruits(ev)
            if os.clock() < (ev.secureAt or 0) then
                for t in pairs(ev.unsecured or {}) do
                    if fruitsWithYou()[t] then return true end
                end
                return false
            end
            local left, names = {}, {}
            for t in pairs(fruitsWithYou()) do
                local o = t:GetAttribute("OriginalName")
                o = (type(o) == "string" and o) or P.fruitOrig(t.Name) or t.Name
                local came = ev.fruitsBefore ~= nil and not ev.fruitsBefore[t]
                if came or P.isKeeper(o, CFG.FruitKeepValue) then
                    local ok = P.fruitSecure and P.fruitSecure(t, came and "volcano" or "carried")
                    if not ok then
                        left[t] = true
                        table.insert(names, o)
                    end
                end
            end
            ev.unsecured = left
            if #names == 0 then return false end
            ev.secureAt = os.clock() + 20
            ev.note = table.concat(names, ", ") .. " could not be stored - no respawn, no hop; trying again every 20 s"
            notify(table.concat(names, ", ") .. " NOT stored - staying in this server")
            return true
        end

        -- ---------- the loot ----------
        local function bonesLying(isle)
            local c = posOf(isle)
            local out = {}
            for _, d in ipairs(workspace:GetChildren()) do
                if d.Name == "DinoBone" and not S.boneSkip[d] then
                    local p = d:IsA("BasePart") and d or d:FindFirstChildWhichIsA("BasePart", true)
                    if p and (not c or (p.Position - c).Magnitude < 3000) then
                        table.insert(out, { inst = d, part = p })
                    end
                end
            end
            return out
        end
        local function eggPrompt(isle)
            local se = core(isle) and core(isle):FindFirstChild("SpawnedDragonEggs")
            for _, d in ipairs(se and se:GetDescendants() or {}) do
                if d:IsA("ProximityPrompt") and d.Enabled and not S.eggSkip[d] then return d end
            end
            return nil
        end

        local function counted()
            return tostring(player:GetAttribute("PrehistoricIslandParticipant") == true)
        end
        local function lootText(h)
            if not h then return "not readable (" .. tostring(S.invWhy) .. ")" end
            return string.format("%d Dinosaur Bones, %d Dragon Egg", h["Dinosaur Bones"] or 0, h["Dragon Egg"] or 0)
        end
        S.lootText = lootText

        local function lootStep(isle, ev, myEpoch)
            local _, r = parts()
            if not r then return end
            ev.base = ev.base or S.have(LOOT, true)            -- what you had before the first pick
            local bones = bonesLying(isle)
            if #bones > 0 then
                local bn = nearestOf(bones, r.Position, function(x) return x.part.Position end)
                ev.note = string.format("picking up dinosaur bones  ·  %d lying", #bones)
                say(ev.note)
                local h0 = S.have({ "Dinosaur Bones" }, true)
                local before = h0 and h0["Dinosaur Bones"]
                flyTo(bn.part.Position)
                local onAt = os.clock()
                task.wait(0.3)
                lockAt(bn.part.Position + UP * 2)
                local now, up = gained("Dinosaur Bones", before, 2, myEpoch)
                -- Slowly (user, 2026-10-10): BoneMin..BoneMax s on each bone.
                local lo = math.max(tonumber(CFG.BoneMin) or 0.5, 0)
                local hi = math.max(tonumber(CFG.BoneMax) or 1, lo)
                local dwell = lo + math.random() * (hi - lo)
                while os.clock() - onAt < dwell and not stale(myEpoch) do task.wait(0.05) end
                if up then
                    local n = now - before
                    ev.bones += n
                    S.tally.bones += n
                    ev.lastPickAt = os.clock()
                    S.boneSkip[bn.inst] = true             -- yours: never again, gone or not
                    print(string.format("[NexusStella] loot: Dinosaur Bones %d -> %d - in your inventory", before, now))
                elseif bn.inst.Parent then
                    local n = (S.boneTries[bn.inst] or 0) + 1
                    S.boneTries[bn.inst] = n
                    if n >= 3 then S.boneSkip[bn.inst] = true end
                elseif before == nil then
                    ev.bonesUnread = (ev.bonesUnread or 0) + 1
                    ev.lastPickAt = os.clock()
                    print("[NexusStella] loot: a bone went - your inventory is not readable here, NOT confirmed ("
                        .. tostring(S.invWhy) .. ")")
                else
                    ev.bonesGone = (ev.bonesGone or 0) + 1
                    print(string.format("[NexusStella] loot: a bone went but your Dinosaur Bones stayed %d - NOT given to you"
                        .. " (counted by the game: %s)%s", before, counted(),
                        (before >= 99) and " - 99 is the most you can hold" or ""))
                end
                return
            end
            local pp = eggPrompt(isle)
            if pp then
                local at = posOf(pp.Parent)
                ev.note = "the Dragon Egg"
                say(ev.note)
                local h0 = S.have({ "Dragon Egg" }, true)
                local before = h0 and h0["Dragon Egg"]
                local had = fruitsWithYou()
                if at then flyTo(at + UP * 3) end
                if stale(myEpoch) then return end
                if at then lockAt(at + UP * 3) end         -- still, right here, the whole pickup
                holdPrompt(pp, myEpoch)
                local pressAt = os.clock()
                local stay = math.max(tonumber(CFG.EggStay) or 4, 0)
                -- Stay by it while the game hands it over (its pickup plays);
                -- a prompt still there after 2.5 s = it was not taken.
                local now, up = gained("Dragon Egg", before, math.max(6, stay + 2), myEpoch, function(t)
                    return t > 2.5 and pp.Parent ~= nil and pp.Enabled
                end)
                -- ITS ANIMATION (user, 2026-10-10: ~3 s into the inventory;
                -- moved before it ends = not yours): stood still EggStay s
                -- after E, the count up or not. Prompt still on = not taken.
                if not (pp.Parent and pp.Enabled) then
                    while os.clock() - pressAt < stay and not stale(myEpoch) do task.wait(0.1) end
                end
                -- THE EGG'S ROLL: a fruit in your backpack that was not there
                -- before E - stored at once, confirmed (P.fruitSecure).
                local came = newFruits(had)
                for _, t in ipairs(came) do
                    S.eggSkip[pp] = true
                    ev.fruits = (ev.fruits or 0) + 1
                    ev.lastPickAt = os.clock()
                    print("[NexusStella] loot: the Dragon Egg gave a FRUIT - " .. t.Name .. " - storing it now")
                    notify(t.Name .. " from the Dragon Egg! Storing it")
                    if P.fruitSecure then P.fruitSecure(t, "volcano egg") end
                end
                if up then
                    ev.eggs += 1
                    S.tally.eggs += 1
                    ev.lastPickAt = os.clock()
                    S.eggSkip[pp] = true
                    notify("Dragon Egg - in your inventory!")
                    print(string.format("[NexusStella] loot: Dragon Egg %d -> %d - in your inventory", before, now))
                elseif #came > 0 then
                    ev.note = "the egg gave a fruit, not an egg"           -- said and stored above
                elseif pp.Parent and pp.Enabled then
                    local n = (S.eggTries[pp] or 0) + 1
                    S.eggTries[pp] = n
                    if n >= 2 then
                        S.eggSkip[pp] = true
                        ev.note = "the egg will not come - it needs the Dragon Tether, a hit on a golem or vent, and the relic over 90%"
                        print("[NexusStella] volcano: " .. ev.note)
                    end
                elseif before == nil then
                    S.eggSkip[pp] = true
                    ev.eggUnread = true
                    ev.lastPickAt = os.clock()
                    print("[NexusStella] loot: the egg's prompt went - your inventory is not readable here, NOT confirmed ("
                        .. tostring(S.invWhy) .. ")")
                else
                    S.eggSkip[pp] = true
                    ev.eggGone = true
                    print(string.format("[NexusStella] loot: the egg's prompt went but your Dragon Egg stayed %d - NOT given to you"
                        .. " (counted by the game: %s)", before, counted()))
                end
            end
        end

        -- The loot over: the game's count now, said; written for the next
        -- server to check (S.checkLastLoot there).
        local function lootDone(ev)
            local h = S.have(LOOT, true)
            local b = ev.base or {}
            local function arrow(n)
                local x, y = b[n], h and h[n]
                if not (x and y) then return string.format("%s %s", n, y and tostring(y) or "not readable") end
                return string.format("%s %d -> %d (%+d)", n, x, y, y - x)
            end
            ev.final = h
            print(string.format("[NexusStella] volcano: DONE - %d bones, %d egg  ·  %s  ·  %s%s", ev.bones, ev.eggs,
                arrow("Dinosaur Bones"), arrow("Dragon Egg"),
                (((ev.bonesGone or 0) > 0) or ev.eggGone) and "  ·  some went WITHOUT reaching your inventory" or ""))
            if h and writefile then
                pcall(writefile, LOOT_FILE, string.format("bones=%d;eggs=%d;at=%d;job=%s",
                    h["Dinosaur Bones"], h["Dragon Egg"], os.time(), tostring(game.JobId)))
            end
        end

        -- THE LAST SERVER'S LOOT, checked here (user, 2026-10-07: progress
        -- lost). Less here than the last server's game said when it was left
        -- = it was not saved: said, and the Prehistoric hunt stops (the user
        -- decides - "stay after the loot" on the Sea page is the lever).
        function S.checkLastLoot()
            if not readfile then return end
            local ok, s = pcall(readfile, LOOT_FILE)
            if not ok or type(s) ~= "string" or s == "" then return end
            local b, e, at, job = string.match(s, "^bones=(%d+);eggs=(%d+);at=(%d+);job=(.*)$")
            b, e, at = tonumber(b), tonumber(e), tonumber(at)
            if not (b and e and at) then return end
            if job == tostring(game.JobId) then return end          -- a reload in the same server
            if writefile then pcall(writefile, LOOT_FILE, "") end   -- checked once
            if os.time() - at > 1800 then return end                -- old: not this hop
            local h = nil
            for _ = 1, 40 do
                if _G.BFF ~= P then return end
                h = S.have(LOOT, true)
                if h then break end
                task.wait(1)
            end
            if not h then
                S.lootCheck = "the last server's loot NOT checked - your inventory is not readable here ("
                    .. tostring(S.invWhy) .. ")"
                print("[NexusStella] loot: " .. S.lootCheck)
                return
            end
            local hb, he = h["Dinosaur Bones"], h["Dragon Egg"]
            if hb < b or he < e then
                S.lootCheck = string.format("LOST ON THE HOP - the last server had %d Dinosaur Bones, %d Dragon Egg; "
                    .. "here %d and %d. The game did not save them. Prehistoric hunt stopped - raise \"stay after "
                    .. "the loot\" (Sea page)", b, e, hb, he)
                print("[NexusStella] loot: " .. S.lootCheck)
                notify("Loot LOST on the hop - the hunt stopped (Sea page)")
                if CFG.Hunt and CFG.HuntKind == "prehistoric" then
                    P.setHunt(false)
                    task.defer(function() pcall((P :: any).stop) end)
                end
            else
                S.lootCheck = string.format("the last server's loot is here: %d Dinosaur Bones, %d Dragon Egg - saved", hb, he)
                print("[NexusStella] loot: " .. S.lootCheck)
            end
        end

        local function startEvent(isle, ev, myEpoch)
            local pp, at = promptOf(isle)
            if not (pp and at) then return end
            ev.note = "starting the event at the relic"
            say(ev.note)
            safeFly(at + UP * 3, isle, nil, myEpoch)
            if stale(myEpoch) then return end
            local function cameOn(secs)
                local t0 = os.clock()
                while os.clock() - t0 < secs and not stale(myEpoch) do
                    if eventOn(isle) then
                        ev.startedAt = os.clock()
                        S.tally.events += 1
                        ev.note = "THE VOLCANO EVENT IS ON"
                        print("[NexusStella] volcano: event started")
                        return true
                    end
                    task.wait(0.2)
                end
                return false
            end
            holdPrompt(pp, myEpoch)
            if cameOn(2) or stale(myEpoch) then return end
            -- The key itself, as you would (one hub holds E 1.5 s after the
            -- prompt): standing at it, facing the skull.
            lockAt(at + UP * 3, at)
            holdKey(Enum.KeyCode.E, math.max(1.5, (tonumber(pp.HoldDuration) or 1) + 0.4))
            if cameOn(3) or stale(myEpoch) then return end
            ev.starts += 1
            ev.note = string.format("pressed the relic %d times - the event did not start (the game's own start bug?)", ev.starts)
            print("[NexusStella] volcano: " .. ev.note)
            -- The wiki: "the event does not start, even after interacting" - a
            -- known bug. Four tries: this island is given up (the hunt hops).
            if ev.starts >= 4 then
                ev.complete, ev.stuck = true, true
                print("[NexusStella] volcano: the event will not start here - giving this island up")
            end
        end

        local function defend(isle, ev, myEpoch)
            if os.clock() - (S.lavaAt or 0) > 2 then
                S.lavaAt = os.clock()
                pcall(clearLava, isle)
            end
            if not ev.dumped then
                ev.dumped = true
                pcall(dumpMeters, isle, ev, "event start")
            elseif not ev.dumped2 and ev.startedAt and os.clock() - ev.startedAt > 20 then
                ev.dumped2 = true
                pcall(dumpMeters, isle, ev, "20 s in")
            end
            local pick, vents, free, held = situation(isle, ev)
            ev.liveVents, ev.liveGolems, ev.freeGolems = #vents, #free + #held, #free
            local meters = string.format("relic %s  ·  pressure %s",
                ev.relicPct and string.format("%.0f%%", ev.relicPct) or "?",
                ev.pressurePct and string.format("%.0f%%", ev.pressurePct) or "?")
            if pick == "vent" then
                local _, r = parts()
                local from = r and r.Position or ev.centre or vents[1].pos
                patchVent(ev, nearestOf(vents, from, function(x) return x.pos end), myEpoch)
                ev.note = string.format("vents  ·  %s  ·  %d closed  ·  %d held golems", meters, ev.vents, #held)
            elseif pick == "golem" then
                activeName = "Lava Golem"
                ev.note = string.format("%s  ·  %s  ·  %d down",
                    (#free > 0) and (#free .. " golem(s) NOT held - on them first") or (#held .. " held golem(s)"),
                    meters, ev.golems)
                say(ev.note)
                fight(GOLEM_CUR, GOLEMS)
            else
                local at = ev.relic or relicPos(isle)
                if at then safeFly(at + UP * 25, isle, nil, myEpoch) end
                ev.note = string.format("event on - waiting  ·  %s  ·  %d closed  ·  %d down", meters, ev.vents, ev.golems)
                say(ev.note)
                task.wait(0.2)
            end
        end

        -- THE EVENT, one step. true = it is handling the island (nothing else
        -- runs); false = no island here, or the switch is off.
        function S.volcanoStep()
            if not volcanoOn() then
                letGolemsGo()
                return false
            end
            local isle, mk = island(), marker()
            if not (isle or mk) or (mySea() and mySea() ~= 3) then
                letGolemsGo()
                S.ev = nil
                P.keepGun = nil
                return false
            end
            -- Gone home by respawn after the loot (S.huntStep): the island is
            -- behind you, never flown back to - the hunt goes to the next server.
            local home = S.ev and S.ev.home
            if (home == "done" or home == "failed") and CFG.Hunt and CFG.HuntKind == "prehistoric"
                and (CFG.VolcanoAfter or "hop") == "hop" then
                letGolemsGo()
                P.keepGun = nil
                return false
            end
            local myEpoch = epoch
            if S.driving then stopDrive() end
            if isle then S.lavaOff(isle) end
            if not isle then
                -- Only the marker: far away. Fly there; the island streams in.
                local _, r = parts()
                local keep = tonumber(CFG.VolcanoKeepOut) or 220
                if r and (r.Position - mk).Magnitude > keep * 1.6 + 60 then
                    setState("FLY")
                    S.note = "to the Prehistoric Island (its edge - never the volcano)"
                    say(S.note)
                    safeFly(edgeOf(mk, r.Position, keep), nil, mk, epoch)
                else
                    task.wait(0.3)
                end
                return true
            end
            local ev = S.ev
            if not ev or ev.isle ~= isle then
                ev = { isle = isle, vents = 0, golems = 0, bones = 0, eggs = 0, fruits = 0, starts = 0, note = "island up",
                    fruitsBefore = fruitsWithYou() }
                S.ev = ev
                S.seen = setmetatable({}, { __mode = "k" })
                S.boneSkip, S.boneTries = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
                S.eggSkip, S.eggTries = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
            end
            if not ev.cage then
                local rel, centre = relicPos(isle), volcanoCentre(isle)
                if rel and centre then
                    ev.relic, ev.centre = rel, centre
                    ev.cage = cageSpot(rel, centre, CFG.GolemCage or 60) + UP * (tonumber(CFG.GolemLift) or 60)
                end
            end
            countGolems(ev)
            if CFG.VentGuitar and not ev.gunTried then
                ev.gunTried = true
                pcall(loadVentGun)
            end
            -- The golem weapon, from your inventory if not carried.
            local gw = CFG.GolemWeapon
            if type(gw) == "string" and gw ~= "" and not ev.swordTried then
                ev.swordTried = true
                local has, load = (P :: any).invHas, (P :: any).loadItem
                local carried = false
                for _, t in ipairs(toolNames()) do
                    if t.Name == gw then carried = true end
                end
                if carried then
                    S.golemNote = gw .. " - carried"
                elseif has and load and has(gw) then
                    local ok = load(gw)
                    S.golemNote = gw .. (ok and " - loaded from your inventory" or " - in your inventory, would not load")
                    print("[NexusStella] volcano: " .. S.golemNote)
                else
                    S.golemNote = gw .. " - not found (carried or inventory): the Attack page's M1 pick"
                    print("[NexusStella] volcano: " .. S.golemNote)
                end
            end
            P.keepGun = CFG.VentGuitar and ventGun() or nil
            local active = eventOn(isle)
            ev.active = active
            if active and not ev.startedAt then ev.startedAt = os.clock() end
            -- Once it is on: whether the game counts you (the wiki: only those
            -- there when the relic was touched get loot) and what you have
            -- before; a death during it is said (no loot after one).
            if active and not ev.saidCounted then
                ev.saidCounted = true
                ev.life = player.Character
                ev.base = ev.base or S.have(LOOT, true)
                print("[NexusStella] volcano: event on - " .. ((player:GetAttribute("PrehistoricIslandParticipant") == true)
                    and "you ARE counted by the game (PrehistoricIslandParticipant) - the bones and the egg can be yours"
                    or "you are NOT counted by the game (PrehistoricIslandParticipant off) - no bones or egg for you this time")
                    .. "  ·  you have " .. lootText(ev.base))
            end
            if active and ev.life and player.Character ~= ev.life and not ev.died then
                ev.died = true
                print("[NexusStella] volcano: you died during the event - the game gives no bones or egg after a death (wiki)")
            end
            local pp = promptOf(isle)
            local lootLeft = CFG.VolcanoLoot and not active
                and (#bonesLying(isle) > 0 or eggPrompt(isle) ~= nil)
            -- OVER: it ran here and is not on now. COMPLETE: over, nothing left
            -- to pick (8 s for the bones and the egg to come).
            if active then ev.ran = true end
            if ev.ran and not active and not ev.overAt then
                ev.overAt = os.clock()
                print(string.format("[NexusStella] volcano: event over - %d vents, %d golems down", ev.vents, ev.golems))
            end
            if ev.overAt and not ev.complete and not lootLeft and os.clock() - ev.overAt > 8 then
                -- Anything picked and the hunt about to leave the server: stay
                -- LootStay s after the last pick first, so the game saves it
                -- (user, 2026-10-07: loot lost - the loop left ~3 s after the
                -- last bone, ~10 s after the egg).
                local picked = ev.bones + ev.eggs + (ev.fruits or 0) + (ev.bonesUnread or 0) + (ev.eggUnread and 1 or 0)
                local leaving = CFG.Hunt and CFG.HuntKind == "prehistoric" and (CFG.VolcanoAfter or "hop") == "hop"
                local stay = (picked > 0 and leaving) and math.max(tonumber(CFG.LootStay) or 20, 0) or 0
                local since = os.clock() - (ev.lastPickAt or ev.overAt)
                if since < stay then
                    letGolemsGo()
                    ev.note = string.format("loot in - staying %s so the game saves it, then %sthe next server",
                        mmss(stay - since), CFG.RespawnHome and "home by respawn and " or "")
                    S.note = ev.note
                    say(ev.note)
                    setState("VOLCANO")
                    task.wait(0.5)
                    return true
                end
                ev.complete = true
                S.tally.done = (S.tally.done or 0) + 1
                lootDone(ev)
            end
            if ev.complete and (ev.stuck or (CFG.VolcanoAfter or "hop") == "hop") then
                letGolemsGo()
                if CFG.Hunt and CFG.HuntKind == "prehistoric" then
                    return false        -- the hunt hops (huntStep: E.why)
                end
                ev.note = "event done - hunt off, so no hop; holding here"
                S.note = ev.note
                say(ev.note)
                task.wait(0.5)
                return true
            end
            if ev.complete then
                -- "again": a fresh event on this island.
                ev.complete, ev.ran, ev.overAt, ev.home = false, false, nil, nil
            end
            local ph = phase(active, pp ~= nil and pp.Enabled, lootLeft)
            ev.phase = ph
            ev.counted = player:GetAttribute("PrehistoricIslandParticipant")
            setState("VOLCANO")
            activeName = "Prehistoric Island"
            if ph ~= "defend" then letGolemsGo() end
            if ph == "defend" then
                defend(isle, ev, myEpoch)
            elseif ph == "loot" then
                lootStep(isle, ev, myEpoch)
            elseif ph == "start" then
                startEvent(isle, ev, myEpoch)
            else
                local at = frontOf(isle)
                if at then safeFly(at, isle, nil, myEpoch) end
                ev.note = "island up - the event is over or not ready; holding at the relic"
                say(ev.note)
                task.wait(0.5)
            end
            S.note = ev.note
            return true
        end

        -- For the tests.
        S._t = {
            metersFrom = metersFrom, headingFor = headingFor, yawOf = yawOf, turnStep = turnStep,
            cageSpot = cageSpot, standFor = standFor, phase = phase, defendPick = defendPick,
            ventLive = ventLive, golemBuild = golemBuild, driveTick = driveTick, drive = drive,
            mirageFits = mirageFits, blueGear = blueGear, keysDown = keysDown, seatOf = seatOf,
            nextHeading = nextHeading, searchLeg = searchLeg, arcPath = arcPath, edgeOf = edgeOf,
            pctFrom = pctFrom, pctText = pctText, readMeters = readMeters, cageTick = cageTick,
            situation = situation, golemHeld = golemHeld, ventCast = ventCast,
            gunM1 = gunM1, gunForVents = gunForVents, qtyOf = qtyOf,
        }
        -- The last server's loot, checked once this one's inventory reads.
        task.defer(function() pcall(S.checkLastLoot) end)
        -- ANY THING TO BREAK (the ember hunt's trees), aimed: v = { pos, part,
        -- model, alive = fn, learn = table }. The gun M1 first (the wiki,
        -- Dragon Hunter: "Skull Guitar or Bazooka ... the m1 can break them"),
        -- else the skills of every weapon you carry; never a plain M1 (user,
        -- 2026-10-05: a fighting style's M1 does nothing to a tree). nil key =
        -- nothing fired (every key cooling).
        function S.castAt(v)
            local g = gunForVents(v.learn)
            if g then return gunM1(v, g) end
            v.noM1 = true
            return ventCast(v)
        end
    end
    build()
end

-- =========================================================
-- EMBER HUNT
-- =========================================================
-- THE BLAZE EMBER HUNT (Third Sea; HuntKind "ember"). The Dragon Hunter in
-- the Dragon Dojo (Hydra Island) gives "Hunt" quests, one at a time, no
-- limit (the wiki, 2026-10): defeat 3 Hydra Enforcers, defeat 3 Venomous
-- Assailants, or destroy 10 trees on Hydra Island. A quest drops 3 Blaze
-- Embers that drift toward you; run through one to take it. He gives
-- nothing without Dragon Talon at 500 mastery and the Dojo's Yellow Belt.
-- Two public hubs (2026) agree on the game's side:
--   Modules.Net["RF/DragonHunter"]:InvokeServer({ Context = "RequestQuest" })
--   Modules.Net["RF/DragonHunter"]:InvokeServer({ Context = "Check" })
--       -> { Text = "Defeat 3 Hydra Enforcers" / "Destroy 10 ..." }, or no Text
--   workspace.EmberTemplate (its Part)        an ember lying there
--   notification "Head back to the Dojo to complete more tasks."   done
-- THE QUEST is asked for from wherever you are (user: "remotely ... no
-- problem"). No quest that way, or one taken that way never finishes (more
-- kills than it asks, no "Head back"), = to the Dragon Hunter from then on.
-- THE TREES (user, 2026-10-04): the medium trees on the ground break, NOT
-- the two giant ones, and the bamboo maybe not. The hubs break the bamboo
-- ("Tree" / Group / "Meshes/bambootree"), so: every tree-like model on the
-- island, the giants left out by height (EmberTreeMax), bamboo LAST, and a
-- tree that stands through 8 casts is left alone for 5 min. Which key breaks
-- trees is learned (as the vents'). Every candidate is written to
-- workspace/bff_ember_trees.txt the first time - to pin the real kind.
do
    local function build()
        local M: { [string]: any } = {
            note = "off", quest = nil, kind = nil, mob = nil, need = nil,
            have = nil, haveAt = 0, progress = 0, back = false,
            mustVisit = false, visits = 0, checkAt = 0,
            tally = { quests = 0, embers = 0, trees = 0 },
            learn = {},          -- which key breaks trees: key -> { casts, closed }
            skip = setmetatable({}, { __mode = "k" }),        -- embers given up on
            treeSkip = setmetatable({}, { __mode = "k" }),    -- tree model -> until when
            treeTries = setmetatable({}, { __mode = "k" }),
            probed = false,
        }
        P.ember = M
        local HUNTER_AT = Vector3.new(5864, 1209, 810)    -- by the Dragon Hunter (redz-style hub)
        local CAMPS = {
            ["Hydra Enforcer"]     = Vector3.new(4620, 1002, 399),
            ["Venomous Assailant"] = Vector3.new(4697, 1100, 946),
        }

        -- ---------- pure (tools/ember_test.py) ----------
        -- What a Check reply asks for: kind ("defeat" | "trees" | "unknown"),
        -- the enemy, how many. nil = no quest.
        local function parseQuest(text)
            if type(text) ~= "string" or text == "" then return nil end
            local low = string.lower(text)
            local n = tonumber(string.match(text, "%d+"))
            if string.find(low, "venom", 1, true) then return "defeat", "Venomous Assailant", n or 3 end
            if string.find(low, "enforcer", 1, true) or (string.find(low, "hydra", 1, true)
                and not string.find(low, "tree", 1, true)) then
                return "defeat", "Hydra Enforcer", n or 3
            end
            if string.find(low, "tree", 1, true) or string.find(low, "destroy", 1, true) then
                return "trees", nil, n or 10
            end
            return "unknown", nil, n
        end

        -- A quest taken from afar that never finishes: more done than it asks
        -- (+3 spare) and no "Head back" = it was not really taken.
        local function remoteFailed(progress, need)
            return need ~= nil and progress >= need + 3
        end

        -- Trees in the order to break them: not too tall (the giants never
        -- break), bamboo last (user), a kind that broke one first, then nearest.
        -- t = { height, bamboo, kind, dist }; kinds = kind -> { tries, broke }.
        local function treeOrder(list, maxH, kinds)
            local out = {}
            for _, t in ipairs(list) do
                if t.height <= maxH then
                    local k = kinds[t.kind]
                    if not (k and k.tries >= 3 and k.broke == 0) then table.insert(out, t) end
                end
            end
            local function rank(t)
                local k = kinds[t.kind]
                if k and k.broke > 0 then return 0 end
                return t.bamboo and 2 or 1
            end
            table.sort(out, function(a, b)
                local ra, rb = rank(a), rank(b)
                if ra ~= rb then return ra < rb end
                return a.dist < b.dist
            end)
            return out
        end
        M.kinds = {}

        -- ---------- the game ----------
        local function hunterRF() return netRemote("RF", "DragonHunter") end
        local function check()
            local rf = hunterRF()
            if not rf then return nil end
            local ok, res = pcall(function() return rf:InvokeServer({ Context = "Check" }) end)
            if ok and type(res) == "table" and type(res.Text) == "string" and res.Text ~= "" then return res.Text end
            return nil
        end
        local function request()
            local rf = hunterRF()
            if rf then pcall(function() return rf:InvokeServer({ Context = "RequestQuest" }) end) end
        end

        local function hunterAt()
            -- Not ipairs: it stops at the first nil (no workspace.NPCs).
            local folders = { workspace:FindFirstChild("NPCs"), RS:FindFirstChild("NPCs") }
            for i = 1, 2 do
                local f = folders[i]
                local m = f and f:FindFirstChild("Dragon Hunter")
                if m then
                    local ok, p = pcall(function() return m:GetPivot().Position end)
                    if ok and p then return p end
                end
            end
            return HUNTER_AT
        end

        local function notify(text)
            pcall(function()
                game:GetService("StarterGui"):SetCore("SendNotification", {
                    Title = "Fast Farm", Text = text, Duration = 20,
                })
            end)
        end

        -- The game's notification: this quest is done. It stays on screen a
        -- while, so not believed in the first 12 s of a quest just taken.
        local function headBack()
            if os.clock() - (M.takenAt or -100) < 12 then return false end
            local ok, hit = pcall(function()
                local n = player.PlayerGui:FindFirstChild("Notifications")
                for _, d in ipairs(n and n:GetDescendants() or {}) do
                    if (d:IsA("TextLabel") or d:IsA("TextButton"))
                        and string.find(d.Text, "Head back to the Dojo", 1, true) then
                        return true
                    end
                end
                return false
            end)
            return ok and hit
        end

        local function emberCount()
            local cf = commF()
            local ok, inv = pcall(function() return cf and cf:InvokeServer("getInventory") end)
            if not (ok and type(inv) == "table") then return nil end
            local n = 0
            for _, it in pairs(inv) do
                if type(it) == "table" and it.Name == "Blaze Ember" then n = tonumber(it.Count) or 0 end
            end
            M.have, M.haveAt = n, os.clock()
            return n
        end

        local function embersLying()
            local out = {}
            for _, d in ipairs(workspace:GetChildren()) do
                if d.Name == "EmberTemplate" and not M.skip[d] then
                    local p = d:FindFirstChild("Part")
                    if p and p:IsA("BasePart") and p.Position.Y > 0 then
                        table.insert(out, { model = d, part = p })
                    end
                end
            end
            return out
        end
        P.embersLying = embersLying

        -- Onto it and stay on it (it drifts) till it goes; 8 s, else left.
        local function grabEmber(em, myEpoch)
            releasePile()
            setState("EMBER")
            M.note = "a Blaze Ember - going through it"
            say(M.note)
            local _, r = parts()
            if r and (r.Position - em.part.Position).Magnitude > 150 then
                flyTo(em.part.Position)
                if stale(myEpoch) then return end
            end
            local t0 = os.clock()
            while em.model.Parent and em.part.Parent and os.clock() - t0 < 8 and not stale(myEpoch) do
                lockAt(em.part.Position)
                task.wait(0.05)
            end
            if stale(myEpoch) then return end
            if em.model.Parent and em.part.Parent then
                M.skip[em.model] = true
                M.note = "an ember would not be taken in 8 s - left"
            else
                M.tally.embers += 1
                M.note = string.format("Blaze Ember taken  ·  %d this session", M.tally.embers)
                print("[NexusStella] ember: " .. M.note)
            end
            say(M.note)
        end

        -- ---------- the trees ----------
        local function mainPart(m)
            local best, bv = nil, -1
            for _, d in ipairs(m:GetDescendants()) do
                if d:IsA("BasePart") then
                    local v = d.Size.X * d.Size.Y * d.Size.Z
                    if v > bv then best, bv = d, v end
                end
            end
            return best
        end
        -- Every tree-like model on Hydra Island (the outermost one of a nest).
        local function treesHere()
            local map = workspace:FindFirstChild("Map")
            local isle = map and map:FindFirstChild("Waterfall")
            if not isle then return {} end
            local _, r = parts()
            local from = r and r.Position or hunterAt()
            local out = {}
            for _, m in ipairs(isle:GetDescendants()) do
                if m:IsA("Model") and string.find(string.lower(m.Name), "tree", 1, true) then
                    local outer = m.Parent
                    local nested = false
                    while outer and outer ~= isle do
                        if outer:IsA("Model") and string.find(string.lower(outer.Name), "tree", 1, true) then
                            nested = true
                            break
                        end
                        outer = outer.Parent
                    end
                    local part = (not nested) and mainPart(m) or nil
                    if part and part.Anchored and os.clock() >= (M.treeSkip[m] or 0) then
                        local okS, size = pcall(function() return m:GetExtentsSize() end)
                        local h = okS and size.Y or part.Size.Y
                        local bamboo = false
                        for _, d in ipairs(m:GetDescendants()) do
                            if string.find(string.lower(d.Name), "bamboo", 1, true) then bamboo = true break end
                        end
                        local kind = m.Name .. "/" .. part.Name
                        table.insert(out, { model = m, part = part, height = h, bamboo = bamboo,
                            kind = kind, dist = (part.Position - from).Magnitude, at = part.Position })
                    end
                end
            end
            return out
        end
        P.treesHere = treesHere

        local function probeTrees(list)
            if M.probed then return end
            M.probed = true
            local lines = { "[NexusStella] ember hunt - tree-like models on Hydra Island (" .. #list .. ")",
                "name / main part | height | bamboo | position" }
            for _, t in ipairs(list) do
                table.insert(lines, string.format("%s | %.0f | %s | %.0f, %.0f, %.0f", t.kind, t.height,
                    tostring(t.bamboo), t.at.X, t.at.Y, t.at.Z))
            end
            local text = table.concat(lines, "\n")
            if writefile then pcall(writefile, "NexusStella/ember_trees.txt", text) end
            print(string.format("[NexusStella] ember: %d tree-like models on the island - list in workspace/bff_ember_trees.txt", #list))
        end

        -- One cast at the first tree in order. true = it broke.
        local function breakTree(myEpoch)
            local all = treesHere()
            probeTrees(all)
            local list = treeOrder(all, CFG.EmberTreeMax or 120, M.kinds)
            local t = list[1]
            if not t then
                M.note = "no tree to break here (all down, too tall, or given up) - waiting"
                say(M.note)
                task.wait(1)
                return false
            end
            local _, r = parts()
            if not r then return false end
            local out = Vector3.new(r.Position.X - t.at.X, 0, r.Position.Z - t.at.Z)
            if out.Magnitude < 1 then out = Vector3.new(1, 0, 0) end
            local stand = t.at + out.Unit * (CFG.VentDistance or 12) + Vector3.new(0, 6, 0)
            if (r.Position - stand).Magnitude > 4 then
                releasePile()
                setState("FLY")
                flyTo(stand, { face = t.at })
                if stale(myEpoch) then return false end
            end
            lockAt(stand, t.at)
            setState("TREE")
            M.note = string.format("breaking trees  ·  %d / %s  ·  %s", M.progress, tostring(M.need or "?"), t.kind)
            say(M.note)
            local pos0 = t.part.Position
            local v = {
                pos = t.at, part = t.part, model = t.model, learn = M.learn,
                alive = function()
                    local p = t.part
                    return t.model.Parent ~= nil and p.Parent ~= nil and p.Anchored
                        and p.Transparency < 1 and (p.Position - pos0).Magnitude < 3
                end,
            }
            local fired, broke = (P :: any).sea.castAt(v)
            if not fired then
                M.note = "every key cooling - waiting (no plain M1 on a tree)"
                return false
            end
            local k = M.kinds[t.kind] or { tries = 0, broke = 0 }
            M.kinds[t.kind] = k
            if broke then
                k.broke += 1
                M.progress += 1
                M.tally.trees += 1
                M.treeTries[t.model] = nil
                print(string.format("[NexusStella] ember: tree broken (%s)  ·  %d / %s", t.kind, M.progress, tostring(M.need or "?")))
                return true
            end
            local n = (M.treeTries[t.model] or 0) + 1
            M.treeTries[t.model] = n
            if n >= 8 then
                k.tries += 1
                M.treeTries[t.model] = nil
                M.treeSkip[t.model] = os.clock() + 300
                print("[NexusStella] ember: a tree stood through 8 casts, left 5 min (" .. t.kind .. ")")
            end
            return false
        end

        -- ---------- the quest ----------
        local function takeQuest(text, how)
            local kind, mob, need = parseQuest(text)
            if text ~= M.quest or how then
                M.progress = 0
                if how then M.tally.quests += 1 end
            end
            M.quest, M.kind, M.mob, M.need = text, kind, mob, need
            M.back = false
            M.takenAt = os.clock()
            if how then
                M.how = how
                print(string.format("[NexusStella] ember: quest (%s): %s", how, text))
            end
        end

        -- The quest to do now, or nil (M.note says why).
        local function quest(myEpoch)
            local now = os.clock()
            if M.quest and not M.back and now - M.checkAt < 15 then return M.quest end
            M.checkAt = now
            local text = check()
            if text and not M.back then
                if text ~= M.quest then takeQuest(text, nil) end
                return text
            end
            -- None, or the last one is done: a new one.
            if not M.mustVisit then
                request()
                task.wait(0.5)
                text = check()
                if text then takeQuest(text, "asked from here") return text end
            end
            local at = hunterAt()
            local _, r = parts()
            if r and (r.Position - at).Magnitude > 8 then
                releasePile()
                setState("FLY")
                M.note = "to the Dragon Hunter (Dragon Dojo) for a quest"
                say(M.note)
                flyTo(at + Vector3.new(0, 3, 0))
                if stale(myEpoch) then return nil end
            end
            lockAt(at + Vector3.new(0, 3, 0))
            request()
            task.wait(0.5)
            text = check()
            if text then
                M.visits = 0
                takeQuest(text, "at the Dragon Hunter")
                return text
            end
            M.visits += 1
            M.note = "the Dragon Hunter gave no quest (" .. M.visits .. ")"
            say(M.note)
            task.wait(2)
            return nil
        end

        local function fightBreak()
            -- Borrowed (the Volcanic Magnet's embers): while the Prehistoric hunt is on.
            local mine = (CFG.Hunt and CFG.HuntKind == "ember")
                or (M.borrowed and CFG.Hunt and CFG.HuntKind == "prehistoric")
            return not mine or #embersLying() > 0 or headBack()
        end

        -- true = busy here (the director's contract; this hunt never hops).
        -- borrowed = run for another job (the Volcanic Magnet): what would stop
        -- the hunt is written to M.blocked instead, and no stop-at count.
        function M.step(myEpoch, borrowed)
            M.borrowed, M.blocked = borrowed and true or false, nil
            local sea = mySea()
            if sea and sea ~= 3 then
                M.note = "Blaze Embers come only from the Third Sea - hunt stopped"
                say(M.note)
                if borrowed then M.blocked = "not the Third Sea" return false end
                P.stop("Blaze Embers: not the Third Sea")
                return true
            end
            local now = os.clock()
            if now - (M.haveAt or 0) > 20 then pcall(emberCount) end
            local stopAt = CFG.EmberStopAt or 99
            if not borrowed and M.have and M.have >= stopAt then
                M.note = string.format("you have %d Blaze Embers (stop at %d) - hunt done", M.have, stopAt)
                say(M.note)
                notify("Blaze Embers: " .. M.have)
                P.stop("Blaze Embers: enough")
                return true
            end
            -- 1. An ember lying there: through it.
            local em = embersLying()[1]
            if em then
                grabEmber(em, myEpoch)
                return true
            end
            -- 2. Done?
            if headBack() and M.quest and not M.back then
                M.back = true
                if M.how == "asked from here" then M.remoteOk = true end
                print("[NexusStella] ember: quest done - " .. tostring(M.quest))
            end
            if not M.back and M.how == "asked from here" and not M.remoteOk
                and remoteFailed(M.progress, M.need) then
                M.mustVisit, M.back = true, true
                print("[NexusStella] ember: a quest asked for from afar never finished - to the Dragon Hunter from now on")
            end
            -- 3. The quest.
            local text = quest(myEpoch)
            if stale(myEpoch) then return true end
            if not text then
                if M.visits >= 3 then
                    M.note = "the Dragon Hunter gives no quest - he needs Dragon Talon at 500 mastery "
                        .. "and the Dojo Trainer's Yellow Belt - hunt stopped"
                    say(M.note)
                    if borrowed then
                        M.blocked = "the Dragon Hunter gives no quest (Dragon Talon 500 + Yellow Belt?)"
                        return false
                    end
                    notify("Blaze Embers: no quest (Dragon Talon 500 + Yellow Belt?)")
                    P.stop("Blaze Embers: no quest")
                end
                return true
            end
            if M.kind == "defeat" then
                local mob = M.mob
                if not nearestLoaded(mob) then
                    local dest = campOf(mob, CAMPS[mob])
                    if not dest then
                        M.note = "cannot find where " .. mob .. " lives"
                        say(M.note)
                        task.wait(1)
                        return true
                    end
                    releasePile()
                    setState("FLY")
                    M.note = string.format("to the %ss  ·  %d / %s", mob, M.progress, tostring(M.need))
                    say(M.note)
                    flyTo(dest + Vector3.new(0, CFG.HeightSafe or 20, 0), { stream = mob })
                    task.wait(0.5)
                    return true
                end
                M.note = string.format("defeating %ss  ·  %d / %s", mob, M.progress, tostring(M.need))
                activeName = "Blaze Embers"
                local k0 = stats.kills
                fight({ name = mob, breakIf = fightBreak }, { [mob] = true })
                M.progress += math.max(0, stats.kills - k0)
                return true
            end
            if M.kind == "trees" then
                breakTree(myEpoch)
                return true
            end
            M.note = "a quest this script does not know: " .. tostring(text) .. " - abandon it at the Dragon Hunter"
            say(M.note)
            task.wait(2)
            return true
        end

        M.hunterAt = hunterAt
        M._t = { parseQuest = parseQuest, remoteFailed = remoteFailed, treeOrder = treeOrder }
    end
    build()
end

-- =========================================================
-- VOLCANIC MAGNET
-- =========================================================
-- Before the Prehistoric hunt sails (user, 2026-10-06: with the magnet the
-- island comes far more often - the wiki: "drastically increases the spawn
-- chances"; it is CONSUMED when the island spawns, so every trip wants a new
-- one; you hold at most 1). In your inventory = sail. Not: craft it - 15
-- Blaze Ember + 10 Scrap Metal at the Dragon Hunter. The game's own way
-- (decompiled client v4623: DialoguesList/NPCs/DragonHunter, CraftWindow),
-- Net RF "Craft": ("PossibleHardcode", name) -> ("Check", name), whose
-- .Result carries Recipe / Could / ErrorMessage -> ("Craft", Recipe, 1, {})
-- - quantity 1, no chosen ingredients. Needs the Dojo's Yellow Belt
-- (CraftUtil). CommF_("CraftItem", ...) - the hubs' - was refused 3 times
-- out of 3 on the user's client (2026-10-31 log); the last resort now.
-- From here first, then at him. Short of
-- either: Scrap Metal from Forest Pirates (else Pirate Millionaires - the
-- wiki's Third Sea droppers, the hubs' picks), Blaze Embers by the Ember
-- hunt's own quests. Anything that cannot be done (no Ember quests, the
-- craft refused 3 times, the inventory unreadable) = sail without it, said.
do
    local function build()
        local G: { [string]: any } = { note = "-", crafts = 0, tries = 0, gaveUp = nil, inv = nil, invAt = 0 }
        P.magnet = G
        local SCRAP_MOBS = { "Forest Pirate", "Pirate Millionaire" }
        local SCRAP_AT = {
            ["Forest Pirate"]      = Vector3.new(-13206, 425, -7964),
            ["Pirate Millionaire"] = Vector3.new(81, 43, 5724),
        }
        local NEED_EMBER, NEED_SCRAP = 15, 10

        -- Pure (tools/vmagnet_test.py): what to do with these counts.
        -- "sail" (have one) | "craft" | "scrap" | "embers".
        local function plan(c)
            if (c.magnet or 0) >= 1 then return "sail" end
            if (c.ember or 0) >= NEED_EMBER and (c.scrap or 0) >= NEED_SCRAP then return "craft" end
            if (c.scrap or 0) < NEED_SCRAP then return "scrap" end
            return "embers"
        end

        -- { magnet, ember, scrap } off the game's inventory, 3 s cache; nil = unreadable.
        local function counts(fresh)
            if not fresh and G.inv and os.clock() - G.invAt < 3 then return G.inv end
            -- The game's item list first (P.sea.have): getInventory answered
            -- nothing on the user's client before every sail (2026-10-06,
            -- "inventory not readable"). getInventory below: the fallback.
            local sea = (P :: any).sea
            local h = sea and sea.have and sea.have({ "Volcanic Magnet", "Blaze Ember", "Scrap Metal" }, true)
            if h then
                local c = { magnet = h["Volcanic Magnet"] or 0, ember = h["Blaze Ember"] or 0, scrap = h["Scrap Metal"] or 0 }
                G.inv, G.invAt = c, os.clock()
                return c
            end
            local cf = commF()
            local ok, inv = pcall(function() return cf and cf:InvokeServer("getInventory") end)
            if not (ok and type(inv) == "table") then return nil end
            local c = { magnet = 0, ember = 0, scrap = 0 }
            for _, it in pairs(inv) do
                if type(it) == "table" then
                    local n = tonumber(it.Count) or 1
                    if it.Name == "Volcanic Magnet" then c.magnet = n
                    elseif it.Name == "Blaze Ember" then c.ember = n
                    elseif it.Name == "Scrap Metal" then c.scrap = n end
                end
            end
            G.inv, G.invAt = c, os.clock()
            return c
        end

        local function huntOn() return CFG.Hunt and CFG.HuntKind == "prehistoric" end

        local function craft(myEpoch)
            local cf = commF()
            local function try()
                local rf = netRemote("RF", "Craft")
                if rf then
                    pcall(function() return rf:InvokeServer("PossibleHardcode", "Volcanic Magnet") end)
                    local okC, chk = pcall(function() return rf:InvokeServer("Check", "Volcanic Magnet") end)
                    local res = okC and type(chk) == "table" and type(chk.Result) == "table" and chk.Result or nil
                    if res and res.Could == false then
                        print("[NexusStella] magnet: the game's check says no - " .. tostring(res.ErrorMessage or "short of something"))
                    end
                    pcall(function() return rf:InvokeServer("Craft", (res and res.Recipe) or "Volcanic Magnet", 1, {}) end)
                else
                    pcall(function() return cf and cf:InvokeServer("CraftItem", "Craft", "Volcanic Magnet") end)
                end
                -- The count, up to 3 s (the game's push can trail the answer).
                local t0 = os.clock()
                repeat
                    task.wait(0.5)
                    local c = counts(true)
                    if c and c.magnet >= 1 then return true end
                until os.clock() - t0 > 3 or stale(myEpoch)
                return false
            end
            G.note = "crafting the Volcanic Magnet"
            say(G.note)
            if try() then
                G.crafts += 1
                G.tries = 0
                print("[NexusStella] magnet: Volcanic Magnet crafted (from here)")
                return
            end
            -- At the Dragon Hunter.
            local at = ((P :: any).ember and (P :: any).ember.hunterAt and (P :: any).ember.hunterAt())
                or Vector3.new(5864, 1209, 810)
            releasePile()
            setState("FLY")
            G.note = "to the Dragon Hunter to craft the Volcanic Magnet"
            say(G.note)
            flyTo(at + Vector3.new(0, 3, 0))
            if stale(myEpoch) then return end
            lockAt(at + Vector3.new(0, 3, 0))
            if try() then
                G.crafts += 1
                G.tries = 0
                print("[NexusStella] magnet: Volcanic Magnet crafted (at the Dragon Hunter)")
                return
            end
            G.tries += 1
            G.note = "the craft did not take (" .. G.tries .. ")"
            if G.tries >= 3 then
                G.gaveUp = "the craft was refused 3 times"
                print("[NexusStella] magnet: " .. G.gaveUp .. " - sailing without it")
            end
        end

        local function farmScrap(c, myEpoch)
            local mob = nil
            for _, n in ipairs(SCRAP_MOBS) do
                if nearestLoaded(n) then mob = n break end
            end
            G.note = string.format("Scrap Metal for the magnet: %d / %d", c.scrap, NEED_SCRAP)
            if not mob then
                mob = SCRAP_MOBS[1]
                local dest = campOf(mob, SCRAP_AT[mob])
                releasePile()
                setState("FLY")
                say(G.note .. "  ·  to the " .. mob .. "s")
                if dest then flyTo(dest + Vector3.new(0, CFG.HeightSafe or 20, 0), { stream = mob }) end
                task.wait(0.3)
                return
            end
            say(G.note)
            activeName = "Scrap Metal"
            local t0 = os.clock()
            fight({ name = mob, breakIf = function()
                -- Every 10 s back here to count again.
                return not huntOn() or os.clock() - t0 > 10
            end }, { [mob] = true })
        end

        -- true = busy getting the magnet; false = sail (have it, or cannot).
        function G.step(myEpoch)
            if not CFG.SeaMagnet then return false end
            if G.gaveUp then
                G.note = "sailing without the Volcanic Magnet - " .. G.gaveUp
                return false
            end
            local c = counts(false)
            if not c then
                G.note = "inventory not readable - sailing without the Volcanic Magnet"
                return false
            end
            local what = plan(c)
            if what == "sail" then
                G.note = "Volcanic Magnet in your inventory"
                return false
            end
            setState("MAGNET")
            if what == "craft" then
                craft(myEpoch)
                return not G.gaveUp
            end
            if what == "scrap" then
                farmScrap(c, myEpoch)
                return true
            end
            local M = (P :: any).ember
            if not (M and M.step) then
                G.gaveUp = "no Blaze Ember hunt"
                return false
            end
            G.note = string.format("Blaze Embers for the magnet: %d / %d  ·  %s", c.ember, NEED_EMBER, tostring(M.note))
            say(G.note)
            M.step(myEpoch, true)
            if M.blocked then
                G.gaveUp = "Blaze Embers: " .. tostring(M.blocked)
                print("[NexusStella] magnet: " .. G.gaveUp .. " - sailing without it")
                return false
            end
            G.inv = nil            -- an ember may have come: count again
            return true
        end

        G._t = { plan = plan }
    end
    build()
end

-- =========================================================
-- LEARNED KEYS, KEPT
-- =========================================================
-- Which key closes vents (P.sea.learn) and which breaks trees (P.ember.learn)
-- are kept in workspace/bff_learn.json across sessions: "Dragon Talon C
-- never closed one" is learned once, not every event. Read at load, written
-- every 15 s when a cast was added.
do
    local function build()
        local FILE = "NexusStella/learn.json"
        local HS = game:GetService("HttpService")
        local function total(t)
            local n = 0
            for _, L in pairs(t or {}) do n += (tonumber(L.casts) or 0) end
            return n
        end
        -- Pure: a saved table back into { key = { casts, closed } }, bad rows dropped.
        local function clean(t)
            local out = {}
            if type(t) ~= "table" then return out end
            for k, L in pairs(t) do
                if type(k) == "string" and type(L) == "table" then
                    local c, d = tonumber(L.casts), tonumber(L.closed)
                    if c and d and c >= 0 and d >= 0 and d <= c then out[k] = { casts = c, closed = d } end
                end
            end
            return out
        end
        P.learnClean = clean
        if readfile and isfile then
            local ok, data = pcall(function()
                if not isfile(FILE) then return nil end
                return HS:JSONDecode(readfile(FILE))
            end)
            if ok and type(data) == "table" then
                local S, M = (P :: any).sea, (P :: any).ember
                if S then
                    for k, L in pairs(clean(data.vents)) do S.learn[k] = S.learn[k] or L end
                end
                if M then
                    for k, L in pairs(clean(data.trees)) do M.learn[k] = M.learn[k] or L end
                end
            end
        end
        if not writefile then return end
        local saved = -1
        task.spawn(function()
            while _G.BFF == nil or _G.BFF == P do
                task.wait(15)
                local S, M = (P :: any).sea, (P :: any).ember
                local n = total(S and S.learn) + total(M and M.learn)
                if n ~= saved then
                    saved = n
                    pcall(function()
                        writefile(FILE, HS:JSONEncode({ vents = S and S.learn or {}, trees = M and M.learn or {} }))
                    end)
                end
            end
        end)
    end
    build()
end

-- =========================================================
-- MAIN LOOP
-- =========================================================
local function step()
    local _, root = parts()
    if not root then
        say("waiting for character")
        task.wait(0.5)
        return
    end
    -- HANDS OFF (the Mirage: your turn at the moon): nothing but the hunt's
    -- own watch runs - no escape, no haki keys, no other island.
    local off = P.handsOff
    -- At the wheel the boat outruns what hurts you; flying up would leave it.
    if not off and healthPct() < (CFG.EscapeBelow or 0.35) and not (P.sea and P.sea.driving) then
        escape()
        return
    end
    if not off then pcall(keepHaki) end

    -- THE LEVIATHAN: its own switch - on = only the Leviathan (its heart, or
    -- nothing of it up yet = the character is yours; nothing else runs).
    if P.seaev and P.seaev.leviStep() then return end
    -- The volcano event goes before every mode while its island is up.
    if not off and P.sea and P.sea.volcanoStep() then return end
    if CFG.Hunt then huntStep() return end
    if CFG.RandomMode then randomStep() return end
    if CFG.RaidMode then raidStep() return end
    -- The circuit only when switched on. No mode left (a hunt switched off
    -- mid-run): the farm stops - nothing runs, so V3 / V4 rest too - unless
    -- the volcano event alone is on and waited for.
    if not CFG.Circuit then
        if CFG.Volcano then
            say("no mode on - waiting for the volcano event")
            task.wait(0.5)
            return
        end
        say("no mode on - stopped")
        print("[NexusStella] no mode on - the farm stopped")
        task.spawn(function() pcall(P.stop) end)
        task.wait(0.5)
        return
    end

    local list = circuit()
    if #list == 0 then
        say(P.circuitNote)
        task.wait(1.5)
        return
    end
    if circuitIdx > #list then circuitIdx = 1 end
    local names = {}
    for _, t in ipairs(list) do names[t.name] = true end

    -- A boss on the circuit that is up goes first.
    if CFG.BossFirst then
        for i, t in ipairs(list) do
            if BOSS[t.name] and bossUp(t.name) then circuitIdx = i break end
        end
    end
    local cur = list[circuitIdx]
    activeName = cur.name

    -- Quests by your level: none running, the giver first. Refused: the next
    -- look picks another.
    if cur.quest and not cur.quest.running then
        P.quest.take(cur.quest)
        return
    end
    -- My list: the species being fought takes its own quest when your level
    -- allows one; a running quest of any species on the list is kept.
    if not cur.quest and not CFG.Quests and CFG.ListQuests then
        local w, running = P.quest.forList(names, cur.name)
        if w then
            P.quest.take(w)
            return
        end
        if running == cur.name then cur.quest = { enemy = running, running = true } end
    end

    -- A BOSS is one enemy on a long respawn. While it is not up: the rest of
    -- the circuit, or -- when nothing else on the circuit can be fought (it
    -- is alone, or every other one is a boss that is not up either) -- wait
    -- over its spawn, however long.
    if not BOSS[cur.name] then P.bossWaitSince = nil end
    if BOSS[cur.name] then
        local other = false
        for i, t in ipairs(list) do
            if i ~= circuitIdx and (not BOSS[t.name] or bossUp(t.name)) then other = true break end
        end
        if bossUp(cur.name) then
            P.bossWaitSince = nil
        elseif other then
            say(cur.name .. " has not spawned - next on the circuit")
            advance(list)
            releasePile()
            task.wait(0.2)
            return
        else
            local spot = campOf(cur.name, cur.spot)
            local _, r = parts()
            local over = spot and (spot + Vector3.new(0, CFG.HeightSafe or 20, 0))
            if r and over and (r.Position - over).Magnitude > 150 then
                releasePile()
                setState("FLY")
                say("flying to where " .. cur.name .. " spawns")
                flyTo(over, { stream = cur.name })
            end
            setState("WAIT")
            P.bossWaitSince = P.bossWaitSince or os.clock()
            say(string.format("waiting for %s to spawn  %ds", cur.name,
                math.floor(os.clock() - P.bossWaitSince)))
            task.wait(0.5)
            return
        end
    end

    -- To where the species IS, unless already fighting it. A loaded one is the
    -- truth (its own spawn spot); otherwise the game's spawn points; the
    -- table only if the game says nothing.
    do
        local _, r = parts()
        local e = nearestLoaded(cur.name)
        local dest, src
        if e then
            dest, src = homeOf(e), "loaded"
        else
            dest, src = campOf(cur.name, cur.spot)
        end
        local atPile = pileCentre ~= nil and pileFor == cur.name
        if r and dest and not atPile
            and (r.Position - (dest + Vector3.new(0, CFG.HeightSafe or 20, 0))).Magnitude > 150 then
            releasePile()
            setState("FLY")
            say(string.format("flying to %s  (%s)", cur.name, src))
            flyTo(dest + Vector3.new(0, CFG.HeightSafe or 20, 0), { stream = cur.name })
        elseif not dest then
            say("cannot find where " .. cur.name .. " lives - go near it once")
        end
    end

    local why = fight(cur, names)
    if why == "done" then
        releasePile()
        say("quest done  -  the next one")
    elseif why == "empty" and BOSS[cur.name] then
        -- Down (someone else's kill, or it left): the next step sees it is not
        -- up and does the rest of the circuit, or waits for it. Still listed
        -- as parked while you stand at it for 10 s: that entry is not believed
        -- for a minute, so the farm cannot hover over nothing for ever.
        local at, where = bossWhere(cur.name)
        local _, r = parts()
        if where == "parked" and r and (at - r.Position).Magnitude < 300 then
            local miss = P.bossMiss[cur.name]
            if not miss then
                P.bossMiss[cur.name] = os.clock()
            elseif os.clock() - miss > 10 then
                P.bossMiss[cur.name] = nil
                P.bossStale[cur.name] = os.clock() + 60
            end
            say(cur.name .. " is listed as up but is not here yet")
        else
            P.bossMiss[cur.name] = nil
            say(cur.name .. " is down")
        end
        task.wait(0.5)
    elseif why == "empty" then
        -- The next camp while this one respawns; alone on the circuit: wait.
        if #list > 1 then
            advance(list)
            releasePile()
        else
            waitRespawn(cur, names)
        end
    end
    -- "hurt" and "sweep": the next step decides.
end

local mainGen = 0

local function mainLoop()
    mainGen += 1
    local gen = mainGen
    while P.running and gen == mainGen do
        local ok, err = pcall(step)
        if not ok then
            log("step error: " .. tostring(err))
            say("recovered from an error: " .. string.sub(tostring(err), 1, 90))
            attacking = false
            task.wait(0.6)
        end
        task.wait(0.03)
    end
end

-- Cooldown bars, the setup measurement, new weapons, housekeeping.
local function sideLoop()
    local gen = mainGen
    local lastSlow = 0
    while P.running and gen == mainGen do
        pcall(cdTick)
        local now = os.clock()
        if now - lastSlow > 1 then
            lastSlow = now
            if meas and setupKey() ~= meas.key then rollMeas() end
            pcall(syncWeapons)
            pcall((P :: any).masteryTick)
            pcall((P :: any).fightGoalTick)
            if math.random() < 0.05 then
                for m, t in pairs(countedDead) do
                    if now - t > 120 then countedDead[m] = nil end
                end
            end
        end
        task.wait(0.1)
    end
end

-- =========================================================
