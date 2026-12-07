-- Arrived by an elite hunt's hop: its settings back, and the hunt goes on.
do
    local resumed = false
    pcall(function() resumed = P.takeCarry() end)
    -- The team AFTER the carried settings: the one you picked, not the default.
    task.spawn(function() pcall(P.pickTeam) end)
    task.spawn(function() pcall(P.lightRun) end)
    pcall(syncWeapons)
    say(resumed and ("elite hunt carried over (" .. tostring(P.elite.carried) .. ")")
        or "loaded - pick targets, then press Start")
    P.panel()
    -- FACTORY is this server's: a new server starts with it off.
    CFG.Factory = false
    if resumed then task.defer(P.start)
    elseif CFG.Pvp then CFG.Pvp = false task.defer(P.pvpSet, true) end
end
-- Water is land from load, farm running or not (farm_pro's, unchanged).
task.spawn(function()
    while _G.BFF == P do
        pcall(keepWater)
        task.wait(0.25)
    end
end)
-- ROUTES: every portal pad that streams in is kept (its spot, its Pivot), farm
-- running or not - the next long trip knows it.
task.spawn(function()
    while _G.BFF == P do
        pcall(function() if P.route and P.route.scan then P.route.scan() end end)
        task.wait(3)
    end
end)
-- The server news: one look a second from load, farm running or not.
task.spawn(function()
    while _G.BFF == P do
        if P.news then pcall(P.news.tick) end
        task.wait(1)
    end
end)
-- Your trades (TRADES): listened to from load, farm running or not.
task.spawn(function()
    if P.trades then pcall(P.trades.listen) end
    while _G.BFF == P do
        if P.trades then pcall(P.trades.tick) end
        task.wait(1)
    end
    if P.trades then pcall(P.trades.unlisten) end
end)
-- Race V3 / V4 (RACE): watched from load; fired only while a mode runs or PvP is on.
task.spawn(function()
    while _G.BFF == P do
        if P.race then pcall(P.race.tick) end
        task.wait(0.1)
    end
    if P.race then pcall(P.race.unhook) end
end)
do
    local deepConn
    deepConn = RunService.Heartbeat:Connect(function()
        if _G.BFF ~= P then
            deepConn:Disconnect()
            parkFloor()
            return
        end
        pcall(deepTick)
    end)
end
print("[NexusStella] loaded. Use the panel, or _G.BFF.start()")
