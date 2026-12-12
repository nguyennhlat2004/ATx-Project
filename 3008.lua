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

local ItemsDropdown
local ConstructionDropdown

-- Cache chi luu target, khong luu/quet toan bo descendant cua map.
local itemTargets = {} -- [label] = Instance
local itemTargetLabels = {} -- [Instance] = label
local itemTargetContainers = {} -- [Instance] = Items container
local constructionTargets = {} -- [label] = Instance
local constructionTargetLabels = {} -- [Instance] = label

local shelfStates = {} -- [Middle_ShelfFull] = state
local containerStates = {} -- [Items Folder/Model] = state
local usedItemLabels = {}
local usedConstructionLabels = {}
local shelfCounter = 0

local selectedItem
local selectedConstruction

local EMPTY_ITEMS = "(Khong tim thay Items)"
local EMPTY_CONSTRUCTION = "(Khong tim thay Construction)"
local REFRESH_DELAY = 0.25

local itemsDirty = false
local constructionsDirty = false
local itemsRefreshQueued = false
local constructionsRefreshQueued = false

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

local function UpdateDropdown(dropdown, labels, targets, oldTarget, emptyLabel)
    table.sort(labels)

    local values = labels
    if #values == 0 then
        values = {emptyLabel}
    end

    dropdown:SetValues(values)

    local labelToSelect = values[1]
    if oldTarget then
        for label, target in pairs(targets) do
            if target == oldTarget then
                labelToSelect = label
                break
            end
        end
    end

    dropdown:SetValue(labelToSelect)
    return targets[labelToSelect]
end

local function RefreshItemsDropdown()
    local labels = {}
    for label in pairs(itemTargets) do
        table.insert(labels, label)
    end

    selectedItem = UpdateDropdown(
        ItemsDropdown,
        labels,
        itemTargets,
        selectedItem,
        EMPTY_ITEMS
    )
    itemsDirty = false

    return #labels
end

local function RefreshConstructionsDropdown()
    local labels = {}
    for label in pairs(constructionTargets) do
        table.insert(labels, label)
    end

    selectedConstruction = UpdateDropdown(
        ConstructionDropdown,
        labels,
        constructionTargets,
        selectedConstruction,
        EMPTY_CONSTRUCTION
    )
    constructionsDirty = false

    return #labels
end

-- Gom nhieu add/remove lien tiep thanh mot lan cap nhat Dropdown.
local function QueueItemsRefresh()
    itemsDirty = true
    if itemsRefreshQueued then
        return
    end

    itemsRefreshQueued = true
    task.delay(REFRESH_DELAY, function()
        itemsRefreshQueued = false
        if itemsDirty then
            RefreshItemsDropdown()
        end
    end)
end

local function QueueConstructionsRefresh()
    constructionsDirty = true
    if constructionsRefreshQueued then
        return
    end

    constructionsRefreshQueued = true
    task.delay(REFRESH_DELAY, function()
        constructionsRefreshQueued = false
        if constructionsDirty then
            RefreshConstructionsDropdown()
        end
    end)
end

local function AddItemTarget(item, container)
    if not IsTeleportTarget(item)
        or IsItemsContainer(item)
        or itemTargetLabels[item]
    then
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

local function RegisterContainer(container, shelf)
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
    }
    containerStates[container] = state
    shelfState.containers[container] = true

    -- Chi lang nghe con truc tiep cua Items, khong lang nghe part ben trong item.
    table.insert(state.connections, container.ChildAdded:Connect(function(item)
        AddItemTarget(item, container)
    end))
    table.insert(state.connections, container.ChildRemoved:Connect(function(item)
        RemoveItemTarget(item)
    end))

    for _, item in ipairs(container:GetChildren()) do
        AddItemTarget(item, container)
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

local function RegisterShelf(shelf)
    if shelfStates[shelf] then
        return
    end

    shelfCounter += 1
    local state = {
        index = shelfCounter,
        containerCounter = 0,
        containers = {},
        connections = {},
    }
    shelfStates[shelf] = state

    table.insert(state.connections, shelf.ChildAdded:Connect(function(child)
        if IsItemsContainer(child) then
            RegisterContainer(child, shelf)
        end
    end))
    table.insert(state.connections, shelf.ChildRemoved:Connect(function(child)
        local containerState = containerStates[child]
        if containerState and containerState.shelf == shelf then
            UnregisterContainer(child)
        end
    end))

    -- Dung GetChildren o dung cap Items thay vi GetDescendants toan bo shelf.
    for _, child in ipairs(shelf:GetChildren()) do
        if IsItemsContainer(child) then
            RegisterContainer(child, shelf)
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
    if not IsTeleportTarget(construction)
        or constructionTargetLabels[construction]
    then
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
    shelfCounter = 0

    for _, shelf in ipairs(Floor:GetChildren()) do
        if shelf.Name == "Middle_ShelfFull" then
            RegisterShelf(shelf)
        end
    end

    return RefreshItemsDropdown()
end

local function RebuildConstructionsCache()
    constructionTargets = {}
    constructionTargetLabels = {}
    usedConstructionLabels = {}

    for _, construction in ipairs(Outdoors:GetChildren()) do
        AddConstructionTarget(construction)
    end

    return RefreshConstructionsDropdown()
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
    Content = "Cache + ChildAdded/ChildRemoved. Left Ctrl de thu nho/mo UI.",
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

MainTab:AddButton({
    Title = "Teleport To Items Selected",
    Description = "Teleport toi item dang duoc chon",
    Callback = function()
        TeleportTo(selectedItem, "Item")
    end,
})

MainTab:AddButton({
    Title = "Refresh Items",
    Description = "Rebuild cache o dung cap Middle_ShelfFull/Items",
    Callback = function()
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

MainTab:AddButton({
    Title = "Teleport To Construction Selected",
    Description = "Teleport toi construction dang duoc chon",
    Callback = function()
        TeleportTo(selectedConstruction, "Construction")
    end,
})

MainTab:AddButton({
    Title = "Refresh Construction",
    Description = "Rebuild cache construction trong Outdoors",
    Callback = function()
        local count = RebuildConstructionsCache()
        Notify("Construction", "Da cache " .. count .. " construction.")
    end,
})

-- Event o cap Floor/Outdoors, khong hook DescendantAdded tren Workspace.
Floor.ChildAdded:Connect(function(child)
    if child.Name == "Middle_ShelfFull" then
        RegisterShelf(child)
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

-- Khoi tao cache mot lan; cac thay doi sau do di qua event.
for _, shelf in ipairs(Floor:GetChildren()) do
    if shelf.Name == "Middle_ShelfFull" then
        RegisterShelf(shelf)
    end
end

for _, construction in ipairs(Outdoors:GetChildren()) do
    AddConstructionTarget(construction)
end

local itemCount = RefreshItemsDropdown()
local constructionCount = RefreshConstructionsDropdown()

Window:SelectTab(1)

-- Bo comment dong duoi neu muon UI tu thu nho ngay khi chay:
-- Window:Minimize()

Notify(
    "Teleport Hub",
    string.format(
        "Da cache %d Items va %d Construction.",
        itemCount,
        constructionCount
    )
)
