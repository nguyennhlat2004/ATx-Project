local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")

local function fallbackNotify(content)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = "Nexus Stella ⭐️",
            Text = tostring(content),
            Duration = 8
        })
    end)
end

local loaded, Fluent = pcall(function()
    return loadstring(game:HttpGet("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"))()
end)

if not loaded or not Fluent then
    fallbackNotify("Không thể tải Fluent UI: " .. tostring(Fluent))
    return
end

local function notify(content, duration)
    local ok = pcall(function()
        Fluent:Notify({
            Title = "Nexus Stella ⭐️",
            Content = tostring(content),
            Duration = duration or 6
        })
    end)
    if not ok then
        fallbackNotify(content)
    end
end

local initialized, initError = pcall(function()
    local env = getgenv and getgenv() or nil
    if env and env.PetapetaCleanup then
        pcall(env.PetapetaCleanup)
    end

    local Window = Fluent:CreateWindow({
        Title = "Nexus Stella ⭐️",
        SubTitle = "By nhat0258 | v1.0.4",
        TabWidth = 130,
        Size = UDim2.fromOffset(500, 360),
        Acrylic = false,
        Theme = "Darker",
        MinimizeKey = Enum.KeyCode.LeftControl
    })

    local Main = Window:AddTab({ Title = "Chapter 1", Icon = "home" })
    local Chapter2 = Window:AddTab({ Title = "Chapter 2", Icon = "book-open" })
    local Farm = Window:AddTab({ Title = "Farm", Icon = "coins" })
    local alive = true
    local itemFolder
    local itemFolderConnections = {}
    local farmSpawnedZeni = setmetatable({}, { __mode = "k" })
    local boxes = {}
    local keys = {}
    local dolls = {}
    local dollNames = {
        DollBlue = "Doll Blue",
        DollRed = "Doll Red",
        DollWhite = "Doll White",
        DollYellow = "Doll Yellow",
        DollBlackHead = "Doll Black Head"
    }
    local originalHolds = {}
    local instantHolds = {}
    local farmHolds = {}
    local holdStates = {}
    local autoCollect = false
    local collectSelection = {}
    local collectKnown = {}
    local syncCollectTargets
    local collectLastFired = setmetatable({}, { __mode = "k" })
    local lastKeyEquip = 0
    local collectDefaults = { "Key", "Ofuda Box", "Zeni", "DollBlue", "DollRed", "DollWhite", "DollYellow", "DollBlackHead", "Lighter", "Dish", "Shiruwan", "Tyawan", "StepLadder", "Zataku", "Oke", "Key_UnderFloor", "Rope2", "Shovel", "Key_Shelf", "Toolbox" }
    for _, name in ipairs(collectDefaults) do collectKnown[name] = true end
    local function collectName(object)
        local name = object.Name
        if name == "OfudaBox" or name:match("^OfudaBox%d+$") then return "Ofuda Box" end
        if name:match("^Zeni_%d+$") then return "Zeni" end
        return name
    end

    local level9TargetSpecs = {
        { name = "StepLadder", container = "SpawnedItems", path = { "StepLadder" }, promptPath = { "InteractPoint", "ItemInteractP" } },
        { name = "Zataku", container = "Rooms", path = { "WarifuRoom", "Zataku" } },
        { name = "Oke", container = "SpawnedItems", path = { "Oke" }, promptPath = { "InteractPoint", "ItemInteractP" } },
        { name = "Key_UnderFloor", container = "SpawnedItems", path = { "Key_UnderFloor" }, promptPath = { "InteractPoint", "ItemInteractP" } },
        { name = "Rope2", container = "SpawnedItems", path = { "Rope2" }, promptPath = { "InteractPoint", "ItemInteractP" } },
        { name = "Shovel", container = "SpawnedItems", path = { "Shovel" }, promptPath = { "InteractPoint", "ItemInteractP" } },
        { name = "Key_Shelf", container = "SpawnedItems", path = { "Key_Shelf" }, promptPath = { "InteractPoint", "ItemInteractP" } },
        { name = "Toolbox", container = "Rooms", path = { "JanitorialRoom", "Toolbox" } }
    }

    local function level9FindPath(root, path)
        local current = root
        if not current then return nil end
        for _, name in ipairs(path or {}) do
            current = current and current:FindFirstChild(name)
            if not current then return nil end
        end
        return current
    end

    local function getLevel9Targets()
        local server = Workspace:FindFirstChild("Server")
        local spawnedItems = server and server:FindFirstChild("SpawnedItems")
        local generated = server and server:FindFirstChild("MapGenerated")
        local rooms = generated and generated:FindFirstChild("Rooms")
        local targets = {}
        for _, spec in ipairs(level9TargetSpecs) do
            local root
            if spec.container == "SpawnedItems" then
                root = spawnedItems
            else
                root = rooms
            end
            local object = level9FindPath(root, spec.path)
            if object and object.Parent then
                local prompt
                if spec.promptPath then
                    prompt = level9FindPath(object, spec.promptPath)
                    if prompt and not prompt:IsA("ProximityPrompt") then prompt = nil end
                end
                table.insert(targets, { name = spec.name, object = object, prompt = prompt, spec = spec })
            end
        end
        return targets
    end
    local fixDollHead = false
    local lastBackgroundError = 0
    local lastCallbackNotice = {}
    local describeLevel
    local nightVision = true
    local lightingOriginal = {}
    local hiddenAtmospheres = {}
    local lightingTargets = {
        Ambient = Color3.fromRGB(255, 255, 255),
        OutdoorAmbient = Color3.fromRGB(255, 255, 255),
        Brightness = 2,
        GlobalShadows = false,
        FogStart = 0,
        FogEnd = 100000,
        ClockTime = 0
    }

    local function disconnectAll(connections)
        for _, connection in ipairs(connections) do
            connection:Disconnect()
        end
        table.clear(connections)
    end

    local function backgroundError(err)
        local message = tostring(err)
        if message:find("PETAPETA_CHARACTER_UNAVAILABLE", 1, true) or message:find("Không tìm thấy", 1, true) or message:find("Chưa tìm thấy", 1, true) then return end
        if os.clock() - lastBackgroundError >= 20 then
            lastBackgroundError = os.clock()
            notify("Lỗi tác vụ ngầm: " .. tostring(err))
        end
    end

    local function guarded(callback)
        local ok, err = pcall(callback)
        if not ok then
            backgroundError(err)
        end
    end

    local function findPosition(object)
        if typeof(object) == "Vector3" then return CFrame.new(object) end
        if object:IsA("BasePart") then
            return object.CFrame
        end
        if object:IsA("Model") then
            return object:GetPivot()
        end
        if object:IsA("Attachment") then
            return object.WorldCFrame
        end
        local part = object:FindFirstChildWhichIsA("BasePart", true)
        return part and part.CFrame or nil
    end

    local function characterRoot()
        local player = Players.LocalPlayer
        local character = player and player.Character
        local humanoid = character and character:FindFirstChildWhichIsA("Humanoid")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root or not humanoid or humanoid.Health <= 0 then
            error("PETAPETA_CHARACTER_UNAVAILABLE", 0)
        end
        return character, root
    end

    local teleportTo

    local function nearest(objects, root)
        local best, bestDistance
        for object in pairs(objects) do
            if object.Parent then
                local cf = findPosition(object)
                if cf then
                    local distance = (cf.Position - root.Position).Magnitude
                    if not bestDistance or distance < bestDistance then
                        best = object
                        bestDistance = distance
                    end
                end
            end
        end
        return best
    end

    local function addBox(object)
        if object.Name == "OfudaBox" or object.Name:match("^OfudaBox%d+$") then
            boxes[object] = true
        end
    end

    local function acquireHold(prompt, owner)
        local state = holdStates[prompt]
        if not state then
            state = { original = prompt.HoldDuration }
            holdStates[prompt] = state
        end
        state[owner] = true
        if owner == "aura" then originalHolds[prompt] = true elseif owner == "instant" then instantHolds[prompt] = true else farmHolds[prompt] = true end
        if prompt.HoldDuration ~= 0 then prompt.HoldDuration = 0 end
    end

    local function releaseHold(prompt, owner)
        if owner == "aura" then originalHolds[prompt] = nil elseif owner == "instant" then instantHolds[prompt] = nil else farmHolds[prompt] = nil end
        local state = holdStates[prompt]
        if not state then return end
        state[owner] = nil
        if not state.aura and not state.instant and not state.farm then
            pcall(function()
                if prompt.Parent and prompt.HoldDuration == 0 then prompt.HoldDuration = state.original end
            end)
            holdStates[prompt] = nil
        end
    end

    local function restoreHold(prompt)
        releaseHold(prompt, "aura")
    end

    local function removeKey(key)
        local entry = keys[key]
        if not entry then
            return
        end
        if entry.prompt then
            restoreHold(entry.prompt)
        end
        disconnectAll(entry.connections)
        keys[key] = nil
    end

    local function addKey(key, scope)
        if key.Name ~= "Key" or keys[key] then
            return
        end
        local entry = { connections = {}, pending = false, scope = scope }
        keys[key] = entry
        local function refreshPrompt()
            local point = key:FindFirstChild("InteractPoint")
            local prompt = point and point:FindFirstChild("ItemInteractP")
            if prompt and not prompt:IsA("ProximityPrompt") then
                prompt = nil
            end
            if entry.prompt and entry.prompt ~= prompt then
                restoreHold(entry.prompt)
            end
            entry.prompt = prompt
        end
        local function scheduleRefresh()
            if entry.pending then
                return
            end
            entry.pending = true
            task.defer(function()
                entry.pending = false
                guarded(function()
                    if alive and keys[key] == entry then
                        refreshPrompt()
                    end
                end)
            end)
        end
        table.insert(entry.connections, key.DescendantAdded:Connect(scheduleRefresh))
        table.insert(entry.connections, key.DescendantRemoving:Connect(scheduleRefresh))
        refreshPrompt()
    end

    local function addItem(item)
        addBox(item)
        if (item:IsA("Model") or item:IsA("BasePart") or item:IsA("Tool")) and item.Name:match("^Zeni_%d+$") then
            farmSpawnedZeni[item] = true
        end
        addKey(item, "item")
        if dollNames[item.Name] and (item:IsA("Model") or item:IsA("BasePart")) then
            dolls[item] = dollNames[item.Name]
        end
    end

    local function bindItems(folder)
        if itemFolder == folder then
            return
        end
        disconnectAll(itemFolderConnections)
        table.clear(boxes)
        table.clear(dolls)
        table.clear(farmSpawnedZeni)
        for key, entry in pairs(keys) do
            if entry.scope == "item" then removeKey(key) end
        end
        itemFolder = folder
        if not folder then
            return
        end
        for _, item in ipairs(folder:GetChildren()) do
            addItem(item)
        end
        table.insert(itemFolderConnections, folder.ChildAdded:Connect(function(item)
            guarded(function()
                addItem(item)
            end)
        end))
        table.insert(itemFolderConnections, folder.ChildRemoved:Connect(function(item)
            guarded(function()
                boxes[item] = nil
                dolls[item] = nil
                farmSpawnedZeni[item] = nil
                removeKey(item)
            end)
        end))
    end

    local function refreshPaths()
        local server = Workspace:FindFirstChild("Server")
        bindItems(server and server:FindFirstChild("SpawnedItems"))
    end

    local function runCallback(callback)
        return function(...)
            local ok, err = pcall(callback, ...)
            if ok then return end
            local text = tostring(err)
            if text:find("PETAPETA_CHARACTER_UNAVAILABLE", 1, true) or text:find("Không tìm thấy", 1, true) or text:find("Chưa tìm thấy", 1, true) or text:find("chưa xuất hiện", 1, true) then return end
            text = text:gsub("^.-:%d+:%s*", "")
            local now = os.clock()
            if not lastCallbackNotice[text] or now - lastCallbackNotice[text] >= 8 then
                lastCallbackNotice[text] = now
                notify(text, 8)
            end
        end
    end

    local RunService = game:GetService("RunService")
    local Player = Window:AddTab({ Title = "Player", Icon = "user" })
    local mapFolder
    local mapConnections = {}
    local mapDoors = {}
    local mapTouches = {}
    local mapSafes = {}
    local mapPapers = {}
    local dollRoomPapers = {}
    local ritualSheets = {}
    local televisions = {}
    local dollHeadPrompts = {}
    local dollMovePrompts = {}
    local removedDoors = {}
    local deleteDoors = false
    local notifyEnemy = false
    local lastEnemies = {}
    local mapHides = {}
    local mapEspItems = {}
    local mapEspNames = { Rope = true, Lighter = true, Dish = true }
    local enemies = {}
    local enemyRootParts = setmetatable({}, { __mode = "k" })
    local enemyMotion = setmetatable({}, { __mode = "k" })
    local lastEnemyScan = -math.huge
    local enemyScanInterval = 0.25
    local lastTargetSync = -math.huge
    local targetSyncInterval = 0.5
    local espEntries = {}
    local espPlayerEnabled = false
    local espSelection = {}
    local level9EspEnabled = false
    local level9DoorBreakEnabled = false
    local level9DoorBreakGeneration = 0
    local espValues = { "Key", "Ofuda Box", "Hint Paper", "Safe", "Doll", "Dish", "Lighter", "Rope", "Mop", "Zeni", "Shiruwan", "Tyawan", "Petapeta", "Tủ trốn", "Hộp Level 8", "Hộp dự đoán Kid" }
    local function normalizeEspName(name)
        if dollNames[name] then return "Doll" end
        for _, title in pairs(dollNames) do
            if title == name then return "Doll" end
        end
        if name:match("^Zeni_%d+$") then return "Zeni" end
        return name
    end
    local espAllowed = {}
    for _, name in ipairs(espValues) do espAllowed[name] = true end

    local enemyApi = {}
    do
    local function enemyPartValid(enemy, part)
        if not enemy or not part then return false end
        local ok, valid = pcall(function()
            return part:IsA("BasePart") and part.Parent ~= nil and part:IsDescendantOf(enemy)
        end)
        return ok and valid == true
    end

    local function findEnemyPart(enemy)
        local part = enemy:FindFirstChild("HumanoidRootPart", true)
        if part and part:IsA("BasePart") then return part end
        part = enemy.PrimaryPart
        if part and part:IsA("BasePart") then return part end
        return enemy:FindFirstChildWhichIsA("BasePart", true)
    end

    local function getEnemyPart(enemy)
        if not enemy or not enemy.Parent then return nil end
        local cached = enemyRootParts[enemy]
        if cached == false then return nil end
        if enemyPartValid(enemy, cached) then return cached end
        local ok, part = pcall(findEnemyPart, enemy)
        if not ok or not enemyPartValid(enemy, part) then
            enemyRootParts[enemy] = false
            enemyMotion[enemy] = nil
            return nil
        end
        enemyRootParts[enemy] = part
        return part
    end

    local function updateEnemyMotion(enemy, now)
        if enemyRootParts[enemy] == false then enemyRootParts[enemy] = nil end
        local part = getEnemyPart(enemy)
        if not part then
            enemyMotion[enemy] = nil
            return
        end
        local position = part.Position
        local previous = enemyMotion[enemy]
        local velocity
        if previous and previous.part == part then
            local elapsed = now - previous.time
            if elapsed > 0.03 and elapsed < 2 then
                velocity = (position - previous.position) / elapsed
            end
        end
        local ok, physicalVelocity = pcall(function() return part.AssemblyLinearVelocity end)
        if (not velocity or velocity.Magnitude < 0.5) and ok and typeof(physicalVelocity) == "Vector3" and physicalVelocity.Magnitude >= 0.5 then
            velocity = physicalVelocity
        end
        if velocity and velocity.Magnitude > 500 then velocity = nil end
        enemyMotion[enemy] = { part = part, position = position, time = now, velocity = velocity }
    end

    local function getEnemyPosition(enemy)
        local part = getEnemyPart(enemy)
        return part and part.Position or nil
    end

    local function getEnemyVelocity(enemy)
        local part = getEnemyPart(enemy)
        local state = enemyMotion[enemy]
        if part and state and state.part == part and state.velocity then return state.velocity end
        if part then
            local ok, velocity = pcall(function() return part.AssemblyLinearVelocity end)
            if ok and typeof(velocity) == "Vector3" and velocity.Magnitude <= 500 then return velocity end
        end
        return nil
    end

    local function enemyNear(position, distance)
        if not position then return false end
        local limit = distance or 60
        local limitSquared = limit * limit
        for enemy in pairs(enemies) do
            local part = getEnemyPart(enemy)
            if part then
                local delta = part.Position - position
                if delta:Dot(delta) <= limitSquared then return true end
            end
        end
        return false
    end

    enemyApi.getEnemyPart = getEnemyPart
    enemyApi.updateEnemyMotion = updateEnemyMotion
    enemyApi.getEnemyPosition = getEnemyPosition
    enemyApi.getEnemyVelocity = getEnemyVelocity
    enemyApi.enemyNear = enemyNear
    end

    local syncEspTargets
    local featureConnections = {}
    local farmEnabled = false
    local ropeActive = false
    local farmGeneration = 0
    local farmFlying = false
    local farmEvadeAnchor
    local farmEvadeCharacter
    local farmMap
    local farmVisited = setmetatable({}, { __mode = "k" })
    local farmBlocked = setmetatable({}, { __mode = "k" })
    local farmAttempts = setmetatable({}, { __mode = "k" })
    local farmMapZeni = setmetatable({}, { __mode = "k" })
    local farmShelves = setmetatable({}, { __mode = "k" })
    local farmZabutons = setmetatable({}, { __mode = "k" })
    local farmZabutonRescans = setmetatable({}, { __mode = "k" })
    local farmZabutonRescanStarted = setmetatable({}, { __mode = "k" })
    local farmDrawerZeni = setmetatable({}, { __mode = "k" })
    local farmZeniDrawerOwners = setmetatable({}, { __mode = "k" })
    local farmSlidePrompts = setmetatable({}, { __mode = "k" })
    local farmSlidePromptOwners = setmetatable({}, { __mode = "k" })
    local farmZeniPromptCache = setmetatable({}, { __mode = "k" })
    local farmEvadePoint
    local farmEvadeDirection
    local farmEvadeEnemy
    local function clearFarmEvade()
        farmEvadeAnchor = nil
        farmEvadeCharacter = nil
        farmEvadePoint = nil
        farmEvadeDirection = nil
        farmEvadeEnemy = nil
    end
    local function farmZeniNode(object)
        return object and (object:IsA("Model") or object:IsA("BasePart") or object:IsA("Tool")) and object.Name:match("^Zeni_%d+$") ~= nil
    end
    local function farmDrawerNode(object)
        return object and object.Name:match("^tana[123]$") ~= nil and object.Parent and object.Parent.Name == "Shelf"
    end
    local function trackFarmZeniNode(object, adding)
        if adding then
            if not farmZeniNode(object) or farmMapZeni[object] then return end
            farmMapZeni[object] = true
            local owners = {}
            local parent = object.Parent
            while parent and parent ~= mapFolder do
                if farmDrawerNode(parent) then
                    local contents = farmDrawerZeni[parent]
                    if not contents then
                        contents = setmetatable({}, { __mode = "k" })
                        farmDrawerZeni[parent] = contents
                    end
                    contents[object] = true
                    table.insert(owners, parent)
                end
                parent = parent.Parent
            end
            farmZeniDrawerOwners[object] = owners
        else
            farmMapZeni[object] = nil
            for _, drawer in ipairs(farmZeniDrawerOwners[object] or {}) do
                local contents = farmDrawerZeni[drawer]
                if contents then
                    contents[object] = nil
                    if not next(contents) then farmDrawerZeni[drawer] = nil end
                end
            end
            farmZeniDrawerOwners[object] = nil
            farmZeniPromptCache[object] = nil
        end
    end
    local function trackFarmSlidePrompt(prompt, adding)
        if not prompt or not prompt:IsA("ProximityPrompt") then return end
        if adding then
            if prompt.Name ~= "slidePrompt" or farmSlidePromptOwners[prompt] then return end
            local point = prompt.Parent
            while point and point ~= mapFolder and point.Name ~= "InteractPoint" do
                point = point.Parent
            end
            if not point or point == mapFolder then return end
            local owner = point.Parent
            local owners = { point }
            farmSlidePrompts[point] = prompt
            if owner and (farmDrawerNode(owner) or owner.Name == "Zabuton") then
                farmSlidePrompts[owner] = prompt
                table.insert(owners, owner)
            end
            farmSlidePromptOwners[prompt] = owners
        else
            for _, owner in ipairs(farmSlidePromptOwners[prompt] or {}) do
                if farmSlidePrompts[owner] == prompt then farmSlidePrompts[owner] = nil end
            end
            farmSlidePromptOwners[prompt] = nil
        end
    end
    local function clearFarmMapCaches()
        table.clear(farmMapZeni)
        table.clear(farmShelves)
        table.clear(farmZabutons)
        table.clear(farmZabutonRescans)
        table.clear(farmZabutonRescanStarted)
        table.clear(farmDrawerZeni)
        table.clear(farmZeniDrawerOwners)
        table.clear(farmSlidePrompts)
        table.clear(farmSlidePromptOwners)
        table.clear(farmZeniPromptCache)
    end
    local instantEnabled = false
    local instantPrompts = {}
    local instantConnections = {}
    local flyActive = false
    local flySerial = 0
    local hoverConnection
    local function stopFarmHover()
        if hoverConnection then
            hoverConnection:Disconnect()
            hoverConnection = nil
        end
    end
    local function startFarmHover()
        stopFarmHover()
        local player = Players.LocalPlayer
        local character = player and player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local humanoid = character and character:FindFirstChildWhichIsA("Humanoid")
        if not root or not humanoid or humanoid.Health <= 0 then return end
        local target = root.CFrame
        hoverConnection = RunService.Heartbeat:Connect(function()
            if not alive or not (farmEnabled or ropeActive) or Players.LocalPlayer.Character ~= character or not root.Parent or humanoid.Health <= 0 then
                stopFarmHover()
                return
            end
            if flyActive then
                if not farmFlying and not ropeActive then stopFarmHover() end
                return
            end
            pcall(function()
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
                root.CFrame = target
            end)
        end)
    end
    local tpWalk = false
    local tpSpeed = 16
    local noclip = false
    local noclipCollisions = {}
    local function restoreNoclip()
        for part, value in pairs(noclipCollisions) do
            pcall(function() if part.Parent then part.CanCollide = value end end)
            noclipCollisions[part] = nil
        end
    end
    local espGui = Instance.new("ScreenGui")
    espGui.Name = "PetapetaESP"
    espGui.ResetOnSpawn = false
    espGui.IgnoreGuiInset = true
    espGui.DisplayOrder = -100
    espGui.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui") or CoreGui

    local function hideDoor(door)
        local parent = door.Parent
        if deleteDoors and parent and not removedDoors[door] then
            removedDoors[door] = parent
            door.Parent = nil
        end
    end

    local function restoreDoors()
        local cached = removedDoors
        removedDoors = {}
        for door, parent in pairs(cached) do
            if parent and parent:IsDescendantOf(Workspace) then
                pcall(function() if not door.Parent then door.Parent = parent end end)
            end
        end
    end

    local function removeMapObject(object)
        if farmZeniNode(object) or farmMapZeni[object] then trackFarmZeniNode(object, false) end
        if object:IsA("ProximityPrompt") and (object.Name == "slidePrompt" or farmSlidePromptOwners[object]) then
            trackFarmSlidePrompt(object, false)
        end
        farmShelves[object] = nil
        farmZabutons[object] = nil
        farmZabutonRescans[object] = nil
        farmZabutonRescanStarted[object] = nil
        mapDoors[object] = nil
        mapTouches[object] = nil
        mapSafes[object] = nil
        mapPapers[object] = nil
        dollRoomPapers[object] = nil
        ritualSheets[object] = nil
        televisions[object] = nil
        dollHeadPrompts[object] = nil
        dollMovePrompts[object] = nil
        if keys[object] and keys[object].scope == "map" then removeKey(object) end
        mapHides[object] = nil
        mapEspItems[object] = nil
    end

    local function addMapObject(object)
        if farmZeniNode(object) then trackFarmZeniNode(object, true) end
        if object.Name == "Shelf" then farmShelves[object] = true end
        if object.Name == "Zabuton" then farmZabutons[object] = true end
        if object:IsA("ProximityPrompt") and object.Name == "slidePrompt" then trackFarmSlidePrompt(object, true) end
        if mapEspNames[object.Name] and (object:IsA("Model") or object:IsA("BasePart") or object:IsA("Tool")) then
            mapEspItems[object] = true
        end
        local parent = object.Parent
        local inRoomDoorContainer = parent and (parent.Name == "Room" or (parent.Name == "Doors" and parent.Parent and parent.Parent.Name == "Room"))
        if object:IsA("Model") and (object.Name:match("^Fusuma%d+$") or (inRoomDoorContainer and (object.Name == "Door" or object.Name:match("^Door%d+$")))) then
            mapDoors[object] = true
            if deleteDoors then task.defer(function() guarded(function() hideDoor(object) end) end) end
        elseif object:IsA("Model") and object.Name == "Safe" then
            mapSafes[object] = true
        elseif object.Name == "Key" and object.Parent and object.Parent.Name == "Safe" then
            addKey(object, "map")
        elseif object:IsA("ProximityPrompt") and object.Name == "HeadlessDoll" and object.Parent and object.Parent.Name == "NoHeadPromptPoint" and object.Parent.Parent and object.Parent.Parent.Name == "DollHouseGimic" then
            dollHeadPrompts[object] = true
        elseif object:IsA("ProximityPrompt") and object.Name == "MoveDolls" and object.Parent and object.Parent.Name == "GimicPromptPoint" and object.Parent.Parent and object.Parent.Parent.Name == "DollHouseGimic" then
            dollMovePrompts[object] = true
        elseif (object:IsA("Model") or object:IsA("BasePart")) and object.Name == "HintPaper" then
            mapPapers[object] = true
        elseif object:IsA("Model") and (object.Name == "TelevisionW" or object.Name == "TelevisionN") then
            televisions[object] = true
        elseif object.Name == "Paper" and object.Parent and object.Parent.Name == "DollHouseGimic" then
            dollRoomPapers[object] = true
        elseif object.Name == "Sheet" and object.Parent and object.Parent.Name == "Other" and object.Parent.Parent and object.Parent.Parent.Name == "Room" then
            ritualSheets[object] = true
        elseif object:IsA("Model") and object.Name == "HideTansu" then
            mapHides[object] = true
        elseif object:IsA("BasePart") and (object.Name == "EventArea" or object.Name == "closePart") then
            mapTouches[object] = true
        end
    end

    local function bindMap(folder)
        if folder == mapFolder then
            return
        end
        disconnectAll(mapConnections)
        for key, entry in pairs(keys) do
            if entry.scope == "map" then removeKey(key) end
        end
        restoreDoors()
        table.clear(mapDoors)
        table.clear(mapTouches)
        table.clear(mapSafes)
        table.clear(mapPapers)
        table.clear(dollRoomPapers)
        table.clear(ritualSheets)
        table.clear(televisions)
        table.clear(dollHeadPrompts)
        table.clear(dollMovePrompts)
        table.clear(mapHides)
        table.clear(mapEspItems)
        clearFarmMapCaches()
        mapFolder = folder
        if not folder then
            return
        end
        for _, object in ipairs(folder:GetDescendants()) do
            addMapObject(object)
        end
        table.insert(mapConnections, folder.DescendantAdded:Connect(function(object)
            guarded(function()
                addMapObject(object)
            end)
        end))
        table.insert(mapConnections, folder.DescendantRemoving:Connect(function(object)
            guarded(function()
                removeMapObject(object)
            end)
        end))
    end

    local oldRefreshPaths = refreshPaths
    refreshPaths = function(forceEnemyScan)
        oldRefreshPaths()
        local server = Workspace:FindFirstChild("Server")
        local generated = server and server:FindFirstChild("MapGenerated")
        bindMap(generated and generated:FindFirstChild("Rooms"))
        local now = os.clock()
        if not forceEnemyScan and now - lastEnemyScan < enemyScanInterval then
            if now - lastTargetSync >= targetSyncInterval then
                lastTargetSync = now
                if syncCollectTargets then syncCollectTargets() end
                if syncEspTargets then syncEspTargets() end
            end
            return
        end
        lastEnemyScan = now
        local client = Workspace:FindFirstChild("Client")
        local enemyFolder = client and client:FindFirstChild("Enemy")
        local clientEnemy = enemyFolder and enemyFolder:FindFirstChild("ClientEnemy")
        local currentEnemies = {}
        if clientEnemy then
            if clientEnemy:IsA("Model") and (clientEnemy.PrimaryPart or clientEnemy:FindFirstChild("HumanoidRootPart") or clientEnemy:FindFirstChildWhichIsA("Humanoid")) then
                currentEnemies[clientEnemy] = true
            end
            for _, object in ipairs(clientEnemy:GetDescendants()) do
                if object:IsA("Model") then
                    local parent = object.Parent
                    local nested = false
                    while parent and parent ~= clientEnemy do
                        if parent:IsA("Model") then nested = true break end
                        parent = parent.Parent
                    end
                    if not nested and not currentEnemies[clientEnemy] then currentEnemies[object] = true end
                end
            end
        end
        local appeared = false
        for enemy in pairs(currentEnemies) do
            if not lastEnemies[enemy] then appeared = true end
        end
        for enemy in pairs(lastEnemies) do
            if not currentEnemies[enemy] then
                enemyRootParts[enemy] = nil
                enemyMotion[enemy] = nil
            end
        end
        table.clear(enemies)
        for enemy in pairs(currentEnemies) do
            enemies[enemy] = true
            enemyApi.updateEnemyMotion(enemy, now)
        end
        if notifyEnemy and appeared then notify("Petapeta đã xuất hiện!", 8) end
        lastEnemies = currentEnemies
        lastTargetSync = now
        if syncCollectTargets then syncCollectTargets() end
        if syncEspTargets then syncEspTargets() end
    end

    describeLevel = function()
        local level4 = next(dollRoomPapers) ~= nil or next(dollHeadPrompts) ~= nil or next(dollMovePrompts) ~= nil
        local level5 = next(ritualSheets) ~= nil
        local hasCommon = next(boxes) ~= nil
        for key, entry in pairs(keys) do
            if key.Parent and entry.scope == "item" then hasCommon = true end
        end
        local function scan(container)
            if not container then return end
            for _, object in ipairs(container:GetChildren()) do
                local name = object.Name
                if dollNames[name] then level4 = true end
                if name == "Rope" or name == "Lighter" or name == "Dish" then level5 = true end
                if name == "Key" or name:match("^OfudaBox%d+$") then hasCommon = true end
            end
        end
        local player = Players.LocalPlayer
        scan(itemFolder)
        scan(player and player:FindFirstChildOfClass("Backpack"))
        scan(player and player.Character)
        local safe = next(mapSafes) ~= nil
        local categories = (safe and 1 or 0) + (level4 and 1 or 0) + (level5 and 1 or 0)
        if categories > 1 then return "Level chưa rõ: có dữ liệu của nhiều màn." end
        if level4 then return "Level ước tính: 4." end
        if level5 then return "Level ước tính: 5." end
        if safe then return "Level ước tính: 2 hoặc 3." end
        if hasCommon then return "Level có thể là 1; cũng có thể Safe chưa tải ở Level 2–3." end
        return "Chưa đủ dữ liệu để xác định level." 
    end

    local function promptPosition(prompt)
        local holder = prompt.Parent
        if not holder then
            return nil
        end
        if holder:IsA("Attachment") then
            return holder.WorldPosition
        end
        local cf = findPosition(holder)
        return cf and cf.Position or nil
    end

    local function tryDoor(door, character, root)
        local prim = door:FindFirstChild("Prim", true)
        if prim then
            for _, descendant in ipairs(prim:GetDescendants()) do
                if descendant:IsA("ProximityPrompt") and descendant.Enabled then
                    local position = promptPosition(descendant)
                    if position and (position - root.Position).Magnitude <= descendant.MaxActivationDistance and type(fireproximityprompt) == "function" then
                        guarded(function()
                            fireproximityprompt(descendant)
                        end)
                    end
                end
            end
        end
        if type(firetouchinterest) == "function" then
            for part in pairs(mapTouches) do
                if part.Parent and (part.Position - root.Position).Magnitude <= 12 then
                    guarded(function()
                        firetouchinterest(root, part, 0)
                        firetouchinterest(root, part, 1)
                    end)
                end
            end
        end
    end

    local function doorPoint(door, from)
        local prim = door:FindFirstChild("Prim", true)
        local cf = prim and findPosition(prim) or findPosition(door)
        if not cf then
            return nil
        end
        local side = (from - cf.Position):Dot(cf.LookVector) >= 0 and 1 or -1
        return cf.Position + cf.LookVector * side * 3, cf.Position
    end

    teleportTo = function(target, verticalOffset, absoluteY, travelSpeed, landingTime, direct, cancelWhen)
        if flyActive then
            error("Đang bay tới mục tiêu khác.")
        end
        local character, root = characterRoot()
        local targetCF = findPosition(target)
        if not targetCF then
            error("Không tìm thấy vị trí của mục tiêu.")
        end
        refreshPaths()
        local targetPosition = targetCF.Position
        local side = (root.Position - targetPosition):Dot(targetCF.LookVector) >= 0 and 1 or -1
        local finish = targetPosition + targetCF.LookVector * side * 4 + Vector3.new(0, 2 + (verticalOffset or 0), 0)
        if absoluteY then finish = Vector3.new(targetPosition.X, absoluteY, targetPosition.Z) end
        local start = root.Position
        local path = finish - start
        local pathLengthSquared = path:Dot(path)
        local candidates = {}
        if pathLengthSquared > 1 and not direct then
            for door in pairs(mapDoors) do
                if door.Parent then
                    local point = doorPoint(door, start)
                    if point then
                        local projection = (point - start):Dot(path) / pathLengthSquared
                        if projection > 0 and projection < 1 and (point - (start + path * projection)).Magnitude <= 12 then
                            table.insert(candidates, { door = door, point = point, order = projection })
                        end
                    end
                end
            end
        end
        table.sort(candidates, function(a, b)
            return a.order < b.order
        end)
        local waypoints = {}
        for i = 1, math.min(#candidates, 8) do
            table.insert(waypoints, candidates[i])
        end
        table.insert(waypoints, { point = finish })
        local length = 0
        local previous = start
        for _, waypoint in ipairs(waypoints) do
            length = length + (waypoint.point - previous).Magnitude
            previous = waypoint.point
        end
        local duration = math.clamp(length / (travelSpeed or 450), 0.12, 3)
        flyActive = true
        flySerial = flySerial + 1
        local serial = flySerial
        local collisions = {}
        local added
        local humanoid = character:FindFirstChildWhichIsA("Humanoid")
        local oldPlatform = humanoid and humanoid.PlatformStand
        local function disableCollision(part)
            if part:IsA("BasePart") and collisions[part] == nil then
                collisions[part] = part.CanCollide
                part.CanCollide = false
            end
        end
        local success, failure = pcall(function()
            for _, part in ipairs(character:GetDescendants()) do
                disableCollision(part)
            end
            added = character.DescendantAdded:Connect(function(part)
                guarded(function()
                    disableCollision(part)
                end)
            end)
            if humanoid then
                humanoid.PlatformStand = true
            end
            for waypointIndex, waypoint in ipairs(waypoints) do
                if not alive or serial ~= flySerial or not root.Parent or Players.LocalPlayer.Character ~= character or (humanoid and humanoid.Health <= 0) then
                    error("PETAPETA_CHARACTER_UNAVAILABLE", 0)
                end
                local from = root.Position
                local segment = (waypoint.point - from).Magnitude
                local segmentTime = math.max(0.01, duration * segment / math.max(length, 1))
                if waypointIndex == #waypoints then segmentTime = math.max(segmentTime, landingTime or 0.4) end
                local elapsed = 0
                while elapsed < segmentTime do
                    if not alive or serial ~= flySerial or not root.Parent or Players.LocalPlayer.Character ~= character or (humanoid and humanoid.Health <= 0) then
                        error("PETAPETA_CHARACTER_UNAVAILABLE", 0)
                    end
                    local delta = RunService.Heartbeat:Wait()
                    if cancelWhen and cancelWhen() then error("PETAPETA_FARM_INTERRUPTED", 0) end
                    elapsed = elapsed + delta
                    local progress = math.min(elapsed / segmentTime, 1)
                    if waypointIndex == #waypoints then progress = 1 - (1 - progress) ^ 2 end
                    local position = from:Lerp(waypoint.point, progress)
                    local deltaLook = waypoint.point - position
                    local look = Vector3.new(deltaLook.X, 0, deltaLook.Z)
                    if look.Magnitude < 0.01 then
                        local targetLook = targetPosition - position
                        look = Vector3.new(targetLook.X, 0, targetLook.Z)
                    end
                    if look.Magnitude < 0.01 then
                        local currentLook = root.CFrame.LookVector
                        look = Vector3.new(currentLook.X, 0, currentLook.Z)
                        if look.Magnitude < 0.01 then look = Vector3.new(0, 0, -1) end
                    end
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                    character:PivotTo(CFrame.lookAt(position, position + look))
                end
                if waypoint.door and waypoint.door.Parent then
                    tryDoor(waypoint.door, character, root)
                end
            end
            local direction = targetPosition - root.Position
            local horizontal = Vector3.new(direction.X, 0, direction.Z)
            if horizontal.Magnitude > 0.01 then
                character:PivotTo(CFrame.lookAt(root.Position, root.Position + horizontal))
                local camera = Workspace.CurrentCamera
                if camera and (targetPosition - camera.CFrame.Position).Magnitude > 0.01 then
                    camera.CFrame = CFrame.lookAt(camera.CFrame.Position, targetPosition)
                end
            end
        end)
        if added then
            added:Disconnect()
        end
        pcall(function()
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end)
        for part, value in pairs(collisions) do
            pcall(function()
                if part.Parent then
                    part.CanCollide = value
                end
            end)
        end
        if humanoid and humanoid.Parent then
            pcall(function()
                humanoid.PlatformStand = oldPlatform
            end)
        end
        flyActive = false
        if not noclip then restoreNoclip() end
        if not success then
            error(failure)
        end
    end

    local function hintLabel(paper)
        local gui = paper and (paper:FindFirstChild("SurfaceGui") or paper:FindFirstChildWhichIsA("SurfaceGui", true))
        local label = gui and (gui:FindFirstChild("TextLabel") or gui:FindFirstChildWhichIsA("TextLabel", true))
        if label and label:IsA("TextLabel") then
            return label
        end
        return nil
    end

    local function closestHint(root)
        local available = {}
        for paper in pairs(mapPapers) do
            local label = hintLabel(paper)
            if paper.Parent and label and label.Text ~= "" then
                available[paper] = true
            end
        end
        return nearest(available, root)
    end

    local function renderPart(object)
        if object:IsA("BasePart") then
            return object
        end
        if object:IsA("Model") then
            return object.PrimaryPart or object:FindFirstChildWhichIsA("BasePart", true)
        end
        if object:IsA("Tool") then return object:FindFirstChildWhichIsA("BasePart", true) end
        return nil
    end

    local function level9EspObject(target)
        if renderPart(target.object) then return target.object end
        local current = target.prompt and target.prompt.Parent
        while current and current ~= target.object.Parent do
            if current:IsA("BasePart") or current:IsA("Model") or current:IsA("Tool") then return current end
            current = current.Parent
        end
        return target.object:FindFirstChildWhichIsA("BasePart", true)
    end

    local function destroyEsp(object)
        local entry = espEntries[object]
        if entry then
            entry.highlight:Destroy()
            entry.billboard:Destroy()
            entry.line:Destroy()
            espEntries[object] = nil
        end
    end

    local function createEsp(object, kind, title, color)
        local part = renderPart(object)
        if not part then return end
        local highlight = Instance.new("Highlight")
        highlight.Adornee = object:IsA("Tool") and part or object
        highlight.FillColor = color
        highlight.OutlineColor = color
        highlight.FillTransparency = 0.65
        highlight.OutlineTransparency = 0
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.Parent = espGui
        local billboard = Instance.new("BillboardGui")
        billboard.Adornee = part
        billboard.AlwaysOnTop = true
        billboard.Size = UDim2.fromOffset(180, 52)
        billboard.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
        billboard.Parent = espGui
        local text = Instance.new("TextLabel")
        text.BackgroundTransparency = 1
        text.Size = UDim2.fromScale(1, 1)
        text.Font = Enum.Font.FredokaOne
        text.TextSize = 14
        text.TextColor3 = color
        text.TextStrokeTransparency = 0
        text.Parent = billboard
        local line = Instance.new("Frame")
        line.AnchorPoint = Vector2.new(0.5, 0.5)
        line.BackgroundColor3 = color
        line.BorderSizePixel = 0
        line.Visible = false
        line.Parent = espGui
        espEntries[object] = { highlight = highlight, billboard = billboard, text = text, line = line, part = part, kind = kind, title = title }
    end

    local level8Targets = (function()
        local cachedMap
        local savedByRoom = setmetatable({}, { __mode = "k" })
        return function(reset)
        local boxes, predicted = {}, {}
        if reset or cachedMap ~= mapFolder then
            savedByRoom = setmetatable({}, { __mode = "k" })
            cachedMap = mapFolder
        end
        if reset or not mapFolder then return boxes, predicted end
        for _, room in ipairs(mapFolder:GetChildren()) do
            if room.Name:match("^TsuzuraRoom[%w]*$") then
                local roomBoxes = {}
                for _, object in ipairs(room:GetDescendants()) do
                    if object.Name == "Tsuzura" then
                        local box = object:FindFirstChild("Box")
                        if box and renderPart(box) then
                            roomBoxes[box] = true
                            boxes[box] = true
                        elseif renderPart(object) then
                            boxes[object] = true
                        end
                    elseif object.Name == "BoxUnit" then
                        -- Render models/parts directly, and use a representative
                        -- part if BoxUnit is a Folder. Avoid duplicate Tsuzura.
                        if not object:FindFirstChild("Tsuzura", true) then
                            local representation = renderPart(object) and object or object:FindFirstChildWhichIsA("BasePart", true)
                            if representation then boxes[representation] = true end
                        end
                    end
                end
                -- The Kid hint belongs to the central TsuzuraRoom. A nearest
                -- box is only a spatial guess, not proof that it contains a Kid.
                if room.Name == "TsuzuraRoom" and next(roomBoxes) then
                    local state = savedByRoom[room]
                    if not state then
                        state = {}
                        savedByRoom[room] = state
                    end
                    local observed = {}
                    local function considerKids(kids)
                        local points = {}
                        local function addKid(kid)
                            local part
                            if kid:IsA("Model") then
                                part = kid:FindFirstChild("HumanoidRootPart", true) or renderPart(kid)
                            elseif kid:IsA("BasePart") then
                                part = kid
                            end
                            if part and part:IsA("BasePart") and part.Parent then table.insert(points, { kid = kid, position = part.Position }) end
                        end
                        local function scan(container)
                            for _, child in ipairs(container:GetChildren()) do
                                if child:IsA("Model") or child:IsA("BasePart") then
                                    addKid(child)
                                elseif child:IsA("Folder") then
                                    scan(child)
                                end
                            end
                        end
                        if kids:IsA("Model") and kids:FindFirstChildWhichIsA("Humanoid") then addKid(kids) else scan(kids) end
                        for _, point in ipairs(points) do
                            local nearestBoxes, bestDistance = {}, nil
                            local position = point.position
                            for box in pairs(roomBoxes) do
                                local part = renderPart(box)
                                if box.Parent and part and part.Parent then
                                    local distance = (part.Position - position).Magnitude
                                    if not bestDistance or distance < bestDistance - 0.05 then
                                        bestDistance = distance
                                        table.clear(nearestBoxes)
                                        table.insert(nearestBoxes, box)
                                    elseif math.abs(distance - bestDistance) <= 0.05 then
                                        table.insert(nearestBoxes, box)
                                    end
                                end
                            end
                            local nearestSet = {}
                            for _, box in ipairs(nearestBoxes) do nearestSet[box] = true end
                            observed[point.kid] = nearestSet
                        end
                    end
                    for _, child in ipairs(room:GetChildren()) do
                        if child.Name == "Kids" then considerKids(child) end
                    end
                    -- Each Kid retains its own last nearest box even after
                    -- it disappears; other Kids moving must not erase it.
                    -- If the same instance returns, update its record instead
                    -- of accumulating that Kid's old intermediate positions.
                    for kid, current in pairs(observed) do state[kid] = current end
                    for kid, remembered in pairs(state) do
                        for box in pairs(remembered) do
                            if box.Parent and roomBoxes[box] then
                                predicted[box] = true
                            else
                                remembered[box] = nil
                            end
                        end
                        if not next(remembered) then state[kid] = nil end
                    end
                end
            end
        end
        return boxes, predicted
        end
    end)()

    local function collectEsp()
        local wanted = {}
        if espSelection["Key"] then
            for key, entry in pairs(keys) do
                local safe = entry.scope == "map" and key.Parent
                local unlocked = safe and safe:FindFirstChild("Unlocked")
                if entry.scope ~= "map" or (unlocked and unlocked:IsA("BoolValue") and unlocked.Value) then
                    wanted[key] = { "Items", "Key", Color3.fromRGB(0, 255, 100) }
                end
            end
        end
        if espSelection["Ofuda Box"] then
            for box in pairs(boxes) do wanted[box] = { "Items", box.Name, Color3.fromRGB(0, 255, 100) } end
        end
        if espSelection["Hint Paper"] then
            for paper in pairs(mapPapers) do wanted[paper] = { "Items", "Hint Paper", Color3.fromRGB(0, 255, 100) } end
        end
        if espSelection["Safe"] then
            for safe in pairs(mapSafes) do
                local door = safe:FindFirstChild("Door")
                if door and (door:IsA("Model") or door:IsA("BasePart")) then
                    wanted[door] = { "Items", "Safe", Color3.fromRGB(0, 255, 100) }
                end
            end
        end
        for doll, title in pairs(dolls) do
            if espSelection["Doll"] then wanted[doll] = { "Dolls", title, Color3.fromRGB(0, 255, 100) } end
        end
        if itemFolder then
            for _, item in ipairs(itemFolder:GetChildren()) do
                local name = dollNames[item.Name] or collectName(item)
                if espSelection[name] and name ~= "Key" and name ~= "Ofuda Box" and not dollNames[item.Name] and (item:IsA("Model") or item:IsA("BasePart") or item:IsA("Tool")) then
                    wanted[item] = { "Items", name, Color3.fromRGB(0, 255, 100) }
                end
            end
        end
        for item in pairs(mapEspItems) do
            if item.Parent and espSelection[item.Name] then
                local ancestor = item.Parent
                local nested = false
                while ancestor and ancestor ~= mapFolder do
                    if ancestor.Name == item.Name and mapEspItems[ancestor] then nested = true break end
                    ancestor = ancestor.Parent
                end
                if not nested then wanted[item] = { "Items", item.Name, Color3.fromRGB(0, 255, 100) } end
            end
        end
        if espSelection["Hộp Level 8"] or espSelection["Hộp dự đoán Kid"] then
            local level8Boxes, predicted = level8Targets()
            if espSelection["Hộp Level 8"] then
                for box in pairs(level8Boxes) do wanted[box] = { "Level8Box", "Hộp Level 8", Color3.fromRGB(80, 200, 255) } end
            end
            if espSelection["Hộp dự đoán Kid"] then
                for box in pairs(predicted) do wanted[box] = { "Level8KidGuess", "Dự đoán Kid", Color3.fromRGB(255, 120, 40) } end
            end
        end
        if level9EspEnabled then
            for _, target in ipairs(getLevel9Targets()) do
                local object = level9EspObject(target)
                if object and object.Parent then
                    wanted[object] = { "Level9", "Level 9 · " .. target.name, Color3.fromRGB(255, 170, 60) }
                end
            end
        end
        if espPlayerEnabled then
            for _, player in ipairs(Players:GetPlayers()) do
                if player ~= Players.LocalPlayer then
                    local character = player.Character
                    if character and character.Parent then
                        wanted[character] = { "Player", player.Name, Color3.fromRGB(180, 80, 255) }
                    end
                end
            end
        end
        if espSelection["Petapeta"] then
            for enemy in pairs(enemies) do wanted[enemy] = { "Enemy", "Petapeta", Color3.fromRGB(255, 50, 50) } end
        end
        if espSelection["Tủ trốn"] then
            for hide in pairs(mapHides) do wanted[hide] = { "Hide", "Tủ trốn", Color3.fromRGB(255, 225, 0) } end
        end
        for object, entry in pairs(espEntries) do
            local info = wanted[object]
            if not info or not object.Parent or not entry.part.Parent or (entry.part ~= object and not entry.part:IsDescendantOf(object)) or entry.kind ~= info[1] or entry.title ~= info[2] then
                destroyEsp(object)
            end
        end
        for object, info in pairs(wanted) do
            if object.Parent and not espEntries[object] then
                guarded(function() createEsp(object, info[1], info[2], info[3]) end)
            end
        end
    end

    local function updateEsp()
        local camera = Workspace.CurrentCamera
        local player = Players.LocalPlayer
        local character = player and player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not camera or not root then
            for _, entry in pairs(espEntries) do
                entry.line.Visible = false
                entry.billboard.Enabled = false
                entry.highlight.Enabled = false
            end
            return
        end
        for object, entry in pairs(espEntries) do
            if object.Parent and entry.part.Parent then
                entry.billboard.Enabled = true
                entry.highlight.Enabled = true
                local pos = entry.part.Position
                local distance = root and math.floor((pos - root.Position).Magnitude + 0.5) or 0
                entry.text.Text = entry.title .. "\n" .. distance .. " studs"
                local point, visible = camera:WorldToViewportPoint(pos)
                entry.line.Visible = visible and point.Z > 0
                if entry.line.Visible then
                    local origin = Vector2.new(camera.ViewportSize.X / 2, camera.ViewportSize.Y)
                    local dest = Vector2.new(point.X, point.Y)
                    local diff = dest - origin
                    entry.line.Position = UDim2.fromOffset((origin.X + dest.X) / 2, (origin.Y + dest.Y) / 2)
                    entry.line.Size = UDim2.fromOffset(diff.Magnitude, 1)
                    entry.line.Rotation = math.deg(math.atan2(diff.Y, diff.X))
                end
            end
        end
    end

    local EspSection = Main:AddSection("ESP")
    local espDropdown = EspSection:AddDropdown("EspTargets", {
        Title = "Chọn ESP",
        Description = "Có thể chọn nhiều mục cùng lúc",
        Values = espValues,
        Multi = true,
        Default = {},
        Callback = runCallback(function(value)
            local level8Boxes = espSelection["Hộp Level 8"]
            local level8Kids = espSelection["Hộp dự đoán Kid"]
            espSelection = {}
            if type(value) == "table" then
                for name, enabled in pairs(value) do
                    if enabled == true and espAllowed[name] then espSelection[name] = true end
                end
            end
            espSelection["Hộp Level 8"] = level8Boxes
            espSelection["Hộp dự đoán Kid"] = level8Kids
            refreshPaths()
            collectEsp()
        end)
    })

    syncEspTargets = function()
        local changed = false
        if itemFolder then
            for _, item in ipairs(itemFolder:GetChildren()) do
                if item:IsA("Model") or item:IsA("BasePart") or item:IsA("Tool") then
                    local name = normalizeEspName(collectName(item))
                    if name ~= "" and #name <= 120 and not espAllowed[name] then
                        espAllowed[name] = true
                        table.insert(espValues, name)
                        changed = true
                    end
                end
            end
        end
        if changed then
            table.sort(espValues)
            espDropdown:SetValues(espValues)
        end
    end

    local NotifySection = Main:AddSection("Notify")
    NotifySection:AddToggle("NotifyPetapeta", {
        Title = "Notify Petapeta",
        Default = false,
        Callback = runCallback(function(value)
            notifyEnemy = value
            if value then
                lastEnemies = {}
                refreshPaths()
            end
        end)
    })

    local DoorSection = Main:AddSection("Door")
    DoorSection:AddToggle("DeleteDoor", {
        Title = "Delete Door",
        Default = false,
        Callback = runCallback(function(value)
            deleteDoors = value
            if value then
                refreshPaths()
                local list = {}
                for door in pairs(mapDoors) do table.insert(list, door) end
                for _, door in ipairs(list) do
                    if door.Parent then hideDoor(door) end
                end
            else
                restoreDoors()
            end
        end)
    })

    local PlayerSection = Player:AddSection("Walk Speed")
    PlayerSection:AddToggle("TPWalk", { Title = "Walk Speed", Default = false, Callback = runCallback(function(value) tpWalk = value end) })
    PlayerSection:AddSlider("TPWalkSpeed", { Title = "Speed (stud/s)", Default = 16, Min = 16, Max = 200, Rounding = 0, Callback = runCallback(function(value) tpSpeed = value end) })

    local VisionSection = Player:AddSection("Vision")
    VisionSection:AddToggle("NightVision", {
        Title = "Night Vision",
        Default = true,
        Callback = runCallback(function(value)
            nightVision = value
            if not value then
                for property, original in pairs(lightingOriginal) do
                    pcall(function() Lighting[property] = original end)
                    lightingOriginal[property] = nil
                end
                for atmosphere, parent in pairs(hiddenAtmospheres) do
                    pcall(function()
                        if not atmosphere.Parent and (parent == Lighting or parent:IsDescendantOf(Lighting)) then
                            atmosphere.Parent = parent
                        end
                    end)
                    hiddenAtmospheres[atmosphere] = nil
                end
            end
        end)
    })

    local PlayerEspSection = Player:AddSection("ESP")
    PlayerEspSection:AddToggle("EspPlayers", {
        Title = "ESP Player",
        Default = false,
        Callback = runCallback(function(value)
            espPlayerEnabled = value
            collectEsp()
        end)
    })

    local InteractionSection = Player:AddSection("Interaction")
    InteractionSection:AddToggle("InstantInteraction", {
        Title = "Instant Interaction",
        Description = "HoldDuration = 0 trong 100 studs",
        Default = false,
        Callback = runCallback(function(value)
            instantEnabled = value
            disconnectAll(instantConnections)
            if value then
                table.insert(instantConnections, Workspace.DescendantAdded:Connect(function(object)
                    if object:IsA("ProximityPrompt") then instantPrompts[object] = true end
                end))
                table.insert(instantConnections, Workspace.DescendantRemoving:Connect(function(object)
                    if instantPrompts[object] then
                        instantPrompts[object] = nil
                        releaseHold(object, "instant")
                    end
                end))
                for _, object in ipairs(Workspace:GetDescendants()) do
                    if object:IsA("ProximityPrompt") then instantPrompts[object] = true end
                end
            else
                table.clear(instantPrompts)
                for prompt in pairs(instantHolds) do releaseHold(prompt, "instant") end
            end
        end)
    })

    local MovementSection = Player:AddSection("Movement")
    MovementSection:AddToggle("Noclip", { Title = "Noclip", Default = false, Callback = runCallback(function(value)
        noclip = value
        if not value and not flyActive then restoreNoclip() end
    end) })
    table.insert(featureConnections, RunService.Stepped:Connect(function()
        guarded(function()
            if noclip and not flyActive then
                local character = Players.LocalPlayer.Character
                if character then
                    for _, part in ipairs(character:GetDescendants()) do
                        if part:IsA("BasePart") then
                            if noclipCollisions[part] == nil then noclipCollisions[part] = part.CanCollide end
                            part.CanCollide = false
                        end
                    end
                end
            end
        end)
    end))

    table.insert(featureConnections, RunService.Heartbeat:Connect(function(delta)
        guarded(function()
            if tpWalk and not flyActive then
                local player = Players.LocalPlayer
                local character = player and player.Character
                local humanoid = character and character:FindFirstChildWhichIsA("Humanoid")
                if humanoid and humanoid.Health > 0 and humanoid.MoveDirection.Magnitude > 0 then
                    local extra = math.max(0, tpSpeed - humanoid.WalkSpeed)
                    character:TranslateBy(humanoid.MoveDirection * extra * delta)
                end
            end
        end)
    end))
    table.insert(featureConnections, RunService.RenderStepped:Connect(function()
        guarded(updateEsp)
    end))
    task.spawn(function()
        while alive do
            guarded(collectEsp)
            task.wait(1)
        end
    end)
    local function teleportOfuda()
        refreshPaths()
        local _, root = characterRoot()
        local box = nearest(boxes, root)
        if not box then error("Không tìm thấy Ofuda Box trong SpawnedItems.") end
        teleportTo(box, nil, 38)
    end

    local function teleportSpawnedKey()
        refreshPaths()
        local _, root = characterRoot()
        local available = {}
        for key, entry in pairs(keys) do
            if key.Parent and entry.scope == "item" then available[key] = true end
        end
        local key = nearest(available, root)
        if not key then error("Không tìm thấy Key trong SpawnedItems.") end
        teleportTo(key, nil, 38)
    end

    local function teleportSafe()
        refreshPaths()
        local _, root = characterRoot()
        local doors = {}
        for safe in pairs(mapSafes) do
            local door = safe:FindFirstChild("Door")
            if door and door.Parent then doors[door] = true end
        end
        local door = nearest(doors, root)
        if not door then error("Không tìm thấy Safe.Door trong Server.MapGenerated.Rooms.") end
        teleportTo(door)
    end

    local function teleportSafeKey()
        refreshPaths()
        local _, root = characterRoot()
        local safe = nearest(mapSafes, root)
        if not safe then error("Không tìm thấy Safe trong Server.MapGenerated.Rooms.") end
        local unlocked = safe:FindFirstChild("Unlocked")
        if not unlocked or not unlocked:IsA("BoolValue") or not unlocked.Value then
            error("Safe chưa báo Unlock; Key có thể đang bị ẩn. Hãy mở khóa Safe trước.")
        end
        local key = safe:FindFirstChild("Key")
        local keyHere = safe:FindFirstChild("KeyHere")
        local keyPosition = key and findPosition(key)
        local expectedPosition = keyHere and findPosition(keyHere)
        if not keyPosition or not expectedPosition or (keyPosition.Position - expectedPosition.Position).Magnitude > 30 then
            error("Key trong Safe chưa xuất hiện tại KeyHere; hãy đợi rồi thử lại.")
        end
        teleportTo(key, nil, 38)
    end

    local function teleportHint()
        refreshPaths()
        local _, root = characterRoot()
        local paper = nearest(mapPapers, root)
        if not paper then error("Không tìm thấy HintPaper trong Server.MapGenerated.Rooms.") end
        teleportTo(paper)
    end

    local function showHintPaper()
        refreshPaths()
        local _, root = characterRoot()
        local paper = closestHint(root)
        local label = paper and hintLabel(paper)
        if not label or label.Text == "" then return end
        notify(label.Text, 25)
    end

    local Level1Teleport = Main:AddSection("Teleport · Level 1")
    Level1Teleport:AddButton({ Title = "Teleport To Key", Callback = runCallback(teleportSpawnedKey, "Level 1") })
    Level1Teleport:AddButton({ Title = "Teleport To Ofuda Box", Callback = runCallback(teleportOfuda) })

    for _, level in ipairs({ 2, 3 }) do
        local section = Main:AddSection("Teleport · Level " .. level)
        section:AddButton({ Title = "Teleport To Key (Safe)", Callback = runCallback(teleportSafeKey, "Level 2–3") })
        section:AddButton({ Title = "Teleport To Ofuda Box", Callback = runCallback(teleportOfuda) })
        section:AddButton({ Title = "Teleport To Safe", Callback = runCallback(teleportSafe, "Level 2–3") })
        section:AddButton({ Title = "Teleport To Hint Paper", Callback = runCallback(teleportHint, "Level 2–3") })
        section:AddButton({ Title = "Show Hint Paper", Callback = runCallback(showHintPaper) })
    end

    -- Share only the auto-read code label with Safe Spy; keep the other Safe locals scoped.
    local safeSpyState = { label = "", rawAnswer = "", answerSource = "" }
    do
    local SafeSpySection = Main:AddSection("Safe Spy · Level 2–3")
    local safeSpyEnabled = false
    local safeSpyInstalled = false
    local safeSpyMode = "off"
    local safeSpyEntries = {}
    local safeSpyWriteWarned = false
    local safeSpyFile = "Petapeta_SafeSpy.json"

    -- Small, bounded serialization of only arguments passed to Safe-named
    -- remotes and the known memo event. Never sends or alters an invocation.
    local function safeSpyValue(value, depth, seen)
        local kind = typeof(value)
        if kind == "nil" then return { type = "nil" } end
        if kind == "boolean" or kind == "number" then
            if kind == "number" and (value ~= value or math.abs(value) == math.huge) then
                return { type = kind, value = tostring(value) }
            end
            return { type = kind, value = value }
        end
        if kind == "string" then return { type = kind, value = value:sub(1, 300) } end
        if kind == "Instance" then
            local ok, path = pcall(function() return value:GetFullName() end)
            return { type = kind, value = ok and path or "<unavailable>" }
        end
        if kind == "table" then
            if depth >= 4 then return { type = kind, truncated = "depth" } end
            if seen[value] then return { type = kind, truncated = "cycle" } end
            seen[value] = true
            local entries, count = {}, 0
            for key, item in pairs(value) do
                count = count + 1
                if count > 40 then break end
                table.insert(entries, { key = safeSpyValue(key, depth + 1, seen), value = safeSpyValue(item, depth + 1, seen) })
            end
            seen[value] = nil
            return { type = kind, entries = entries, truncated = count > 40 }
        end
        local ok, text = pcall(tostring, value)
        return { type = kind, value = ok and text:sub(1, 300) or "<unavailable>" }
    end
    local function safeSpyUi()
        local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
        local gameUI = playerGui and playerGui:FindFirstChild("GameUI")
        local lockUI = gameUI and gameUI:FindFirstChild("SafeLockUI")
        if not lockUI then return { found = false } end
        local result = { found = true, objects = {} }
        local nodes = { lockUI }
        for _, object in ipairs(lockUI:GetDescendants()) do table.insert(nodes, object) end
        for index, object in ipairs(nodes) do
            if index > 250 then result.truncated = true break end
            local ok, entry = pcall(function()
                local name = object:GetFullName()
                local marker = name:find("SafeLockUI", 1, true)
                local item = { path = marker and name:sub(marker) or object.Name, class = object.ClassName }
                if object:IsA("GuiObject") then
                    item.visible = object.Visible
                    item.rotation = object.Rotation
                end
                if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
                    item.text = object.Text:sub(1, 200)
                end
                if object:IsA("ValueBase") then item.value = safeSpyValue(object.Value, 0, {}) end
                local attrs = object:GetAttributes()
                if next(attrs) then item.attributes = safeSpyValue(attrs, 0, {}) end
                return item
            end)
            if ok then table.insert(result.objects, entry) end
        end
        return result
    end
    local function safeSpyFlush()
        if type(writefile) ~= "function" then return false end
        local ok = pcall(function()
            writefile(safeSpyFile, HttpService:JSONEncode({ version = 1, filter = "Safe-named remotes and MemoTextColorUpdateEvent only", entries = safeSpyEntries }))
        end)
        if not ok and not safeSpyWriteWarned then
            safeSpyWriteWarned = true
            notify("Safe Spy không ghi được file; dùng nút in log trong console.", 8)
        end
        return ok
    end
    -- Converts the auto-read answer's A-L position label for comparison only;
    -- this does not invoke a remote or change a dial.
    local function safeSpyGuess(label)
        if type(label) ~= "string" then return nil end
        local code = label:upper():gsub("[%s,;:%-]", "")
        if not code:match("^[A-L][A-L][A-L]$") then return nil end
        return { code:byte(1) - 64, code:byte(2) - 64, code:byte(3) - 64 }
    end
    local function safeSpyAppend(entry)
        entry.mode = entry.mode or safeSpyMode
        entry.guessedAlphabet123 = safeSpyGuess(entry.label)
        if safeSpyState.rawAnswer ~= "" then
            entry.autoReadAnswer = safeSpyState.rawAnswer
            entry.autoReadSource = safeSpyState.answerSource
        end
        if #safeSpyEntries >= 150 then table.remove(safeSpyEntries, 1) end
        table.insert(safeSpyEntries, entry)
        safeSpyFlush()
    end
    local function safeSpyInstall()
        if safeSpyInstalled then return true end
        if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then
            return false
        end
        local oldNamecall
        local closure = function(remote, ...)
            local method = getnamecallmethod()
            if alive and safeSpyEnabled and (method == "FireServer" or method == "InvokeServer") then
                local matchOk, matches = pcall(function()
                    if not (remote:IsA("RemoteEvent") or remote:IsA("RemoteFunction")) then return false end
                    return remote.Name:lower():find("safe", 1, true) ~= nil or remote.Name == "MemoTextColorUpdateEvent"
                end)
                if matchOk and matches then
                    local args = table.pack(...)
                    local capturedOk, captured = pcall(function()
                        local encoded = {}
                        for index = 1, math.min(args.n, 20) do encoded[index] = safeSpyValue(args[index], 0, {}) end
                        local result = { type = "remote", time = os.time(), label = safeSpyState.label,
                            autoReadAnswer = safeSpyState.rawAnswer, autoReadSource = safeSpyState.answerSource,
                            mode = "hook", remote = remote:GetFullName(), method = method,
                            argumentCount = args.n, arguments = encoded }
                        local guess, first = safeSpyGuess(safeSpyState.label), args[1]
                        if guess and type(first) == "table" and type(first[1]) == "number" and type(first[2]) == "number" and type(first[3]) == "number" then
                            local observed = { first[1], first[2], first[3] }
                            result.comparison = { observed = observed, expected = guess,
                                matches = observed[1] == guess[1] and observed[2] == guess[2] and observed[3] == guess[3],
                                note = "Comparison uses the auto-read code converted to A-L positions; it is diagnostic only and never rotates the rings." }
                        end
                        return result
                    end)
                    if capturedOk then
                        task.defer(function()
                            if alive then
                                local ok, ui = pcall(safeSpyUi)
                                if ok then captured.ui = ui end
                                safeSpyAppend(captured)
                            end
                        end)
                    end
                end
            end
            return oldNamecall(remote, ...)
        end
        if type(newcclosure) == "function" then closure = newcclosure(closure) end
        local ok, previous = pcall(function() return hookmetamethod(game, "__namecall", closure) end)
        if not ok or type(previous) ~= "function" then
            return false
        end
        oldNamecall = previous
        safeSpyInstalled = true
        return true
    end
    local safeSpyToggle
    safeSpyToggle = SafeSpySection:AddToggle("SafeSpyEnabled", {
        Title = "Safe Spy (chỉ ghi log)", Description = "Tự gắn code Auto Safe đã đọc nếu có; không xoay vòng.", Default = false,
        Callback = runCallback(function(value)
            if value then
                safeSpyMode = safeSpyInstall() and "hook" or "guess"
                safeSpyEnabled = true
                safeSpyAppend({ type = "start", time = os.time(), label = safeSpyState.label, ui = safeSpyUi() })
                local status = safeSpyMode == "hook" and "Safe Spy: đang bắt remote." or "Không hook được: chỉ đoán A=1…L=12, KHÔNG bắt arg."
                local output = type(writefile) == "function" and (" Log: " .. safeSpyFile) or " Không có writefile; dùng nút in log."
                notify(status .. output, 10)
            else
                safeSpyEnabled = false
                safeSpyMode = "off"
                safeSpyFlush()
            end
        end)
    })
    SafeSpySection:AddButton({
        Title = "Ghi trạng thái vòng Safe",
        Description = "Chụp trạng thái GUI và mã tự đọc nếu đã có",
        Callback = runCallback(function()
            safeSpyAppend({ type = "snapshot", time = os.time(), label = safeSpyState.label, ui = safeSpyUi() })
            notify("Đã ghi trạng thái Safe vào log.", 4)
        end)
    })
    SafeSpySection:AddButton({
        Title = "In Safe Spy log ra console",
        Callback = runCallback(function()
            print("[Nexus Safe Spy] " .. HttpService:JSONEncode({ version = 1, entries = safeSpyEntries }))
            notify("Đã in Safe Spy log ra console.", 4)
        end)
    })

    end

    do
    (function()
    -- Safe input is deliberately GUI-driven. The outgoing remote observed by
    -- Safe Spy is never used to set or rotate a dial.
    local SafeInputSection = Main:AddSection("Auto Open Safe · Beta")
    local safeInputCurrent = "AAA"
    local safeInputCurrentRevision = 1
    local safeInputAutoUsedCurrentRevision = 0
    local safeInputBusy = false
    local safeInputAutoEnabled = false
    local safeInputAutoGeneration = 0
    local safeInputAutoLock
    local safeInputAutoProcessedLock
    local safeInputAutoLastWarn = 0
    local safeInputClickBackend
    local safeInputClickEntries = {}
    local safeInputClickLogPath = "Petapeta_SafeClickLog.json"

    -- The current answer uses A-L directly: A=1, B=2, ... L=12.
    -- No legacy Katakana-to-position inference is used.
    local safeDialSymbolOrder = { "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L" }
    local safeDialSymbolIndex = {}
    for index, symbol in ipairs(safeDialSymbolOrder) do safeDialSymbolIndex[symbol] = index end

    local function safeInputLog(eventName, fields)
        local entry = { event = eventName, time = os.time() }
        for key, value in pairs(fields or {}) do entry[key] = value end
        if #safeInputClickEntries >= 160 then table.remove(safeInputClickEntries, 1) end
        table.insert(safeInputClickEntries, entry)
        local ok, encoded = pcall(function() return HttpService:JSONEncode(entry) end)
        if ok then
            print("[Nexus SafeClick] " .. encoded)
        else
            print("[Nexus SafeClick] " .. tostring(eventName) .. " (JSON encode failed)")
        end
    end

    local function safeInputFlushClickLog()
        if type(writefile) ~= "function" then return false end
        return pcall(function()
            writefile(safeInputClickLogPath, HttpService:JSONEncode({ version = 1, entries = safeInputClickEntries }))
        end)
    end

    local function safeInputParseCurrent(text)
        if type(text) ~= "string" or not text:match("%S") then text = "AAA" end
        local code = text:upper():gsub("<[^>]->", ""):gsub("[%s,;:%-]", "")
        if not code:match("^[A-L][A-L][A-L]$") then return nil, code end
        return { code:byte(1) - 64, code:byte(2) - 64, code:byte(3) - 64 }, code
    end

    local function safeInputCurrentIsDefault()
        local _, code = safeInputParseCurrent(safeInputCurrent)
        return code == "AAA"
    end

    local function safeInputCurrentReady()
        return safeInputCurrentRevision > safeInputAutoUsedCurrentRevision or safeInputCurrentIsDefault()
    end

    local function safeInputCodeTokens(text)
        if type(text) ~= "string" then return nil end
        local code = text:gsub("<[^>]->", ""):gsub("[%s%p]", ""):upper()
        if not code:match("^[A-L][A-L][A-L]$") then return nil end
        return { code:sub(1, 1), code:sub(2, 2), code:sub(3, 3) }, code
    end

    local function safeInputParseAnswer(text)
        local chars, rawCode = safeInputCodeTokens(text)
        if not chars then return nil end
        local indices = {}
        for index, char in ipairs(chars) do
            indices[index] = safeDialSymbolIndex[char]
        end
        return indices, rawCode, chars
    end

    local function safeInputReadHudCode()
        local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
        local gameUI = playerGui and playerGui:FindFirstChild("GameUI")
        local memo = gameUI and gameUI:FindFirstChild("Cp2SafeCode")
        memo = memo and memo:FindFirstChild("MemoFolder")
        if not memo then return nil end
        local parts = {}
        for index = 1, 3 do
            local entry = memo:FindFirstChild(string.format("Code%02d", index))
            local label = entry and (entry:FindFirstChild("ParamLabel", true) or entry:FindFirstChildWhichIsA("TextLabel", true))
            if not label or not label:IsA("TextLabel") or label.Text == "" then return nil end
            parts[index] = label.Text
        end
        return table.concat(parts), "PlayerGui.GameUI.Cp2SafeCode.MemoFolder"
    end

    local function safeInputReadAnswer()
        local hudText, hudSource = safeInputReadHudCode()
        if hudText then
            local indices, rawCode, symbols = safeInputParseAnswer(hudText)
            if indices then return indices, rawCode, symbols, hudSource end
        end

        refreshPaths()
        local _, root = characterRoot()
        local nearestPaper = root and closestHint(root)
        local orderedPapers = {}
        if nearestPaper then table.insert(orderedPapers, nearestPaper) end
        for paper in pairs(mapPapers) do
            if paper ~= nearestPaper and paper.Parent then table.insert(orderedPapers, paper) end
        end
        for _, paper in ipairs(orderedPapers) do
            local label = hintLabel(paper)
            if label and label.Text ~= "" then
                local indices, rawCode, symbols = safeInputParseAnswer(label.Text)
                if indices then
                    local ok, source = pcall(function() return paper:GetFullName() end)
                    return indices, rawCode, symbols, "HintPaper: " .. (ok and source or paper.Name)
                end
            end
        end
        return nil, nil, nil, "Không đọc được mã 3 ký tự từ Cp2SafeCode hoặc HintPaper."
    end

    local function safeInputCircle(lock, index)
        if not lock then return nil end
        local name = "Circle" .. tostring(index)
        return lock:FindFirstChild(name) or lock:FindFirstChild(name, true)
    end

    local function safeInputButton(lock, index, direction)
        local circle = safeInputCircle(lock, index)
        if not circle then return nil, nil, nil end
        local side = circle:FindFirstChild(direction) or circle:FindFirstChild(direction, true)
        if not side then return nil, circle, nil end
        if side:IsA("GuiButton") then return side, circle, side end
        local named = side:FindFirstChild("Button", true)
        if named and named:IsA("GuiButton") then return named, circle, side end
        local descendant = side:FindFirstChildWhichIsA("GuiButton", true)
        if descendant then return descendant, circle, side end
        -- Older UI builds attach a click handler directly to a Frame.
        if side:IsA("GuiObject") then return side, circle, side end
        return nil, circle, side
    end

    local function safeInputButtonInfo(button)
        local info = { name = button and button.Name, class = button and button.ClassName }
        if not button then return info end
        local okPath, path = pcall(function() return button:GetFullName() end)
        info.path = okPath and path or button.Name
        local okGeometry = pcall(function()
            local position, size = button.AbsolutePosition, button.AbsoluteSize
            info.position = { x = position.X, y = position.Y }
            info.size = { x = size.X, y = size.Y }
            info.center = { x = position.X + size.X / 2, y = position.Y + size.Y / 2 }
            info.rotation = button.Rotation
            info.visible = button.Visible
        end)
        if not okGeometry then info.geometryError = true end
        return info
    end

    local function safeInputButtons(lock, index, direction)
        local circle = safeInputCircle(lock, index)
        local side = circle and (circle:FindFirstChild(direction) or circle:FindFirstChild(direction, true))
        if not side then return {} end
        local buttons, seen = {}, {}
        local function add(object)
            if object and object:IsA("GuiObject") and not seen[object] then
                seen[object] = true
                table.insert(buttons, object)
            end
        end
        if side:IsA("GuiButton") then add(side) end
        local named = side:FindFirstChild("Button", true)
        if named and named:IsA("GuiButton") then add(named) end
        for _, object in ipairs(side:GetDescendants()) do
            if object:IsA("GuiButton") then add(object) end
        end
        add(side) -- Some game versions attach input connections to a Frame.
        return buttons
    end

    local function safeInputVisible(button)
        if not button or not button.Parent then return false end
        local node = button
        local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
        while node and node ~= playerGui do
            if node:IsA("GuiObject") and not node.Visible then return false end
            if node:IsA("ScreenGui") and not node.Enabled then return false end
            node = node.Parent
        end
        return node == playerGui
    end

    -- UI change is evidence only that a click path produced a visible reaction;
    -- it does not prove a correct letter or a server-side safe unlock.
    local function safeInputVisual(lock, index)
        local circle = safeInputCircle(lock, index)
        if not circle then return nil end
        local values = {}
        local objects = { circle }
        for _, item in ipairs(circle:GetDescendants()) do table.insert(objects, item) end
        local left = circle:FindFirstChild("Left") or circle:FindFirstChild("Left", true)
        local right = circle:FindFirstChild("Right") or circle:FindFirstChild("Right", true)
        for i, object in ipairs(objects) do
            local node, isControl = object, false
            while node and node ~= circle do
                if node == left or node == right then isControl = true break end
                node = node.Parent
            end
            if object:IsA("GuiObject") and not isControl then
                local ok, value = pcall(function()
                    local entry = tostring(i) .. ":" .. tostring(object.Visible) .. ":" .. tostring(object.Rotation) .. ":" .. tostring(object.Position)
                    if object:IsA("TextLabel") or object:IsA("TextBox") or object:IsA("TextButton") then
                        entry ..= ":" .. object.Text .. ":" .. tostring(object.TextColor3) .. ":" .. tostring(object.TextTransparency)
                    end
                    if object:IsA("ImageLabel") or object:IsA("ImageButton") then
                        entry ..= ":" .. object.Image .. ":" .. tostring(object.ImageRectOffset) .. ":" .. tostring(object.ImageRectSize)
                            .. ":" .. tostring(object.ImageColor3) .. ":" .. tostring(object.ImageTransparency)
                    end
                    return entry
                end)
                if ok then table.insert(values, value) end
            end
        end
        return #values > 0 and table.concat(values, "|") or nil
    end

    local function safeInputMethods(button)
        local methods = {}
        local function addSignal(signalName)
            local function fireArguments()
                if signalName == "MouseButton1Down" or signalName == "MouseButton1Up" then
                    local p, size = button.AbsolutePosition, button.AbsoluteSize
                    return p.X + size.X / 2, p.Y + size.Y / 2
                end
                if signalName == "Activated" then return nil, 1 end
                return
            end
            local okSignal, signal = pcall(function() return button[signalName] end)
            if not okSignal or not signal then return end
            if type(getconnections) == "function" then
                local got, list = pcall(getconnections, signal)
                if got and type(list) == "table" then
                    local fires, callbacks = {}, {}
                    for _, connection in ipairs(list) do
                        local enabledOk, enabled = pcall(function() return connection.Enabled end)
                        if not enabledOk or enabled ~= false then
                            local fireOk, fire = pcall(function() return connection.Fire end)
                            if not fireOk or type(fire) ~= "function" then
                                fireOk, fire = pcall(function() return connection.fire end)
                            end
                            if fireOk and type(fire) == "function" then table.insert(fires, { connection, fire }) end
                            local fnOk, fn = pcall(function() return connection.Function end)
                            if fnOk and type(fn) == "function" then table.insert(callbacks, fn) end
                        end
                    end
                    if #fires > 0 then
                        table.insert(methods, {
                            name = "getconnections.Fire/" .. signalName,
                            connectionCount = #fires,
                            call = function()
                                for _, pair in ipairs(fires) do pair[2](pair[1], fireArguments()) end
                            end
                        })
                    end
                    if #callbacks > 0 then
                        table.insert(methods, {
                            name = "getconnections.Function/" .. signalName,
                            connectionCount = #callbacks,
                            call = function() for _, fn in ipairs(callbacks) do fn(fireArguments()) end end
                        })
                    end
                end
            end
            if type(firesignal) == "function" then
                table.insert(methods, {
                    name = "firesignal/" .. signalName,
                    call = function() firesignal(signal, fireArguments()) end
                })
            end
        end
        for _, signalName in ipairs({ "MouseButton1Click", "Activated", "MouseButton1Down", "MouseButton1Up" }) do
            addSignal(signalName)
        end
        if type(mousemoveabs) == "function" and type(mouse1click) == "function" then
            table.insert(methods, { name = "mousemoveabs + mouse1click", call = function()
                local p, z = button.AbsolutePosition, button.AbsoluteSize
                if z.X <= 0 or z.Y <= 0 then error("Nút chưa có kích thước.") end
                mousemoveabs(p.X + z.X / 2, p.Y + z.Y / 2)
                mouse1click()
            end })
        end
        if type(mousemoveabs) == "function" and type(mouse1press) == "function" and type(mouse1release) == "function" then
            table.insert(methods, { name = "mousemoveabs + mouse1press/release", call = function()
                local p, z = button.AbsolutePosition, button.AbsoluteSize
                if z.X <= 0 or z.Y <= 0 then error("Nút chưa có kích thước.") end
                mousemoveabs(p.X + z.X / 2, p.Y + z.Y / 2)
                mouse1press()
                task.wait(0.06)
                mouse1release()
            end })
        end
        return methods
    end

    local safeInputPreferred
    local function safeInputClick(lock, index, direction)
        local buttons = safeInputButtons(lock, index, direction)
        if #buttons == 0 then return false, { error = "Không thấy nút " .. direction .. " của Circle" .. index .. "." } end
        local methods = {}
        for _, button in ipairs(buttons) do
            if safeInputVisible(button) then
                for _, method in ipairs(safeInputMethods(button)) do
                    method.button = button
                    table.insert(methods, method)
                end
            end
        end
        if #methods == 0 then return false, { error = "Không có phương thức bấm UI khả dụng." } end
        if safeInputPreferred then
            for i, method in ipairs(methods) do
                if method.name == safeInputPreferred then table.insert(methods, 1, table.remove(methods, i)) break end
            end
        end
        local tried, lastError = {}, nil
        for _, method in ipairs(methods) do
            if not alive or safeInputGui() ~= lock then return false, { error = "UI Safe đã đóng." } end
            if safeInputVisible(method.button) then
                local before = safeInputVisual(lock, index)
                if not before then return false, { error = "Không đọc được trạng thái vòng để kiểm tra; dừng để tránh bấm sai." } end
                table.insert(tried, method.name)
                local ok, err = pcall(method.call)
                if not ok then lastError = tostring(err) end
                for _ = 1, 5 do
                    task.wait(0.15)
                    if not alive or safeInputGui() ~= lock then return false, { error = "UI Safe đã đóng; kiểm tra lại vòng." } end
                    local after = safeInputVisual(lock, index)
                    if after and after ~= before then
                        safeInputPreferred = method.name
                        safeInputClickBackend = { method = method.name }
                        local info = safeInputButtonInfo(method.button)
                        info.method = method.name
                        info.connectionCount = method.connectionCount
                        safeInputLog("click_backend_selected", { method = method.name, tried = tried, button = info })
                        return true, info
                    end
                end
            end
        end
        local suffix = lastError and ("; lỗi cuối: " .. lastError:sub(1, 120)) or ""
        return false, { error = "Chưa thấy Circle" .. index .. " thay đổi sau " .. #tried .. " cách. Kiểm tra chữ hiện tại trước khi thử lại" .. suffix, tried = tried }
    end

    local function safeInputCircleSnapshot(lock, index)
        local circle = safeInputCircle(lock, index)
        local labels = {}
        if not circle then return labels end
        local objects = { circle }
        for _, object in ipairs(circle:GetDescendants()) do table.insert(objects, object) end
        for _, object in ipairs(objects) do
            if #labels >= 32 then break end
            if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
                local text = object.Text
                if type(text) == "string" and text:match("%S") then
                    local position = object.AbsolutePosition
                    table.insert(labels, {
                        name = object.Name,
                        text = text:sub(1, 40),
                        layoutOrder = object.LayoutOrder,
                        position = { x = position.X, y = position.Y },
                        rotation = object.Rotation
                    })
                end
            end
        end
        return labels
    end

    local function safeInputBuildPlan(lock)
        local current, currentCode = safeInputParseCurrent(safeInputCurrent)
        if not current then return nil, nil, "Nhập giá trị hiện tại dạng 3 chữ A–L; để trống sẽ dùng AAA." end
        local answer, rawAnswer, answerSymbols, source = safeInputReadAnswer()
        if not answer then return nil, nil, source or "Không đọc được đáp án Safe." end
        lock = lock or safeInputGui()
        if not lock then return nil, nil, "Mở UI Safe trước khi chạy." end

        local plan = {}
        local rotations = 0
        local circlePaths = {}
        local seenCircles = {}
        local initialCircleText = {}
        for index = 1, 3 do
            local right = (answer[index] - current[index]) % 12
            local left = (current[index] - answer[index]) % 12
            local direction, count = "Right", right
            if left < right then direction, count = "Left", left end
            local circle = safeInputCircle(lock, index)
            if not circle then return nil, nil, "Không tìm thấy SafeLockUI.Circle" .. index .. "." end
            if seenCircles[circle] then return nil, nil, "Circle" .. index .. " trỏ nhầm cùng UI object với Circle" .. seenCircles[circle] .. "." end
            seenCircles[circle] = index
            initialCircleText[index] = safeInputCircleSnapshot(lock, index)
            local okPath, path = pcall(function() return circle:GetFullName() end)
            circlePaths[index] = okPath and path or circle.Name
            local sidePath, buttonInfo
            if count > 0 then
                local button, _, side = safeInputButton(lock, index, direction)
                if not button then return nil, nil, "Không thấy nút " .. direction .. " của Circle" .. index .. "." end
                local okSide, resolvedSidePath = pcall(function() return side:GetFullName() end)
                sidePath = okSide and resolvedSidePath or (side and side.Name)
                buttonInfo = safeInputButtonInfo(button)
            end
            table.insert(plan, {
                index = index,
                direction = direction,
                count = count,
                currentIndex = current[index],
                targetIndex = answer[index],
                targetSymbol = answerSymbols[index],
                sidePath = sidePath,
                buttonInfo = buttonInfo
            })
            rotations = rotations + count
        end

        safeSpyState.label = string.char(64 + answer[1]) .. string.char(64 + answer[2]) .. string.char(64 + answer[3])
        safeSpyState.rawAnswer = rawAnswer
        safeSpyState.answerSource = source
        local planInfo = {
            source = source,
            rawAnswer = rawAnswer,
            targetSymbols = answerSymbols,
            targetIndices = answer,
            symbolOrder = safeDialSymbolOrder,
            initialCircleText = initialCircleText,
            clickBackend = safeInputClickBackend and safeInputClickBackend.method or "auto-pick-on-first-click",
            currentInput = currentCode,
            currentIndices = current,
            circles = circlePaths,
            steps = plan
        }
        return plan, rotations, nil, planInfo
    end

    local function safeInputThreatened()
        refreshPaths()
        local player = Players.LocalPlayer
        local character = player and player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root or not root.Parent then return true end
        if enemyApi.enemyNear(root.Position, 60) then return true end
        local safe = nearest(mapSafes, root)
        local safeCFrame = safe and findPosition(safe)
        return safeCFrame ~= nil and enemyApi.enemyNear(safeCFrame.Position, 60)
    end

    local function safeInputRunPlan(lock, plan, rotations, auto, token, planInfo)
        if safeInputBusy then return false end
        if auto and not safeInputCurrentReady() then return false end
        if auto and not safeInputCurrentIsDefault() then
            safeInputAutoUsedCurrentRevision = safeInputCurrentRevision
        end
        safeInputBusy = true
        if auto then safeInputAutoProcessedLock = lock end
        safeInputLog("plan", planInfo or { rotations = rotations })
        if rotations == 0 then
            safeInputLog("plan_no_click", { rotations = 0, note = "All three target indices already match current input." })
            safeInputBusy = false
            notify("Đáp án đã trùng giá trị hiện tại; không cần xoay. Hãy kiểm tra rồi tự xác nhận Safe.", 10)
            return true
        end
        -- The click backend is selected per attempt and accepted only after
        -- the targeted circle visibly changes.
        task.spawn(function()
            local ok, err = pcall(function()
                for _, step in ipairs(plan) do
                    for rotation = 1, step.count do
                        if not alive or safeInputGui() ~= lock then
                            error("UI Safe đã đóng; hãy kiểm tra lại các vòng.", 0)
                        end
                        if auto then
                            if not safeInputAutoEnabled or token ~= safeInputAutoGeneration then
                                error("Auto Safe đã tắt.", 0)
                            end
                            while true do
                                if not alive or safeInputGui() ~= lock then
                                    error("UI Safe đã đóng; hãy kiểm tra lại các vòng.", 0)
                                end
                                if not safeInputAutoEnabled or token ~= safeInputAutoGeneration then
                                    error("Auto Safe đã tắt.", 0)
                                end
                                if not safeInputThreatened() then break end
                                task.wait(0.2)
                            end
                        end
                        local _, circle, side = safeInputButton(lock, step.index, step.direction)
                        local okSide, sidePath = pcall(function() return side and side:GetFullName() end)
                        local before = safeInputCircleSnapshot(lock, step.index)
                        local clicked, clickInfo = safeInputClick(lock, step.index, step.direction)
                        if not clicked then
                            safeInputLog("click_failed", {
                                circle = step.index, direction = step.direction, rotation = rotation,
                                targetIndex = step.targetIndex, targetSymbol = step.targetSymbol,
                                button = clickInfo and clickInfo.path, side = okSide and sidePath or nil,
                                method = clickInfo and clickInfo.method,
                                error = clickInfo and clickInfo.error, before = before,
                                circlePath = circle and circle:GetFullName() or nil
                            })
                            safeInputFlushClickLog()
                            error(clickInfo and clickInfo.error or "Không bấm được nút Safe.", 0)
                        end
                        task.wait(0.35)
                        local after = safeInputCircleSnapshot(lock, step.index)
                        local beforeJson = HttpService:JSONEncode(before)
                        local afterJson = HttpService:JSONEncode(after)
                        safeInputLog("click", {
                            circle = step.index,
                            direction = step.direction,
                            rotation = rotation,
                            rotationsForCircle = step.count,
                            currentIndex = step.currentIndex,
                            targetIndex = step.targetIndex,
                            targetSymbol = step.targetSymbol,
                            method = clickInfo and clickInfo.method,
                            signal = clickInfo and clickInfo.signal,
                            connectionCount = clickInfo and clickInfo.connectionCount,
                            firedConnections = clickInfo and clickInfo.firedConnections,
                            button = clickInfo,
                            sidePath = okSide and sidePath or nil,
                            circlePath = circle and circle:GetFullName() or nil,
                            before = before,
                            after = after,
                            visibleTextChanged = beforeJson ~= afterJson
                        })
                    end
                end
                if alive then
                    notify("Đã thử xoay " .. rotations .. " lần. Kiểm tra từng vòng rồi tự xác nhận Safe.", 10)
                end
            end)
            safeInputBusy = false
            safeInputFlushClickLog()
            if not ok and alive then
                local intentionallyStopped = auto and (not safeInputAutoEnabled or token ~= safeInputAutoGeneration)
                if not intentionallyStopped then notify("Auto Safe dừng: " .. tostring(err), 10) end
            end
        end)
        return true
    end


    SafeInputSection:AddInput("SafeInputCurrent", {
        Title = "Vị trí hiện tại 3 vòng", Description = "Nhập A–L theo vòng 1–3; để trống dùng AAA. Đáp án tự đọc. Đổi Safe thì cập nhật vị trí hiện tại.",
        Default = "AAA", Placeholder = "Mặc định AAA", Numeric = false, Finished = false,
        Callback = runCallback(function(value)
            local nextValue = type(value) == "string" and value or ""
            if nextValue ~= safeInputCurrent then
                safeInputCurrent = nextValue
                safeInputCurrentRevision = safeInputCurrentRevision + 1
            end
        end)
    })
    SafeInputSection:AddButton({
        Title = "Test bấm Safe: Circle1 Right",
        Description = "Thử từng cách; chỉ tiếp tục khi Circle1 có phản hồi trực quan. Kiểm tra chữ hiện tại sau khi thử.",
        Callback = runCallback(function()
            if safeInputBusy then return end
            local lock = safeInputGui()
            if not lock then notify("Mở UI Safe trước khi thử.", 8) return end
            safeInputBusy = true
            task.spawn(function()
                local ok, changed, info = pcall(safeInputClick, lock, 1, "Right")
                safeInputBusy = false
                if alive then
                    if ok and changed then
                        notify("Circle1 có phản hồi với " .. tostring(info and info.method or "không rõ phương thức") .. ". Kiểm tra chữ hiện tại.", 9)
                    else
                        local detail = ok and info and info.error or changed
                        notify("Test Safe dừng: " .. tostring(detail), 10)
                    end
                end
            end)
        end)
    })
    SafeInputSection:AddButton({
        Title = "Preview Safe plan (không bấm)",
        Description = "Đọc code và in vị trí/hướng/lượt từng vòng ra console trước khi xoay",
        Callback = runCallback(function()
            local lock = safeInputGui()
            local plan, rotations, why, planInfo = safeInputBuildPlan(lock)
            if not plan then notify(why, 8) return end
            safeInputLog("plan_preview", planInfo)
            notify("Đã in plan (" .. rotations .. " lượt) ra console; chưa bấm nút nào.", 8)
        end)
    })
    SafeInputSection:AddButton({
        Title = "Auto Open Safe (Beta)", Description = "Xoay bằng UI; kiểm tra kết quả và xác nhận thủ công",
        Callback = runCallback(function()
            if safeInputBusy then return end
            local lock = safeInputGui()
            local plan, rotations, why, planInfo = safeInputBuildPlan(lock)
            if not plan then notify(why, 8) return end
            local auto = safeInputAutoEnabled
            safeInputRunPlan(lock, plan, rotations, auto, auto and safeInputAutoGeneration or nil, planInfo)
        end)
    })
    SafeInputSection:AddToggle("AutoSafe", {
        Title = "Auto Safe (Beta)",
        Description = "Chạy một lần khi Safe UI hiện; dùng UI, chờ nếu quái cách người chơi/Safe dưới 60 studs; vẫn xác nhận thủ công.",
        Default = false,
        Callback = runCallback(function(value)
            safeInputAutoEnabled = value
            safeInputAutoGeneration = safeInputAutoGeneration + 1
        end)
    })
    SafeInputSection:AddButton({
        Title = "In Safe Click log",
        Description = "In phương thức bấm, Circle/path, tọa độ và text trước/sau ra console",
        Callback = runCallback(function()
            print("[Nexus SafeClickLog] " .. HttpService:JSONEncode({ version = 1, entries = safeInputClickEntries }))
            local saved = safeInputFlushClickLog()
            notify(saved and ("Đã in log và lưu " .. safeInputClickLogPath .. ".") or "Đã in log ra console; executor không lưu được file.", 6)
        end)
    })

    task.spawn(function()
        while alive do
            local lock = safeInputGui()
            if not lock then
                safeInputAutoLock = nil
                safeInputAutoProcessedLock = nil
                safeInputAutoLastWarn = 0
            else
                if safeInputAutoLock ~= lock then
                    safeInputAutoLock = lock
                    safeInputAutoProcessedLock = nil
                    safeInputAutoLastWarn = 0
                end
                if safeInputAutoEnabled and safeInputAutoProcessedLock ~= lock and not safeInputBusy then
                    if not safeInputCurrentReady() then
                        if os.clock() - safeInputAutoLastWarn >= 8 then
                            safeInputAutoLastWarn = os.clock()
                            notify("Auto Safe đang chờ: nhập lại vị trí hiện tại A–L của Safe này; để trống hoặc AAA sẽ dùng mặc định.", 8)
                        end
                    else
                        local ok, plan, rotations, why, planInfo = pcall(safeInputBuildPlan, lock)
                        if not ok then
                            why = tostring(plan)
                            plan = nil
                            planInfo = nil
                        end
                        if plan then
                            local token = safeInputAutoGeneration
                            if not safeInputThreatened() then
                                safeInputRunPlan(lock, plan, rotations, true, token, planInfo)
                            end
                        elseif os.clock() - safeInputAutoLastWarn >= 8 then
                            safeInputAutoLastWarn = os.clock()
                            notify("Auto Safe đang chờ: " .. tostring(why), 8)
                        end
                    end
                end
            end
            task.wait(0.2)
        end
    end)

    end)()
    end

    local Level4Teleport = Main:AddSection("Teleport · Level 4")

    local teleportAllDolls
    Level4Teleport:AddButton({
        Title = "Teleport To Doll",
        Description = "Bay tới và thử nhặt tất cả Doll",
        Callback = runCallback(function() teleportAllDolls() end)
    })

    Level4Teleport:AddButton({
        Title = "Teleport To Doll Room",
        Callback = runCallback(function()
            refreshPaths()
            local _, root = characterRoot()
            local paper = nearest(dollRoomPapers, root)
            if not paper then
                error("Không tìm thấy DollHouseGimic.Paper trong Server.MapGenerated.Rooms.")
            end
            teleportTo(paper, -8)
        end)
    })

    Level4Teleport:AddButton({
        Title = "Mở chế độ xếp Doll",
        Callback = runCallback(function()
            if type(fireproximityprompt) ~= "function" then error("Executor không hỗ trợ fireproximityprompt.") end
            refreshPaths()
            local _, root = characterRoot()
            local closest, distance
            for prompt in pairs(dollMovePrompts) do
                local position = promptPosition(prompt)
                if prompt.Parent and position then
                    local current = (position - root.Position).Magnitude
                    if not distance or current < distance then closest, distance = prompt, current end
                end
            end
            if not closest then error("Không tìm thấy DollHouseGimic.GimicPromptPoint.MoveDolls.") end
            if not closest.Enabled or distance > closest.MaxActivationDistance then error("Hãy đến gần MoveDolls và kiểm tra prompt đã bật.") end
            fireproximityprompt(closest)
            notify("Đã thử mở chế độ xếp Doll; tự xếp theo bảng trong phòng.")
        end)
    })

    local Level5Teleport = Main:AddSection("Teleport · Level 5")
    local function getTVCodes()
        local seen = {}
        local codes = {}
        local function addCode(code)
            if code == "123456" then return end
            if not seen[code] then
                seen[code] = true
                table.insert(codes, code)
            end
        end
        local function addText(value)
            if type(value) ~= "string" and type(value) ~= "number" then return end
            local text = tostring(value):gsub("<[^>]->", "")
            for code in text:gmatch("%d+") do
                if #code >= 3 and #code <= 8 then addCode(code) end
            end
        end
        local function isText(object)
            return object:IsA("TextLabel") or object:IsA("TextBox") or object:IsA("TextButton")
        end
        local function readTV(tv)
            pcall(function()
                local code = tv:GetAttribute("Code")
                if type(code) == "string" or type(code) == "number" then
                    local text = tostring(code):match("^%s*(.-)%s*$")
                    if text ~= "" then addCode(text) end
                end
            end)
            for _, object in ipairs(tv:GetDescendants()) do
                pcall(function()
                    if isText(object) then addText(object.Text) end
                    if (object:IsA("StringValue") or object:IsA("IntValue") or object:IsA("NumberValue")) and object.Name:lower():find("code", 1, true) then
                        addText(object.Value)
                    end
                end)
            end
        end
        for _, object in ipairs(Workspace:GetDescendants()) do
            if (object.Name == "TelevisionW" or object.Name == "TelevisionN") and object:IsA("Model") and object.Parent then
                pcall(readTV, object)
            end
        end
        local player = Players.LocalPlayer
        local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
        if playerGui then
            local function memoName(name)
                local lower = name:lower():gsub("[%s_%-]", "")
                return lower:find("memo", 1, true) or lower:find("notepaper", 1, true) or lower:find("keyword", 1, true) or lower:find("ghichep", 1, true) or lower:find("tukhoa", 1, true)
            end
            local function hasMarker(text)
                local lower = text:lower()
                return lower:find("keyword", 1, true) or lower:find("key word", 1, true) or lower:find("từ khóa", 1, true) or text:find("TỪ KHÓA", 1, true)
            end
            for _, object in ipairs(playerGui:GetDescendants()) do
                pcall(function()
                    if not isText(object) then return end
                    local parent = object
                    local isMemo = false
                    while parent and parent ~= playerGui do
                        if memoName(parent.Name) then isMemo = true break end
                        parent = parent.Parent
                    end
                    if isMemo or hasMarker(object.Text) then addText(object.Text) end
                    if hasMarker(object.Text) and object.Parent and object.Parent ~= playerGui then
                        local siblings = object.Parent:GetDescendants()
                        if #siblings <= 35 then
                            for _, sibling in ipairs(siblings) do
                                if isText(sibling) then addText(sibling.Text) end
                            end
                        end
                    end
                end)
            end
        end
        table.sort(codes)
        return codes
    end
    local function ropeDoors(shelf)
        local left, right
        for _, object in ipairs(shelf:GetDescendants()) do
            local name = object.Name:lower()
            if (object:IsA("BasePart") or object:IsA("Model")) then
                if (name == "doorl" or name == "ldoor") and not left then left = object end
                if (name == "doorr" or name == "rdoor") and not right then right = object end
            end
        end
        return left, right
    end
    local function ropeDoorSnapshot(left, right)
        local parts = {}
        local function add(object)
            if object:IsA("BasePart") then parts[object] = object.CFrame end
            for _, part in ipairs(object:GetDescendants()) do
                if part:IsA("BasePart") then parts[part] = part.CFrame end
            end
        end
        add(left)
        add(right)
        return parts
    end
    local function ropeDoorsMoved(parts)
        for part, cf in pairs(parts) do
            if part.Parent and ((part.Position - cf.Position).Magnitude > 0.02 or part.CFrame.LookVector:Dot(cf.LookVector) < 0.9999 or part.CFrame.UpVector:Dot(cf.UpVector) < 0.9999) then return true end
        end
        return false
    end
    local function ropeFindShelf(root)
        local targets = {}
        if mapFolder then
            for _, object in ipairs(mapFolder:GetDescendants()) do
                if object.Name == "DialShelf" and (object:IsA("Model") or object:IsA("BasePart")) then
                    local left, right = ropeDoors(object)
                    if left and right and next(ropeDoorSnapshot(left, right)) then targets[object] = true end
                end
            end
        end
        return nearest(targets, root)
    end
    local function ropeTravel(target)
        if not alive or not ropeActive or not target or not target.Parent or flyActive then return false end
        local cf = findPosition(target)
        if not cf then return false end
        stopFarmHover()
        local destination = cf.Position + Vector3.new(0, 2, 0)
        local ok = pcall(teleportTo, destination, nil, destination.Y, 1200, 0.15, true)
        if ok and alive and ropeActive then startFarmHover() end
        return ok and alive and ropeActive
    end
    -- Shared traversal for Notify and the Rope fallback. Re-scan after each visit so
    -- televisions which stream in while moving can also be found.
    local function visitTelevisions(onArrival)
        local visited = {}
        while alive and ropeActive do
            local server = Workspace:FindFirstChild("Server")
            if not server or not server.Parent then break end
            local targets = {}
            for _, tv in ipairs(server:GetDescendants()) do
                if tv:IsA("Model") and (tv.Name == "TelevisionN" or tv.Name == "TelevisionW") and not visited[tv] then
                    targets[tv] = true
                end
            end
            local _, root = characterRoot()
            local tv = nearest(targets, root)
            if not tv then break end
            visited[tv] = true
            if ropeTravel(tv) then
                task.wait(2)
                if not alive or not ropeActive then return false end
                onArrival()
            elseif tv.Parent then
                notify("Không thể bay đến TV để tìm mã.", 7)
                return false
            end
        end
        return alive and ropeActive
    end
    local function waitForFarmFlight()
        if flyActive and farmFlying then
            flySerial = flySerial + 1
            local deadline = os.clock() + 3
            while alive and flyActive and os.clock() < deadline do task.wait(0.1) end
        end
        if flyActive then
            notify("Đang di chuyển; hãy thử lại sau.", 6)
            return false
        end
        return alive and ropeActive
    end
    teleportAllDolls = function()
        if ropeActive then return end
        if type(fireproximityprompt) ~= "function" then
            notify("Executor không hỗ trợ fireproximityprompt.", 7)
            return
        end
        ropeActive = true
        farmGeneration = farmGeneration + 1
        stopFarmHover()
        task.spawn(function()
            local ok, err = pcall(function()
                if not waitForFarmFlight() then return end
                refreshPaths()
                local visited = {}
                while alive and ropeActive do
                    local candidates = {}
                    for doll in pairs(dolls) do
                        if doll.Parent and not visited[doll] then candidates[doll] = true end
                    end
                    local _, root = characterRoot()
                    local doll = nearest(candidates, root)
                    if not doll then break end
                    visited[doll] = true
                    local point = doll:FindFirstChild("InteractPoint", true)
                    local prompt = point and point:FindFirstChild("ItemInteractP", true)
                    if not prompt or not prompt:IsA("ProximityPrompt") then
                        for _, descendant in ipairs(doll:GetDescendants()) do
                            if descendant:IsA("ProximityPrompt") and descendant.Name == "ItemInteractP" then
                                prompt = descendant
                                break
                            end
                        end
                    end
                    if prompt and prompt:IsA("ProximityPrompt") and prompt.Enabled and prompt.Parent then
                        local position = promptPosition(prompt)
                        if position and prompt.MaxActivationDistance > 0 then
                            stopFarmHover()
                            local destination = position + Vector3.new(0, math.min(1, prompt.MaxActivationDistance * 0.3), 0)
                            local flown = pcall(teleportTo, destination, nil, destination.Y, 1200, 0.15, true)
                            if not flown then error("Không thể bay tới Doll.") end
                            if not alive or not ropeActive then return end
                            startFarmHover()
                            task.wait(0.5)
                            for _ = 1, 2 do
                                if not alive or not ropeActive or not doll.Parent or not prompt.Parent or not prompt.Enabled then break end
                                local _, currentRoot = characterRoot()
                                local currentPosition = promptPosition(prompt)
                                if not currentPosition or (currentPosition - currentRoot.Position).Magnitude > prompt.MaxActivationDistance then break end
                                local fired, fireError = pcall(function()
                                    acquireHold(prompt, "farm")
                                    fireproximityprompt(prompt)
                                end)
                                releaseHold(prompt, "farm")
                                if not fired then error(fireError) end
                                task.wait(0.5)
                            end
                        end
                    end
                end
            end)
            ropeActive = false
            stopFarmHover()
            if not ok and alive then notify("Lỗi TP nhặt Doll: " .. tostring(err), 7) end
        end)
    end
    local function tryRopeStorage()
        if not waitForFarmFlight() then return end
        local remote = game:GetService("ReplicatedStorage"):FindFirstChild("PlayerStage5GimmickDialCodeEvent")
        if not remote or not remote:IsA("RemoteEvent") then
            notify("Không thể sử dụng remote mở tủ Rope.", 7)
            return
        end
        refreshPaths()
        local _, root = characterRoot()
        local shelf = ropeFindShelf(root)
        if not shelf then
            notify("Không đọc được hai cửa tủ Rope để kiểm tra.", 7)
            return
        end
        local left, right = ropeDoors(shelf)
        local attempted = {}
        local candidates = {}
        local function rememberCodes()
            for _, code in ipairs(getTVCodes()) do
                if code:match("^%d+$") and #code >= 3 and #code <= 8 then candidates[code] = true end
            end
        end
        local function testCodes()
            local codes = {}
            for code in pairs(candidates) do
                if not attempted[code] then table.insert(codes, code) end
            end
            table.sort(codes)
            for _, code in ipairs(codes) do
                if not alive or not ropeActive or not shelf.Parent or not left.Parent or not right.Parent then return false end
                local before = ropeDoorSnapshot(left, right)
                if not next(before) then return false end
                attempted[code] = true
                remote:FireServer(code)
                local deadline = os.clock() + 2
                while alive and ropeActive and shelf.Parent and os.clock() < deadline do
                    if ropeDoorsMoved(before) then
                        notify("Cửa tủ Rope đã chuyển động: " .. code, 8)
                        return true
                    end
                    task.wait(0.1)
                end
            end
            return false
        end
        rememberCodes()
        if testCodes() then return end
        if not visitTelevisions(rememberCodes) then return end
        if not alive or not ropeActive or not shelf.Parent then return end
        if not ropeTravel(shelf) then
            notify("Không thể quay lại tủ Rope để thử mã.", 7)
            return
        end
        rememberCodes()
        -- Retry earlier candidates at the shelf too: the first remote calls may
        -- have been sent from too far away to open it.
        table.clear(attempted)
        if testCodes() then return end
        if alive and ropeActive then notify("Không mở được tủ Rope bằng các mã đã đọc.", 8) end
    end
    Level5Teleport:AddButton({
        Title = "Auto Open Rope Storage Box",
        Callback = runCallback(function()
            if ropeActive then return end
            ropeActive = true
            farmGeneration = farmGeneration + 1
            stopFarmHover()
            task.spawn(function()
                local ok, err = pcall(tryRopeStorage)
                ropeActive = false
                stopFarmHover()
                if not ok and alive then notify("Lỗi thử mở tủ Rope: " .. tostring(err), 7) end
            end)
        end)
    })

    local function showTVCodes(codes)
        if #codes == 0 then
            notify("Code: chưa có", 8)
            return
        end
        table.sort(codes)
        for i = 1, #codes, 6 do
            local group = {}
            for j = i, math.min(i + 5, #codes) do table.insert(group, '- "' .. codes[j] .. '"') end
            notify(table.concat(group, "\n"), 25)
        end
    end
    Level5Teleport:AddButton({
        Title = "Notify TV Code",
        Callback = runCallback(function()
            if ropeActive then return end
            refreshPaths()
            local codes = getTVCodes()
            if #codes > 0 then
                showTVCodes(codes)
                return
            end
            ropeActive = true
            farmGeneration = farmGeneration + 1
            stopFarmHover()
            task.spawn(function()
                local ok, err = pcall(function()
                    if not waitForFarmFlight() then return end
                    local found = {}
                    local function rememberCodes()
                        for _, code in ipairs(getTVCodes()) do found[code] = true end
                    end
                    rememberCodes()
                    if not visitTelevisions(rememberCodes) then return end
                    if not alive or not ropeActive then return end
                    rememberCodes()
                    local collected = {}
                    for code in pairs(found) do table.insert(collected, code) end
                    showTVCodes(collected)
                end)
                ropeActive = false
                stopFarmHover()
                if not ok and alive then notify("Lỗi tìm TV: " .. tostring(err), 7) end
            end)
        end)
    })

    for _, name in ipairs({ "Rope", "Lighter", "Dish" }) do
        local targetName = name
        Level5Teleport:AddButton({
            Title = "Teleport To " .. targetName,
            Callback = runCallback(function()
                refreshPaths()
                local _, root = characterRoot()
                local available = {}
                if itemFolder then
                    for _, item in ipairs(itemFolder:GetChildren()) do
                        if item.Name == targetName then available[item] = true end
                    end
                end
                local target = nearest(available, root)
                if not target then return end
                teleportTo(target, nil, 38)
            end)
        })
    end

    Level5Teleport:AddButton({
        Title = "Teleport To Rituals Room",
        Callback = runCallback(function()
            refreshPaths()
            local _, root = characterRoot()
            local sheet = nearest(ritualSheets, root)
            if not sheet then error("Không tìm thấy Room.Other.Sheet trong Server.MapGenerated.Rooms.") end
            teleportTo(sheet, nil, 42.5)
        end)
    })

    local Level6Teleport = Main:AddSection("Teleport · Level 6")
    Level6Teleport:AddButton({
        Title = "Skip Puzzle And Run",
        Callback = runCallback(function()
            local server = Workspace:FindFirstChild("Server")
            local core = server and server:FindFirstChild("MapCore")
            local floor = core and core:FindFirstChild("_1stFloor")
            local room = floor and floor:FindFirstChild("1st_6")
            local entrance = room and room:FindFirstChild("Entrance")
            local target = entrance and entrance:FindFirstChild("Entrance")
            local targetCF = target and findPosition(target)
            if targetCF then
                local position = targetCF.Position + Vector3.new(0, 8, 0)
                teleportTo(position, nil, position.Y)
            end
        end)
    })

    do -- Chapter 2 UI/helpers are scoped to stay below executor local limits
    local Chapter2EspSection = Chapter2:AddSection("ESP")
    local Chapter2TeleportSection = Chapter2:AddSection("Teleport")
    local Level7Section = Chapter2:AddSection("Level 7")
    local Level9Section = Chapter2:AddSection("Level 9")

    Chapter2EspSection:AddToggle("Level9ESP", {
        Title = "Level 9 ESP",
        Description = "Hiện StepLadder, Zataku, Oke, Key_UnderFloor, Rope2, Shovel, Key_Shelf và Toolbox.",
        Default = false,
        Callback = runCallback(function(value)
            level9EspEnabled = value
            refreshPaths()
            collectEsp()
        end)
    })
    local zodiacNames = {
        rat = "Chuột", mouse = "Chuột", ox = "Trâu", cow = "Trâu", bull = "Trâu",
        tiger = "Hổ", rabbit = "Mèo/Thỏ", hare = "Mèo/Thỏ", dragon = "Rồng",
        snake = "Rắn", horse = "Ngựa", sheep = "Dê", goat = "Dê", ram = "Dê",
        monkey = "Khỉ", rooster = "Gà", chicken = "Gà", bird = "Gà",
        dog = "Chó", boar = "Lợn rừng", pig = "Lợn",
        nezumi = "Chuột", ushi = "Trâu", tora = "Hổ", usagi = "Mèo/Thỏ", tatsu = "Rồng",
        hebi = "Rắn", uma = "Ngựa", hitsuji = "Dê", saru = "Khỉ", tori = "Gà", inu = "Chó", inoshishi = "Lợn rừng",
        ["子"] = "Chuột", ["丑"] = "Trâu", ["寅"] = "Hổ", ["卯"] = "Mèo/Thỏ", ["辰"] = "Rồng", ["巳"] = "Rắn",
        ["午"] = "Ngựa", ["未"] = "Dê", ["申"] = "Khỉ", ["酉"] = "Gà", ["戌"] = "Chó", ["亥"] = "Lợn rừng"
    }
    local function getLevel7Hints()
        local found = {}
        local server = Workspace:FindFirstChild("Server")
        local generated = server and server:FindFirstChild("MapGenerated")
        local serverRooms = generated and generated:FindFirstChild("Rooms")
        local client = Workspace:FindFirstChild("Client")
        local mirror = client and client:FindFirstChild("Mirror")
        local mirrorRooms = mirror and mirror:FindFirstChild("Rooms")
        local serverData = generated or serverRooms
        local mirrorData = mirror or mirrorRooms
        -- Verified by inspecting the Roblox thumbnail: this asset is a
        -- circled digit 2. This identifies the numeral, not the animal.
        local numberAssets = { ["71788217602282"] = { [2] = true } }

        local function allObjects(container)
            local objects = {}
            if not container then return objects end
            table.insert(objects, container)
            for _, object in ipairs(container:GetDescendants()) do table.insert(objects, object) end
            return objects
        end

        local function collectAnimal(object, animals)
            local function add(value)
                if type(value) ~= "string" then return end
                local name = value:lower():gsub("<[^>]->", ""):gsub("[%s_%-]", "")
                if zodiacNames[name] then animals[zodiacNames[name]] = true end
            end
            add(object.Name)
            pcall(function()
                if object:IsA("ValueBase") then add(object.Value) end
                if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then add(object.Text) end
            end)
        end

        local function numberFromName(name)
            local normalized = tostring(name or ""):lower():gsub("[%s%p_]", "")
            local token = normalized:match("^no(%d+)$") or normalized:match("^number(%d+)$") or normalized:match("^num(%d+)$") or normalized:match("^code(%d+)$")
            local number = tonumber(token)
            if number and number >= 1 and number <= 3 then return number end
            return nil
        end

        local function numberFromText(text)
            if type(text) ~= "string" then return nil end
            local normalized = text:lower():match("^%s*(.-)%s*$")
            local token = normalized:match("^no[%s%p]*(%d+)$")
                or normalized:match("^number[%s%p]*(%d+)$")
                or normalized:match("^num[%s%p]*(%d+)$")
                or normalized:match("^code[%s%p]*(%d+)$")
                or normalized:match("^([1-3])$")
            local number = tonumber(token)
            if number and number >= 1 and number <= 3 then return number end
            return nil
        end

        local function numberForObject(object)
            local number = numberFromName(object.Name)
            if number then return number end
            if object:IsA("ValueBase") then
                local value = object.Value
                if type(value) == "number" and value >= 1 and value <= 3 and value % 1 == 0 then return value end
                number = numberFromText(tostring(value))
                if number then return number end
            end
            if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
                number = numberFromText(object.Text)
                if number then return number end
            end
            return nil
        end

        local function assetIds(object)
            local ids = {}
            for _, property in ipairs({ "Image", "Texture", "TextureID", "ColorMap" }) do
                pcall(function()
                    local value = object[property]
                    if type(value) == "string" then
                        local id = value:match("rbxassetid://(%d+)") or value:match("[?&]id=(%d+)")
                        if id then ids[id] = true end
                    end
                end)
            end
            return ids
        end

        local function wholeImage(object)
            local ok, size = pcall(function() return object.ImageRectSize end)
            return not ok or not size or (size.X == 0 and size.Y == 0)
        end

        local function learnNumberAssets(container)
            for _, parent in ipairs(allObjects(container)) do
                if parent.Name == "EtoNum" then
                    for _, marker in ipairs(allObjects(parent)) do
                        local number = numberForObject(marker)
                        if number then
                            -- No2 may be a wrapper with the actual ImageLabel nested below it.
                            for _, assetObject in ipairs(allObjects(marker)) do
                                if wholeImage(assetObject) then
                                    for id in pairs(assetIds(assetObject)) do
                                        numberAssets[id] = numberAssets[id] or {}
                                        numberAssets[id][number] = true
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end

        learnNumberAssets(serverData)
        learnNumberAssets(mirrorData)

        local function nearestEtoNum(eto, container)
            local current = eto.Parent
            while current and current ~= container do
                if current.Name == "EtoNum" then return current end
                local numberPart = current:FindFirstChild("EtoNum")
                if numberPart then return numberPart end
                current = current.Parent
            end
            return nil
        end

        local function examine(container, source)
            for _, eto in ipairs(allObjects(container)) do
                if eto.Name == "Eto" then
                    pcall(function()
                        local numberPart = nearestEtoNum(eto, container)
                        if not numberPart then return end
                        local animals = {}
                        local numbers = {}
                        for _, object in ipairs(allObjects(eto)) do collectAnimal(object, animals) end
                        for _, object in ipairs(allObjects(numberPart)) do
                            local number = numberForObject(object)
                            if number then numbers[number] = true end
                            if wholeImage(object) then
                                for id in pairs(assetIds(object)) do
                                    local mapped = numberAssets[id]
                                    if mapped then
                                        local unique, count = nil, 0
                                        for known in pairs(mapped) do
                                            unique = known
                                            count = count + 1
                                        end
                                        if count == 1 then numbers[unique] = true end
                                    end
                                end
                            end
                        end
                        for number in pairs(numbers) do
                            found[number] = found[number] or {}
                            for animal in pairs(animals) do
                                found[number][animal] = found[number][animal] or {}
                                found[number][animal][source] = true
                            end
                        end
                    end)
                end
            end
        end

        examine(serverData, "Server")
        examine(mirrorData, "Mirror")

        -- Check the specified Onsen mirror on both replicated room trees.
        -- Pair only identical Onsen/Mirrors/MirrorN paths; MirrorN itself is
        -- not the clue number and must never be used as one.
        local numberEvidence, onsenNotes = {}, {}
        local function getOnsenMirrors(rooms)
            local onsen = rooms and rooms:FindFirstChild("Onsen")
            return onsen and onsen:FindFirstChild("Mirrors")
        end
        local serverMirrors = getOnsenMirrors(serverRooms)
        local clientMirrors = getOnsenMirrors(mirrorRooms)
        local function animalNames(mirrorObject, animals)
            for _, object in ipairs(allObjects(mirrorObject)) do
                if object.Name == "Eto" then
                    for _, child in ipairs(allObjects(object)) do collectAnimal(child, animals) end
                end
            end
        end
        local seenMirrors = {}
        for _, entry in ipairs({ { serverMirrors }, { clientMirrors } }) do
            local mirrorSet = entry[1]
            for _, mirrorObject in ipairs(mirrorSet and mirrorSet:GetChildren() or {}) do
                if mirrorObject.Name:match("^Mirror%d+$") then
                    local numberPart = mirrorObject:FindFirstChild("EtoNum")
                    local inner = numberPart and numberPart:FindFirstChild("EtoNum")
                    local image = inner and inner:FindFirstChild("ImageLabel")
                    if image and image:IsA("ImageLabel") then
                        local animals = {}
                        animalNames(mirrorObject, animals)
                        local otherSet = mirrorSet == serverMirrors and clientMirrors or serverMirrors
                        local counterpart = otherSet and otherSet:FindFirstChild(mirrorObject.Name)
                        if counterpart then animalNames(counterpart, animals) end
                        local names = {}
                        for name in pairs(animals) do table.insert(names, name) end
                        table.sort(names)
                        local ids = assetIds(image)
                        local id = next(ids)
                        local mapped = id and numberAssets[id]
                        local number, count = nil, 0
                        if mapped and wholeImage(image) then
                            for candidate in pairs(mapped) do number = candidate count += 1 end
                        end
                        local identity = mirrorObject.Name .. ":" .. tostring(id or image.Image)
                        if not seenMirrors[identity] then
                            seenMirrors[identity] = true
                            if count == 1 then
                                numberEvidence[number] = true
                                if #names > 0 then
                                    found[number] = found[number] or {}
                                    for _, name in ipairs(names) do
                                        found[number][name] = found[number][name] or {}
                                        found[number][name].Onsen = true
                                    end
                                else
                                    table.insert(onsenNotes, "Onsen " .. mirrorObject.Name .. ": ảnh số " .. number .. ", chưa rõ con.")
                                end
                            else
                                local rect = image.ImageRectSize
                                local offset = image.ImageRectOffset
                                local hasRect = rect and (rect.X ~= 0 or rect.Y ~= 0)
                                local imageText = id or (image.Image ~= "" and image.Image or "trống")
                                local rectText = hasRect and ("; rect " .. tostring(offset) .. "/" .. tostring(rect)) or ""
                                local label = #names > 0 and table.concat(names, "/") or "chưa rõ con"
                                table.insert(onsenNotes, "Onsen " .. mirrorObject.Name .. ": " .. label .. " · ảnh " .. imageText .. rectText .. " (chưa rõ số)")
                            end
                        end
                    end
                end
            end
        end
        local lines = {}
        for number = 1, 3 do
            if found[number] and next(found[number]) then
                local names = {}
                for animal in pairs(found[number]) do table.insert(names, animal) end
                table.sort(names)
                for _, animal in ipairs(names) do
                    local sources = {}
                    if found[number][animal].Server then table.insert(sources, "Server") end
                    if found[number][animal].Mirror then table.insert(sources, "Mirror") end
                    if found[number][animal].Onsen then table.insert(sources, "Onsen") end
                    table.insert(lines, number .. "?: " .. animal .. " (" .. table.concat(sources, "/") .. "; chưa xác thực)")
                end
            elseif numberEvidence[number] then
                table.insert(lines, number .. ": đã thấy ảnh số, chưa đọc được con vật.")
            else
                table.insert(lines, number .. ": chưa đủ dữ liệu số và con vật.")
            end
        end
        for _, note in ipairs(onsenNotes) do table.insert(lines, note) end
        return lines
    end
    Level7Section:AddButton({
        Title = "Notify Zodiac Code",
        Callback = runCallback(function()
            local lines = getLevel7Hints()
            if #lines > 0 then
                notify(table.concat(lines, "\n"), 30)
            else
                notify("Chưa tìm thấy dữ liệu Eto/EtoNum của Level 7.", 8)
            end
        end)
    })
    Level7Section:AddButton({
        Title = "In log Zodiac Onsen",
        Description = "In cây Mirror và asset ra console nếu chưa đọc được con vật.",
        Callback = runCallback(function()
            local report = { version = 1, mirrors = {} }
            local server = Workspace:FindFirstChild("Server")
            local generated = server and server:FindFirstChild("MapGenerated")
            local client = Workspace:FindFirstChild("Client")
            local clientMirror = client and client:FindFirstChild("Mirror")
            for _, entry in ipairs({ { "Server", generated and generated:FindFirstChild("Rooms") }, { "Mirror", clientMirror and clientMirror:FindFirstChild("Rooms") } }) do
                local onsen = entry[2] and entry[2]:FindFirstChild("Onsen")
                local mirrors = onsen and onsen:FindFirstChild("Mirrors")
                if mirrors then
                    for _, mirrorObject in ipairs(mirrors:GetChildren()) do
                        if mirrorObject.Name:match("^Mirror%d+$") then
                            local record = { source = entry[1], name = mirrorObject.Name, objects = {} }
                            for _, object in ipairs(mirrorObject:GetDescendants()) do
                                if #record.objects >= 160 then break end
                                local row = { name = object.Name, class = object.ClassName }
                                pcall(function() row.path = object:GetFullName() end)
                                for _, property in ipairs({ "Image", "Texture", "TextureID", "ColorMap", "Text", "Value", "Visible", "ImageRectOffset", "ImageRectSize" }) do
                                    pcall(function()
                                        local value = object[property]
                                        if value ~= nil then row[property] = tostring(value) end
                                    end)
                                end
                                table.insert(record.objects, row)
                            end
                            table.insert(report.mirrors, record)
                        end
                    end
                end
            end
            print("[Nexus Zodiac Onsen] " .. HttpService:JSONEncode(report))
            notify("Đã in log Zodiac Onsen ra console.", 6)
        end)
    })
    local function teleportLevel7(targets)
        local _, root = characterRoot()
        local target = nearest(targets, root)
        local cf = target and findPosition(target)
        if cf then teleportTo(target, nil, cf.Position.Y + 3) end
    end
    Chapter2TeleportSection:AddButton({
        Title = "Teleport To Mop",
        Callback = runCallback(function()
            refreshPaths()
            local targets = {}
            if itemFolder then
                for _, object in ipairs(itemFolder:GetChildren()) do
                    if object.Name == "Mop" then targets[object] = true end
                end
            end
            teleportLevel7(targets)
        end)
    })
    local function level7Rooms()
        local server = Workspace:FindFirstChild("Server")
        local generated = server and server:FindFirstChild("MapGenerated")
        return generated and generated:FindFirstChild("Rooms")
    end
    for _, destination in ipairs({
        { title = "Teleport To Painting Hint", room = "PaintingsRoom", path = { "Paintings", "PaintingGimmickSuccess", "HintPaper" } },
        { title = "Teleport To Dial Shelf", room = "KinkoRoom", path = { "DialShelf" } },
        { title = "Teleport To Toilet", room = "Toilet", path = {} }
    }) do
        local info = destination
        Chapter2TeleportSection:AddButton({
            Title = info.title,
            Callback = runCallback(function()
                local rooms = level7Rooms()
                if not rooms then return end
                local targets = {}
                for _, room in ipairs(rooms:GetChildren()) do
                    if room.Name == info.room then
                        local target = room
                        for _, name in ipairs(info.path) do
                            target = target and target:FindFirstChild(name)
                        end
                        if target then targets[target] = true end
                    end
                end
                teleportLevel7(targets)
            end)
        })
    end

    local function teleportLevel9Target(targetName)
        refreshPaths()
        local targetInfo
        for _, target in ipairs(getLevel9Targets()) do
            if target.name == targetName then
                targetInfo = target
                break
            end
        end
        if not targetInfo then error("Không tìm thấy mục tiêu Level 9: " .. targetName .. ".") end
        local target = targetInfo.prompt and targetInfo.prompt.Parent or targetInfo.object
        if not findPosition(target) then target = targetInfo.object end
        teleportTo(target)
    end

    for _, spec in ipairs(level9TargetSpecs) do
        local targetName = spec.name
        Chapter2TeleportSection:AddButton({
            Title = "Teleport To " .. targetName .. " (Level 9)",
            Callback = runCallback(function()
                teleportLevel9Target(targetName)
            end)
        })
    end

    Level9Section:AddToggle("AutoBreakDoorLevel9", {
        Title = "Auto Break Door",
        Description = "Liên tục gọi JailCellHit tới GaolDoor khi bật; tắt toggle để dừng.",
        Default = false,
        Callback = runCallback(function(value)
            level9DoorBreakEnabled = value
            level9DoorBreakGeneration = level9DoorBreakGeneration + 1
            local generation = level9DoorBreakGeneration
            if not value then return end
            task.spawn(function()
                local lastNotice = 0
                while alive and level9DoorBreakEnabled and generation == level9DoorBreakGeneration do
                    local server = Workspace:FindFirstChild("Server")
                    local generated = server and server:FindFirstChild("MapGenerated")
                    local rooms = generated and generated:FindFirstChild("Rooms")
                    local jailCell = rooms and rooms:FindFirstChild("JailCell")
                    local gaol = jailCell and jailCell:FindFirstChild("Gaol")
                    local door = gaol and gaol:FindFirstChild("GaolDoor")
                    local remote = ReplicatedStorage:FindFirstChild("PlayerStage9GimmickEvent")
                    if remote and remote:IsA("RemoteEvent") and door then
                        local args = {}
                        args[1] = "JailCellHit"
                        args[2] = door
                        local ok, err = pcall(function()
                            remote:FireServer(unpack(args))
                        end)
                        if not ok and os.clock() - lastNotice >= 5 then
                            lastNotice = os.clock()
                            notify("Auto Break Door lỗi: " .. tostring(err), 6)
                        end
                    elseif os.clock() - lastNotice >= 5 then
                        lastNotice = os.clock()
                        notify("Auto Break Door đang chờ PlayerStage9GimmickEvent hoặc JailCell.Gaol.GaolDoor.", 6)
                    end
                    task.wait(0.2)
                end
            end)
        end)
    })

    local Level8Section = Chapter2:AddSection("Level 8")
    Level8Section:AddToggle("Level8BoxesEsp", {
        Title = "ESP Hộp Level 8", Default = false,
        Callback = runCallback(function(value)
            espSelection["Hộp Level 8"] = value == true
            collectEsp()
        end)
    })
    Level8Section:AddToggle("Level8KidGuessEsp", {
        Title = "ESP Hộp gần Kid (dự đoán)", Default = false,
        Callback = runCallback(function(value)
            espSelection["Hộp dự đoán Kid"] = value == true
            collectEsp()
        end)
    })
    Level8Section:AddButton({
        Title = "Xóa hộp Kid đã lưu",
        Description = "Xóa dự đoán cũ; nếu Kid đang hiện thì sẽ dự đoán lại.",
        Callback = runCallback(function()
            level8Targets(true)
            collectEsp()
        end)
    })
    do
        local enabled = false
        local autoToggle
        local attempts = setmetatable({}, { __mode = "k" })
        -- Only use prompts belonging to the predicted box or its own
        -- Tsuzura. Do not guess a remote or fire a neighboring box's prompt.
        local function boxPrompt(box)
            local scope = box
            if box.Parent and box.Parent.Name == "Tsuzura" then scope = box.Parent end
            local candidate, count = nil, 0
            local function inspect(item)
                if item:IsA("ProximityPrompt") and item.Parent and item.Enabled then
                    local pos = promptPosition(item)
                    if pos then candidate = item count += 1 end
                end
            end
            inspect(scope)
            for _, item in ipairs(scope:GetDescendants()) do inspect(item) end
            return count == 1 and candidate or nil
        end
        local function chooseTarget(predicted, root)
            local bestBox, bestPrompt, bestDistance
            for box in pairs(predicted) do
                if box.Parent then
                    local prompt = boxPrompt(box)
                    local pos = prompt and promptPosition(prompt)
                    local attempt = prompt and attempts[prompt]
                    local action = prompt and prompt.ActionText or ""
                    if prompt and (not attempt or (attempt.action == action and attempt.count < 3 and os.clock() - attempt.last >= 1)) then
                        local distance = (pos - root.Position).Magnitude
                        if not bestDistance or distance < bestDistance then
                            bestBox, bestPrompt, bestDistance = box, prompt, distance
                        end
                    end
                end
            end
            return bestBox, bestPrompt
        end
        autoToggle = Level8Section:AddToggle("Level8AutoKidBox", {
            Title = "Auto chọn hộp gần Kid (Beta)", Default = false,
            Description = "Dự đoán theo khoảng cách; cần prompt trên hộp.",
            Callback = runCallback(function(value)
                if value and type(fireproximityprompt) ~= "function" then
                    notify("Executor không hỗ trợ fireproximityprompt.")
                    if autoToggle then autoToggle:SetValue(false) end
                    return
                end
                enabled = value == true
                if not enabled then attempts = setmetatable({}, { __mode = "k" }) end
            end)
        })
        -- Observe while either feature is enabled, even while auto movement
        -- is paused, so a short-lived Kid can leave a remembered box.
        task.spawn(function()
            while alive do
                if mapFolder and (enabled or espSelection["Hộp dự đoán Kid"]) then guarded(level8Targets) end
                task.wait(0.1)
            end
        end)
        task.spawn(function()
            while alive do
                if enabled and not farmEnabled and not ropeActive and not flyActive then
                    guarded(function()
                        refreshPaths()
                        local _, predicted = level8Targets()
                        for trackedPrompt, attempt in pairs(attempts) do
                            if not trackedPrompt.Parent or not trackedPrompt.Enabled or not predicted[attempt.box] then
                                attempts[trackedPrompt] = nil
                            end
                        end
                        local _, root = characterRoot()
                        local box, prompt = chooseTarget(predicted, root)
                        if not box or not prompt then return end
                        local action = prompt.ActionText
                        local pos = promptPosition(prompt)
                        if not pos then return end
                        if (pos - root.Position).Magnitude > prompt.MaxActivationDistance then
                            local ok, err = pcall(teleportTo, pos, nil, pos.Y, 450, 0.2, true, function()
                                if not enabled or farmEnabled or ropeActive or not box.Parent or not prompt.Parent or not prompt.Enabled then return true end
                                local _, current = level8Targets()
                                return not current[box]
                            end)
                            if not ok then
                                if tostring(err):find("PETAPETA_FARM_INTERRUPTED", 1, true) then return end
                                error(err)
                            end
                        end
                        if not alive or not enabled or farmEnabled or ropeActive or not box.Parent or not prompt.Parent or not prompt.Enabled or prompt.ActionText ~= action then return end
                        local _, current = level8Targets()
                        local _, latestRoot = characterRoot()
                        local latestPos = promptPosition(prompt)
                        if not current[box] or boxPrompt(box) ~= prompt or not latestPos or (latestPos - latestRoot.Position).Magnitude > prompt.MaxActivationDistance then return end
                        local attempt = attempts[prompt]
                        if not attempt then attempt = { box = box, action = action, count = 0 } attempts[prompt] = attempt end
                        attempt.count += 1
                        attempt.last = os.clock()
                        fireproximityprompt(prompt)
                    end)
                end
                task.wait(0.25)
            end
        end)
    end
    end -- Chapter 2 UI and Level 7/8/9 helpers

    local Aura = Main:AddSection("Collect Aura")
    local collectDropdown = Aura:AddDropdown("CollectTargets", {
        Title = "Chọn Items",
        Description = "Có thể chọn nhiều items cùng lúc",
        Values = collectDefaults,
        Multi = true,
        Default = {},
        Callback = runCallback(function(value)
            collectSelection = {}
            if type(value) == "table" then
                for name, enabled in pairs(value) do
                    if enabled == true and type(name) == "string" and name ~= "Rope" then collectSelection[name] = true end
                end
            end
        end)
    })
    syncCollectTargets = function()
        local changed = false
        local function remember(object)
            local name = collectName(object)
            if name ~= "" and name ~= "Rope" and not collectKnown[name] then
                collectKnown[name] = true
                changed = true
            end
        end
        if itemFolder then
            for _, item in ipairs(itemFolder:GetChildren()) do remember(item) end
        end
        for safe in pairs(mapSafes) do
            if safe.Parent then
                for _, item in ipairs(safe:GetChildren()) do
                    if item.Name == "Key" or item:FindFirstChild("whereInteractP") then remember(item) end
                end
            end
        end
        for _, target in ipairs(getLevel9Targets()) do remember(target.object) end
        if changed then
            local values = {}
            for name in pairs(collectKnown) do table.insert(values, name) end
            table.sort(values)
            collectDropdown:SetValues(values)
        end
    end
    refreshPaths()
    local collectToggle
    collectToggle = Aura:AddToggle("CollectAuraEnabled", {
        Title = "Collect Aura",
        Default = false,
        Callback = runCallback(function(value)
            if value and type(fireproximityprompt) ~= "function" then
                notify("Executor không hỗ trợ fireproximityprompt.")
                if collectToggle then collectToggle:SetValue(false) end
                return
            end
            autoCollect = value
            if not value then
                for prompt in pairs(originalHolds) do restoreHold(prompt) end
            else
                refreshPaths()
            end
        end)
    })

    local dollHeadToggle
    dollHeadToggle = Aura:AddToggle("FixDollHead", {
        Title = "Fix Doll Head Aura",
        Default = false,
        Callback = runCallback(function(value)
            if value and type(fireproximityprompt) ~= "function" then
                notify("Executor không hỗ trợ fireproximityprompt.")
                if dollHeadToggle then dollHeadToggle:SetValue(false) end
                return
            end
            fixDollHead = value
            if value then
                refreshPaths()
            end
        end)
    })

    local farmShelfParts = setmetatable({}, { __mode = "k" })
    local farmShelfConnections = {}
    local function farmDisableShelfPart(part)
        if not part:IsA("BasePart") then return end
        if farmShelfParts[part] == nil then farmShelfParts[part] = part.CanCollide end
        if part.CanCollide then part.CanCollide = false end
    end
    local function farmDisableShelf(shelf)
        if not shelf or farmShelfConnections[shelf] then return end
        farmShelfConnections[shelf] = shelf.DescendantAdded:Connect(function(part)
            guarded(function()
                if alive and farmEnabled then farmDisableShelfPart(part) end
            end)
        end)
        if shelf:IsA("BasePart") then farmDisableShelfPart(shelf) end
        for _, part in ipairs(shelf:GetDescendants()) do farmDisableShelfPart(part) end
    end
    local function farmRestoreShelves()
        for shelf, connection in pairs(farmShelfConnections) do
            connection:Disconnect()
            farmShelfConnections[shelf] = nil
        end
        for part, original in pairs(farmShelfParts) do
            pcall(function() if part.Parent then part.CanCollide = original end end)
            farmShelfParts[part] = nil
        end
    end
    local FarmSection = Farm:AddSection("Zeni")
    local farmToggle
    farmToggle = FarmSection:AddToggle("FarmZeni", {
        Title = "Farm Zeni (OP)",
        Default = false,
        Callback = runCallback(function(value)
            if value and type(fireproximityprompt) ~= "function" then
                notify("Executor không hỗ trợ fireproximityprompt.")
                if farmToggle then farmToggle:SetValue(false) end
                return
            end
            farmEnabled = value
            farmGeneration = farmGeneration + 1
            clearFarmEvade()
            if value then refreshPaths(true) end
            if not value then
                if farmFlying then flySerial = flySerial + 1 end
                if not ropeActive then stopFarmHover() end
                farmRestoreShelves()
                for prompt in pairs(farmHolds) do releaseHold(prompt, "farm") end
            end
        end)
    })

    -- Keep farm helpers in their own scope for executors with a 200-local limit.
    local farmApi = {
        pending = nil,
        nextOutside = nil,
        promptFlights = setmetatable({}, { __mode = "k" }),
        completeText = setmetatable({}, { __mode = "k" })
    }
    do
    (function()
    local FARM_ENEMY_RADIUS = 60
    local FARM_EVADE_DISTANCE = 30
    local function farmPromptIn(object, named)
        if not object then return nil end
        if named then
            local prompt = object:FindFirstChild(named, true)
            return prompt and prompt:IsA("ProximityPrompt") and prompt or nil
        end
        return object:FindFirstChildWhichIsA("ProximityPrompt", true)
    end
    local function farmSlidePrompt(object)
        if not object then return nil end
        local cached = farmSlidePrompts[object]
        if cached and cached.Parent and cached:IsA("ProximityPrompt") and cached.Name == "slidePrompt" then
            local ok, inside = pcall(function() return cached:IsDescendantOf(object) end)
            if ok and inside then return cached end
        end
        local prompt = object:FindFirstChild("slidePrompt", true)
        if prompt and prompt:IsA("ProximityPrompt") then
            farmSlidePrompts[object] = prompt
            return prompt
        end
        farmSlidePrompts[object] = nil
        return nil
    end
    local function farmSlideState(prompt)
        return prompt and prompt.ActionText:lower():match("^%s*(.-)%s*$") or ""
    end
    local function farmZeniObject(object)
        return farmZeniNode(object)
    end
    -- Meshes/coin can be an instance name containing a slash or a coin
    -- nested under a Meshes container. Preserve every matching BasePart.
    local function farmCoinFrames(object)
        local frames = {}
        for _, part in ipairs(object:GetDescendants()) do
            if part:IsA("BasePart") then
                local current, matched = part, false
                while current and current ~= object do
                    local name = current.Name:lower()
                    local parent = current.Parent
                    if name == "meshes/coin" or name == "meshes/coins" or
                        ((name == "coin" or name == "coins") and parent and parent.Name:lower() == "meshes") then
                        matched = true
                        break
                    end
                    current = parent
                end
                if matched then
                    local ok, cf = pcall(function() return part.CFrame end)
                    if ok and cf then table.insert(frames, { part = part, original = cf }) end
                end
            end
        end
        return #frames > 0 and frames or nil
    end
    local function farmCoinFramesChanged(frames)
        if not frames then return false end
        for _, entry in ipairs(frames) do
            local part = entry.part
            if part and part.Parent then
                local ok, cf = pcall(function() return part.CFrame end)
                if ok and cf and cf ~= entry.original then return true end
            end
        end
        return false
    end
    local function farmZeniPrompt(object)
        local cached = farmZeniPromptCache[object]
        if cached and cached.Parent and cached:IsA("ProximityPrompt") then
            local ok, inside = pcall(function() return cached:IsDescendantOf(object) end)
            if ok and inside then return cached end
        end
        local point = object and object:FindFirstChild("InteractPoint", true)
        local prompt = point and farmPromptIn(point) or nil
        farmZeniPromptCache[object] = prompt
        return prompt
    end
    -- Cache events normally maintain this index, but a drawer/item can be
    -- streamed or reparented while the listener is being rebuilt. Reconcile
    -- the individual drawer from its live descendants rather than silently
    -- treating an incomplete cache as an empty drawer.
    local farmDrawerScanTimes = setmetatable({}, { __mode = "k" })
    local function farmZeniInsideDrawer(item, drawer)
        if not item or not item.Parent then return false end
        local ancestor = item.Parent
        while ancestor and ancestor ~= drawer do
            if ancestor.Name == "Chabudai" then return false end
            ancestor = ancestor.Parent
        end
        return ancestor == drawer
    end
    local function farmSyncDrawerZeni(drawer, force)
        if not drawer or not drawer.Parent then return nil end
        local now = os.clock()
        if not force and farmDrawerScanTimes[drawer] and now - farmDrawerScanTimes[drawer] < 0.25 then
            return farmDrawerZeni[drawer]
        end
        farmDrawerScanTimes[drawer] = now
        local contents = farmDrawerZeni[drawer] or setmetatable({}, { __mode = "k" })
        for item in pairs(contents) do
            if not farmZeniInsideDrawer(item, drawer) then contents[item] = nil end
        end
        for _, item in ipairs(drawer:GetDescendants()) do
            if farmZeniObject(item) then
                -- Never turn Chabudai contents into farm targets.
                if farmZeniInsideDrawer(item, drawer) then
                    if not farmMapZeni[item] then trackFarmZeniNode(item, true) end
                    contents[item] = true
                    local owners = farmZeniDrawerOwners[item]
                    if not owners then owners = {} farmZeniDrawerOwners[item] = owners end
                    local known = false
                    for _, owner in ipairs(owners) do if owner == drawer then known = true break end end
                    if not known then table.insert(owners, drawer) end
                end
            end
        end
        farmDrawerZeni[drawer] = next(contents) and contents or nil
        return farmDrawerZeni[drawer]
    end
    local function farmHasZeni(object)
        if not object or not object.Parent then return false end
        local contents = farmDrawerZeni[object]
        if contents then
            for item in pairs(contents) do
                if farmZeniInsideDrawer(item, object) then return true end
                contents[item] = nil
            end
            if not next(contents) then farmDrawerZeni[object] = nil end
        end
        contents = farmSyncDrawerZeni(object, false)
        return contents ~= nil and next(contents) ~= nil
    end

    local function farmScheduleZabutonRescan(object)
        if farmZabutonRescanStarted[object] then return end
        farmZabutonRescanStarted[object] = true
        local now = os.clock()
        farmZabutonRescans[object] = {
            nextAt = now + 0.22,
            untilAt = now + 3,
            forced = setmetatable({}, { __mode = "k" })
        }
    end

    local function farmAttemptPending(object, category)
        local attempt = farmAttempts[object]
        if not attempt then return false end
        local prompt = attempt.prompt
        local parentChanged = not object.Parent or attempt.parent ~= object.Parent
        local promptGone = not prompt or not prompt.Parent
        local actionChanged = prompt and prompt.Parent and prompt.ActionText ~= attempt.action
        if parentChanged or promptGone or actionChanged then
            farmAttempts[object] = nil
            return false
        end
        if not prompt.Enabled then return true end
        local cooldown = category == 1 and 1.25 or 2
        if os.clock() - attempt.time < cooldown then return true end
        farmAttempts[object] = nil
        return false
    end

    local function farmJobs(root)
        local jobs = {}
        local seenZeni = {}
        -- Use the cached enemy roots, reading only their live Position each pass.
        local enemyPositions = {}
        for enemy in pairs(enemies) do
            local part = enemyApi.getEnemyPart(enemy)
            if part and part.Parent then table.insert(enemyPositions, part.Position) end
        end
        local queuedZeni = {}
        local function addJob(category, object, prompt, fromDrawer, outside)
            if not object or not object.Parent or not prompt or not prompt.Parent then return end
            if category == 1 and queuedZeni[object] then return end
            if category == 1 and farmApi.completeText[object] then
                if farmSlideState(prompt) == farmApi.completeText[object] then return end
                farmApi.completeText[object] = nil
            end
            if category ~= 1 and (farmVisited[object] or farmBlocked[object]) then return end
            if not prompt.Enabled then
                farmAttemptPending(object, category)
                return
            end
            if farmAttemptPending(object, category) then return end
            local position = promptPosition(prompt)
            if not position then return end
            local enemyDistance
            for _, enemyPosition in ipairs(enemyPositions) do
                local distance = (position - enemyPosition).Magnitude
                if not enemyDistance or distance < enemyDistance then enemyDistance = distance end
            end
            table.insert(jobs, {
                category = category,
                object = object,
                prompt = prompt,
                fromDrawer = fromDrawer,
                outside = outside == true,
                distance = (position - root.Position).Magnitude,
                enemyDistance = enemyDistance
            })
            if category == 1 then queuedZeni[object] = true end
        end

        for item in pairs(farmSpawnedZeni) do
            if item.Parent and farmZeniObject(item) then
                seenZeni[item] = true
                addJob(1, item, farmZeniPrompt(item), nil, true)
            else
                farmSpawnedZeni[item] = nil
            end
        end

        for object in pairs(farmMapZeni) do
            if object.Parent and not seenZeni[object] then
                local parent = object.Parent
                local inside = false
                local openedContainer = false
                local fromDrawer = false
                local excluded = false
                while parent and parent ~= mapFolder do
                    if farmDrawerNode(parent) then
                        fromDrawer = true
                        if farmVisited[parent] or farmBlocked[parent] then openedContainer = true end
                    elseif parent.Name == "Zabuton" then
                        if farmVisited[parent] or farmBlocked[parent] then openedContainer = true end
                    end
                    if parent.Name == "Chabudai" then
                        inside = true
                        excluded = true
                        break
                    elseif parent.Name == "Shelf" or parent.Name == "Zabuton" then
                        inside = true
                        break
                    end
                    parent = parent.Parent
                end
                if not excluded and (not inside or openedContainer) then
                    seenZeni[object] = true
                    addJob(1, object, farmZeniPrompt(object), fromDrawer, false)
                end
            end
        end

        for shelf in pairs(farmShelves) do
            if shelf.Parent then
                for index = 1, 3 do
                    local drawer = shelf:FindFirstChild("tana" .. index)
                    if drawer then
                        local point = drawer:FindFirstChild("InteractPoint")
                        local prompt = farmSlidePrompt(point or drawer)
                        local state = farmSlideState(prompt)
                        if state == "restore" then
                            if not farmVisited[drawer] then farmDrawerScanTimes[drawer] = nil end
                            farmVisited[drawer] = "opened"
                            farmBlocked[drawer] = nil
                            farmAttempts[drawer] = nil
                        elseif state == "search" and farmHasZeni(drawer) then
                            addJob(2, drawer, prompt)
                        end
                        if farmVisited[drawer] then
                            -- Queue each distinct Zeni inside the open drawer.
                            -- A live scan repairs missed DescendantAdded events;
                            -- queuedZeni prevents duplicates from the map cache.
                            local contents = farmSyncDrawerZeni(drawer, false)
                            for item in pairs(contents or {}) do
                                if item.Parent then addJob(1, item, farmZeniPrompt(item), true, false) end
                            end
                        end
                    end
                end
            end
        end

        for object in pairs(farmZabutons) do
            if object.Parent then
                local prompt = farmSlidePrompt(object)
                local state = farmSlideState(prompt)
                if state == "restore" then
                    farmVisited[object] = "opened"
                    farmBlocked[object] = nil
                    farmAttempts[object] = nil
                    farmScheduleZabutonRescan(object)
                elseif state == "search" then
                    farmZabutonRescans[object] = nil
                    farmZabutonRescanStarted[object] = nil
                    addJob(3, object, prompt)
                end
            end
        end

        local rescanNow = os.clock()
        for zabuton, rescan in pairs(farmZabutonRescans) do
            if not zabuton.Parent or rescanNow > rescan.untilAt then
                farmZabutonRescans[zabuton] = nil
            elseif rescanNow >= rescan.nextAt then
                rescan.nextAt = rescanNow + 0.2
                local cushionCF = findPosition(zabuton)
                if cushionCF then
                    local candidates = {}
                    for item in pairs(farmSpawnedZeni) do candidates[item] = true end
                    for item in pairs(farmMapZeni) do candidates[item] = true end
                    for _, item in ipairs(zabuton:GetDescendants()) do
                        if farmZeniNode(item) then candidates[item] = true end
                    end
                    if itemFolder then
                        for _, item in ipairs(itemFolder:GetChildren()) do
                            if farmZeniNode(item) then candidates[item] = true end
                        end
                    end
                    for item in pairs(candidates) do
                        if item.Parent and farmZeniNode(item) then
                            local itemCF = findPosition(item)
                            if itemCF and (itemCF.Position - cushionCF.Position).Magnitude <= 30 then
                                seenZeni[item] = true
                                if not rescan.forced[item] then
                                    rescan.forced[item] = true
                                    farmAttempts[item] = nil
                                    farmVisited[item] = nil
                                    farmBlocked[item] = nil
                                    farmApi.completeText[item] = nil
                                end
                                addJob(1, item, farmZeniPrompt(item), nil, farmSpawnedZeni[item] == true or item.Parent == itemFolder)
                            end
                        end
                    end
                end
            end
        end

        table.sort(jobs, function(a, b)
            if a.category ~= b.category then return a.category < b.category end
            if a.enemyDistance and b.enemyDistance and a.enemyDistance ~= b.enemyDistance then
                return a.enemyDistance > b.enemyDistance
            end
            return a.distance < b.distance
        end)
        return jobs
    end

    local function farmEnemyNear(position)
        return enemyApi.enemyNear(position, FARM_ENEMY_RADIUS)
    end

    local function farmNearestThreat(anchor, targetPosition)
        local bestEnemy, bestReference, bestDistance
        for enemy in pairs(enemies) do
            local position = enemyApi.getEnemyPosition(enemy)
            if position then
                local distance = (position - anchor).Magnitude
                local reference = anchor
                if targetPosition then
                    local targetDistance = (position - targetPosition).Magnitude
                    if targetDistance < distance then
                        distance = targetDistance
                        reference = targetPosition
                    end
                end
                if distance <= FARM_ENEMY_RADIUS and (not bestDistance or distance < bestDistance) then
                    bestEnemy, bestReference, bestDistance = enemy, reference, distance
                end
            end
        end
        return bestEnemy, bestReference
    end

    local function farmEvadeAxis(enemy, reference)
        local velocity = enemyApi.getEnemyVelocity(enemy)
        local xSpeed = velocity and velocity.X or 0
        local zSpeed = velocity and velocity.Z or 0
        if math.max(math.abs(xSpeed), math.abs(zSpeed)) < 0.5 then
            -- If studs/second cannot be sampled yet, use a one-time away-from-threat fallback.
            local position = enemyApi.getEnemyPosition(enemy)
            if position then
                xSpeed = reference.X - position.X
                zSpeed = reference.Z - position.Z
            end
        end
        if math.abs(xSpeed) >= math.abs(zSpeed) then
            return Vector3.new(xSpeed < 0 and -1 or 1, 0, 0)
        end
        return Vector3.new(0, 0, zSpeed < 0 and -1 or 1)
    end

    local function farmSafety(targetPosition, generation)
        local safetyMap = mapFolder
        local function active()
            return alive and farmEnabled and not ropeActive and generation == farmGeneration and mapFolder == safetyMap
        end
        if not active() then return false end
        local character, root = characterRoot()
        if farmEvadeCharacter ~= character then clearFarmEvade() end
        local savedTarget
        local function target()
            local position
            if type(targetPosition) == "function" then
                position = targetPosition()
            else
                position = targetPosition
            end
            if position then savedTarget = position end
            return savedTarget
        end
        local function threatened(reference)
            local currentTarget = target()
            return farmEnemyNear(reference) or (currentTarget and farmEnemyNear(currentTarget))
        end

        if not farmEvadeAnchor then
            refreshPaths()
            local targetNow = target()
            local enemy, reference = farmNearestThreat(root.Position, targetNow)
            if not enemy then return true end
            -- A full scan/sample is rare: do it only once after a threat is found.
            refreshPaths(true)
            targetNow = target()
            enemy, reference = farmNearestThreat(root.Position, targetNow)
            if not enemy then return true end
            farmEvadeAnchor = root.Position
            farmEvadeCharacter = character
            farmEvadeEnemy = enemy
            farmEvadeDirection = farmEvadeAxis(enemy, reference or root.Position)
            -- Move 30 studs along the measured horizontal X/Z travel axis; keep original Y.
            farmEvadePoint = farmEvadeAnchor + farmEvadeDirection * FARM_EVADE_DISTANCE
        end

        local anchor = farmEvadeAnchor
        local evadePoint = farmEvadePoint
        local direction = farmEvadeDirection
        local selectedEnemy = farmEvadeEnemy
        if not anchor or not evadePoint or not direction then return false end

        local function selectedEnemyPassed()
            if not selectedEnemy or not selectedEnemy.Parent then return true end
            local position = enemyApi.getEnemyPosition(selectedEnemy)
            if not position then return true end
            local progress = (position - anchor):Dot(direction)
            return progress >= FARM_EVADE_DISTANCE
        end
        local function fly(point, cancel)
            if not active() or flyActive then return false end
            stopFarmHover()
            farmFlying = true
            local ok = pcall(teleportTo, point, nil, point.Y, 1200, 0.15, true, cancel)
            farmFlying = false
            if active() and Players.LocalPlayer.Character == character then startFarmHover() end
            return ok and active() and Players.LocalPlayer.Character == character
        end

        while active() and Players.LocalPlayer.Character == character and root.Parent do
            refreshPaths()
            local targetNow = target()
            local stillThreatened = farmEnemyNear(anchor) or (targetNow and farmEnemyNear(targetNow))
            local position = selectedEnemy and enemyApi.getEnemyPosition(selectedEnemy) or nil
            local safelyPast = selectedEnemyPassed()
            if position and not stillThreatened then
                local clearOfAnchor = (position - anchor).Magnitude > FARM_ENEMY_RADIUS
                local clearOfTarget = not targetNow or (position - targetNow).Magnitude > FARM_ENEMY_RADIUS
                if clearOfAnchor and clearOfTarget then safelyPast = true end
            end
            if not stillThreatened and safelyPast then
                local returned = fly(anchor, function()
                    if not active() then return true end
                    if os.clock() - lastEnemyScan >= enemyScanInterval then refreshPaths() end
                    return threatened(anchor)
                end)
                if returned then
                    refreshPaths()
                    if not threatened(anchor) then
                        clearFarmEvade()
                        return true
                    end
                elseif not active() or Players.LocalPlayer.Character ~= character then
                    return false
                end
            end

            if (root.Position - evadePoint).Magnitude > 1 then
                if not fly(evadePoint, function() return not active() end) then return false end
            elseif not hoverConnection then
                startFarmHover()
            end
            task.wait(0.2)
        end
        return false
    end
    local function farmGoAndFire(prompt, generation, drawer, expectedAction, outsideObject, fireState)
        if not alive or not farmEnabled or ropeActive or generation ~= farmGeneration or not prompt.Parent or not prompt.Enabled then return false end
        local character = Players.LocalPlayer.Character
        local humanoid = character and character:FindFirstChildWhichIsA("Humanoid")
        local initialRoot = character and character:FindFirstChild("HumanoidRootPart")
        local startingMap = mapFolder
        if not humanoid or humanoid.Health <= 0 or not initialRoot then return false end
        local function valid()
            return alive and farmEnabled and not ropeActive and generation == farmGeneration and mapFolder == startingMap
                and Players.LocalPlayer.Character == character and humanoid.Parent and humanoid.Health > 0 and initialRoot.Parent
                and prompt.Parent and prompt.Enabled and (not drawer or farmHasZeni(drawer))
        end
        local lastEnemyRefresh = -math.huge
        local function currentTarget()
            if not valid() then return nil end
            if os.clock() - lastEnemyRefresh >= 0.25 then
                refreshPaths()
                lastEnemyRefresh = os.clock()
            end
            return promptPosition(prompt)
        end
        local function unsafe()
            local position = currentTarget()
            return not position or farmEnemyNear(position) or farmEnemyNear(initialRoot.Position)
        end
        local function flyTo(target, abortIfUnsafe)
            if flyActive or not valid() then return false end
            stopFarmHover()
            farmFlying = true
            local ok = pcall(teleportTo, target, nil, target.Y, 1200, 0.15, true, abortIfUnsafe and unsafe or nil)
            farmFlying = false
            if ok and valid() then startFarmHover() end
            return ok and valid()
        end
        while valid() do
            local position = currentTarget()
            if not position or prompt.MaxActivationDistance <= 0 then return false end
            if farmEvadeAnchor or farmEnemyNear(position) or farmEnemyNear(initialRoot.Position) then
                if not farmSafety(currentTarget, generation) then return false end
            else
                local interrupted = false
                if drawer then
                    local shelf = drawer.Parent
                    while shelf and shelf.Name ~= "Shelf" do shelf = shelf.Parent end
                    if shelf then farmDisableShelf(shelf) end
                    local center
                    if drawer:IsA("Model") then
                        local ok, cf = pcall(function() return drawer:GetBoundingBox() end)
                        if ok and cf then center = cf.Position end
                    end
                    if not center then
                        local cf = findPosition(drawer)
                        center = cf and cf.Position
                    end
                    if not center then return false end
                    local _, root = characterRoot()
                    if (center - root.Position).Magnitude > 0.15 and not flyTo(center, true) then interrupted = true end
                end
                if not valid() then return false end
                local _, root = characterRoot()
                local currentPosition = currentTarget()
                if not currentPosition then return false end
                if farmEnemyNear(currentPosition) or farmEnemyNear(root.Position) then interrupted = true end
                if not interrupted and (currentPosition - root.Position).Magnitude > math.min(2.5, prompt.MaxActivationDistance * 0.75) then
                    local target = currentPosition + Vector3.new(0, math.min(2, prompt.MaxActivationDistance * 0.4), 0)
                    if not flyTo(target, true) then interrupted = true end
                end
                if not valid() then return false end
                if not interrupted then
                    if not hoverConnection then startFarmHover() end
                    if unsafe() then interrupted = true end
                end
                if not interrupted then
                    local latestAction = farmSlideState(prompt)
                    if expectedAction ~= nil and latestAction ~= expectedAction then return false end
                    if (drawer or prompt.Name == "slidePrompt") and latestAction ~= "search" then return false end
                    local _, currentRoot = characterRoot()
                    local latestPosition = currentTarget()
                    if not latestPosition or (latestPosition - currentRoot.Position).Magnitude > prompt.MaxActivationDistance then return false end
                    -- Queue the fire after arrival so a yielding executor does
                    -- not block confirmation. Multiple in-flight calls share
                    -- the farm hold until the last one finishes.
                    local state = fireState or {}
                    local inFlight = farmApi.promptFlights[prompt] or 0
                    if inFlight >= 16 or (not state.started and inFlight > 0) then return false end
                    farmApi.promptFlights[prompt] = inFlight + 1
                    state.inFlight = (state.inFlight or 0) + 1
                    task.defer(function()
                        local ok, err = pcall(function()
                            if not valid() or unsafe() then return end
                            local location = promptPosition(prompt)
                            if not location or (location - initialRoot.Position).Magnitude > prompt.MaxActivationDistance then return end
                            local action = farmSlideState(prompt)
                            if expectedAction ~= nil and action ~= expectedAction then return end
                            if (drawer or prompt.Name == "slidePrompt") and action ~= "search" then return end
                            if outsideObject then
                                if not outsideObject.Parent then return end
                                if not state.started then
                                    -- If a prior pre-fire attempt failed, take a
                                    -- fresh baseline just before the first fire.
                                    state.originalCoinFrames = farmCoinFrames(outsideObject)
                                    if not state.originalCoinFrames then
                                        if not state.missingCoinNotified then
                                            state.missingCoinNotified = true
                                            notify("Không tìm thấy part Meshes/coin trong Zeni ngoài.", 8)
                                        end
                                        return
                                    end
                                    state.missingCoinNotified = false
                                elseif farmCoinFramesChanged(state.originalCoinFrames) then
                                    -- Never re-fire after any original coin moved.
                                    return
                                end
                            end
                            acquireHold(prompt, "farm")
                            state.started = true
                            state.lastFireAt = os.clock()
                            fireproximityprompt(prompt)
                        end)
                        local count = (farmApi.promptFlights[prompt] or 1) - 1
                        if count <= 0 then
                            farmApi.promptFlights[prompt] = nil
                            releaseHold(prompt, "farm")
                        else
                            farmApi.promptFlights[prompt] = count
                        end
                        state.inFlight = math.max((state.inFlight or 1) - 1, 0)
                        if not ok then backgroundError(err) end
                    end)
                    return true, nil, state
                elseif not unsafe() then
                    -- Flight failed for a reason other than an approaching enemy.
                    return false
                end
            end
        end
        return false
    end

    local function farmWaitForConfirmation(job, generation, initialAction, originalCoinFrames, fireState)
        local object, prompt = job.object, job.prompt
        local character = Players.LocalPlayer.Character
        local startingMap = mapFolder
        local lastTarget = prompt.Parent and promptPosition(prompt) or nil
        local lastAttempt, lastRefresh = os.clock(), -math.huge
        while alive and farmEnabled and not ropeActive and generation == farmGeneration and mapFolder == startingMap and Players.LocalPlayer.Character == character do
            if not object.Parent then return true end -- disappeared, no longer available
            local baseline = fireState and fireState.originalCoinFrames or originalCoinFrames
            local fireStarted = not fireState or fireState.started == true
            if job.category == 1 and job.outside and fireStarted and baseline then
                if farmCoinFramesChanged(baseline) then
                    -- Skip this object for only the next planning pass, not a
                    -- permanent blacklist while the model still exists.
                    farmApi.nextOutside = object
                    return true
                end
            end
            if not prompt.Parent then
                if job.category == 1 and not job.outside then return true end
                if job.category ~= 1 then
                    local replacement = farmSlidePrompt(object)
                    if replacement and replacement.Parent then
                        prompt = replacement
                    else
                        farmVisited[object] = farmHasZeni(object) and "opened" or "empty"
                        farmBlocked[object] = nil
                        farmAttempts[object] = nil
                        if job.category == 3 then farmScheduleZabutonRescan(object) end
                        return true
                    end
                end
            end
            local text = farmSlideState(prompt)
            if job.category == 1 then
                if not job.outside then
                    -- Map/container Zeni retains the prompt-based confirmation.
                    if not prompt.Parent or not prompt.Enabled then return true end
                    if text == "collected" or text == "picked up" or text == "obtained" or text == "claimed" or (initialAction == "search" and text == "restore") then
                        farmApi.completeText[object] = text -- skip only while this success text remains
                        return true
                    end
                end
                -- Outside Zeni waits for a captured coin CFrame to change (or
                -- the model to disappear), even if its prompt disables first.
            else
                if text == "restore" then
                    if job.category == 2 then farmDrawerScanTimes[object] = nil end
                    farmVisited[object] = farmHasZeni(object) and "opened" or "empty"
                    farmBlocked[object] = nil
                    farmAttempts[object] = nil
                    if job.category == 3 then farmScheduleZabutonRescan(object) end
                    return true
                end
            end
            if prompt.Parent then lastTarget = promptPosition(prompt) or lastTarget end
            local _, root = characterRoot()
            if os.clock() - lastRefresh >= 0.2 then
                refreshPaths()
                lastRefresh = os.clock()
            end
            if farmEvadeAnchor or farmEnemyNear(root.Position) or (lastTarget and farmEnemyNear(lastTarget)) then
                if not farmSafety(function() return lastTarget end, generation) then return false end
            end
            -- Never leave for another item without confirmation. If the same
            -- original action remains enabled, retry it at a limited rate;
            -- don't fire a different ActionText that appeared later.
            local sameAction = job.category == 1 and text == initialAction or job.category ~= 1 and text == "search"
            local retryAfter = math.max(lastAttempt, fireState and fireState.lastFireAt or lastAttempt)
            if prompt.Parent and prompt.Enabled and sameAction and os.clock() - retryAfter >= 0.2 then
                lastAttempt = os.clock()
                farmGoAndFire(prompt, generation, job.category == 2 and object or nil, initialAction, job.outside and object or nil, fireState)
            end
            task.wait() -- next scheduler tick; no fixed post-pickup delay
        end
        return false
    end
    local function farmOpenContainer(job, generation)
        local object, prompt = job.object, job.prompt
        if not object.Parent or not prompt.Parent or not prompt.Enabled then return false end
        local initialAction = farmSlideState(prompt)
        if initialAction ~= "search" then return false end
        local fired, _, fireState = farmGoAndFire(prompt, generation, job.category == 2 and object or nil, initialAction)
        if not fired then return false end
        local pending = { job = job, initialAction = initialAction, fireState = fireState }
        farmApi.pending = pending
        local confirmed = farmWaitForConfirmation(job, generation, initialAction, nil, fireState)
        if confirmed and farmApi.pending == pending then farmApi.pending = nil end
        return confirmed
    end

    farmApi.jobs = farmJobs
    farmApi.safety = farmSafety
    farmApi.goAndFire = farmGoAndFire
    farmApi.waitForConfirmation = farmWaitForConfirmation
    farmApi.openContainer = farmOpenContainer
    farmApi.slideState = farmSlideState
    end)()
    end

    local saveConfig
    ;(function()
    local configPath = "PetapetaDemo_Config.json"
    local configIds = { "EspTargets", "EspPlayers", "Level8BoxesEsp", "Level8KidGuessEsp", "Level8AutoKidBox", "Level9ESP", "AutoBreakDoorLevel9", "NightVision", "InstantInteraction", "Noclip", "TPWalk", "TPWalkSpeed", "CollectTargets", "CollectAuraEnabled", "FixDollHead", "DeleteDoor", "NotifyPetapeta", "AutoSafe" }
    local configAvailable = type(isfile) == "function" and type(readfile) == "function" and type(writefile) == "function"
    local configReady = false
    local configDirty = false
    local saveSerial = 0
    saveConfig = function()
        if not configAvailable or not configDirty then return end
        local values = {}
        for _, id in ipairs(configIds) do
            local option = Fluent.Options[id]
            if option then values[id] = option.Value end
        end
        local ok = pcall(function()
            writefile(configPath, HttpService:JSONEncode({ version = 1, values = values }))
        end)
        if ok then
            configDirty = false
        else
            notify("Không thể lưu config Petapeta trên executor.", 8)
        end
    end
    if configAvailable then
        local existsOk, exists = pcall(isfile, configPath)
        if existsOk and exists then
            local ok, config = pcall(function() return HttpService:JSONDecode(readfile(configPath)) end)
            if ok and type(config) == "table" and type(config.values) == "table" then
                if config.values.CollectTargets == nil and config.values.AutoCollectKey == true then
                    config.values.CollectTargets = { Key = true }
                end
                if config.values.CollectAuraEnabled == nil and type(config.values.AutoCollectKey) == "boolean" then
                    config.values.CollectAuraEnabled = config.values.AutoCollectKey
                end
                if config.values.EspTargets == nil then
                    local old = {}
                    if config.values.EspItems == true then
                        for _, name in ipairs({ "Key", "Ofuda Box", "Hint Paper", "Safe" }) do old[name] = true end
                    end
                    if config.values.EspDolls == true then
                        old["Doll"] = true
                    end
                    if config.values.EspEnemy == true then old["Petapeta"] = true end
                    if config.values.EspHide == true then old["Tủ trốn"] = true end
                    config.values.EspTargets = old
                end
                if type(config.values.EspTargets) == "table" then
                    if config.values.Level8BoxesEsp == nil then config.values.Level8BoxesEsp = config.values.EspTargets["Hộp Level 8"] == true end
                    if config.values.Level8KidGuessEsp == nil then config.values.Level8KidGuessEsp = config.values.EspTargets["Hộp dự đoán Kid"] == true end
                    config.values.EspTargets["Hộp Level 8"] = nil
                    config.values.EspTargets["Hộp dự đoán Kid"] = nil
                end
                for _, id in ipairs(configIds) do
                    local value = config.values[id]
                    local option = Fluent.Options[id]
                    local valid = false
                    if id == "EspTargets" then
                        if type(value) == "table" then
                            local filtered = {}
                            local valuesChanged = false
                            local count = 0
                            for name, enabled in pairs(value) do
                                if enabled == true and type(name) == "string" and #name > 0 and #name <= 120 and count < 100 then
                                    name = normalizeEspName(name)
                                    filtered[name] = true
                                    count = count + 1
                                    if not espAllowed[name] then
                                        espAllowed[name] = true
                                        table.insert(espValues, name)
                                        valuesChanged = true
                                    end
                                end
                            end
                            if valuesChanged then
                                table.sort(espValues)
                                espDropdown:SetValues(espValues)
                            end
                            value = filtered
                            valid = true
                        end
                    elseif id == "CollectTargets" then
                        if type(value) == "table" then
                            local filtered = {}
                            local valuesChanged = false
                            local count = 0
                            for name, enabled in pairs(value) do
                                if type(name) == "string" and name ~= "Rope" and #name > 0 and #name <= 120 and enabled == true and count < 100 then
                                    if name:match("^Zeni_%d+$") then name = "Zeni" end
                                    filtered[name] = true
                                    count = count + 1
                                    if not collectKnown[name] then collectKnown[name] = true valuesChanged = true end
                                end
                            end
                            if valuesChanged then
                                local options = {}
                                for name in pairs(collectKnown) do table.insert(options, name) end
                                table.sort(options)
                                collectDropdown:SetValues(options)
                            end
                            value = filtered
                            valid = true
                        end
                    elseif id == "TPWalkSpeed" then
                        valid = type(value) == "number" and value == value and value >= 16 and value <= 200
                    else
                        valid = type(value) == "boolean"
                    end
                    if option and valid then
                        local restored = pcall(function() option:SetValue(value) end)
                        if not restored then notify("Không khôi phục được cài đặt " .. id .. ".", 8) end
                    end
                end
            else
                notify("Config Petapeta không đọc được; dùng cài đặt mặc định.", 8)
            end
        elseif not existsOk then
            notify("Không thể kiểm tra file config Petapeta.", 8)
        end
        for _, id in ipairs(configIds) do
            local option = Fluent.Options[id]
            if option then
                option:OnChanged(function()
                    if not configReady then return end
                    configDirty = true
                    saveSerial = saveSerial + 1
                    local current = saveSerial
                    task.delay(0.6, function()
                        if alive and current == saveSerial then saveConfig() end
                    end)
                end)
            end
        end
        configReady = true
    else
        notify("Executor không hỗ trợ lưu config cục bộ; cài đặt chỉ giữ trong phiên này.", 10)
    end

    end)()

    local logoGui = (function()
    local oldLogo = CoreGui:FindFirstChild("NexusLogoGui")
    if oldLogo then
        oldLogo:Destroy()
    end

    local logoGui = Instance.new("ScreenGui")
    logoGui.Name = "NexusLogoGui"
    logoGui.ResetOnSpawn = false
    logoGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    logoGui.DisplayOrder = 10000
    logoGui.Parent = CoreGui

    local logo = Instance.new("ImageButton")
    logo.Name = "Logo"
    logo.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    logo.BackgroundTransparency = 0.5
    logo.Position = UDim2.new(0.1, 0, 0.1, 0)
    logo.Size = UDim2.fromOffset(50, 50)
    logo.Active = true
    logo.Draggable = true
    logo.Image = "rbxassetid://13347535978"
    logo.Parent = logoGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 12)
    corner.Parent = logo

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(255, 255, 255)
    stroke.Thickness = 1
    stroke.Transparency = 0.5
    stroke.Parent = logo

    task.spawn(function()
        local ok, asset = pcall(function()
            if type(isfile) ~= "function" or type(writefile) ~= "function" or type(getcustomasset) ~= "function" then
                return nil
            end
            local fileName = "NexusLogo_ATx.png"
            if not isfile(fileName) then
                writefile(fileName, game:HttpGet("https://raw.githubusercontent.com/nguyennhlat2004/Roblox-Api/main/ATx.png"))
            end
            return getcustomasset(fileName)
        end)
        if ok and asset and alive and logo.Parent then
            logo.Image = asset
        end
    end)

    logo.MouseButton1Click:Connect(runCallback(function()
        Window:Minimize()
    end))

    return logoGui
    end)()

    if env then
        env.PetapetaCleanup = function()
            saveConfig()
            alive = false
            level9DoorBreakEnabled = false
            level9DoorBreakGeneration = level9DoorBreakGeneration + 1
            farmEnabled = false
            ropeActive = false
            farmGeneration = farmGeneration + 1
            clearFarmEvade()
            stopFarmHover()
            farmRestoreShelves()
            for prompt in pairs(farmHolds) do releaseHold(prompt, "farm") end
            noclip = false
            if not flyActive then restoreNoclip() end
            deleteDoors = false
            restoreDoors()
            flySerial = flySerial + 1
            disconnectAll(featureConnections)
            disconnectAll(instantConnections)
            instantEnabled = false
            for prompt in pairs(instantHolds) do releaseHold(prompt, "instant") end
            table.clear(instantPrompts)
            disconnectAll(mapConnections)
            for object in pairs(espEntries) do
                destroyEsp(object)
            end
            pcall(function() espGui:Destroy() end)
            disconnectAll(itemFolderConnections)
            for key in pairs(keys) do
                removeKey(key)
            end
            for prompt in pairs(originalHolds) do
                restoreHold(prompt)
            end
            table.clear(boxes)
            table.clear(dolls)
            table.clear(farmSpawnedZeni)
            clearFarmMapCaches()
            nightVision = false
            for property, value in pairs(lightingOriginal) do
                pcall(function() Lighting[property] = value end)
                lightingOriginal[property] = nil
            end
            for atmosphere, parent in pairs(hiddenAtmospheres) do
                pcall(function()
                    if not atmosphere.Parent and (parent == Lighting or parent:IsDescendantOf(Lighting)) then
                        atmosphere.Parent = parent
                    end
                end)
                hiddenAtmospheres[atmosphere] = nil
            end
            pcall(function()
                logoGui:Destroy()
            end)
            pcall(function()
                Fluent:Destroy()
            end)
        end
    end

    Window:SelectTab(1)
    Window:Minimize()
    guarded(refreshPaths)
    task.spawn(function()
        while alive do
            if nightVision then
                guarded(function()
                    for property, value in pairs(lightingTargets) do
                        guarded(function()
                            if lightingOriginal[property] == nil then
                                lightingOriginal[property] = Lighting[property]
                            end
                            if Lighting[property] ~= value then
                                Lighting[property] = value
                            end
                        end)
                    end
                    for _, atmosphere in ipairs(Lighting:GetDescendants()) do
                        if atmosphere:IsA("Atmosphere") then
                            guarded(function()
                                local parent = atmosphere.Parent
                                if parent then
                                    hiddenAtmospheres[atmosphere] = parent
                                    atmosphere.Parent = nil
                                end
                            end)
                        end
                    end
                end)
            end
            task.wait(0.5)
        end
    end)
    task.spawn(function()
        while alive do
            guarded(refreshPaths)
            task.wait(2)
        end
    end)
    task.spawn(function()
        while alive do
            local worked = false
            if farmEnabled and not ropeActive and not flyActive then
                guarded(function()
                    local generation = farmGeneration
                    local _, root = characterRoot()
                    refreshPaths()
                    if farmMap ~= mapFolder then
                        farmRestoreShelves()
                        farmMap = mapFolder
                        clearFarmEvade()
                        farmVisited = setmetatable({}, { __mode = "k" })
                        farmBlocked = setmetatable({}, { __mode = "k" })
                        farmAttempts = setmetatable({}, { __mode = "k" })
                        farmApi.completeText = setmetatable({}, { __mode = "k" })
                        farmApi.pending = nil
                        farmApi.nextOutside = nil
                        table.clear(farmApi.promptFlights)
                    end
                    if farmApi.pending then
                        worked = true
                        local pending = farmApi.pending
                        local ok, confirmed = pcall(farmApi.waitForConfirmation, pending.job, generation, pending.initialAction, pending.originalCoinFrames, pending.fireState)
                        if ok and confirmed and farmApi.pending == pending then farmApi.pending = nil end
                        if not ok then error(confirmed) end
                        return
                    end
                    if not farmApi.safety(nil, generation) then return end
                    local jobs = farmApi.jobs(root)
                    local job = jobs[1]
                    -- Deprioritize the just-confirmed outside object for this
                    -- planning pass only; no lasting blacklist while it exists.
                    local excluded = farmApi.nextOutside
                    farmApi.nextOutside = nil
                    if excluded and job and job.object == excluded then
                        job = nil
                        for _, candidate in ipairs(jobs) do
                            if candidate.object ~= excluded then job = candidate break end
                        end
                    end
                    if not job then return end
                    worked = true
                    farmAttempts[job.object] = {
                        time = os.clock(), prompt = job.prompt,
                        action = job.prompt.ActionText, parent = job.object.Parent
                    }
                    if job.category == 1 then
                        local initialAction = farmApi.slideState(job.prompt)
                        local fired, originalCoinFrames, fireState = farmApi.goAndFire(job.prompt, generation, nil, initialAction, job.outside and job.object or nil)
                        if fired then
                            local pending = { job = job, initialAction = initialAction, originalCoinFrames = originalCoinFrames, fireState = fireState }
                            farmApi.pending = pending
                            local ok, confirmed = pcall(farmApi.waitForConfirmation, job, generation, initialAction, originalCoinFrames, fireState)
                            if ok and confirmed and farmApi.pending == pending then farmApi.pending = nil end
                            if not ok then error(confirmed) end
                        end
                    else
                        farmApi.openContainer(job, generation)
                    end
                end)
            end
            task.wait(worked and 0 or 0.25)
        end
    end)
    task.spawn(function()
        while alive do
            if instantEnabled then
                guarded(function()
                    local player = Players.LocalPlayer
                    local character = player and player.Character
                    local root = character and character:FindFirstChild("HumanoidRootPart")
                    local humanoid = character and character:FindFirstChildWhichIsA("Humanoid")
                    for prompt in pairs(instantPrompts) do
                        pcall(function()
                            local position = prompt.Parent and promptPosition(prompt)
                            if root and root.Parent and humanoid and humanoid.Health > 0 and position and (position - root.Position).Magnitude <= 100 then
                                acquireHold(prompt, "instant")
                            elseif instantHolds[prompt] then
                                releaseHold(prompt, "instant")
                            end
                        end)
                    end
                end)
            end
            task.wait(0.25)
        end
    end)
    task.spawn(function()
        while alive do
            if autoCollect then
                guarded(function()
                    local player = Players.LocalPlayer
                    local character = player and player.Character
                    local root = character and character:FindFirstChild("HumanoidRootPart")
                    local humanoid = character and character:FindFirstChildWhichIsA("Humanoid")
                    if not root or not humanoid or humanoid.Health <= 0 then
                        for prompt in pairs(originalHolds) do restoreHold(prompt) end
                        return
                    end
                    local activePrompts = {}
                    local visitedPrompts = {}
                    local function scanItem(item)
                        if not item.Parent or item.Name == "Rope" or not collectSelection[collectName(item)] then return end
                        local descendants = item:GetDescendants()
                        if item:IsA("ProximityPrompt") then table.insert(descendants, item) end
                        for _, prompt in ipairs(descendants) do
                            local current = prompt
                            local ropePrompt = false
                            while current and current ~= item do
                                if current.Name == "Rope" then ropePrompt = true break end
                                current = current.Parent
                            end
                            if not ropePrompt and prompt:IsA("ProximityPrompt") and not visitedPrompts[prompt] then
                                visitedPrompts[prompt] = true
                                pcall(function()
                                    local position = prompt.Parent and promptPosition(prompt)
                                    if prompt.Enabled and position and (position - root.Position).Magnitude <= prompt.MaxActivationDistance then
                                        if collectName(item) == "Ofuda Box" then
                                            local key = character:FindFirstChild("Key")
                                            if not key or not key:IsA("Tool") then
                                                local backpack = player:FindFirstChildOfClass("Backpack")
                                                key = backpack and backpack:FindFirstChild("Key")
                                                if key and key:IsA("Tool") and os.clock() - lastKeyEquip >= 0.5 then
                                                    lastKeyEquip = os.clock()
                                                    humanoid:EquipTool(key)
                                                end
                                                return
                                            end
                                        end
                                        acquireHold(prompt, "aura")
                                        activePrompts[prompt] = true
                                        if not collectLastFired[prompt] or os.clock() - collectLastFired[prompt] >= 0.5 then
                                            collectLastFired[prompt] = os.clock()
                                            fireproximityprompt(prompt)
                                        end
                                    end
                                end)
                            end
                        end
                    end
                    if itemFolder then
                        for _, item in ipairs(itemFolder:GetChildren()) do scanItem(item) end
                    end
                    for _, target in ipairs(getLevel9Targets()) do scanItem(target.object) end
                    for safe in pairs(mapSafes) do
                        if safe.Parent then
                            local unlocked = safe:FindFirstChild("Unlocked")
                            if unlocked and unlocked:IsA("BoolValue") and unlocked.Value then
                                for _, item in ipairs(safe:GetChildren()) do
                                    if item.Name == "Key" or item:FindFirstChild("whereInteractP") then scanItem(item) end
                                end
                            end
                        end
                    end
                    for prompt in pairs(originalHolds) do
                        if not activePrompts[prompt] or not prompt.Parent then restoreHold(prompt) end
                    end
                end)
            end
            task.wait(0.35)
        end
    end)
    task.spawn(function()
        while alive do
            if fixDollHead then
                guarded(function()
                    local player = Players.LocalPlayer
                    local character = player and player.Character
                    local root = character and character:FindFirstChild("HumanoidRootPart")
                    local humanoid = character and character:FindFirstChildWhichIsA("Humanoid")
                    local backpack = player and player:FindFirstChildOfClass("Backpack")
                    if not root or not humanoid or humanoid.Health <= 0 then return end
                    for prompt in pairs(dollHeadPrompts) do
                        local position = prompt.Parent and promptPosition(prompt)
                        if prompt.Enabled and position and (position - root.Position).Magnitude <= prompt.MaxActivationDistance then
                            local tool = character:FindFirstChild("DollBlackHead") or (backpack and backpack:FindFirstChild("DollBlackHead"))
                            if tool and tool:IsA("Tool") then
                                if tool.Parent ~= character then
                                    humanoid:EquipTool(tool)
                                    task.wait(0.15)
                                end
                                if alive and fixDollHead and tool.Parent == character and prompt.Parent and prompt.Enabled then
                                    local current = promptPosition(prompt)
                                    if current and (current - root.Position).Magnitude <= prompt.MaxActivationDistance then
                                        fireproximityprompt(prompt)
                                    end
                                end
                            end
                        end
                    end
                end)
            end
            task.wait(0.5)
        end
    end)
end)

if not initialized then
    notify("Không thể khởi tạo: " .. tostring(initError), 8)
end
