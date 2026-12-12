local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

local Fluent = loadstring(game:HttpGet(
    "https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"
))()

local Window = Fluent:CreateWindow({
    Title = "Teleport Hub",
    SubTitle = "Items & Construction",
    TabWidth = 160,
    Size = UDim2.fromOffset(580, 460),
    Acrylic = false,
    Theme = "Darker",
    MinimizeKey = Enum.KeyCode.LeftControl,
})

local MainTab = Window:AddTab({
    Title = "Main",
    Icon = "home",
})

local GameObjects = Workspace:WaitForChild("GameObjects")
local Physical = GameObjects:WaitForChild("Physical")
local Map = Physical:WaitForChild("Map")
local Floor = Map:WaitForChild("Floor")
local Outdoors = Floor:WaitForChild("Outdoors")

local PAGE_SIZE = 40
local SCAN_BATCH = 100
local REFRESH_DELAY = 0.2
local EMPTY_ITEMS = "(Khong tim thay Items)"
local EMPTY_CONSTRUCTION = "(Khong tim thay Construction)"

local ItemsDropdown
local ConstructionDropdown

local itemTargets = {}
local itemTargetLabels = {}
local itemTargetContainers = {}
local constructionTargets = {}
local constructionTargetLabels = {}
local shelfStates = {}
local containerStates = {}
local usedItemLabels = {}
local usedConstructionLabels = {}
local itemSortedLabels = {}
local constructionSortedLabels = {}

local shelfCounter = 0
local itemSortedDirty = true
local constructionSortedDirty = true
local itemsDirty = false
local constructionsDirty = false
local itemsRefreshQueued = false
local constructionsRefreshQueued = false
local itemsInitializing = true
local constructionsInitializing = true
local itemPage = 1
local constructionPage = 1
local itemQuery = ""
local constructionQuery = ""
local selectedItem
local selectedConstruction

local function Notify(title, content)
    Fluent:Notify({
        Title = title,
        Content = content,
        Duration = 4,
    })
end

local function IsTeleportTarget(instance)
    return instance:IsA("Model")
        or instance:IsA("Folder")
        or instance:IsA("BasePart")
end

local function IsItemsContainer(instance)
    return instance.Name == "Items"
        and (instance:IsA("Folder") or instance:IsA("Model"))
end

local function MakeUniqueLabel(baseLabel, usedLabels)
    local count = (usedLabels[baseLabel] or 0) + 1
    usedLabels[baseLabel] = count
    if count == 1 then
        return baseLabel
    end
    return string.format("%s #%d", baseLabel, count)
end

local function GetFilteredLabels(sortedLabels, query)
    local filtered = {}
    local needle = string.lower(query)
    for _, label in ipairs(sortedLabels) do
        if needle == "" or string.find(string.lower(label), needle, 1, true) then
            table.insert(filtered, label)
        end
    end
    return filtered
end

local function RenderPagedDropdown(dropdown, targets, reverseLabels, sortedLabels, query, page, selectedTarget, emptyLabel)
    local filtered = GetFilteredLabels(sortedLabels, query)
    local pageCount = math.max(1, math.ceil(#filtered / PAGE_SIZE))
    if page < 1 then
        page = 1
    elseif page > pageCount then
        page = pageCount
    end

    local values = {}
    local firstIndex = (page - 1) * PAGE_SIZE + 1
    local lastIndex = math.min(firstIndex + PAGE_SIZE - 1, #filtered)
    for index = firstIndex, lastIndex do
        table.insert(values, filtered[index])
    end

    local selectedLabel = selectedTarget and reverseLabels[selectedTarget]
    local selectedOnPage = false
    if selectedLabel then
        for _, label in ipairs(values) do
            if label == selectedLabel then
                selectedOnPage = true
                break
            end
        end
    end
    if not selectedOnPage then
        selectedLabel = values[1]
    end

    if #values == 0 then
        values = {emptyLabel}
        selectedLabel = emptyLabel
    end

    dropdown:SetValues(values)
    dropdown:SetValue(selectedLabel)
    return targets[selectedLabel], page, #filtered, pageCount
end

local function GetItemSortedLabels()
    if itemSortedDirty then
        table.clear(itemSortedLabels)
        for label in pairs(itemTargets) do
            table.insert(itemSortedLabels, label)
        end
        table.sort(itemSortedLabels)
        itemSortedDirty = false
    end
    return itemSortedLabels
end

local function GetConstructionSortedLabels()
    if constructionSortedDirty then
        table.clear(constructionSortedLabels)
        for label in pairs(constructionTargets) do
            table.insert(constructionSortedLabels, label)
        end
        table.sort(constructionSortedLabels)
        constructionSortedDirty = false
    end
    return constructionSortedLabels
end

local function RefreshItemsView()
    local total = #GetItemSortedLabels()
    local filteredCount
    local pageCount
    selectedItem, itemPage, filteredCount, pageCount = RenderPagedDropdown(
        ItemsDropdown,
        itemTargets,
        itemTargetLabels,
        itemSortedLabels,
        itemQuery,
        itemPage,
        selectedItem,
        EMPTY_ITEMS
    )
    itemsDirty = false
    return total, filteredCount, pageCount
end

local function RefreshConstructionsView()
    local total = #GetConstructionSortedLabels()
    local filteredCount
    local pageCount
    selectedConstruction, constructionPage, filteredCount, pageCount = RenderPagedDropdown(
        ConstructionDropdown,
        constructionTargets,
        constructionTargetLabels,
        constructionSortedLabels,
        constructionQuery,
        constructionPage,
        selectedConstruction,
        EMPTY_CONSTRUCTION
    )
    constructionsDirty = false
    return total, filteredCount, pageCount
end

local function QueueItemsRefresh()
    itemsDirty = true
    itemSortedDirty = true
    if itemsInitializing or itemsRefreshQueued then
        return
    end
    itemsRefreshQueued = true
    task.delay(REFRESH_DELAY, function()
        itemsRefreshQueued = false
        if itemsDirty then
            RefreshItemsView()
        end
    end)
end

local function QueueConstructionsRefresh()
    constructionsDirty = true
    constructionSortedDirty = true
    if constructionsInitializing or constructionsRefreshQueued then
        return
    end
    constructionsRefreshQueued = true
    task.delay(REFRESH_DELAY, function()
        constructionsRefreshQueued = false
        if constructionsDirty then
            RefreshConstructionsView()
        end
    end)
end

local function AddItemTarget(item, container)
    if not IsTeleportTarget(item) or IsItemsContainer(item) or itemTargetLabels[item] then
        return
    end
    local containerState = containerStates[container]
    local shelfState = containerState and shelfStates[containerState.shelf]
    if not containerState or not shelfState then
        return
    end

    local baseLabel = string.format(
        "%s | Shelf %d / Items %d",
        item.Name,
        shelfState.index,
        containerState.index
    )
    local label = MakeUniqueLabel(baseLabel, usedItemLabels)
    itemTargets[label] = item
    itemTargetLabels[item] = label
    itemTargetContainers[item] = container
    containerState.items[item] = true
    QueueItemsRefresh()
end

local function RemoveItemTarget(item)
    local label = itemTargetLabels[item]
    if not label then
        return
    end
    itemTargetLabels[item] = nil
    itemTargets[label] = nil

    local container = itemTargetContainers[item]
    itemTargetContainers[item] = nil
    local containerState = container and containerStates[container]
    if containerState then
        containerState.items[item] = nil
    end
    if selectedItem == item then
        selectedItem = nil
    end
    QueueItemsRefresh()
end

local function RegisterContainer(container, shelf, batch)
    if containerStates[container] then
        return
    end
    local shelfState = shelfStates[shelf]
    if not shelfState then
        return
    end

    shelfState.containerCounter += 1
    local state = {
        shelf = shelf,
        index = shelfState.containerCounter,
        items = {},
        connections = {},
        scanned = 0,
    }
    containerStates[container] = state
    shelfState.containers[container] = true

    table.insert(state.connections, container.ChildAdded:Connect(function(item)
        AddItemTarget(item, container)
    end))
    table.insert(state.connections, container.ChildRemoved:Connect(function(item)
        RemoveItemTarget(item)
    end))

    for _, item in ipairs(container:GetChildren()) do
        if containerStates[container] ~= state then
            return
        end
        AddItemTarget(item, container)
        if batch then
            state.scanned += 1
            if state.scanned % SCAN_BATCH == 0 then
                task.wait()
            end
        end
    end
end

local function UnregisterContainer(container)
    local state = containerStates[container]
    if not state then
        return
    end
    for _, connection in ipairs(state.connections) do
        connection:Disconnect()
    end
    containerStates[container] = nil

    local shelfState = shelfStates[state.shelf]
    if shelfState then
        shelfState.containers[container] = nil
    end

    local items = {}
    for item in pairs(state.items) do
        table.insert(items, item)
    end
    for _, item in ipairs(items) do
        RemoveItemTarget(item)
    end
    QueueItemsRefresh()
end

local function RegisterShelf(shelf, batch)
    if shelfStates[shelf] then
        return
    end
    shelfCounter += 1
    local state = {
        index = shelfCounter,
        containerCounter = 0,
        containers = {},
        connections = {},
        scanned = 0,
    }
    shelfStates[shelf] = state

    table.insert(state.connections, shelf.ChildAdded:Connect(function(child)
        if IsItemsContainer(child) then
            RegisterContainer(child, shelf, false)
        end
    end))
    table.insert(state.connections, shelf.ChildRemoved:Connect(function(child)
        local containerState = containerStates[child]
        if containerState and containerState.shelf == shelf then
            UnregisterContainer(child)
        end
    end))

    for _, child in ipairs(shelf:GetChildren()) do
        if shelfStates[shelf] ~= state then
            return
        end
        if IsItemsContainer(child) then
            RegisterContainer(child, shelf, batch)
        end
        if batch then
            state.scanned += 1
            if state.scanned % SCAN_BATCH == 0 then
                task.wait()
            end
        end
    end
    QueueItemsRefresh()
end

local function UnregisterShelf(shelf)
    local state = shelfStates[shelf]
    if not state then
        return
    end
    shelfStates[shelf] = nil
    for _, connection in ipairs(state.connections) do
        connection:Disconnect()
    end

    local containers = {}
    for container in pairs(state.containers) do
        table.insert(containers, container)
    end
    for _, container in ipairs(containers) do
        UnregisterContainer(container)
    end
    QueueItemsRefresh()
end

local function AddConstructionTarget(construction)
    if not IsTeleportTarget(construction) or constructionTargetLabels[construction] then
        return
    end
    local label = MakeUniqueLabel(construction.Name, usedConstructionLabels)
    constructionTargets[label] = construction
    constructionTargetLabels[construction] = label
    QueueConstructionsRefresh()
end

local function RemoveConstructionTarget(construction)
    local label = constructionTargetLabels[construction]
    if not label then
        return
    end
    constructionTargetLabels[construction] = nil
    constructionTargets[label] = nil
    if selectedConstruction == construction then
        selectedConstruction = nil
    end
    QueueConstructionsRefresh()
end

local function RebuildItemsCache()
    if itemsInitializing then
        return 0
    end
    itemsInitializing = true
    local shelves = {}
    for shelf in pairs(shelfStates) do
        table.insert(shelves, shelf)
    end
    for _, shelf in ipairs(shelves) do
        UnregisterShelf(shelf)
    end

    itemTargets = {}
    itemTargetLabels = {}
    itemTargetContainers = {}
    usedItemLabels = {}
    itemSortedDirty = true
    shelfCounter = 0

    for _, shelf in ipairs(Floor:GetChildren()) do
        if shelf.Name == "Middle_ShelfFull" then
            RegisterShelf(shelf, false)
        end
    end
    itemsInitializing = false
    return RefreshItemsView()
end

local function RebuildConstructionsCache()
    if constructionsInitializing then
        return 0
    end
    constructionsInitializing = true
    constructionTargets = {}
    constructionTargetLabels = {}
    usedConstructionLabels = {}
    constructionSortedDirty = true

    for _, construction in ipairs(Outdoors:GetChildren()) do
        AddConstructionTarget(construction)
    end
    constructionsInitializing = false
    return RefreshConstructionsView()
end

local function ChangeItemPage(delta)
    itemPage += delta
    local _, filteredCount, pageCount = RefreshItemsView()
    Notify("Items", "Trang " .. itemPage .. "/" .. pageCount .. " | " .. filteredCount .. " ket qua")
end

local function ChangeConstructionPage(delta)
    constructionPage += delta
    local _, filteredCount, pageCount = RefreshConstructionsView()
    Notify("Construction", "Trang " .. constructionPage .. "/" .. pageCount .. " | " .. filteredCount .. " ket qua")
end

local function GetTargetInfo(target)
    if not target or not target.Parent then
        return nil
    end
    if target:IsA("BasePart") then
        return target.Position, target.Size.Y / 2
    end
    if target:IsA("Model") then
        local ok, boundingCFrame, size = pcall(function()
            return target:GetBoundingBox()
        end)
        if ok and boundingCFrame and size and size.Magnitude > 0 then
            return boundingCFrame.Position, size.Y / 2
        end
    end
    local part = target:FindFirstChildWhichIsA("BasePart", true)
    if part then
        return part.Position, part.Size.Y / 2
    end
    return nil
end

local function TeleportTo(target, targetType)
    if not target or not target.Parent then
        Notify("Teleport", "Hay chon mot " .. targetType .. " hop le truoc.")
        return
    end
    local character = LocalPlayer.Character
    local rootPart = character and character:FindFirstChild("HumanoidRootPart")
    if not character or not rootPart then
        Notify("Teleport", "Khong tim thay nhan vat hoac HumanoidRootPart.")
        return
    end

    local position, halfHeight = GetTargetInfo(target)
    if not position then
        Notify("Teleport", "Target khong co BasePart de xac dinh vi tri.")
        return
    end
    local destination = position + Vector3.new(0, (halfHeight or 0) + 4, 0)
    local ok, err = pcall(function()
        character:PivotTo(CFrame.new(destination))
        rootPart.AssemblyLinearVelocity = Vector3.zero
    end)
    if not ok then
        Notify("Teleport", "Khong the teleport: " .. tostring(err))
        return
    end
    Notify("Teleport thanh cong", targetType .. ": " .. target.Name)
end

MainTab:AddParagraph({
    Title = "Teleport",
    Content = "40 muc moi trang. Tim trong cache, dung ChildAdded/ChildRemoved. Left Ctrl de thu nho/mo UI.",
})

ItemsDropdown = MainTab:AddDropdown("ItemsDropdown", {
    Title = "Teleport To Items",
    Values = {EMPTY_ITEMS},
    Multi = false,
    Default = 1,
})
ItemsDropdown:OnChanged(function(value)
    selectedItem = itemTargets[value]
end)

local ItemsSearch = MainTab:AddInput("ItemsSearch", {
    Title = "Search Cached Items",
    Default = "",
    Placeholder = "Pallet...",
    Numeric = false,
    Finished = false,
})
ItemsSearch:OnChanged(function(value)
    itemQuery = tostring(value or "")
    itemPage = 1
    RefreshItemsView()
end)

MainTab:AddButton({
    Title = "Teleport To Items Selected",
    Callback = function()
        TeleportTo(selectedItem, "Item")
    end,
})
MainTab:AddButton({
    Title = "Items Previous Page",
    Callback = function()
        ChangeItemPage(-1)
    end,
})
MainTab:AddButton({
    Title = "Items Next Page",
    Callback = function()
        ChangeItemPage(1)
    end,
})
MainTab:AddButton({
    Title = "Refresh Items",
    Callback = function()
        if itemsInitializing then
            Notify("Items", "Dang khoi tao cache.")
            return
        end
        local count = RebuildItemsCache()
        Notify("Items", "Da cache " .. count .. " item.")
    end,
})

ConstructionDropdown = MainTab:AddDropdown("ConstructionDropdown", {
    Title = "Teleport To Construction",
    Values = {EMPTY_CONSTRUCTION},
    Multi = false,
    Default = 1,
})
ConstructionDropdown:OnChanged(function(value)
    selectedConstruction = constructionTargets[value]
end)

local ConstructionSearch = MainTab:AddInput("ConstructionSearch", {
    Title = "Search Cached Construction",
    Default = "",
    Placeholder = "Construction...",
    Numeric = false,
    Finished = false,
})
ConstructionSearch:OnChanged(function(value)
    constructionQuery = tostring(value or "")
    constructionPage = 1
    RefreshConstructionsView()
end)

MainTab:AddButton({
    Title = "Teleport To Construction Selected",
    Callback = function()
        TeleportTo(selectedConstruction, "Construction")
    end,
})
MainTab:AddButton({
    Title = "Construction Previous Page",
    Callback = function()
        ChangeConstructionPage(-1)
    end,
})
MainTab:AddButton({
    Title = "Construction Next Page",
    Callback = function()
        ChangeConstructionPage(1)
    end,
})
MainTab:AddButton({
    Title = "Refresh Construction",
    Callback = function()
        if constructionsInitializing then
            Notify("Construction", "Dang khoi tao cache.")
            return
        end
        local count = RebuildConstructionsCache()
        Notify("Construction", "Da cache " .. count .. " construction.")
    end,
})

Floor.ChildAdded:Connect(function(child)
    if child.Name == "Middle_ShelfFull" then
        RegisterShelf(child, false)
    end
end)
Floor.ChildRemoved:Connect(function(child)
    if shelfStates[child] then
        UnregisterShelf(child)
    end
end)
Outdoors.ChildAdded:Connect(function(construction)
    AddConstructionTarget(construction)
end)
Outdoors.ChildRemoved:Connect(function(construction)
    RemoveConstructionTarget(construction)
end)

Window:SelectTab(1)

task.defer(function()
    local scannedShelves = 0
    for _, shelf in ipairs(Floor:GetChildren()) do
        if shelf.Name == "Middle_ShelfFull" then
            RegisterShelf(shelf, true)
            scannedShelves += 1
            if scannedShelves % SCAN_BATCH == 0 then
                task.wait()
            end
        end
    end
    itemsInitializing = false
    local itemCount = RefreshItemsView()

    local scannedConstructions = 0
    for _, construction in ipairs(Outdoors:GetChildren()) do
        AddConstructionTarget(construction)
        scannedConstructions += 1
        if scannedConstructions % SCAN_BATCH == 0 then
            task.wait()
        end
    end
    constructionsInitializing = false
    local constructionCount = RefreshConstructionsView()

    Notify(
        "Teleport Hub",
        string.format("Da cache %d Items va %d Construction.", itemCount, constructionCount)
    )
end)
