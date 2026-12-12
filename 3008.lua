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
    MinimizeKey = Enum.KeyCode.LeftControl, -- Left Ctrl: thu nho/mo UI
})

local MainTab = Window:AddTab({
    Title = "Main",
    Icon = "home",
})

-- Dung WaitForChild de map kip load truoc khi quet du lieu.
local GameObjects = Workspace:WaitForChild("GameObjects")
local Physical = GameObjects:WaitForChild("Physical")
local Map = Physical:WaitForChild("Map")
local Floor = Map:WaitForChild("Floor")
local Outdoors = Floor:WaitForChild("Outdoors")

local ItemsDropdown
local ConstructionDropdown

local itemTargets = {}
local constructionTargets = {}
local selectedItem
local selectedConstruction

local EMPTY_ITEMS = "(Khong tim thay Items)"
local EMPTY_CONSTRUCTION = "(Khong tim thay Construction)"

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

-- Tao ten khong trung nhau de Dropdown khong gop nhung item cung ten.
local function MakeUniqueLabel(baseLabel, usedLabels)
    local count = (usedLabels[baseLabel] or 0) + 1
    usedLabels[baseLabel] = count

    if count == 1 then
        return baseLabel
    end

    return string.format("%s #%d", baseLabel, count)
end

-- Cap nhat Values va giu lua chon cu neu target van con trong map.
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

local function RefreshItems()
    local oldTarget = selectedItem
    local labels = {}
    local usedLabels = {}
    local seenTargets = {}

    itemTargets = {}

    -- Quet tat ca Middle_ShelfFull, khong chi shelf dau tien.
    local shelfIndex = 0
    for _, shelf in ipairs(Floor:GetChildren()) do
        if shelf.Name == "Middle_ShelfFull" then
            shelfIndex += 1

            -- Ho tro nhieu Folder/Model ten Items trong cung mot shelf.
            local itemContainerIndex = 0
            for _, descendant in ipairs(shelf:GetDescendants()) do
                local isItemsContainer = descendant.Name == "Items"
                    and (descendant:IsA("Folder") or descendant:IsA("Model"))

                if isItemsContainer then
                    itemContainerIndex += 1

                    for _, item in ipairs(descendant:GetChildren()) do
                        local isNestedItemsContainer = item.Name == "Items"
                            and (item:IsA("Folder") or item:IsA("Model"))

                        if IsTeleportTarget(item)
                            and not isNestedItemsContainer
                            and not seenTargets[item]
                        then
                            seenTargets[item] = true

                            local baseLabel = string.format(
                                "%s | Shelf %d / Items %d",
                                item.Name,
                                shelfIndex,
                                itemContainerIndex
                            )
                            local label = MakeUniqueLabel(baseLabel, usedLabels)

                            itemTargets[label] = item
                            table.insert(labels, label)
                        end
                    end
                end
            end
        end
    end

    selectedItem = UpdateDropdown(
        ItemsDropdown,
        labels,
        itemTargets,
        oldTarget,
        EMPTY_ITEMS
    )

    return #labels
end

local function RefreshConstructions()
    local oldTarget = selectedConstruction
    local labels = {}
    local usedLabels = {}

    constructionTargets = {}

    -- Outdoors chua cac construction can hien thi trong Dropdown.
    for _, construction in ipairs(Outdoors:GetChildren()) do
        if IsTeleportTarget(construction) then
            local label = MakeUniqueLabel(construction.Name, usedLabels)
            constructionTargets[label] = construction
            table.insert(labels, label)
        end
    end

    selectedConstruction = UpdateDropdown(
        ConstructionDropdown,
        labels,
        constructionTargets,
        oldTarget,
        EMPTY_CONSTRUCTION
    )

    return #labels
end

-- Tra ve vi tri trung tam va nua chieu cao de dat nhan vat len tren target.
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

    -- Folder khong co GetBoundingBox nen tim BasePart dau tien ben trong.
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

    -- Cong them chieu cao target va 4 studs de khong spawn ben trong model.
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
    Content = "Chon target trong Dropdown roi bam nut teleport. Left Ctrl de thu nho/mo UI.",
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
    Description = "Quet lai tat ca Middle_ShelfFull/Items",
    Callback = function()
        local count = RefreshItems()
        Notify("Items", "Da tim thay " .. count .. " item.")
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
    Description = "Quet lai cac construction trong Outdoors",
    Callback = function()
        local count = RefreshConstructions()
        Notify("Construction", "Da tim thay " .. count .. " construction.")
    end,
})

local itemCount = RefreshItems()
local constructionCount = RefreshConstructions()

Window:SelectTab(1)

-- Bo comment dong duoi neu muon UI tu thu nho ngay khi chay:
-- Window:Minimize()

Notify(
    "Teleport Hub",
    string.format(
        "Da tai %d Items va %d Construction.",
        itemCount,
        constructionCount
    )
)
