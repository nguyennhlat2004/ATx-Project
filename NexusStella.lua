--[[
	Nexus Stella ⭐ - Fixed & Redz UI Edition
	UI: Redz Library V5 (patched) | Title: Nexus Stella ⭐ | By nhat0258
	Repo: https://github.com/nguyennhlat2004/ATx-Project
]]

local L_1_ = {}
L_1_[2] = table["concat"]

-- Cleanup previous session GUIs / tween part if re-executed
pcall(function()
	local env = (type(getgenv) == "function" and getgenv()) or _G
	if type(env.NexusStellaCleanup) == "function" then
		pcall(env.NexusStellaCleanup)
	end
	local guiParent = (type(gethui) == "function" and gethui()) or game:GetService("CoreGui")
	for _, name in ipairs({"NexusLogoGui", "ControlGUI"}) do
		local oldGui = guiParent:FindFirstChild(name) or game:GetService("CoreGui"):FindFirstChild(name)
		if oldGui then oldGui:Destroy() end
	end
	local oldPart = workspace:FindFirstChild("Rip_Indra")
	if oldPart then oldPart:Destroy() end
end)

do
	ply = game:GetService("Players")
	plr = ply["LocalPlayer"]
	replicated = game:GetService("ReplicatedStorage")
	TeleportService = game:GetService("TeleportService")
	TW = game:GetService("TweenService")
	Lighting = game:GetService("Lighting")
	vim1 = game:GetService("VirtualInputManager")
	vim2 = game:GetService("VirtualUser")
	RunSer = game:GetService("RunService")
	Stats = game:GetService("Stats")
	Enemies = workspace:WaitForChild("Enemies", 15)
	TeamSelf = plr["Team"]

	-- Refresh cached character refs on spawn / respawn (fixes stale Root after dying)
	L_1_["RefreshCharacter"] = function(char)
		char = char or plr["Character"]
		if not char then return end
		Root = char:FindFirstChild("HumanoidRootPart") or char:WaitForChild("HumanoidRootPart", 10)
		local energyObj = char:FindFirstChild("Energy") or char:WaitForChild("Energy", 5)
		Energy = energyObj and energyObj["Value"] or 0
		local data = plr:FindFirstChild("Data")
		local lvObj = data and data:FindFirstChild("Level")
		Lv = lvObj and lvObj["Value"] or 0
	end
	L_1_["RefreshCharacter"](plr["Character"] or plr["CharacterAdded"]:Wait())
	plr["CharacterAdded"]:Connect(function(char)
		task.wait(0.1)
		L_1_["RefreshCharacter"](char)
	end)
	if plr["Data"] and plr["Data"]:FindFirstChild("Level") then
		plr["Data"]["Level"]:GetPropertyChangedSignal("Value"):Connect(function()
			Lv = plr["Data"]["Level"]["Value"]
		end)
	end

	BringConnections = {}
	BossList = {}
	MaterialList = {}
	NPCList = {}
	shouldTween = false
	SelectedIsland = _G["SelectedIsland"] or nil -- optional Instance filter for chest farm (nil = all)
	BerryArray = _G["BerryArray"] or nil -- optional berry name allowlist (nil = all berries)
	_B = true
	_G["BringRange"] = tonumber(_G["BringRange"]) or 350
	_G["SpeedB"] = tonumber(_G["SpeedB"]) or 300
	_G["MobM"] = tonumber(_G["MobM"]) or 6
	_G["NearestRange"] = tonumber(_G["NearestRange"]) or 1500
	if _G["NearestNoBoss"] == nil then _G["NearestNoBoss"] = true end
	_G["ChooseWP"] = _G["ChooseWP"] or "Melee"
	SetSpeedBoat = tonumber(SetSpeedBoat) or 300
	(getgenv())["FarmFlySpeed"] = tonumber((getgenv())["FarmFlySpeed"]) or 320
	(getgenv())["ManualFlySpeed"] = tonumber((getgenv())["ManualFlySpeed"]) or 150
	L_1_["LockedMobs"] = setmetatable({}, { __mode = "k" })
	L_1_["AnimatorStripped"] = setmetatable({}, { __mode = "k" })
	SoulGuitar = false
	KenTest = true
	L_1_["DojoDebug"] = false -- was 'debug = false' which destroyed Lua's debug library!
	Brazier1 = false
	Brazier2 = false
	Brazier3 = false
	Sec = .1
	ClickState = 0
	Num_self = 25
	(getgenv())["JumpValue"] = 50
	(getgenv())["WalkSpeedValue"] = 30
end

if not game:IsLoaded() then
	game["Loaded"]:Wait()
end
do
	local pg = plr:WaitForChild("PlayerGui", 30)
	if pg then pg:WaitForChild("Main", 30) end
end
World1 = game["PlaceId"] == 2753915549 or game["PlaceId"] == 85211729168715
World2 = game["PlaceId"] == 4442272183 or game["PlaceId"] == 79091703265657
World3 = game["PlaceId"] == 7449423635 or game["PlaceId"] == 100117331123089
Marines = function()
	replicated["Remotes"]["CommF_"]:InvokeServer("SetTeam", "Marines")
end
Pirates = function()
	replicated["Remotes"]["CommF_"]:InvokeServer("SetTeam", "Pirates")
end
if World1 then
	BossList = {
		"The Gorilla King";
		"Bobby",
		"The Saw";
		"Yeti",
		"Mob Leader";
		"Vice Admiral",
		"Saber Expert",
		"Warden";
		"Chief Warden";
		"Swan",
		"Magma Admiral",
		"Fishman Lord";
		"Wysper",
		"Thunder God",
		"Cyborg";
		"Ice Admiral",
		"Greybeard"
	}
elseif World2 then
	BossList = {
		"Diamond",
		"Jeremy",
		"Orbitus";
		"Don Swan";
		"Smoke Admiral",
		"Awakened Ice Admiral",
		"Tide Keeper",
		"Darkbeard";
		"Cursed Captain";
		"Order"
	}
elseif World3 then
	BossList = {
		"Stone",
		"Hydra Leader",
		"Kilo Admiral";
		"Captain Elephant";
		"Beautiful Pirate";
		"Cake Queen";
		"Dough King";
		"Longma",
		"Soul Reaper";
		"rip_indra True Form";
		"Tyrant of the Skies"
	}
end
if World1 then
	MaterialList = {
		L_1_[2]({
			"Leather + Scrap Meta";
			"l"
		}),
		"Angel Wings",
		"Magma Ore",
		"Fish Tail"
	}
elseif World2 then
	MaterialList = {
		L_1_[2]({
			"Leather + Scrap Meta";
			"l"
		}),
		"Radioactive Material",
		"Ectoplasm",
		"Mystic Droplet",
		"Magma Ore",
		"Vampire Fang"
	}
elseif World3 then
	MaterialList = {
		"Scrap Metal",
		"Demonic Wisp";
		"Conjured Cocoa";
		"Dragon Scale",
		"Gunpowder",
		"Fish Tail",
		"Mini Tusk"
	}
end
L_1_[15] = {
	"Flame",
	"Ice",
	"Quake",
	"Light";
	"Dark",
	"String",
	"Rumble",
	"Magma",
	"Human: Buddha",
	"Sand",
	"Bird: Phoenix",
	"Dough"
}
L_1_[138] = {
	"Snow Lurker";
	"Arctic Warrior";
	"Hidden Key";
	"Awakened Ice Admiral"
}
L_1_[24] = {
	["Mob"] = "Mythological Pirate",
	["Mob2"] = "Cursed Skeleton",
	"Hell's Messenger";
	["Mob3"] = "Cursed Skeleton";
	"Heaven's Guardian"
}
L_1_[26] = {
	"Part",
	"SpawnLocation";
	"Terrain";
	"WedgePart",
	"MeshPart"
}
L_1_[81] = {
	"Swan Pirate";
	"Jeremy"
}
L_1_[126] = {
	"Forest Pirate";
	"Captain Elephant"
}
L_1_[110] = {
	"Fajita";
	"Jeremy",
	"Diamond"
}
L_1_[12] = {
	"Beast Hunter",
	"Lantern",
	"Guardian";
	"Grand Brigade",
	"Dinghy",
	"Sloop",
	"The Sentinel"
}
L_1_[122] = {
	"Cookie Crafter"
}
L_1_[95] = {
	"Reborn Skeleton"
}
L_1_[22] = {
	["Pirate Millionaire"] = CFrame["new"](-712.82727050781, 98.577049255371, 5711.9541015625);
	["Pistol Billionaire"] = CFrame["new"](-723.43316650391, 147.42906188965, 5931.9931640625);
	["Dragon Crew Warrior"] = CFrame["new"](7021.5043945312, 55.762702941895, -730.12908935547);
	["Dragon Crew Archer"] = CFrame["new"](6625, 378, 244);
	["Female Islander"] = CFrame["new"](4692.7939453125, 797.97668457031, 858.84802246094),
	["Venomous Assailant"] = CFrame["new"](4902, 670, 39),
	["Marine Commodore"] = CFrame["new"](2401, 123, -7589);
	["Marine Rear Admiral"] = CFrame["new"](3588, 229, -7085);
	["Fishman Raider"] = CFrame["new"](-10941, 332, -8760);
	["Fishman Captain"] = CFrame["new"](-11035, 332, -9087);
	["Forest Pirate"] = CFrame["new"](-13446, 413, -7760),
	["Mythological Pirate"] = CFrame["new"](-13510, 584, -6987);
	["Jungle Pirate"] = CFrame["new"](-11778, 426, -10592);
	["Musketeer Pirate"] = CFrame["new"](-13282, 496, -9565);
	["Reborn Skeleton"] = CFrame["new"](-8764, 142, 5963);
	["Living Zombie"] = CFrame["new"](-10227, 421, 6161);
	["Demonic Soul"] = CFrame["new"](-9579, 6, 6194),
	["Possessed Mummy"] = CFrame["new"](-9579, 6, 6194),
	["Peanut Scout"] = CFrame["new"](-1993, 187, -10103),
	["Peanut President"] = CFrame["new"](-2215, 159, -10474);
	["Ice Cream Chef"] = CFrame["new"](-877, 118, -11032),
	["Ice Cream Commander"] = CFrame["new"](-877, 118, -11032),
	["Cookie Crafter"] = CFrame["new"](-2021, 38, -12028);
	["Cake Guard"] = CFrame["new"](-2024, 38, -12026),
	["Baking Staff"] = CFrame["new"](-1932, 38, -12848),
	["Head Baker"] = CFrame["new"](-1932, 38, -12848);
	["Cocoa Warrior"] = CFrame["new"](95, 73, -12309);
	[L_1_[2]({
		"Chocolate Bar Battle";
		"r"
	})] = CFrame["new"](647, 42, -12401),
	["Sweet Thief"] = CFrame["new"](116, 36, -12478);
	["Candy Rebel"] = CFrame["new"](47, 61, -12889),
	["Ghost"] = CFrame["new"](5251, 5, 1111)
}
L_1_[64] = {
	["RFJobsRemoteFunction"] = replicated["Modules"]["Net"][L_1_[2]({
		"RF/JobsRemoteFunctio";
		"n"
	})];
	["RFCraft"] = ((replicated:WaitForChild("Modules")):WaitForChild("Net")):WaitForChild("RF/Craft")
}
-- ===================== NEXUS COMBAT CORE (v3.3) =====================
-- Unified root/HP readers (HRP -> PrimaryPart -> Engine; Humanoid or Health ValueBase),
-- true sea surface (WaterBase-Plane is a 112-stud slab: Position.Y + Size.Y/2),
-- safe hitbox grow/restore, pure-Lua ReplicatedStorage.Mouse silent-aim shadow,
-- and a non-blocking mastery-aware sea skill caster (client v4623 mechanics).

L_1_["Num"] = function(v, default)
	local n = tonumber(v)
	if n == nil or n ~= n or n == math["huge"] or n == -math["huge"] then return default end
	return n
end

L_1_["SEA_CREATURE_NAMES"] = {
	["Terrorshark"] = true, ["Shark"] = true, ["Piranha"] = true,
	["Sea Beast"] = true, ["SeaBeast"] = true, ["Leviathan"] = true,
}

L_1_["GetEnemyRoot"] = function(m)
	if not m then return nil end
	if m:IsA("BasePart") then return m end
	local r = m:FindFirstChild("HumanoidRootPart")
	if r and r:IsA("BasePart") then return r end
	local pp = nil
	pcall(function() pp = m["PrimaryPart"] end)
	if pp and pp:IsA("BasePart") then return pp end
	local eng = m:FindFirstChild("Engine")
	if eng and eng:IsA("BasePart") then return eng end
	return m:FindFirstChildWhichIsA("BasePart", true)
end

L_1_["GetEnemyHP"] = function(m)
	if not m or not m["Parent"] then return 0, 0 end
	local hum = m:FindFirstChildOfClass("Humanoid") or m:FindFirstChild("Humanoid")
	if hum then
		return tonumber(hum["Health"]) or 0, tonumber(hum["MaxHealth"]) or 100
	end
	local hpObj = m:FindFirstChild("Health")
	if hpObj and hpObj:IsA("ValueBase") then
		local v = tonumber(hpObj["Value"]) or 0
		local mxObj = m:FindFirstChild("MaxHealth")
		local mx = (mxObj and mxObj:IsA("ValueBase") and tonumber(mxObj["Value"])) or tonumber(m:GetAttribute("MaxHealth")) or math["max"](v, 1)
		return v, mx
	end
	local attrHp = tonumber(m:GetAttribute("Health"))
	if attrHp then return attrHp, tonumber(m:GetAttribute("MaxHealth")) or math["max"](attrHp, 1) end
	return 0, 0
end

L_1_["IsSeaCreature"] = function(m)
	if not m then return false end
	local nm = tostring(m["Name"])
	if L_1_["SEA_CREATURE_NAMES"][nm] then return true end
	if string["find"](string["lower"](nm), "terrorshark", 1, true) or string["find"](string["lower"](nm), "leviathan", 1, true) then return true end
	if m:GetAttribute("IsBoat") or m:FindFirstChild("VehicleSeat") then return true end
	return m["Parent"] == workspace:FindFirstChild("SeaBeasts")
end

L_1_["GetSeaSurfaceY"] = function()
	local map = workspace:FindFirstChild("Map")
	local p = map and map:FindFirstChild("WaterBase-Plane")
	if p and p:IsA("BasePart") then
		local ok, sz = pcall(function() return p["Size"] end)
		if ok and sz and sz["Y"] > 0 then return p["Position"]["Y"] + sz["Y"] / 2 end
		return p["Position"]["Y"] + 56
	end
	return 0.5
end

L_1_["AimTargetPos"] = nil
L_1_["AimTargetPart"] = nil
L_1_["AimTime"] = 0
L_1_["SeaUserFlags"] = L_1_["SeaUserFlags"] or {}
L_1_["_inToggleInit"] = false

L_1_["SetAimTarget"] = function(pos, part)
	if typeof(pos) == "CFrame" then pos = pos["Position"] end
	if typeof(pos) ~= "Vector3" then return end
	L_1_["AimTargetPos"] = pos
	L_1_["AimTargetPart"] = part
	L_1_["AimTime"] = os.clock()
	MousePos = pos
end

L_1_["AimCFrameAt"] = function(pos)
	local cam = workspace["CurrentCamera"]
	local o = (cam and cam["CFrame"]["Position"]) or (pos + Vector3["new"](0, 10, 1))
	local d = pos - o
	if d["Magnitude"] > 0.01 then
		return CFrame["lookAt"](pos, pos + d["Unit"])
	end
	return CFrame["new"](pos)
end

-- Local hitbox grow (60x60x60) so camera-raycast skills land on sharks / sea beasts / boats.
-- Restores exact original Size / CanCollide / Transparency on target switch, toggle-off, or close.
local grownHitbox = nil
L_1_["ShrinkHitbox"] = function()
	local g = grownHitbox
	grownHitbox = nil
	if g and g.part then
		pcall(function()
			if g.part["Parent"] then
				g.part["Size"] = g.size
				g.part["CanCollide"] = g.collide
				g.part["Transparency"] = g.transp
			end
		end)
	end
end

L_1_["GrowHitbox"] = function(part, minSize)
	if not part or not part:IsA("BasePart") then return end
	if grownHitbox and grownHitbox.part == part then return end
	L_1_["ShrinkHitbox"]()
	local want = minSize or 60
	local ok = pcall(function()
		local s = part["Size"]
		grownHitbox = { part = part, size = s, collide = part["CanCollide"], transp = part["Transparency"] }
		part["Size"] = Vector3["new"](math["max"](s["X"], want), math["max"](s["Y"], want), math["max"](s["Z"], want))
		part["CanCollide"] = false
		part["Transparency"] = 1
	end)
	if not ok then grownHitbox = nil end
end

-- Pure-Lua silent aim on require(ReplicatedStorage.Mouse):
-- Skills & fruit TAP M1 read Mouse.Hit.Position / Mouse.Target from this plain table (client v4623).
-- Shadowing its metatable intercepts ZERO game remotecalls (unlike a session-wide __namecall hook).
local aimModT, aimModMt, aimModOld, aimShadow = nil, nil, nil, nil
local function getMouseModuleTable()
	if aimModT then return aimModT end
	local ok, m = pcall(function()
		local ms = replicated:FindFirstChild("Mouse")
		return ms and require(ms)
	end)
	if ok and type(m) == "table" then aimModT = m end
	return aimModT
end

L_1_["RestoreMouseAim"] = function()
	if not aimModOld then return end
	pcall(function()
		aimModMt["__index"] = aimModOld.index
		aimModMt["__newindex"] = aimModOld.newindex
		rawset(aimModT, "Hit", aimShadow.Hit or CFrame["new"]())
		rawset(aimModT, "Target", aimShadow.Target)
	end)
	aimModOld, aimShadow = nil, nil
end

local function engageMouseAim()
	if aimModOld then return end
	if _G["SilentAimFarm"] == false then return end
	local m = getMouseModuleTable()
	if not m then return end
	local ok = pcall(function()
		local mt = getmetatable(m)
		if type(mt) ~= "table" then
			mt = {}
			setmetatable(m, mt)
		end
		aimModMt = mt
		aimShadow = { Hit = rawget(m, "Hit"), Target = rawget(m, "Target") }
		aimModOld = { index = rawget(mt, "__index"), newindex = rawget(mt, "__newindex") }
		local oldIdx = aimModOld.index
		mt["__newindex"] = function(t, k, v)
			if k == "Hit" or k == "Target" then
				aimShadow[k] = v
				return
			end
			rawset(t, k, v)
		end
		mt["__index"] = function(t, k)
			if k == "Hit" or k == "Target" then
				local pos = L_1_["AimTargetPos"]
				if pos and (os.clock() - L_1_["AimTime"] < 0.5) and getgenv()["OnFarm"] and _G["SilentAimFarm"] ~= false then
					if k == "Target" then
						local p = L_1_["AimTargetPart"]
						if p and p["Parent"] then return p end
						return aimShadow.Target
					end
					return L_1_["AimCFrameAt"](pos)
				end
				return aimShadow[k]
			end
			if type(oldIdx) == "function" then return oldIdx(t, k) end
			if type(oldIdx) == "table" then return oldIdx[k] end
			return nil
		end
		rawset(m, "Hit", nil)
		rawset(m, "Target", nil)
	end)
	if not ok then
		if aimModOld then L_1_["RestoreMouseAim"]() end
		aimModOld, aimShadow = nil, nil
	end
end

task["spawn"](function()
	while true do
		local active = (os.clock() - (L_1_["AimTime"] or 0) < 0.6) and getgenv()["OnFarm"] and _G["SilentAimFarm"] ~= false
		if active then
			pcall(engageMouseAim)
		elseif aimModOld then
			pcall(L_1_["RestoreMouseAim"])
		end
		task["wait"](0.15)
	end
end)

-- Mastery check from PlayerGui.Main.Skills[tool][key].Level (public hub standard)
L_1_["TRANSFORM_FRUITS"] = { "Dragon", "Kitsune", "Yeti", "Gas", "T%-Rex", "Buddha", "Venom", "Mammoth", "Leopard", "Phoenix" }
L_1_["IsTransformFruit"] = function(name)
	name = tostring(name or "")
	for _, pat in ipairs(L_1_["TRANSFORM_FRUITS"]) do
		if string["find"](name, pat) then return true end
	end
	return false
end

L_1_["SkillUnlocked"] = function(toolName, key)
	local ok, res = pcall(function()
		local pg = plr:FindFirstChild("PlayerGui")
		local main = pg and pg:FindFirstChild("Main")
		local skills = main and main:FindFirstChild("Skills")
		local tf = skills and skills:FindFirstChild(toolName)
		local kf = tf and tf:FindFirstChild(key)
		local lv = kf and kf:FindFirstChild("Level")
		if not lv then return true end
		local txt = (lv["ContentText"] ~= nil and lv["ContentText"] ~= "") and lv["ContentText"] or lv["Text"] or ""
		local req = tonumber(string["match"](tostring(txt), "(%d+)"))
		if not req or req <= 1 then return true end
		local bp = plr:FindFirstChildOfClass("Backpack")
		local tool = (plr["Character"] and plr["Character"]:FindFirstChild(toolName)) or (bp and bp:FindFirstChild(toolName))
		local lvlObj = tool and tool:FindFirstChild("Level")
		local cur = (lvlObj and lvlObj:IsA("ValueBase") and tonumber(lvlObj["Value"])) or (tool and tonumber(tool:GetAttribute("Level")))
		if not cur then return true end
		return cur >= req
	end)
	return (not ok) or res ~= false
end

-- Non-blocking sea skill caster: rotates weapon type every 2s (Redz RandomTool style),
-- fires unlocked Z/X/C (+V on non-transform fruit) at 0.14s cadence, aims via SetAimTarget.
do
	local order = { "Blox Fruit", "Melee", "Sword", "Gun" }
	local caster = { slot = 1, switchAt = 0, nextKeyAt = 0, keyIdx = 1, equippedTip = nil }
	local keysFor = {
		["Blox Fruit"] = { "Z", "X", "C", "V" },
		["Melee"] = { "Z", "X", "C" },
		["Sword"] = { "Z", "X" },
		["Gun"] = { "Z", "X" },
	}
	local function hasToolOfTip(tip)
		local bp = plr:FindFirstChildOfClass("Backpack")
		local char = plr["Character"]
		if char then
			for _, t in ipairs(char:GetChildren()) do
				if t:IsA("Tool") and t["ToolTip"] == tip then return true end
			end
		end
		if bp then
			for _, t in ipairs(bp:GetChildren()) do
				if t:IsA("Tool") and t["ToolTip"] == tip then return true end
			end
		end
		return false
	end
	L_1_["SeaSkillCaster"] = function(aimPos, allowCast)
		local now = os.clock()
		L_1_["SetAimTarget"](aimPos, L_1_["AimTargetPart"])
		if _G["AutoSeaSkills"] == false then return end
		if now >= caster.switchAt or not caster.equippedTip or not hasToolOfTip(caster.equippedTip) then
			for i = 1, #order do
				local idx = ((caster.slot - 1 + i) % #order) + 1
				if hasToolOfTip(order[idx]) then
					caster.slot = idx
					caster.equippedTip = order[idx]
					break
				end
			end
			caster.switchAt = now + 2.0
			caster.keyIdx = 1
			if caster.equippedTip and type(weaponSc) == "function" then
				pcall(weaponSc, caster.equippedTip)
			end
		end
		if not allowCast or now < caster.nextKeyAt or not caster.equippedTip then return end
		local char = plr["Character"]
		local tool = char and char:FindFirstChildOfClass("Tool")
		if not tool or tool["ToolTip"] ~= caster.equippedTip then return end
		local keys = keysFor[caster.equippedTip]
		local tries = 0
		while tries <= #keys do
			local k = keys[((caster.keyIdx - 1) % #keys) + 1]
			caster.keyIdx += 1
			tries += 1
			local isTransformV = (k == "V" and caster.equippedTip == "Blox Fruit" and L_1_["IsTransformFruit"](tool["Name"]))
			if (not isTransformV) and L_1_["SkillUnlocked"](tool["Name"], k) then
				local kc = Enum["KeyCode"][k]
				if kc then
					caster.nextKeyAt = now + 0.16
					pcall(function()
						vim1:SendKeyEvent(true, kc, false, game)
						vim1:SendKeyEvent(false, kc, false, game)
					end)
					return
				end
			end
		end
	end
end
-- =================== END NEXUS COMBAT CORE ===================

-- ===================== NEXUS ALL-FUNCTION HELPERS (v3.4) =====================
L_1_["TravelSea"] = function(cmd)
	if os.clock() - (L_1_["_lastTravelSea"] or 0) < 6 then return false end
	L_1_["_lastTravelSea"] = os.clock()
	L_1_["SafeCommF"](cmd)
	return true
end

L_1_["ClickNearPart"] = function(part, stopFlag)
	if not part or not part["Parent"] then return false end
	local hrp = plr["Character"] and plr["Character"]:FindFirstChild("HumanoidRootPart")
	if hrp and not L_1_["NearPos"](hrp["Position"], part["Position"], 15) then
		if not L_1_["GoNear"](part["CFrame"] * CFrame["new"](0, 3, 0), stopFlag, 20, 10) then return false end
	end
	local cd = part:FindFirstChildWhichIsA("ClickDetector", true)
	if cd and type(fireclickdetector) == "function" then pcall(fireclickdetector, cd) return true end
	local pp = part:FindFirstChildWhichIsA("ProximityPrompt", true)
	if pp and type(fireproximityprompt) == "function" then pcall(fireproximityprompt, pp) return true end
	return false
end
L_1_["NearPos"] = function(a, b, dist)
	if typeof(a) == "CFrame" then a = a["Position"] end
	if typeof(b) == "CFrame" then b = b["Position"] end
	if typeof(a) ~= "Vector3" or typeof(b) ~= "Vector3" then return false end
	return (a - b)["Magnitude"] <= (tonumber(dist) or 12)
end

L_1_["LiveTeam"] = function()
	local t = plr and plr["Team"]
	return t and t["Name"] or nil
end

L_1_["EnsureTeam"] = function(teamName)
	if not plr or plr["Team"] ~= nil then return true end
	local want = teamName or _G["DefaultTeam"] or "Pirates"
	local now = os.clock()
	if now - (L_1_["_lastSetTeam"] or 0) < 2 then return false end
	L_1_["_lastSetTeam"] = now
	pcall(function() replicated["Remotes"]["CommF_"]:InvokeServer("SetTeam", want) end)
	return false
end

L_1_["SafeCommF"] = function(...)
	local ok, res = pcall(function(...)
		return replicated["Remotes"]["CommF_"]:InvokeServer(...)
	end, ...)
	if ok then return res end
	return nil
end

L_1_["FRUIT_ALIASES"] = {
	["Rumble-Rumble"] = "Rumble-Rumble", ["Dough Fruit"] = "Dough-Dough", ["Kitsune Fruit"] = "Kitsune-Kitsune",
	["Dragon Fruit"] = "Dragon-Dragon", ["Leopard Fruit"] = "Leopard-Leopard", ["Buddha Fruit"] = "Buddha-Buddha",
	["Magma Fruit"] = "Magma-Magma", ["Light Fruit"] = "Light-Light", ["Dark Fruit"] = "Dark-Dark",
	["Ice Fruit"] = "Ice-Ice", ["Flame Fruit"] = "Flame-Flame", ["T-Rex Fruit"] = "T-Rex-T-Rex",
}

L_1_["FindTool"] = function(name)
	if not name or name == "" then return nil end
	local real = L_1_["FRUIT_ALIASES"][name] or name
	local bp = plr and plr:FindFirstChildOfClass("Backpack")
	local char = plr and plr["Character"]
	return (char and char:FindFirstChild(real)) or (bp and bp:FindFirstChild(real))
		or (char and char:FindFirstChild(name)) or (bp and bp:FindFirstChild(name))
end

L_1_["GetToolMastery"] = function(name)
	local t = L_1_["FindTool"](name)
	local lv = t and t:FindFirstChild("Level")
	if lv and lv:IsA("ValueBase") then return tonumber(lv["Value"]) or 0 end
	return 0
end

-- Cached inventory reader (1.5s TTL) so GetWP/GetIn/OwnsItem don't hammer getInventory 20x/sec
L_1_["GetInventoryCached"] = function(force)
	local now = os.clock()
	if not force and L_1_["_invCache"] and (now - (L_1_["_invCacheAt"] or 0) < 1.5) then
		return L_1_["_invCache"]
	end
	local ok, inv = pcall(function()
		return replicated["Remotes"]["CommF_"]:InvokeServer("getInventory")
	end)
	if ok and type(inv) == "table" then
		L_1_["_invCache"] = inv
		L_1_["_invCacheAt"] = now
		return inv
	end
	return L_1_["_invCache"] or {}
end

L_1_["OwnsItem"] = function(name)
	if not name or name == "" then return false end
	if L_1_["FindTool"](name) then return true end
	local real = L_1_["FRUIT_ALIASES"][name] or name
	for _, item in pairs(L_1_["GetInventoryCached"]()) do
		if type(item) == "table" and (item["Name"] == name or item["Name"] == real) then
			return true
		end
	end
	return false
end

L_1_["PressKey"] = function(key, holdTime)
	local kc = key
	if type(key) == "string" then kc = Enum["KeyCode"][key] end
	if not kc then return end
	local hold = tonumber(holdTime) or 0.06
	pcall(function() vim1:SendKeyEvent(true, kc, false, game) end)
	task["delay"](hold, function()
		pcall(function() vim1:SendKeyEvent(false, kc, false, game) end)
	end)
end

L_1_["QuestHasMob"] = function(title, monName)
	if type(title) ~= "string" or type(monName) ~= "string" or monName == "" then return false end
	local esc = string["gsub"](monName, "([^%w])", "%%%1")
	-- Whole-word match with optional plural 's': "Skeleton" does NOT match "Reformed Skeletons"!
	return string["find"](title, "%f[%w]" .. esc .. "s?%f[%W]") ~= nil
end

L_1_["RealFruitName"] = function(tool)
	if not tool then return nil end
	local orig = tool:GetAttribute("OriginalName")
	if type(orig) == "string" and orig ~= "" then return orig end
	local nm = tostring(tool["Name"])
	if string["find"](nm, "%-") then return nm end
	local base = string["gsub"](nm, " Fruit$", "")
	return base .. "-" .. base
end

-- Temporary weapon override while a quest/style auto-farm trains Mastery of a specific weapon.
-- Restores the user's chosen weapon the moment training finishes or the parent toggle turns off.
L_1_["_trainSessions"] = {}
L_1_["TrainWithWeapon"] = function(weaponName, farmFlag, parentFlagName)
	local prev = L_1_["_trainSessions"][farmFlag]
	if prev and prev.weapon == weaponName and _G[farmFlag] then return end
	if not prev then
		L_1_["_trainSessions"][farmFlag] = {
			weapon = weaponName,
			savedWeapon = (not L_1_["_trainingWeapon"]) and _G["SelectWeapon"] or L_1_["_savedUserWeapon"],
			parent = parentFlagName,
		}
	end
	L_1_["_savedUserWeapon"] = L_1_["_trainSessions"][farmFlag].savedWeapon
	L_1_["_trainingWeapon"] = weaponName
	_G["SelectWeapon"] = weaponName
	_G[farmFlag] = true
end


L_1_["HasPhysicalFruit"] = function(internalName)
	local base = tostring(internalName):match("^([^-]+)") or tostring(internalName)
	for _, holder in ipairs({ plr:FindFirstChildOfClass("Backpack"), plr["Character"] }) do
		if holder then
			for _, t in ipairs(holder:GetChildren()) do
				if t:IsA("Tool") then
					local orig = t:GetAttribute("OriginalName")
					if orig == internalName or t["Name"] == internalName or t["Name"] == (base .. " Fruit") then
						return t
					end
				end
			end
		end
	end
	return nil
end
L_1_["TalkTrevorThrottled"] = function()
	local now = os.clock()
	if now - (L_1_["_lastTrevorTalk"] or 0) < 4 then return end
	L_1_["_lastTrevorTalk"] = now
	L_1_["SafeCommF"]("TalkTrevor", "1")
	task["wait"](0.2)
	L_1_["SafeCommF"]("TalkTrevor", "2")
	task["wait"](0.2)
	L_1_["SafeCommF"]("TalkTrevor", "3")
end

L_1_["StopTraining"] = function(farmFlag, restoreAll)
	L_1_["_trainSessions"][farmFlag] = nil
	if restoreAll or next(L_1_["_trainSessions"]) == nil then
		if L_1_["_trainingWeapon"] then
			_G["SelectWeapon"] = L_1_["_savedUserWeapon"]
			L_1_["_trainingWeapon"] = nil
			L_1_["_savedUserWeapon"] = nil
		end
		_G[farmFlag] = false
	end
end

-- Watcher restores SelectWeapon when parent style toggle is switched OFF mid-training
task["spawn"](function()
	while task["wait"](0.3) do
		local anyLeft = false
		for farmFlag, sess in pairs(L_1_["_trainSessions"]) do
			if sess.parent and not _G[sess.parent] then
				L_1_["StopTraining"](farmFlag, true)
			else
				anyLeft = true
			end
		end
		if not anyLeft and L_1_["_trainingWeapon"] then
			_G["SelectWeapon"] = L_1_["_savedUserWeapon"]
			L_1_["_trainingWeapon"] = nil
			L_1_["_savedUserWeapon"] = nil
		end
	end
end)

-- Blocking-tolerant teleport + proximity arrival (replaces all `Root.Position == target` deadlocks)
L_1_["GoNear"] = function(cf, stopFlagName, maxTime, stopDist)
	if typeof(cf) ~= "CFrame" then return false end
	local char = plr["Character"]
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and L_1_["NearPos"](hrp["Position"], cf["Position"], stopDist or 10) then return true end
	local flagOn = function()
		if stopFlagName == nil then return true end
		return _G[stopFlagName] == true
	end
	return FlyToAndWait(cf, stopDist or 10, maxTime or 25, flagOn)
end
-- =================== END NEXUS ALL-FUNCTION HELPERS ===================

do
	local lastEquipAt, lastEquipName = 0, nil
	EquipWeapon = function(name)
		if not name or name == "" then return false end
		local real = (L_1_["FRUIT_ALIASES"] and L_1_["FRUIT_ALIASES"][name]) or name
		local char = plr["Character"]
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum["Health"] <= 0 then return false end
		local held = char:FindFirstChildOfClass("Tool")
		if held and (held["Name"] == name or held["Name"] == real) then return true end
		local bp = plr:FindFirstChildOfClass("Backpack")
		local tool = (bp and (bp:FindFirstChild(real) or bp:FindFirstChild(name))) or (char and (char:FindFirstChild(real) or char:FindFirstChild(name)))
		if not tool then return false end
		local now = os.clock()
		if lastEquipName == real and (now - lastEquipAt) < 0.15 then return false end
		lastEquipAt, lastEquipName = now, real
		local ok = pcall(function() hum:EquipTool(tool) end)
		return ok
	end

	local function toolMasteryOf(t)
		local lv = t:FindFirstChild("Level")
		return (lv and lv:IsA("ValueBase") and tonumber(lv["Value"])) or 0
	end

	weaponSc = function(tip)
		if not tip or tip == "" then return false end
		local char = plr["Character"]
		local held = char and char:FindFirstChildOfClass("Tool")
		local bp = plr:FindFirstChildOfClass("Backpack")
		-- User's explicit SelectWeapon (or active TrainWithWeapon override) wins BEFORE held-type shortcut,
		-- so switching between two swords of the same type mid-farm actually swaps weapons.
		if _G["SelectWeapon"] and (not held or held["Name"] ~= _G["SelectWeapon"]) then
			local sel = bp and bp:FindFirstChild(_G["SelectWeapon"])
			if sel and sel:IsA("Tool") and sel["ToolTip"] == tip then
				return EquipWeapon(sel["Name"])
			end
		end
		if held and held["ToolTip"] == tip then return true end
		if not bp then return false end
		-- Otherwise pick the SINGLE highest-mastery tool of this type and stop (never equip every sword in 1 tick)
		local best, bestLv = nil, -1
		for _, t in ipairs(bp:GetChildren()) do
			if t:IsA("Tool") and t["ToolTip"] == tip then
				local lv = toolMasteryOf(t)
				if lv > bestLv then best, bestLv = t, lv end
			end
		end
		if best then return EquipWeapon(best["Name"]) end
		return false
	end
end
L_1_[4] = {}
L_1_[4]["__index"] = L_1_[4]
L_1_[4]["Alive"] = function(L_10_arg0)
	local L_11_ = {}
	L_11_[2] = L_10_arg0
	if not L_11_[2] then
		return
	end
	L_11_[3] = L_11_[2]:FindFirstChild("Humanoid")
	return L_11_[3] and L_11_[3]["Health"] > 0
end
L_1_["GetPos"] = function(obj)
	if not obj then return nil end
	if typeof(obj) == "Vector3" then return obj end
	if typeof(obj) == "CFrame" then return obj["Position"] end
	if typeof(obj) == "Instance" then
		if obj:IsA("BasePart") then return obj["Position"] end
		if obj:IsA("Model") then
			local hrp = obj:FindFirstChild("HumanoidRootPart") or obj["PrimaryPart"]
			return hrp and hrp["Position"] or nil
		end
	end
	return nil
end
L_1_[4]["Pos"] = function(L_12_arg0, L_13_arg1)
	local L_14_ = {}
	L_14_[1], L_14_[2] = L_12_arg0, L_13_arg1
	local char = plr["Character"]
	local myHrp = char and char:FindFirstChild("HumanoidRootPart")
	local targetPos = L_1_["GetPos"](L_14_[1])
	if not myHrp or not targetPos then return false end
	return (myHrp["Position"] - targetPos)["Magnitude"] <= (tonumber(L_14_[2]) or 8)
end
L_1_[4]["Dist"] = function(L_15_arg0, L_16_arg1)
	local L_17_ = {}
	L_17_[1], L_17_[2] = L_15_arg0, L_16_arg1
	local char = plr["Character"]
	local myHrp = char and char:FindFirstChild("HumanoidRootPart")
	local targetPos = L_17_[1] and L_1_["GetPos"](L_17_[1])
	if not myHrp or not targetPos then return false end
	return (myHrp["Position"] - targetPos)["Magnitude"] <= (tonumber(L_17_[2]) or 50)
end
L_1_[4]["DistH"] = function(L_18_arg0, L_19_arg1)
	local L_20_ = {}
	L_20_[2], L_20_[3] = L_18_arg0, L_19_arg1
	local char = plr["Character"]
	local myHrp = char and char:FindFirstChild("HumanoidRootPart")
	local targetPos = L_20_[2] and L_1_["GetPos"](L_20_[2])
	if not myHrp or not targetPos then return false end
	return (myHrp["Position"] - targetPos)["Magnitude"] > (tonumber(L_20_[3]) or 50)
end
-- ===================== NEXUS KILL CORE (v3.3) =====================
-- Shared Kill / Kill2 / KillSea: PrimaryPart-safe root & HP, configurable hover Y + n,
-- downward-facing CFrame so camera-raycast & directional skills point at the mob,
-- silent-aim target registration, and no mob-magnet on sea creatures / bosses / raids.

L_1_["IsBossMob"] = function(m)
	if not m then return false end
	if not L_1_["_bossSet"] then
		local s = { Diablo = true, Deandre = true, Urban = true }
		for _, bn in ipairs(BossList or {}) do s[bn] = true end
		L_1_["_bossSet"] = s
	end
	return L_1_["_bossSet"][m["Name"]] == true
end

L_1_["FarmHoverCF"] = function(eRoot, zOffset)
	local ePos = eRoot["Position"]
	local h = L_1_["Num"](_G["FarmDistanceY"], 20)
	local pos
	if zOffset and zOffset ~= 0 then
		pos = (eRoot["CFrame"] * CFrame["new"](0, h, zOffset))["Position"]
	else
		pos = Vector3["new"](ePos["X"], ePos["Y"] + h, ePos["Z"])
	end
	if World3 then
		local seaY = L_1_["GetSeaSurfaceY"]()
		if math["abs"](ePos["Y"] - seaY) < 35 and pos["Y"] < seaY + 12 then
			pos = Vector3["new"](pos["X"], seaY + 12, pos["Z"])
		end
	end
	if _G["LookDownFarm"] ~= false then
		local flat = Vector3["new"](pos["X"] - ePos["X"], 0, pos["Z"] - ePos["Z"])["Magnitude"]
		if flat > 0.5 then
			return CFrame["lookAt"](pos, ePos)
		end
		return CFrame["new"](pos) * CFrame["Angles"](-math["pi"] / 2, 0, 0)
	end
	return CFrame["new"](pos) * CFrame["Angles"](0, math["rad"](180), 0)
end

local function NexusKillImpl(target, flag, zOffset)
	if L_1_["Move"] then L_1_["Move"].ArriveDist = 2.5 end
	if not target or not flag then return end
	local eRoot = L_1_["GetEnemyRoot"](target)
	if not eRoot then return end
	local hp = L_1_["GetEnemyHP"](target)
	if hp <= 0 then return end
	if not L_1_["LockedMobs"][target] then
		L_1_["LockedMobs"][target] = eRoot["CFrame"]
	end
	PosMon = (L_1_["LockedMobs"][target])["Position"]
	PosMonName = target["Name"]
	local isSea = L_1_["IsSeaCreature"](target)
	if not isSea and not L_1_["IsBossMob"](target) then
		BringEnemy()
	end
	EquipWeapon(_G["SelectWeapon"])
	local char = plr["Character"]
	local tool = char and char:FindFirstChildOfClass("Tool")
	L_1_["SetAimTarget"](eRoot["Position"], eRoot)
	L_1_["Move"].Status = "Attacking NPC: " .. tostring(target["Name"])
	_tp(L_1_["FarmHoverCF"](eRoot, zOffset), true)
	if not tool then
		L_1_["EnsureAnyWeapon"]()
		return
	end
	if RandomCFrame then
		wait(.1)
		_tp(eRoot["CFrame"] * CFrame["new"](0, 30, 25), true)
		wait(.1)
		_tp(eRoot["CFrame"] * CFrame["new"](25, 30, 0), true)
		wait(.1)
		_tp(eRoot["CFrame"] * CFrame["new"](-25, 30, 0), true)
		wait(.1)
		_tp(eRoot["CFrame"] * CFrame["new"](0, 30, 25), true)
		wait(.1)
		_tp(eRoot["CFrame"] * CFrame["new"](-25, 30, 0), true)
	end
end

L_1_[4]["Kill"] = function(target, flag)
	NexusKillImpl(target, flag, 0)
end

L_1_[4]["Kill2"] = function(target, flag)
	NexusKillImpl(target, flag, 8)
end

L_1_[4]["KillSea"] = function(target, flag)
	if L_1_["Move"] then L_1_["Move"].ArriveDist = 3 end
	if not target or not flag then return end
	local eRoot = L_1_["GetEnemyRoot"](target)
	if not eRoot or L_1_["GetEnemyHP"](target) <= 0 then return end
	PosMonName = target["Name"]
	L_1_["SetAimTarget"](eRoot["Position"], eRoot)
	L_1_["GrowHitbox"](eRoot, 60)
	local seaY = L_1_["GetSeaSurfaceY"]()
	local ePos = eRoot["Position"]
	local h = L_1_["Num"](_G["SeaFarmHeight"], nil) or L_1_["Num"](_G["FarmDistanceY"], 30)
	local goal = Vector3["new"](ePos["X"], math["max"](seaY + 10, ePos["Y"] + h), ePos["Z"])
	EquipWeapon(_G["SelectWeapon"])
	if not (plr["Character"] and plr["Character"]:FindFirstChildOfClass("Tool")) then L_1_["EnsureAnyWeapon"]() end
	L_1_["Move"].Status = "Attacking Sea NPC: " .. tostring(target["Name"])
	_tp(CFrame["lookAt"](goal, ePos), true)
end
-- =================== END NEXUS KILL CORE ===================

-- ===================== NEXUS MASTERY CORE (v3.4) =====================
L_1_["Sword"] = function(target, flag)
	if L_1_["Move"] then L_1_["Move"].ArriveDist = 2.5 end
	if not target or not flag then return end
	local eRoot = L_1_["GetEnemyRoot"](target)
	if not eRoot or L_1_["GetEnemyHP"](target) <= 0 then return end
	if not L_1_["LockedMobs"][target] then L_1_["LockedMobs"][target] = eRoot["CFrame"] end
	PosMon = (L_1_["LockedMobs"][target])["Position"]
	PosMonName = target["Name"]
	if not L_1_["IsSeaCreature"](target) and not L_1_["IsBossMob"](target) then BringEnemy() end
	weaponSc("Sword")
	L_1_["SetAimTarget"](eRoot["Position"], eRoot)
	_tp(L_1_["FarmHoverCF"](eRoot, 0), true)
end

local masSkillState = { nextAt = 0, idx = 1 }
local function castMasterySkill(tip, keys, eRoot)
	local now = os.clock()
	if now < masSkillState.nextAt then return end
	masSkillState.nextAt = now + 0.22
	local k = keys[((masSkillState.idx - 1) % #keys) + 1]
	masSkillState.idx += 1
	Useskills(tip, k)
end

L_1_[4]["Sword"] = L_1_["Sword"]

L_1_[4]["Mas"] = function(target, flag)
	if L_1_["Move"] then L_1_["Move"].ArriveDist = 2.5 end
	if not target or not flag then return end
	local eRoot = L_1_["GetEnemyRoot"](target)
	local hum = target:FindFirstChild("Humanoid")
	if not eRoot or not hum or hum["Health"] <= 0 then return end
	if not L_1_["LockedMobs"][target] then L_1_["LockedMobs"][target] = eRoot["CFrame"] end
	PosMon = (L_1_["LockedMobs"][target])["Position"]
	PosMonName = target["Name"]
	if not L_1_["IsSeaCreature"](target) and not L_1_["IsBossMob"](target) then BringEnemy() end
	L_1_["SetAimTarget"](eRoot["Position"], eRoot)
	local pct = L_1_["Num"](_G["MasteryHealthPct"], 70)
	HealthM = (hum["MaxHealth"] * pct) / 100
	if hum["Health"] <= HealthM then
		weaponSc("Blox Fruit")
		_tp(L_1_["FarmHoverCF"](eRoot, 0), true)
		castMasterySkill("Blox Fruit", { "Z", "X", "C", "V" }, eRoot)
	else
		weaponSc("Melee")
		_tp(L_1_["FarmHoverCF"](eRoot, 0), true)
	end
end

L_1_["FireGunM1"] = function(target)
	local char = plr["Character"]
	local tool = char and char:FindFirstChildOfClass("Tool")
	if not tool or tool["ToolTip"] ~= "Gun" then return end
	local eRoot = L_1_["GetEnemyRoot"](target)
	if not eRoot then return end
	local aimPos = eRoot["Position"]
	L_1_["SetAimTarget"](aimPos, eRoot)
	MousePos = aimPos
	if tool["Name"] == "Skull Guitar" then
		SoulGuitar = true
		local re = tool:FindFirstChild("RemoteEvent")
		if re then pcall(function() re:FireServer("TAP", aimPos) end) end
	else
		SoulGuitar = false
	end
	-- Game's own Activated/TAP path (carries validator & silent-aim): never click pixel (0,0) UI or bare ShootGunEvent
	pcall(function() tool:Activate() end)
	task["delay"](0.06, function()
		if tool and tool["Parent"] then pcall(function() tool:Deactivate() end) end
	end)
end

L_1_[4]["Masgun"] = function(target, flag)
	if L_1_["Move"] then L_1_["Move"].ArriveDist = 2.5 end
	if not target or not flag then return end
	local eRoot = L_1_["GetEnemyRoot"](target)
	local hum = target:FindFirstChild("Humanoid")
	if not eRoot or not hum or hum["Health"] <= 0 then return end
	if not L_1_["LockedMobs"][target] then L_1_["LockedMobs"][target] = eRoot["CFrame"] end
	PosMon = (L_1_["LockedMobs"][target])["Position"]
	PosMonName = target["Name"]
	if not L_1_["IsSeaCreature"](target) and not L_1_["IsBossMob"](target) then BringEnemy() end
	L_1_["SetAimTarget"](eRoot["Position"], eRoot)
	local pct = L_1_["Num"](_G["MasteryHealthPct"], 70)
	HealthM = (hum["MaxHealth"] * pct) / 100
	if hum["Health"] <= HealthM then
		weaponSc("Gun")
		_tp(L_1_["FarmHoverCF"](eRoot, 8), true)
		castMasterySkill("Gun", { "Z", "X" }, eRoot)
		L_1_["FireGunM1"](target)
	else
		weaponSc("Melee")
		_tp(L_1_["FarmHoverCF"](eRoot, 0), true)
	end
end
-- =================== END NEXUS MASTERY CORE ===================

statsSetings = function(L_42_arg0, L_43_arg1)
	local L_44_ = {}
	L_44_[3], L_44_[2] = L_42_arg0, L_43_arg1
	if L_44_[3] == "Melee" then
		if plr["Data"]["Points"]["Value"] ~= 0 then
			replicated["Remotes"]["CommF_"]:InvokeServer("AddPoint", "Melee", L_44_[2])
		end
	elseif L_44_[3] == "Defense" then
		if plr["Data"]["Points"]["Value"] ~= 0 then
			replicated["Remotes"]["CommF_"]:InvokeServer("AddPoint", "Defense", L_44_[2])
		end
	elseif L_44_[3] == "Sword" then
		if plr["Data"]["Points"]["Value"] ~= 0 then
			replicated["Remotes"]["CommF_"]:InvokeServer("AddPoint", "Sword", L_44_[2])
		end
	elseif L_44_[3] == "Gun" then
		if plr["Data"]["Points"]["Value"] ~= 0 then
			replicated["Remotes"]["CommF_"]:InvokeServer("AddPoint", "Gun", L_44_[2])
		end
	elseif L_44_[3] == "Devil" then
		if plr["Data"]["Points"]["Value"] ~= 0 then
			replicated["Remotes"]["CommF_"]:InvokeServer("AddPoint", "Demon Fruit", L_44_[2])
		end
	end
end
BringEnemy = function()
	if not _B or (type(IsRaidActive) == "function" and IsRaidActive()) then
		table["clear"](L_1_["MagnetTargets"])
		return
	end
	local char = plr["Character"]
	local myHrp = char and char:FindFirstChild("HumanoidRootPart")
	if not myHrp then return end

	local range = tonumber(_G["BringRange"]) or 350
	local maxMobs = tonumber(_G["MobM"]) or 6
	local targetNames = {}
	if type(PosMonName) == "string" and PosMonName ~= "" then
		targetNames[PosMonName] = true
	else
		if type(Mon) == "string" and Mon ~= "" then targetNames[Mon] = true end
		if type(MMon) == "table" then
			for _, nm in ipairs(MMon) do targetNames[nm] = true end
		elseif type(MMon) == "string" then
			targetNames[MMon] = true
		end
	end
	if next(targetNames) == nil then return end

	local bossSet = {}
	for _, b in ipairs(BossList or {}) do bossSet[b] = true end

	local anchor = PosMon or myHrp["Position"]
	local gatherCF = CFrame["new"](anchor)
	local sum, cnt = Vector3["zero"], 0
	local candidates = {}
	local enemies = workspace:FindFirstChild("Enemies")
	if not enemies then return end
	for _, mob in ipairs(enemies:GetChildren()) do
		local mName = mob["Name"]
		if targetNames[mName] and not bossSet[mName] and not (L_1_["IsSeaCreature"] and L_1_["IsSeaCreature"](mob)) then
			local eroot = mob:FindFirstChild("HumanoidRootPart")
			local ehum = mob:FindFirstChild("Humanoid")
			if eroot and ehum and ehum["Health"] > 0 then
				local distPlayer = (eroot["Position"] - myHrp["Position"])["Magnitude"]
				local distAnchor = (eroot["Position"] - anchor)["Magnitude"]
				if distPlayer <= range or distAnchor <= range then
					table["insert"](candidates, { mob = mob, d = distAnchor })
					sum += eroot["Position"]
					cnt += 1
				end
			end
		end
	end
	if cnt == 0 then return end
	local avg = sum / cnt
	if (avg - anchor)["Magnitude"] <= 80 then
		gatherCF = CFrame["new"](avg)
	end
	table["sort"](candidates, function(a, b) return a.d < b.d end)
	local mv = L_1_["Move"]
	if mv and os.clock() - mv.LastSimRadius > 2 then
		mv.LastSimRadius = os.clock()
		pcall(function()
			if sethiddenproperty then sethiddenproperty(plr, "SimulationRadius", math["huge"]) end
		end)
	end
	local taken = 0
	for _, item in ipairs(candidates) do
		if taken >= maxMobs then break end
		taken += 1
		L_1_["MagnetTargets"][item.mob] = gatherCF
	end
end
do
	local skillLastFire = {}
	Useskills = function(tip, key)
		if not key then return end
		if tip and tip ~= "nil" then
			local char = plr["Character"]
			local held = char and char:FindFirstChildOfClass("Tool")
			if not held or held["ToolTip"] ~= tip then
				weaponSc(tip)
			end
		end
		local k = tostring(key)
		local kc = Enum["KeyCode"][k]
		if not kc then return end
		local now = os.clock()
		local id = tostring(tip) .. ":" .. k
		if now - (skillLastFire[id] or 0) < 0.14 then return end
		skillLastFire[id] = now
		L_1_["PressKey"](kc, (k == "Z" or k == "X") and 0.08 or 0.05)
	end
end
L_1_[96] = getrawmetatable(game)
local _envNc = (type(getgenv) == "function" and getgenv()) or _G
-- Unwrap any previous NexusStella hook on re-execute so hooks never chain onto dead L_1_ tables
L_1_[123] = _envNc._NexusOrigNamecall or (L_1_[96] and L_1_[96]["__namecall"])
if L_1_[96] and type(L_1_[123]) == "function" then
	_envNc._NexusOrigNamecall = L_1_[123]
	setreadonly(L_1_[96], false)
	local function nexusNamecall(...)
		local method = getnamecallmethod()
		if method == "FireServer" then
			local args = { ... }
			local rname = tostring(args[1])
			if rname == "RemoteEvent" or rname == "LegacyRemoteEvent" then
				-- PvP explicit aim overrides keep legacy MousePos behavior
				if _G["AimMethod"] and (ABmethod == "Aim Player" or ABmethod == "Nearest Aim") then
					if typeof(args[2]) == "Vector3" or typeof(args[2]) == "CFrame" then
						args[2] = MousePos
						return L_1_[123](unpack(args))
					end
				end
				local aimPos = L_1_["AimTargetPos"]
				if aimPos and (os.clock() - (L_1_["AimTime"] or 0) < 0.6) and getgenv()["OnFarm"] and _G["SilentAimFarm"] ~= false then
					local changed = false
					if typeof(args[2]) == "Vector3" then
						args[2] = aimPos
						changed = true
					elseif typeof(args[2]) == "CFrame" then
						-- New-style moves send CFrame.lookAt, NOT Vector3: preserve the payload type!
						args[2] = L_1_["AimCFrameAt"](aimPos)
						changed = true
					elseif args[2] == "TAP" and typeof(args[3]) == "Vector3" then
						-- Gun TAP click: keep "TAP" tag intact, rewrite only the Vector3 arg3
						args[3] = aimPos
						changed = true
					end
					if changed then return L_1_[123](unpack(args)) end
				elseif MousePos ~= nil and (_G["FarmMastery_G"] and not SoulGuitar or _G["FarmMastery_Dev"] or _G["FarmBlazeEM"] or _G["Prehis_Skills"] or _G["SeaBeast1"] or _G["FishBoat"] or _G["PGB"] or _G["Leviathan1"] or _G["Complete_Trials"]) then
					if typeof(args[2]) == "Vector3" then
						args[2] = MousePos
						return L_1_[123](unpack(args))
					end
				end
			end
		end
		return L_1_[123](...)
	end
	L_1_["_namecallHook"] = newcclosure(nexusNamecall)
	L_1_[96]["__namecall"] = L_1_["_namecallHook"]
end

GetConnectionEnemies = function(nameOrList)
	local char = plr["Character"]
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local best, bestD = nil, math["huge"]
	local function scan(folder)
		if not folder then return end
		for _, m in ipairs(folder:GetChildren()) do
			if m:IsA("Model") then
				local match = (type(nameOrList) == "table" and table["find"](nameOrList, m["Name"]) ~= nil) or (m["Name"] == nameOrList)
				if match and L_1_["GetEnemyHP"](m) > 0 then
					local r = L_1_["GetEnemyRoot"](m)
					if r then
						local d = hrp and (r["Position"] - hrp["Position"])["Magnitude"] or 0
						if d < bestD then best, bestD = m, d end
					end
				end
			end
		end
	end
	scan(replicated)
	scan(workspace:FindFirstChild("Enemies"))
	return best
end
LowCpu = function()
	local L_70_ = {}
	L_70_[4] = true
	L_70_[2] = game
	L_70_[3] = L_70_[2]["Workspace"]
	L_70_[6] = L_70_[2]["Lighting"]
	L_70_[5] = L_70_[3]["Terrain"]
	L_70_[5]["WaterWaveSize"] = 0
	L_70_[5]["WaterWaveSpeed"] = 0
	L_70_[5]["WaterReflectance"] = 0
	L_70_[5]["WaterTransparency"] = 0
	L_70_[6]["GlobalShadows"] = false
	L_70_[6]["FogEnd"] = 9000000000
	L_70_[6]["Brightness"] = 0;
	(settings())["Rendering"]["QualityLevel"] = "Level01"
	for L_71_forvar0, L_72_forvar1 in pairs(L_70_[2]:GetDescendants()) do
		local L_73_ = {}
		L_73_[3], L_73_[2] = L_71_forvar0, L_72_forvar1
		if L_73_[2]:IsA("Part") or L_73_[2]:IsA("Union") or L_73_[2]:IsA("CornerWedgePart") or L_73_[2]:IsA("TrussPart") then
			L_73_[2]["Material"] = "Plastic"
			L_73_[2]["Reflectance"] = 0
		elseif L_73_[2]:IsA("Decal") or L_73_[2]:IsA("Texture") and L_70_[4] then
			L_73_[2]["Transparency"] = 1
		elseif L_73_[2]:IsA("ParticleEmitter") or L_73_[2]:IsA("Trail") then
			L_73_[2]["Lifetime"] = NumberRange["new"](0)
		elseif L_73_[2]:IsA("Explosion") then
			L_73_[2]["BlastPressure"] = 1
			L_73_[2]["BlastRadius"] = 1
		elseif L_73_[2]:IsA("Fire") or L_73_[2]:IsA("SpotLight") or L_73_[2]:IsA("Smoke") or L_73_[2]:IsA("Sparkles") then
			L_73_[2]["Enabled"] = false
		elseif L_73_[2]:IsA("MeshPart") then
			L_73_[2]["Material"] = "Plastic"
			L_73_[2]["Reflectance"] = 0
			L_73_[2]["TextureID"] = 1.0385902758729e+16
		end
	end
	for L_74_forvar0, L_75_forvar1 in pairs(L_70_[6]:GetChildren()) do
		local L_76_ = {}
		L_76_[2], L_76_[1] = L_74_forvar0, L_75_forvar1
		if L_76_[1]:IsA("BlurEffect") or L_76_[1]:IsA("SunRaysEffect") or L_76_[1]:IsA(L_1_[2]({
			"ColorCorrectionEffec",
			"t"
		})) or L_76_[1]:IsA("BloomEffect") or L_76_[1]:IsA("DepthOfFieldEffect") then
			L_76_[1]["Enabled"] = false
		end
	end
end
CheckF = function()
	if GetBP("Dragon-Dragon") or GetBP("Gas-Gas") or GetBP("Yeti-Yeti") or GetBP("Kitsune-Kitsune") or GetBP("T-Rex-T-Rex") then
		return true
	end
end
CheckBoat = function()
	local b = L_1_["Move"] and L_1_["Move"]:FindMyBoat()
	return b or false
end
CheckEnemiesBoat = function()
	for _, m in pairs(workspace["Enemies"]:GetChildren()) do
		local h = m:FindFirstChild("Health")
		if m["Name"] == "FishBoat" and h and (tonumber(h["Value"]) or 0) > 0 then return true end
	end
	return false
end
CheckPirateGrandBrigade = function()
	for _, m in pairs(workspace["Enemies"]:GetChildren()) do
		local h = m:FindFirstChild("Health")
		if (m["Name"] == "PirateGrandBrigade" or m["Name"] == "PirateBrigade") and h and (tonumber(h["Value"]) or 0) > 0 then return true end
	end
	return false
end
CheckShark = function()
	for L_86_forvar0, L_87_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
		local L_88_ = {}
		L_88_[1], L_88_[3] = L_86_forvar0, L_87_forvar1
		if L_88_[3]["Name"] == "Shark" and L_1_[4]["Alive"](L_88_[3]) then
			return true
		end
	end
	return false
end
CheckTerrorShark = function()
	for L_89_forvar0, L_90_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
		local L_91_ = {}
		L_91_[3], L_91_[1] = L_89_forvar0, L_90_forvar1
		if L_91_[1]["Name"] == "Terrorshark" and L_1_[4]["Alive"](L_91_[1]) then
			return true
		end
	end
	return false
end
CheckPiranha = function()
	for L_92_forvar0, L_93_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
		local L_94_ = {}
		L_94_[3], L_94_[1] = L_92_forvar0, L_93_forvar1
		if L_94_[1]["Name"] == "Piranha" and L_1_[4]["Alive"](L_94_[1]) then
			return true
		end
	end
	return false
end
CheckFishCrew = function()
	for L_95_forvar0, L_96_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
		local L_97_ = {}
		L_97_[3], L_97_[2] = L_95_forvar0, L_96_forvar1
		if (L_97_[2]["Name"] == "Fish Crew Member" or L_97_[2]["Name"] == "Haunted Crew Member") and L_1_[4]["Alive"](L_97_[2]) then
			return true
		end
	end
	return false
end
CheckHauntedCrew = function()
	for L_98_forvar0, L_99_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
		local L_100_ = {}
		L_100_[3], L_100_[2] = L_98_forvar0, L_99_forvar1
		if L_100_[2]["Name"] == "Haunted Crew Member" and L_1_[4]["Alive"](L_100_[2]) then
			return true
		end
	end
	return false
end
CheckSeaBeast = function()
	local sbs = workspace:FindFirstChild("SeaBeasts")
	if not sbs then return false end
	for _, m in ipairs(sbs:GetChildren()) do
		if not string["find"](string["lower"](m["Name"]), "leviathan", 1, true) and L_1_["GetEnemyHP"](m) > 0 then return true end
	end
	return false
end
CheckLeviathan = function()
	local sbs = workspace:FindFirstChild("SeaBeasts")
	if not sbs then return false end
	for _, m in ipairs(sbs:GetChildren()) do
		if (string["find"](string["lower"](m["Name"]), "leviathan", 1, true) or m:FindFirstChild("Leviathan Segment")) and L_1_["GetEnemyHP"](m) > 0 then return true end
	end
	return false
end
UpdStFruit = function()
	local bp = plr:FindFirstChildOfClass("Backpack")
	local char = plr["Character"]
	local okCap, fruitsData = pcall(function()
		return replicated["Remotes"]["CommF_"]:InvokeServer("getInventoryFruits")
	end)
	local storedCount = {}
	if okCap and type(fruitsData) == "table" then
		for _, f in pairs(fruitsData) do
			if type(f) == "table" and f["Name"] then
				storedCount[f["Name"]] = tonumber(f["Count"]) or 1
			end
		end
	end
	local cap = 1 + (tonumber(L_1_["SafeCommF"]("GetUnlockables") and 0) or 0)
	for _, container in ipairs({ bp, char }) do
		if container then
			for _, tool in ipairs(container:GetChildren()) do
				if tool:IsA("Tool") and tool:FindFirstChild("EatRemote", true) then
					local realName = L_1_["RealFruitName"](tool)
					local cnt = storedCount[realName] or 0
					if realName and cnt < 1 then
						local res = L_1_["SafeCommF"]("StoreFruit", realName, tool)
						if res ~= nil then storedCount[realName] = cnt + 1 end
					end
				end
			end
		end
	end
end

collectFruits = function(state)
	if not state then return end
	local char = plr["Character"]
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	for _, obj in ipairs(workspace:GetChildren()) do
		pcall(function()
			if obj:IsA("Tool") or obj:IsA("Model") then
				local handle = obj:FindFirstChild("Handle")
				if handle and handle:IsA("BasePart") and (obj:FindFirstChild("EatRemote", true) or string["find"](obj["Name"], "Fruit")) then
					handle["CFrame"] = hrp["CFrame"]
				end
			end
		end)
	end
end

Getmoon = function()
	local sky = Lighting:FindFirstChild("Sky") or Lighting:FindFirstChild("FantasySky")
	if sky and sky["MoonTextureId"] and sky["MoonTextureId"] ~= "" then
		return sky["MoonTextureId"]
	end
	local phase = Lighting:GetAttribute("MoonPhase")
	local phaseTex = {
		[5] = "http://www.roblox.com/asset/?id=9709149431",
		[8] = "http://www.roblox.com/asset/?id=9709149052",
	}
	return phaseTex[tonumber(phase)] or "http://www.roblox.com/asset/?id=9709149431"
end

DropFruits = function()
	local bp = plr:FindFirstChildOfClass("Backpack")
	for _, tool in ipairs((bp and bp:GetChildren()) or {}) do
		if not _G["DropFruit"] then break end
		if tool:IsA("Tool") and tool:FindFirstChild("EatRemote") then
			pcall(function()
				EquipWeapon(tool["Name"])
				task["wait"](0.15)
				local held = plr["Character"] and plr["Character"]:FindFirstChild(tool["Name"])
				local eat = held and held:FindFirstChild("EatRemote")
				if eat then
					local dlg = plr["PlayerGui"]["Main"]:FindFirstChild("Dialogue")
					if dlg then dlg["Visible"] = false end
					eat:InvokeServer("Drop")
				end
			end)
		end
	end
end

GetBP = function(name)
	return L_1_["FindTool"](name)
end

GetIn = function(name)
	return L_1_["OwnsItem"](name)
end
GetM = function(itemName)
	if not itemName then return 0 end
	local ok, inv = pcall(function()
		return replicated["Remotes"]["CommF_"]:InvokeServer("getInventory")
	end)
	if not ok or type(inv) ~= "table" then return 0 end
	local want = tostring(itemName)
	local alias = (want == "Bone") and "Bones" or ((want == "Bones") and "Bone" or nil)
	local fallback = nil
	for _, item in pairs(inv) do
		if type(item) == "table" then
			local nm = item["Name"]
			if nm == want or (alias ~= nil and nm == alias) then
				local cnt = tonumber(item["Count"]) or 0
				if item["Type"] == "Material" then return cnt end
				if fallback == nil then fallback = cnt end
			end
		end
	end
	return fallback or 0
end

GetBoneCount = function()
	local okInv, inv = pcall(function()
		return replicated["Remotes"]["CommF_"]:InvokeServer("getInventory")
	end)
	if okInv and type(inv) == "table" then
		for _, item in pairs(inv) do
			if type(item) == "table" and (item["Name"] == "Bones" or item["Name"] == "Bone") and item["Count"] ~= nil then
				local cnt = tonumber(item["Count"]) or 0
				L_1_["_lastBoneCount"] = cnt
				return cnt
			end
		end
		L_1_["_lastBoneCount"] = 0
		return 0
	end
	-- getInventory temporarily failed: never confuse Death King ("Bones","Check") roll count (1/0) with Bones.
	local okChk, res = pcall(function()
		return replicated["Remotes"]["CommF_"]:InvokeServer("Bones", "Check")
	end)
	if okChk and type(res) == "string" and string.find(string.lower(res), "bone", 1, true) then
		local digits = string.match(res, "(%d+)")
		if digits then return tonumber(digits) or (L_1_["_lastBoneCount"] or 0) end
	end
	return L_1_["_lastBoneCount"] or 0
end

FindRaidTimer = function()
	local pg = plr:FindFirstChild("PlayerGui")
	local main = pg and pg:FindFirstChild("Main")
	if not main then return nil end
	local top = main:FindFirstChild("TopHUDList")
	return (top and top:FindFirstChild("RaidTimer"))
		or main:FindFirstChild("RaidTimer")
		or main:FindFirstChild("Timer")
end

GetRaidIslands = function()
	local wo = workspace:FindFirstChild("_WorldOrigin")
	local loc = wo and wo:FindFirstChild("Locations")
	local out = {}
	if loc then
		for i = 1, 5 do
			local inst = loc:FindFirstChild("Island " .. i)
			if inst then
				local pos = (typeof(inst) == "Vector3" and inst) or (inst:IsA("BasePart") and inst["Position"]) or (inst:IsA("Model") and inst:GetPivot()["Position"]) or (typeof(inst["CFrame"]) == "CFrame" and inst["CFrame"]["Position"]) or nil
				table.insert(out, { idx = i, name = "Island " .. i, inst = inst, pos = pos })
			end
		end
	end
	return out
end

IsRaidActive = function()
	local ok, res = pcall(function()
		-- 1. Game-owned attribute set by Blox Fruits raid controller (Redz RaidManager)
		if plr:GetAttribute("IslandRaiding") == true then return true end
		-- 2. Check ALL known raid timer paths (never stop at a stale invisible TopHUDList.RaidTimer)
		local pg = plr:FindFirstChild("PlayerGui")
		local main = pg and pg:FindFirstChild("Main")
		local foundTimer = false
		if main then
			local top = main:FindFirstChild("TopHUDList")
			local t1 = top and top:FindFirstChild("RaidTimer")
			local t2 = main:FindFirstChild("RaidTimer")
			local t3 = main:FindFirstChild("Timer")
			if t1 then foundTimer = true if t1["Visible"] == true then return true end end
			if t2 then foundTimer = true if t2["Visible"] == true then return true end end
			if t3 then foundTimer = true if t3["Visible"] == true then return true end end
		end
		-- Stale Island 1..5 markers STAY in _WorldOrigin.Locations after a raid ends:
		-- when a timer GUI exists and is hidden (or attr is explicitly false), we are NOT raiding.
		if foundTimer or plr:GetAttribute("IslandRaiding") == false then return false end
		-- 3. Fallback only when neither attr nor timer GUI exists: near an island AND alive mobs present near it
		local char = plr["Character"]
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local enemies = workspace:FindFirstChild("Enemies")
		if hrp and enemies then
			for _, isl in ipairs(GetRaidIslands()) do
				if isl.pos and (hrp["Position"] - isl.pos)["Magnitude"] <= 1500 then
					for _, m in ipairs(enemies:GetChildren()) do
						local r = L_1_["GetEnemyRoot"](m)
						if r and L_1_["GetEnemyHP"](m) > 0 and (r["Position"] - isl.pos)["Magnitude"] <= 1000 then
							return true
						end
					end
				end
			end
		end
		return false
	end)
	return (ok and res) and true or false
end
GetWP = function(name)
	return L_1_["OwnsItem"](name)
end

do
	local energyConnChar = nil
	local soruActive = false
	getInfinity_Ability = function(kind, state)
		local char = plr["Character"]
		if not char then return end
		if kind == "Soru" and state then
			if soruActive then return end
			soruActive = true
			task["spawn"](function()
				pcall(function()
					local soru = char:FindFirstChild("Soru")
					if not soru or type(getgc) ~= "function" then return end
					for _, fn in next, getgc() do
						if typeof(fn) == "function" and getfenv(fn)["script"] == soru then
							for _, up in next, getupvalues(fn) do
								if typeof(up) == "table" then
									up["LastUse"] = 0
								end
							end
						end
					end
				end)
				soruActive = false
			end)
		elseif kind == "Energy" and state then
			if energyConnChar == char then return end
			energyConnChar = char
			local en = char:FindFirstChild("Energy")
			if en then
				en["Changed"]:Connect(function()
					if state and plr["Character"] == char then
						pcall(function() en["Value"] = en["MaxValue"] or Energy or en["Value"] end)
					end
				end)
			end
		elseif kind == "Observation" and state then
			local vr = plr:FindFirstChild("VisionRadius")
			if vr then pcall(function() vr["Value"] = math["min"](tonumber(state) == nil and 2000 or tonumber(state) or 2000, 5000) end) end
		end
	end
end

Hop = function()
	if L_1_["_hopping"] then return end
	L_1_["_hopping"] = true
	task["spawn"](function()
		pcall(function()
			local myJob = game["JobId"]
			local tried = {}
			local pages = {}
			for i = 1, 12 do table["insert"](pages, math["random"](1, 100)) end
			for _, page in ipairs(pages) do
				if not tried[page] then
					tried[page] = true
					local ok, data = pcall(function()
						return replicated["__ServerBrowser"]:InvokeServer(page)
					end)
					if ok and type(data) == "table" then
						local cands = {}
						for jobId, info in pairs(data) do
							local cnt = tonumber(type(info) == "table" and info["Count"] or nil) or 0
							if tostring(jobId) ~= tostring(myJob) and cnt >= 1 and cnt <= 11 then
								table["insert"](cands, { id = jobId, cnt = cnt })
							end
						end
						table["sort"](cands, function(a, b) return a.cnt < b.cnt end)
						if #cands > 0 then
							local pick = cands[math["random"](1, math["min"](3, #cands))]
							-- Sea 3 refuses client TeleportToPlaceInstance ('Secure within universe'): use game's own __ServerBrowser 'teleport'!
							local okTp = pcall(function()
								replicated["__ServerBrowser"]:InvokeServer("teleport", pick.id)
							end)
							if not okTp and not World3 then
								pcall(function() TeleportService:TeleportToPlaceInstance(game["PlaceId"], pick.id, plr) end)
							end
							task["wait"](8)
							L_1_["_hopping"] = false
							return
						end
					end
				end
			end
		end)
		L_1_["_hopping"] = false
	end)
end

-- ===================== NEXUS MOVE ENGINE (ported from Pvp-And-Sea) =====================
-- Replaces Rip_Indra Tween part + BodyClip + red/orange character Highlight with
-- direct Heartbeat(dt) CFrame flight, Stepped noclip, CFrame mob magnet, sea/boat logic.
L_1_[36] = nil
pcall(function()
	local oldPart = workspace:FindFirstChild("Rip_Indra")
	if oldPart then oldPart:Destroy() end
	local oldWater = workspace:FindFirstChild("NexusSeaWalkPart")
	if oldWater then oldWater:Destroy() end
	pcall(function() RunSer:UnbindFromRenderStep("NexusCFrameWalk") end)
	local map = workspace:FindFirstChild("Map")
	local water = map and map:FindFirstChild("WaterBase-Plane")
	-- Restore X/Z if an older NexusStella run shrunk the sea to 1000x1000; NEVER alter thickness Y or Position.Y
	if water and water:IsA("BasePart") and water["Size"]["X"] < 10000 then
		local sz = water["Size"]
		water["Size"] = Vector3["new"](100000, math["max"](sz["Y"], 112), 100000)
	end
	local char0 = plr["Character"]
	if char0 then
		local hl = char0:FindFirstChild("highlight")
		if hl and hl:IsA("Highlight") then hl:Destroy() end
		local hrp0 = char0:FindFirstChild("HumanoidRootPart")
		local bc = hrp0 and hrp0:FindFirstChild("BodyClip")
		if bc then bc:Destroy() end
		for _, nm in ipairs({"BodyGyro", "BodyVelocity"}) do
			local t = char0:FindFirstChild("Torso") or char0:FindFirstChild("UpperTorso")
			local bg = t and t:FindFirstChildOfClass(nm)
			if bg then bg:Destroy() end
		end
	end
end)

L_1_["LockedMobs"] = L_1_["LockedMobs"] or setmetatable({}, { __mode = "k" })
L_1_["AnimatorStripped"] = L_1_["AnimatorStripped"] or setmetatable({}, { __mode = "k" })
L_1_["MagnetTargets"] = setmetatable({}, { __mode = "k" })

local NexusMove = {
	ActiveTarget = nil,
	LastUpdate = 0,
	OneShot = false,
	ArriveDist = 2.5,
	ManualFly = false,
	AutoFlyToSea = false,
	FlyToBoat = false,
	AutoBoatHeight = false,
	SafeBoat = false,
	SeaFlySpeed = 500,
	SeaDirection = Vector3["new"](-0.993, -0.002, 0.116),
	BoatTargetHeight = 200,
	SeaLevel = -3,
	WaitingPosition = Vector3["new"](-16928.926, 30, 434.615),
	SeaPart = nil,
	WalkOnSea = false,
	CFrameWalk = false,
	CFrameSpeed = 25,
	InfiniteJump = false,
	LastSafeBoatUpdate = 0,
	LastSimRadius = 0,
	StreamTimeout = 0.35,
	AllowSit = false,
	BoostLongRange = true,
	LongRangeSpeed = 600,
	CancelEpoch = 0,
	Status = "Idle",
	StopReason = "Boot",
	Closed = false,
	_wasFlying = false,
	_physicsCapturedChar = nil,
	_savedCollide = {},
	_savedAutoRotate = nil,
	_disabledStates = {},
	_noclipBoat = nil,
}
L_1_["Move"] = NexusMove
getgenv()["NexusMove"] = NexusMove

local MoveUIS = game:GetService("UserInputService")

local function MoveGetChar()
	local char = plr["Character"]
	if not char then return nil, nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	return char, hrp, hum
end

local function BoatAssemblyRoot(part)
	if not part then return nil end
	local ok, root = pcall(function() return part["AssemblyRootPart"] end)
	if ok and root then return root end
	return part
end

local function ZeroVel(part)
	if part and part:IsA("BasePart") then
		part["AssemblyLinearVelocity"] = Vector3["zero"]
		part["AssemblyAngularVelocity"] = Vector3["zero"]
	end
end

local function IsAnyFarmFlagOn()
	return (_G["SailBoat_Hydra"] or _G["WardenBoss"] or _G["AutoFactory"] or _G["HighestMirage"] or _G["HCM"] or _G["PGB"] or _G["Leviathan1"] or _G["UPGDrago"] or _G["Complete_Trials"] or _G["TpDrago_Prehis"] or _G["BuyDrago"] or _G["AutoFireFlowers"] or _G["DT_Uzoth"] or _G["AutoBerry"] or _G["Prefully"] or _G["Prehis_Find"] or _G["Prehis_Skills"] or _G["Prehis_DB"] or _G["Prehis_DE"] or _G["FarmBlazeEM"] or _G["Dojoo"] or _G["CollectPresent"] or _G["AutoLawKak"] or _G["TpLab"] or _G["AutoPhoenixF"] or _G["AutoFarmChest"] or _G["AutoHytHallow"] or _G["LongsWord"] or _G["BlackSpikey"] or _G["AutoHolyTorch"] or _G["TrainDrago"] or _G["AutoSaber"] or _G["FarmMastery_Dev"] or _G["CitizenQuest"] or _G["AutoEctoplasm"] or _G["KeysRen"] or _G["Auto_Rainbow_Haki"] or _G["obsFarm"] or _G["AutoBigmom"] or _G["Doughv2"] or _G["AuraBoss"] or _G["Raiding"] or _G["Auto_Cavender"] or _G["TpPly"] or _G["Bartilo_Quest"] or _G["Level"] or _G["FarmEliteHunt"] or _G["AutoZou"] or _G["AutoFarm_Bone"] or (getgenv())["AutoMaterial"] or _G["CraftVM"] or _G["FrozenTP"] or _G["TPDoor"] or _G["AcientOne"] or _G["AutoFarmNear"] or _G["AutoRaidCastle"] or _G["DarkBladev3"] or _G["AutoFarmRaid"] or _G["Auto_Cake_Prince"] or _G["Addealer"] or _G["TPNpc"] or _G["TwinHook"] or _G["FindMirage"] or _G["FarmChestM"] or _G["Shark"] or _G["TerrorShark"] or _G["Piranha"] or _G["MobCrew"] or _G["SeaBeast1"] or _G["FishBoat"] or _G["AutoPole"] or _G["AutoPoleV2"] or _G["Auto_SuperHuman"] or _G["AutoDeathStep"] or _G["Auto_SharkMan_Karate"] or _G["Auto_Electric_Claw"] or _G["AutoDragonTalon"] or _G["Auto_Def_DarkCoat"] or _G["Auto_God_Human"] or _G["Auto_Tushita"] or _G["AutoMatSoul"] or _G["AutoKenVTWO"] or _G["AutoSerpentBow"] or _G["AutoFMon"] or _G["Auto_Soul_Guitar"] or _G["TPGEAR"] or _G["AutoSaw"] or _G["AutoTridentW2"] or _G["AutoEvoRace"] or _G["AutoGetQuestBounty"] or _G["MarinesCoat"] or _G["TravelDres"] or _G["Defeating"] or _G["DummyMan"] or _G["Auto_Yama"] or _G["Auto_SwanGG"] or _G["SwanCoat"] or _G["AutoEcBoss"] or _G["Auto_Mink"] or _G["Auto_Human"] or _G["Auto_Skypiea"] or _G["Auto_Fish"] or _G["CDK_TS"] or _G["CDK_YM"] or _G["CDK"] or _G["AutoFarmGodChalice"] or _G["AutoFistDarkness"] or _G["AutoMiror"] or _G["Teleport"] or _G["AutoKilo"] or _G["AutoGetUsoap"] or _G["Praying"] or _G["TryLucky"] or _G["AutoColShad"] or _G["AutoUnHaki"] or _G["Auto_DonAcces"] or _G["AutoRipIngay"] or _G["DragoV3"] or _G["DragoV1"] or _G["SailBoats"] or _G["NextIs"] or _G["TpLab"] or _G["FarmGodChalice"] or _G["IceBossRen"] or _G["senth"] or _G["senth2"] or _G["Lvthan"] or _G["beasthunter"] or _G["DangerLV"] or _G["Relic123"] or _G["tweenKitsune"] or _G["Collect_Ember"] or _G["AutofindKitIs"] or _G["snaguine"] or _G["TwFruits"] or _G["tweenKitShrine"] or _G["Tp_LgS"] or _G["Tp_MasterA"] or _G["tweenShrine"] or _G["FarmMastery_G"] or _G["FarmMastery_S"] or _G["FarmBoss"] or _G["AutoFarmAllBoss"] or _G["AutoFishSlap"] or _G["FarmTyrant"] or _G["FarmPhaBinh"] or _G["AutoSpawnCP"] or _G["AutoBerryH"] or _G["AutoChestBP"] or _G["FarmEliteHop"] or _G["AutoHop_Dough"] or _G["AutoDoughKing"] or _G["AutoAttackDoughKing"] or _G["AutoChipFruit"] or _G["AutoChipBeli"] or _G["StartEvent"] or _G["AutoMysticIsland"] or _G["AutoPlayerHunter"] or _G["SafeMode"] or _G["AutoKillMob"] or _G["AutoStartPrehistoric"] or _G["AutoUnHaki"] or _G["AutoAttackRipIndra"] or _G["AutoFarmIsland"] or _G["AutoFarmDungeon"] or _G["AutoFarmCandy"] or _G["AutoTP_Gift"] or _G["AutoTPGift"] or _G["AutoTPAndCollect"] or _G["MasterAutoLevel"] or _G["MasterAutoCandy"] or _G["TPFloor1"] or _G["TPFloor2"] or _G["TPFloor3"] or _G["TPFloor4"]) and true or false
end
NexusMove.IsAnyFarmFlagOn = IsAnyFarmFlagOn

local function BoatIsAlive(boat)
	if not boat or not boat["Parent"] then return false end
	local hp = boat:FindFirstChild("Health")
	if hp and hp:IsA("ValueBase") and (tonumber(hp["Value"]) or 0) <= 0 then return false end
	local hum = boat:FindFirstChildOfClass("Humanoid")
	if hum and hum["Health"] <= 0 then return false end
	return true
end
NexusMove.BoatIsAlive = BoatIsAlive

local function BoatRootOf(boat)
	if not boat then return nil end
	return BoatAssemblyRoot(boat["PrimaryPart"] or boat:FindFirstChildWhichIsA("VehicleSeat", true) or boat:FindFirstChild("Engine") or boat:FindFirstChildWhichIsA("BasePart", true))
end
NexusMove.BoatRootOf = BoatRootOf

function NexusMove:FindMyBoat()
	local boats = workspace:FindFirstChild("Boats")
	if not boats then return nil, nil end
	local _, hrp, hum = MoveGetChar()
	local seatPart = hum and hum["SeatPart"]
	if seatPart and seatPart:IsDescendantOf(boats) then
		local boatModel = seatPart:FindFirstAncestorOfClass("Model")
		if boatModel and BoatIsAlive(boatModel) then
			return boatModel, BoatRootOf(boatModel)
		end
	end
	local best, bestPart, bestD = nil, nil, math["huge"]
	for _, boat in ipairs(boats:GetChildren()) do
		local owner = boat:FindFirstChild("Owner")
		if owner and BoatIsAlive(boat) then
			local ok, val = pcall(function() return owner["Value"] end)
			local mine = false
			if ok then
				if typeof(val) == "Instance" then mine = (val == plr or val["Name"] == plr["Name"])
				else mine = (tostring(val) == plr["Name"]) end
			end
			if mine then
				local part = BoatRootOf(boat)
				local d = (part and hrp) and (part["Position"] - hrp["Position"])["Magnitude"] or 0
				if d < bestD then best, bestPart, bestD = boat, part, d end
			end
		end
	end
	return best, bestPart
end

function NexusMove:IsFlying()
	return (not self.Closed) and (self.ActiveTarget ~= nil or self.AutoFlyToSea or self.FlyToBoat or self.ManualFly or self.CFrameWalk)
end

local FLIGHT_BLOCKED_STATES = {
	Enum["HumanoidStateType"]["Swimming"],
	Enum["HumanoidStateType"]["FallingDown"],
	Enum["HumanoidStateType"]["Ragdoll"],
	Enum["HumanoidStateType"]["Climbing"],
}

-- Capture original physics once per character before first flight; restore exactly on stop
function NexusMove:EnterFlightPhysics(char, hrp, hum, allowSeated)
	if not char or not hrp then return end
	if self._physicsCapturedChar ~= char then
		self:ExitFlightPhysics()
		self._physicsCapturedChar = char
		self._savedCollide = {}
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then
				self._savedCollide[part] = part["CanCollide"]
			end
		end
		self._savedAutoRotate = hum and hum["AutoRotate"]
		self._disabledStates = {}
	end
	if hum and hum["Health"] > 0 then
		hum["AutoRotate"] = false
		hum["PlatformStand"] = false
		for _, st in ipairs(FLIGHT_BLOCKED_STATES) do
			if not self._disabledStates[st] then
				local ok = pcall(function()
					if hum:GetStateEnabled(st) then hum:SetStateEnabled(st, false) end
				end)
				self._disabledStates[st] = true
			end
		end
		local seatedSt = Enum["HumanoidStateType"]["Seated"]
		if allowSeated then
			if self._disabledStates[seatedSt] then
				pcall(function() hum:SetStateEnabled(seatedSt, true) end)
				self._disabledStates[seatedSt] = nil
			end
		elseif not self._disabledStates[seatedSt] then
			pcall(function() hum:SetStateEnabled(seatedSt, false) end)
			self._disabledStates[seatedSt] = true
		end
	end
end

function NexusMove:ExitFlightPhysics()
	local char = self._physicsCapturedChar
	if not char and next(self._disabledStates) == nil and self._savedAutoRotate == nil then return end
	self._physicsCapturedChar = nil
	local saved = self._savedCollide
	self._savedCollide = {}
	for part, canC in pairs(saved) do
		pcall(function() if part and part["Parent"] then part["CanCollide"] = canC end end)
	end
	local _, hrp, hum = MoveGetChar()
	if hum then
		pcall(function()
			if self._savedAutoRotate ~= nil then hum["AutoRotate"] = self._savedAutoRotate end
			hum["PlatformStand"] = false
			for st in pairs(self._disabledStates) do
				pcall(function() hum:SetStateEnabled(st, true) end)
			end
		end)
	end
	self._disabledStates = {}
	self._savedAutoRotate = nil
	if hum and hrp and hum["Health"] > 0 and not hum["Sit"] then
		pcall(function()
			local st = hum:GetState()
			if st == Enum["HumanoidStateType"]["Jumping"] or st == Enum["HumanoidStateType"]["Freefall"] or st == Enum["HumanoidStateType"]["Physics"] then
				hum:ChangeState(Enum["HumanoidStateType"]["GettingUp"])
			end
		end)
	end
end

function NexusMove:StopFlight(reason)
	self.ActiveTarget = nil
	self.OneShot = false
	self.CancelEpoch += 1
	self.StopReason = reason or "Stopped"
	self.Status = "Stopped (" .. tostring(self.StopReason) .. ")"
	self:ExitFlightPhysics()
end

function StopMovement()
	NexusMove.ManualFly = false
	NexusMove.AutoFlyToSea = false
	NexusMove.FlyToBoat = false
	NexusMove.AutoBoatHeight = false
	NexusMove.SafeBoat = false
	NexusMove.AllowSit = false
	L_1_[69] = false
	NexusMove:StopFlight("Manual Stop button")
end

L_1_["EnsureAnyWeapon"] = function()
	local char = plr["Character"]
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local bp = plr:FindFirstChildOfClass("Backpack")
	if not hum or not bp then return end
	local sel = _G["SelectWeapon"]
	if sel and sel ~= "" then
		if char:FindFirstChild(sel) then return end -- already holding user's pick: NEVER overwrite SelectWeapon!
		local st = bp:FindFirstChild(sel)
		if st and st:IsA("Tool") then pcall(function() hum:EquipTool(st) end) end
		return
	end
	if L_1_["_trainingWeapon"] then return end
	for _, tip in ipairs({"Melee", "Sword", "Blox Fruit", "Gun"}) do
		for _, t in ipairs(bp:GetChildren()) do
			if t:IsA("Tool") and t["ToolTip"] == tip then
				_G["SelectWeapon"] = t["Name"]
				pcall(function() hum:EquipTool(t) end)
				return
			end
		end
	end
end

-- Pvp-And-Sea flyToPosition: snap Y then step XZ at constant speed (used for boat / sea util)
function NexusMove:FlyYFirst(targetPosition, dt, speed)
	local char, hrp = MoveGetChar()
	if not hrp then return end
	local currentCFrame = hrp["CFrame"]
	local currentPos = currentCFrame["Position"]
	local rotation = currentCFrame["Rotation"]
	local newYPos = Vector3["new"](currentPos["X"], targetPosition["Y"], currentPos["Z"])
	hrp["CFrame"] = CFrame["new"](newYPos) * rotation
	currentPos = hrp["CFrame"]["Position"]
	local xzTargetPos = Vector3["new"](targetPosition["X"], currentPos["Y"], targetPosition["Z"])
	local direction = xzTargetPos - currentPos
	local distance = direction["Magnitude"]
	if distance > 0 then
		direction = direction / distance
		local moveAmount = math["min"](speed * dt, distance)
		hrp["CFrame"] = CFrame["new"](currentPos + direction * moveAmount) * rotation
	end
	hrp["AssemblyLinearVelocity"] = Vector3["zero"]
end

-- Smooth full-3D step toward a CFrame (constant speed, zero velocity, snap on arrival)
function NexusMove:StepToCFrame(targetCF, dt, speed, arriveDist, allowSeated)
	local char, hrp, hum = MoveGetChar()
	if not hrp then return true end
	if hum and hum["Health"] <= 0 then return false end
	self:EnterFlightPhysics(char, hrp, hum, allowSeated and true or false)
	-- Pvp-And-Sea: break SeatWeld first and wait 1 frame before moving CFrame,
	-- otherwise moving HRP in the same frame snaps back to the seat / drags the boat.
	-- Exception: boarding a boat (allowSeated) keeps Seated enabled and stops on seat contact.
	if hum and (hum["Sit"] or hum["SeatPart"] ~= nil) then
		if allowSeated then return true end
		hum["Sit"] = false
		pcall(function() hum:ChangeState(Enum["HumanoidStateType"]["Jumping"]) end)
		return false
	end
	local currentCF = hrp["CFrame"]
	local currentPos = currentCF["Position"]
	local delta = targetCF["Position"] - currentPos
	local dist = delta["Magnitude"]
	local step = speed * dt
	if dist <= math["max"](arriveDist or 2.5, step) then
		hrp["CFrame"] = targetCF
		hrp["AssemblyLinearVelocity"] = Vector3["zero"]
		hrp["AssemblyAngularVelocity"] = Vector3["zero"]
		return true
	end
	local newPos = currentPos + (delta / dist) * step
	local rot = currentCF["Rotation"]
	if dist < 20 then
		local okLerp, lerped = pcall(function()
			return rot:Lerp(targetCF["Rotation"], math["clamp"](dt * 10, 0, 1))
		end)
		if okLerp and lerped then rot = lerped end
	end
	hrp["CFrame"] = CFrame["new"](newPos) * rot
	hrp["AssemblyLinearVelocity"] = Vector3["zero"]
	return false
end

-- Manual CFrame Fly (mobile joystick friendly: no PlatformStand, camera pitch = up/down on touch)
function NexusMove:ManualFlyStep(dt)
	local char, hrp, hum = MoveGetChar()
	if not hrp or not hum or hum["Health"] <= 0 then return end
	self:EnterFlightPhysics(char, hrp, hum, false)
	if hum["Sit"] or hum["SeatPart"] ~= nil then
		hum["Sit"] = false
		pcall(function() hum:ChangeState(Enum["HumanoidStateType"]["Jumping"]) end)
		return
	end
	local moveDir = hum["MoveDirection"]
	local vertical = 0
	if not MoveUIS:GetFocusedTextBox() then
		if MoveUIS:IsKeyDown(Enum["KeyCode"]["Space"]) or MoveUIS:IsKeyDown(Enum["KeyCode"]["E"]) then
			vertical += 1
		end
		if MoveUIS:IsKeyDown(Enum["KeyCode"]["LeftControl"]) or MoveUIS:IsKeyDown(Enum["KeyCode"]["Q"]) then
			vertical -= 1
		end
	end
	local cam = workspace["CurrentCamera"]
	if vertical == 0 and moveDir["Magnitude"] > 0.1 and cam then
		local look = cam["CFrame"]["LookVector"]
		local flat = Vector3["new"](look["X"], 0, look["Z"])
		if flat["Magnitude"] > 0.05 then
			local forwardDot = (moveDir["Unit"]):Dot(flat["Unit"])
			if forwardDot > 0.35 then
				vertical = look["Y"] * forwardDot
			elseif forwardDot < -0.35 then
				vertical = -look["Y"] * (-forwardDot)
			end
		end
	end
	local dir = moveDir + Vector3["new"](0, vertical, 0)
	if dir["Magnitude"] > 1 then dir = dir["Unit"] end
	if dir["Magnitude"] > 0.01 then
		local speed = tonumber(getgenv()["ManualFlySpeed"]) or 150
		hrp["CFrame"] = CFrame["new"](hrp["Position"] + dir * speed * dt) * hrp["CFrame"]["Rotation"]
	end
	hrp["AssemblyLinearVelocity"] = Vector3["zero"]
	hrp["AssemblyAngularVelocity"] = Vector3["zero"]
end

-- Pvp-And-Sea boat step: AutoBoatHeight + SafeBoat (max 90 X/Z jitter) on own boat only
function NexusMove:UpdateBoatStep()
	if not (self.AutoBoatHeight or self.SafeBoat) then return end
	local boat, part = self:FindMyBoat()
	part = BoatAssemblyRoot(part)
	if not part then return end
	local cf = part["CFrame"]
	local nextX, nextZ = cf["X"], cf["Z"]
	local jumped = false
	if self.SafeBoat and (os.clock() - self.LastSafeBoatUpdate >= 0.5) then
		local dirX = (math["random"](1, 2) == 1) and 1 or -1
		local dirZ = (math["random"](1, 2) == 1) and 1 or -1
		nextX += 90 * dirX
		nextZ += 90 * dirZ
		self.LastSafeBoatUpdate = os.clock()
		jumped = true
	end
	if jumped then
		part["CFrame"] = CFrame["new"](nextX, self.BoatTargetHeight, nextZ) * cf["Rotation"]
	else
		part["CFrame"] = CFrame["new"](cf["X"], self.BoatTargetHeight, cf["Z"]) * cf["Rotation"]
	end
	ZeroVel(part)
end

-- Drive own boat smoothly toward target CFrame while seated (whole-boat PivotTo + yaw steering)
function NexusMove:StepBoat(boatOrPart, targetCF, dt)
	local boat = boatOrPart
	if boat and boat:IsA("BasePart") then boat = boat:FindFirstAncestorOfClass("Model") or boat end
	local part = (boat and boat:IsA("Model")) and BoatRootOf(boat) or BoatAssemblyRoot(boat)
	if not part then return end
	local speed = math["max"](tonumber(SetSpeedBoat) or 300, 50)
	local cf = part["CFrame"]
	local y = targetCF["Position"]["Y"]
	if self.AutoBoatHeight then y = math["max"](y, self.BoatTargetHeight) end
	local goal = Vector3["new"](targetCF["Position"]["X"], y, targetCF["Position"]["Z"])
	local flatDelta = Vector3["new"](goal["X"] - cf["Position"]["X"], 0, goal["Z"] - cf["Position"]["Z"])
	local rot = cf["Rotation"]
	if flatDelta["Magnitude"] > 5 then
		local wantCF = CFrame["lookAt"](cf["Position"], cf["Position"] + flatDelta["Unit"])
		local okLerp, lerped = pcall(function()
			return rot:Lerp(wantCF["Rotation"], math["clamp"](dt * 3, 0, 1))
		end)
		if okLerp and lerped then rot = lerped end
	end
	local delta = goal - cf["Position"]
	local dist = delta["Magnitude"]
	local step = speed * dt
	local newPos = (dist <= math["max"](3, step)) and goal or (cf["Position"] + (delta / dist) * step)
	local newCF = CFrame["new"](newPos) * rot
	if boat and boat:IsA("Model") then
		pcall(function() boat:PivotTo(newCF * cf:Inverse() * boat:GetPivot()) end)
	end
	part["CFrame"] = newCF
	ZeroVel(part)
end

-- CFrame mob magnet pin (Pvp-And-Sea style: direct CFrame + zero velocities, no tween spam)
function NexusMove:PinMagnetMobs()
	if not _B then return end
	for mob, gatherCF in pairs(L_1_["MagnetTargets"]) do
		if not mob["Parent"] then
			L_1_["MagnetTargets"][mob] = nil
		else
			local eroot = mob:FindFirstChild("HumanoidRootPart")
			local ehum = mob:FindFirstChild("Humanoid")
			if not eroot or not ehum or ehum["Health"] <= 0 then
				L_1_["MagnetTargets"][mob] = nil
			else
				pcall(function()
					eroot["CFrame"] = gatherCF
					eroot["CanCollide"] = false
					eroot["AssemblyLinearVelocity"] = Vector3["zero"]
					eroot["AssemblyAngularVelocity"] = Vector3["zero"]
					ehum["Sit"] = false
					if not L_1_["AnimatorStripped"][mob] then
						L_1_["AnimatorStripped"][mob] = true
						local anim = ehum:FindFirstChildOfClass("Animator")
						if anim then anim:Destroy() end
					end
				end)
			end
		end
	end
end

-- Main Heartbeat driver
L_1_["MoveHeartbeat"] = RunSer["Heartbeat"]:Connect(function(rawDt)
	if NexusMove.Closed then return end
	local dt = math["min"](tonumber(rawDt) or 0.016, 0.1)
	local char, hrp, hum = MoveGetChar()
	if not hrp then
		getgenv()["OnFarm"] = false
		return
	end

	NexusMove:UpdateBoatStep()
	NexusMove:PinMagnetMobs()

	if NexusMove.ActiveTarget then
		local now = os.clock()
		-- Stream targets MUST be refreshed by an active farm loop within StreamTimeout (0.35s).
		-- Never gated by shouldTween: sticky _G flags from combo loops can no longer keep you flying forever.
		if (not NexusMove.OneShot) and (now - NexusMove.LastUpdate > (NexusMove.StreamTimeout or 0.35)) then
			NexusMove:StopFlight("Farm loop stopped refreshing _tp")
			getgenv()["OnFarm"] = false
		else
			getgenv()["OnFarm"] = true
			local boat, boatPart = NexusMove:FindMyBoat()
			local seatedInBoat = hum and hum["Sit"] and hum["SeatPart"] and boat and hum["SeatPart"]:IsDescendantOf(boat)
			if seatedInBoat and boatPart then
				if NexusMove.AllowSit then
					NexusMove.AllowSit = false
					NexusMove.ActiveTarget = nil
					NexusMove.OneShot = false
					NexusMove.Status = "Boarded own boat"
					NexusMove:ExitFlightPhysics()
					getgenv()["OnFarm"] = false
				else
					NexusMove:EnterFlightPhysics(char, hrp, hum, true)
					NexusMove:StepBoat(boat or boatPart, NexusMove.ActiveTarget, dt)
				end
			else
				local speed = tonumber(getgenv()["FarmFlySpeed"]) or 320
				local distNow = (NexusMove.ActiveTarget["Position"] - hrp["Position"])["Magnitude"]
				if NexusMove.BoostLongRange and distNow > 2000 then
					speed = math["max"](speed, tonumber(NexusMove.LongRangeSpeed) or 600)
				end
				if NexusMove.OneShot then
					NexusMove.Status = string.format("One-shot travel (%.0f m left)", distNow)
				end
				local arrived = NexusMove:StepToCFrame(NexusMove.ActiveTarget, dt, speed, NexusMove.ArriveDist, NexusMove.AllowSit)
				if arrived and NexusMove.AllowSit then
					local _, _, h2 = MoveGetChar()
					if h2 and h2["SeatPart"] ~= nil then
						NexusMove.AllowSit = false
						NexusMove.ActiveTarget = nil
						NexusMove.OneShot = false
						NexusMove.Status = "Boarded boat seat"
						NexusMove:ExitFlightPhysics()
					end
				elseif arrived and NexusMove.OneShot then
					NexusMove:StopFlight("Arrived at target")
				end
			end
		end
	elseif NexusMove.AutoFlyToSea then
		getgenv()["OnFarm"] = true
		NexusMove:EnterFlightPhysics(char, hrp, hum, false)
		if hum and (hum["Sit"] or hum["SeatPart"] ~= nil) then
			hum["Sit"] = false
			pcall(function() hum:ChangeState(Enum["HumanoidStateType"]["Jumping"]) end)
			return
		end
		NexusMove.Status = "Auto Fly To Sea"
		local rotation = hrp["CFrame"]["Rotation"]
		local useY = NexusMove.BoatTargetHeight
		local pos = hrp["Position"]
		local dir = NexusMove.SeaDirection["Unit"]
		local nextPos = pos + dir * (NexusMove.SeaFlySpeed * dt)
		hrp["CFrame"] = CFrame["new"](nextPos["X"], useY, nextPos["Z"]) * rotation
		hrp["AssemblyLinearVelocity"] = Vector3["zero"]
	elseif NexusMove.FlyToBoat then
		getgenv()["OnFarm"] = true
		NexusMove.Status = "Fly To My Boat"
		local _, boatPart = NexusMove:FindMyBoat()
		local targetPos = boatPart and (boatPart["Position"] + Vector3["new"](0, 10, 0)) or NexusMove.WaitingPosition
		if boatPart and (hrp["Position"] - targetPos)["Magnitude"] < 5 then
			NexusMove.FlyToBoat = false
			hrp["AssemblyLinearVelocity"] = Vector3["zero"]
		else
			NexusMove:StepToCFrame(CFrame["new"](targetPos), dt, tonumber(getgenv()["FarmFlySpeed"]) or 320, 4)
		end
	elseif NexusMove.ManualFly then
		NexusMove.Status = "Manual Fly (joystick)"
		NexusMove:ManualFlyStep(dt)
		getgenv()["OnFarm"] = false
	else
		getgenv()["OnFarm"] = false
	end
end)

-- Stepped noclip (Pvp-And-Sea enableNoclip): only while flying/sea/boat/walk-on-sea; never force all parts CanCollide=true
L_1_["MoveStepped"] = RunSer["Stepped"]:Connect(function()
	if NexusMove.Closed then return end
	local char, hrp, hum = MoveGetChar()
	if not char or not hrp then return end
	local active = NexusMove:IsFlying()
	if active then
		NexusMove:EnterFlightPhysics(char, hrp, hum, hum ~= nil and hum["Sit"] == true)
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") and part["CanCollide"] then
				if NexusMove._savedCollide[part] == nil then
					NexusMove._savedCollide[part] = true
				end
				part["CanCollide"] = false
			end
		end
		NexusMove._wasFlying = true
	elseif NexusMove._wasFlying then
		NexusMove._wasFlying = false
		NexusMove:ExitFlightPhysics()
	end

	if NexusMove.WalkOnSea then
		if not NexusMove.SeaPart or not NexusMove.SeaPart["Parent"] then
			local p = Instance["new"]("Part")
			p["Name"] = "NexusSeaWalkPart"
			p["Size"] = Vector3["new"](60, 1, 60)
			p["Transparency"] = 1
			p["Anchored"] = true
			p["CanCollide"] = true
			p["CanQuery"] = false
			p["Parent"] = workspace
			NexusMove.SeaPart = p
		end
		if hum then
			NexusMove.SeaPart["CanCollide"] = not (hum["Sit"] or NexusMove:IsFlying())
			NexusMove.SeaPart["CFrame"] = CFrame["new"](hrp["Position"]["X"], NexusMove.SeaLevel, hrp["Position"]["Z"])
			if not hum["Sit"] and not NexusMove:IsFlying() and hrp["Position"]["Y"] < (NexusMove.SeaLevel - 5) then
				hrp["CFrame"] = CFrame["new"](hrp["Position"]["X"], NexusMove.SeaLevel + 5, hrp["Position"]["Z"]) * hrp["CFrame"]["Rotation"]
				hrp["AssemblyLinearVelocity"] = Vector3["zero"]
			end
		end
	end
end)

-- Farm flag watcher: no BodyClip, NO red/orange Highlight; cleans any leftover highlight/BodyClip
task["spawn"](function()
	local wasFarm = false
	while not NexusMove.Closed do
		local farm = IsAnyFarmFlagOn()
		shouldTween = farm
		if not farm then
			if wasFarm then
				table["clear"](L_1_["MagnetTargets"])
				-- If no farm loop refreshed _tp recently, stop stream flight immediately (even if OneShot was misclassified)
				if NexusMove.ActiveTarget and (os.clock() - NexusMove.LastUpdate > 0.2) then
					NexusMove:StopFlight("All farm flags off")
				end
				local char, hrp = MoveGetChar()
				if char then
					local hl = char:FindFirstChild("highlight")
					if hl and hl:IsA("Highlight") then hl:Destroy() end
					local bc = hrp and hrp:FindFirstChild("BodyClip")
					if bc then bc:Destroy() end
				end
			end
		end
		wasFarm = farm
		task["wait"](0.1)
	end
end)

-- Public movement API used across the whole hub
-- _tp(cf, continuous):
--   continuous == true  -> farm stream (must be refreshed every <0.35s or flight stops)
--   continuous == false -> one-shot travel (flies until arrival or StopMovement)
--   continuous == nil   -> auto-detect from call cadence: repeated calls <0.5s apart = stream;
--                          a single call after >0.8s idle = one-shot (even if a stale _G flag is stuck true)
_tp = function(cf, continuous)
	if typeof(cf) ~= "CFrame" or NexusMove.Closed then return end
	local char, hrp = MoveGetChar()
	if not hrp then return end
	local now = os.clock()
	local gap = now - (NexusMove.LastUpdate or 0)
	local wasActive = NexusMove.ActiveTarget ~= nil
	if continuous == nil then
		continuous = (wasActive and gap < 0.5) and true or false
	end
	NexusMove.ActiveTarget = cf
	NexusMove.LastUpdate = now
	NexusMove.OneShot = not continuous
end
topos = function(cf) return _tp(cf) end
tween = function(cf, continuous) return _tp(cf, continuous) end
TeleportToTarget = function(cf) return _tp(cf) end
notween = function(cf)
	if typeof(cf) ~= "CFrame" then return end
	NexusMove:StopFlight("Instant notween")
	local char, hrp = MoveGetChar()
	if hrp then
		hrp["CFrame"] = cf
		hrp["AssemblyLinearVelocity"] = Vector3["zero"]
	end
end
StopTween = function(state)
	if not state then
		NexusMove:StopFlight("StopTween(false)")
	end
end

-- Blocking fly helper for quest NPCs / fixed waypoints.
-- Aborts within 0.05s when shouldContinue() becomes false OR StopMovement/StopTween bumps CancelEpoch.
FlyToAndWait = function(cf, stopDist, maxTime, shouldContinue)
	if typeof(cf) ~= "CFrame" then
		NexusMove.Status = "FlyToAndWait: missing target CFrame"
		return false
	end
	stopDist = tonumber(stopDist) or 8
	local start = os.clock()
	local myEpoch = NexusMove.CancelEpoch
	local _, hrp = MoveGetChar()
	if not hrp then return false end
	local dist = (hrp["Position"] - cf["Position"])["Magnitude"]
	local estSpeed = NexusMove.BoostLongRange and math["max"](tonumber(getgenv()["FarmFlySpeed"]) or 320, tonumber(NexusMove.LongRangeSpeed) or 600) or (tonumber(getgenv()["FarmFlySpeed"]) or 320)
	local limit = tonumber(maxTime) or math["clamp"](dist / estSpeed + 8, 5, 120)
	-- Never cap long inter-island travel at 35s if distance needs more; allow up to 120s.
	if tonumber(maxTime) and (dist / estSpeed + 5) > limit then
		limit = math["min"](dist / estSpeed + 10, 120)
	end
	NexusMove.ArriveDist = 2.5
	while os.clock() - start < limit do
		if NexusMove.Closed or NexusMove.CancelEpoch ~= myEpoch then return false end
		if shouldContinue and not shouldContinue() then
			if NexusMove.ActiveTarget == cf then NexusMove:StopFlight("Toggle turned off during FlyToAndWait") end
			return false
		end
		if not shouldContinue and not IsAnyFarmFlagOn() then
			if NexusMove.ActiveTarget == cf then NexusMove:StopFlight("No farm flag during FlyToAndWait") end
			return false
		end
		local c, root = MoveGetChar()
		if not root then return false end
		local rem = (root["Position"] - cf["Position"])["Magnitude"]
		NexusMove.Status = string.format("Flying to waypoint (%.0f m left)", rem)
		if rem <= stopDist then
			if NexusMove.ActiveTarget == cf then
				NexusMove.ActiveTarget = nil
				NexusMove.OneShot = false
			end
			root["AssemblyLinearVelocity"] = Vector3["zero"]
			return true
		end
		_tp(cf, true)
		task["wait"](0.05)
	end
	NexusMove.Status = "FlyToAndWait timed out"
	return false
end

ToggleWalkOnSea = function(state)
	NexusMove.WalkOnSea = not not state
	if not NexusMove.WalkOnSea and NexusMove.SeaPart then
		pcall(function() NexusMove.SeaPart:Destroy() end)
		NexusMove.SeaPart = nil
	end
end

ToggleCFrameWalk = function(state)
	NexusMove.CFrameWalk = not not state
	if not state then
		pcall(function() RunSer:UnbindFromRenderStep("NexusCFrameWalk") end)
		return
	end
	pcall(function() RunSer:UnbindFromRenderStep("NexusCFrameWalk") end)
	RunSer:BindToRenderStep("NexusCFrameWalk", Enum["RenderPriority"]["Camera"]["Value"] - 1, function(rawDt)
		if not NexusMove.CFrameWalk or NexusMove.ActiveTarget or NexusMove.AutoFlyToSea or NexusMove.FlyToBoat or NexusMove.ManualFly then return end
		local dt = math["min"](tonumber(rawDt) or 0.016, 0.1)
		local char, hrp, hum = MoveGetChar()
		if hrp and hum then NexusMove:EnterFlightPhysics(char, hrp, hum, false) end
		if hrp and hum and not hum["Sit"] and hum["MoveDirection"]["Magnitude"] > 0 then
			local moveDir = hum["MoveDirection"]
			local flatDir = Vector3["new"](moveDir["X"], 0, moveDir["Z"])
			if flatDir["Magnitude"] > 0 then
				hrp["CFrame"] = CFrame["new"](hrp["Position"] + flatDir["Unit"] * NexusMove.CFrameSpeed * dt) * hrp["CFrame"]["Rotation"]
				local vel = hrp["AssemblyLinearVelocity"]
				hrp["AssemblyLinearVelocity"] = Vector3["new"](0, vel["Y"], 0)
			end
		end
	end)
end

L_1_["InfJumpConn"] = MoveUIS["JumpRequest"]:Connect(function()
	if NexusMove.InfiniteJump and not NexusMove.Closed then
		local _, _, hum = MoveGetChar()
		if hum then
			hum["UseJumpPower"] = true
			pcall(function() hum:ChangeState(Enum["HumanoidStateType"]["Jumping"]) end)
		end
	end
end)

function BTP(L_164_arg0)
	local L_165_ = {}
	L_165_[5] = L_164_arg0
	if typeof(L_165_[5]) ~= "CFrame" then return end
	L_165_[8] = game["Players"]["LocalPlayer"]
	local char = L_165_[8]["Character"]
	L_165_[2] = char and char:FindFirstChild("HumanoidRootPart")
	L_165_[1] = char and char:FindFirstChildOfClass("Humanoid")
	L_165_[7] = L_165_[8]["PlayerGui"] and L_165_[8]["PlayerGui"]:FindFirstChild("Main")
	if not L_165_[2] or not L_165_[1] then return end
	L_165_[4] = L_165_[2]["Position"]
	local guard = 0
	repeat
		guard += 1
		L_165_[1]["Health"] = 0
		L_165_[2]["CFrame"] = L_165_[5]
		local quest = L_165_[7] and L_165_[7]:FindFirstChild("Quest")
		if quest then quest["Visible"] = false end
		if (L_165_[2]["Position"] - L_165_[4])["Magnitude"] > 1 then
			L_165_[4] = L_165_[2]["Position"]
			L_165_[2]["CFrame"] = L_165_[5]
		end
		task["wait"](.5)
	until (L_165_[5]["Position"] - L_165_[2]["Position"])["Magnitude"] <= 2000 or guard > 20
end

function ShutdownMovement()
	NexusMove:StopFlight("ShutdownMovement")
	NexusMove.Closed = true
	NexusMove.ManualFly = false
	NexusMove.AutoFlyToSea = false
	NexusMove.FlyToBoat = false
	NexusMove.AllowSit = false
	pcall(function()
		if L_1_["_trainingWeapon"] then
			_G["SelectWeapon"] = L_1_["_savedUserWeapon"]
			L_1_["_trainingWeapon"] = nil
		end
		if L_1_["_trainSessions"] then table["clear"](L_1_["_trainSessions"]) end
		for _, inst in ipairs(workspace:GetDescendants()) do
			if inst:IsA("GuiObject") or inst:IsA("BillboardGui") then
				if inst["Name"] == "NameEsp" or tostring(inst["Name"]):find("^NameEsp") then pcall(function() inst:Destroy() end) end
			elseif inst["Name"] == "ChestEspAttachment" or tostring(inst["Name"]):find("^BerryEspPart_") then
				pcall(function() inst:Destroy() end)
			end
		end
	end)
	pcall(function() if L_1_["ShrinkHitbox"] then L_1_["ShrinkHitbox"]() end end)
	pcall(function() if L_1_["RestoreMouseAim"] then L_1_["RestoreMouseAim"]() end end)
	pcall(function()
		if L_1_[96] and L_1_["_namecallHook"] and L_1_[96]["__namecall"] == L_1_["_namecallHook"] and L_1_[123] then
			L_1_[96]["__namecall"] = L_1_[123]
		end
	end)
	shouldTween = false
	getgenv()["OnFarm"] = false
	table["clear"](L_1_["MagnetTargets"])
	ToggleWalkOnSea(false)
	ToggleCFrameWalk(false)
	pcall(function() if L_1_["MoveHeartbeat"] then L_1_["MoveHeartbeat"]:Disconnect() end end)
	pcall(function() if L_1_["MoveStepped"] then L_1_["MoveStepped"]:Disconnect() end end)
	pcall(function() if L_1_["InfJumpConn"] then L_1_["InfJumpConn"]:Disconnect() end end)
	pcall(function() if L_1_["ShipSpeedConn"] then L_1_["ShipSpeedConn"]:Disconnect() end end)
	pcall(function()
		local oldPart = workspace:FindFirstChild("Rip_Indra")
		if oldPart then oldPart:Destroy() end
		local char, hrp, hum = MoveGetChar()
		if char then
			local hl = char:FindFirstChild("highlight")
			if hl and hl:IsA("Highlight") then hl:Destroy() end
			local bc = hrp and hrp:FindFirstChild("BodyClip")
			if bc then bc:Destroy() end
			if hum then hum["PlatformStand"] = false end
		end
	end)
end
-- =================== END NEXUS MOVE ENGINE ===================

QuestB = function()
	bMon, Qname, Qdata, PosB, PosQBoss = nil, nil, nil, nil, nil
	if World1 then
		if _G["FindBoss"] == "The Gorilla King" then
			bMon = "The Gorilla King"
			Qname = "JungleQuest"
			Qdata = 3
			PosQBoss = CFrame["new"](-1601.6553955078, 36.85213470459, 153.38809204102)
			PosB = CFrame["new"](-1088.75977, 8.13463783, -488.559906, -0.707134247, 0, .707079291, 0, 1, 0, -0.707079291, 0, -0.707134247)
		elseif _G["FindBoss"] == "Bobby" then
			bMon = "Bobby"
			Qname = "BuggyQuest1"
			Qdata = 3
			PosQBoss = CFrame["new"](-1140.1761474609, 4.752049446106, 3827.4057617188)
			PosB = CFrame["new"](-1087.3760986328, 46.949409484863, 4040.1462402344)
		elseif _G["FindBoss"] == "The Saw" then
			bMon = "The Saw"
			PosB = CFrame["new"](-784.89715576172, 72.427383422852, 1603.5822753906)
		elseif _G["FindBoss"] == "Yeti" then
			bMon = "Yeti"
			Qname = "SnowQuest"
			Qdata = 3
			PosQBoss = CFrame["new"](1386.8073730469, 87.272789001465, -1298.3576660156)
			PosB = CFrame["new"](1218.7956542969, 138.01184082031, -1488.0262451172)
		elseif _G["FindBoss"] == "Mob Leader" then
			bMon = "Mob Leader"
			PosB = CFrame["new"](-2844.7307128906, 7.4180502891541, 5356.6723632813)
		elseif _G["FindBoss"] == "Vice Admiral" then
			bMon = "Vice Admiral"
			Qname = "MarineQuest2"
			Qdata = 2
			PosQBoss = CFrame["new"](-5036.2465820313, 28.677835464478, 4324.56640625)
			PosB = CFrame["new"](-5006.5454101563, 88.032081604004, 4353.162109375)
		elseif _G["FindBoss"] == "Saber Expert" then
			bMon = "Saber Expert"
			PosB = CFrame["new"](-1458.89502, 29.8870335, -50.633564)
		elseif _G["FindBoss"] == "Warden" then
			bMon = "Warden"
			Qname = "ImpelQuest"
			Qdata = 1
			PosB = CFrame["new"](5278.04932, 2.15167475, 944.101929, .220546961, -4.49946401e-06, .975376427, -1.95412576e-05, 1, 9.03162072e-06, -0.975376427, -2.10519756e-05, .220546961)
			PosQBoss = CFrame["new"](5191.86133, 2.84020686, 686.438721, -0.731384635, 0, .681965172, 0, 1, 0, -0.681965172, 0, -0.731384635)
		elseif _G["FindBoss"] == "Chief Warden" then
			bMon = "Chief Warden"
			Qname = "ImpelQuest"
			Qdata = 2
			PosB = CFrame["new"](5206.92578, .997753382, 814.976746, .342041343, -0.00062915677, .939684749, .00191645394, .999998152, -2.80422337e-05, -0.939682961, .00181045406, .342041939)
			PosQBoss = CFrame["new"](5191.86133, 2.84020686, 686.438721, -0.731384635, 0, .681965172, 0, 1, 0, -0.681965172, 0, -0.731384635)
		elseif _G["FindBoss"] == "Swan" then
			bMon = "Swan"
			Qname = "ImpelQuest"
			Qdata = 3
			PosB = CFrame["new"](5325.09619, 7.03906584, 719.570679, -0.309060812, 0, .951042235, 0, 1, 0, -0.951042235, 0, -0.309060812)
			PosQBoss = CFrame["new"](5191.86133, 2.84020686, 686.438721, -0.731384635, 0, .681965172, 0, 1, 0, -0.681965172, 0, -0.731384635)
		elseif _G["FindBoss"] == "Magma Admiral" then
			bMon = "Magma Admiral"
			Qname = "MagmaQuest"
			Qdata = 3
			PosQBoss = CFrame["new"](-5314.6220703125, 12.262420654297, 8517.279296875)
			PosB = CFrame["new"](-5765.8969726563, 82.92064666748, 8718.3046875)
		elseif _G["FindBoss"] == "Fishman Lord" then
			bMon = "Fishman Lord"
			Qname = "FishmanQuest"
			Qdata = 3
			PosQBoss = CFrame["new"](61122.65234375, 18.497442245483, 1569.3997802734)
			PosB = CFrame["new"](61260.15234375, 30.950881958008, 1193.4329833984)
		elseif _G["FindBoss"] == "Wysper" then
			bMon = "Wysper"
			Qname = "SkyExp1Quest"
			Qdata = 3
			PosQBoss = CFrame["new"](-7861.947265625, 5545.517578125, -379.85974121094)
			PosB = CFrame["new"](-7866.1333007813, 5576.4311523438, -546.74816894531)
		elseif _G["FindBoss"] == "Thunder God" then
			bMon = "Thunder God"
			Qname = "SkyExp2Quest"
			Qdata = 3
			PosQBoss = CFrame["new"](-7903.3828125, 5635.9897460938, -1410.923828125)
			PosB = CFrame["new"](-7994.984375, 5761.025390625, -2088.6479492188)
		elseif _G["FindBoss"] == "Cyborg" then
			bMon = "Cyborg"
			Qname = "FountainQuest"
			Qdata = 3
			PosQBoss = CFrame["new"](5258.2788085938, 38.526931762695, 4050.044921875)
			PosB = CFrame["new"](6094.0249023438, 73.770050048828, 3825.7348632813)
		elseif _G["FindBoss"] == "Ice Admiral" then
			bMon = "Ice Admiral"
			Qdata = nil
			PosQBoss = CFrame["new"](1266.08948, 26.1757946, -1399.57678, -0.573599219, 0, -0.81913656, 0, 1, 0, .81913656, 0, -0.573599219)
			PosB = CFrame["new"](1266.08948, 26.1757946, -1399.57678, -0.573599219, 0, -0.81913656, 0, 1, 0, .81913656, 0, -0.573599219)
		elseif _G["FindBoss"] == "Greybeard" then
			bMon = "Greybeard"
			Qdata = nil
			PosQBoss = CFrame["new"](-5081.3452148438, 85.221641540527, 4257.3588867188)
			PosB = CFrame["new"](-5081.3452148438, 85.221641540527, 4257.3588867188)
		end
	end
	if World2 then
		if _G["FindBoss"] == "Diamond" then
			bMon = "Diamond"
			Qname = "Area1Quest"
			Qdata = 3
			PosQBoss = CFrame["new"](-427.5666809082, 73.313781738281, 1835.4208984375)
			PosB = CFrame["new"](-1576.7166748047, 198.59265136719, 13.724286079407)
		elseif _G["FindBoss"] == "Jeremy" then
			bMon = "Jeremy"
			Qname = "Area2Quest"
			Qdata = 3
			PosQBoss = CFrame["new"](636.79943847656, 73.413787841797, 918.00415039063)
			PosB = CFrame["new"](2006.9261474609, 448.95666503906, 853.98284912109)
		elseif _G["FindBoss"] == "Orbitus" then
			bMon = "Orbitus"
			Qname = "MarineQuest3"
			Qdata = 3
			PosQBoss = CFrame["new"](-2441.986328125, 73.359344482422, -3217.5324707031)
			PosB = CFrame["new"](-2172.7399902344, 103.32216644287, -4015.025390625)
		elseif _G["FindBoss"] == "Don Swan" then
			bMon = "Don Swan"
			PosB = CFrame["new"](2286.2004394531, 15.177839279175, 863.8388671875)
		elseif _G["FindBoss"] == "Smoke Admiral" then
			bMon = "Smoke Admiral"
			Qname = "IceSideQuest"
			Qdata = 3
			PosQBoss = CFrame["new"](-5429.0473632813, 15.977565765381, -5297.9614257813)
			PosB = CFrame["new"](-5275.1987304688, 20.757257461548, -5260.6669921875)
		elseif _G["FindBoss"] == "Awakened Ice Admiral" then
			bMon = "Awakened Ice Admiral"
			Qname = "FrostQuest"
			Qdata = 3
			PosQBoss = CFrame["new"](5668.9780273438, 28.519989013672, -6483.3520507813)
			PosB = CFrame["new"](6403.5439453125, 340.29766845703, -6894.5595703125)
		elseif _G["FindBoss"] == "Tide Keeper" then
			bMon = "Tide Keeper"
			Qname = "ForgottenQuest"
			Qdata = 3
			PosQBoss = CFrame["new"](-3053.9814453125, 237.18954467773, -10145.0390625)
			PosB = CFrame["new"](-3795.6423339844, 105.88877105713, -11421.307617188)
		elseif _G["FindBoss"] == "Darkbeard" then
			bMon = "Darkbeard"
			Qdata = nil
			PosQBoss = CFrame["new"](3677.08203125, 62.751937866211, -3144.8332519531)
			PosB = CFrame["new"](3677.08203125, 62.751937866211, -3144.8332519531)
		elseif _G["FindBoss"] == "Cursed Captaim" then
			bMon = "Cursed Captain"
			Qdata = nil
			PosQBoss = CFrame["new"](916.928589, 181.092773, 33422)
			PosB = CFrame["new"](916.928589, 181.092773, 33422)
		elseif _G["FindBoss"] == "Order" then
			bMon = "Order"
			Qdata = nil
			PosQBoss = CFrame["new"](-6217.2021484375, 28.047645568848, -5053.1357421875)
			PosB = CFrame["new"](-6217.2021484375, 28.047645568848, -5053.1357421875)
		end
	end
	if World3 then
		if _G["FindBoss"] == "Stone" then
			bMon = "Stone"
			Qname = "PiratePortQuest"
			Qdata = 3
			PosQBoss = CFrame["new"](-289.76705932617, 43.819011688232, 5579.9384765625)
			PosB = CFrame["new"](-1027.6512451172, 92.404174804688, 6578.8530273438)
		elseif _G["FindBoss"] == "Hydra Leader" then
			bMon = "Hydra Leader"
			Qname = "VenomCrewQuest"
			Qdata = 3
			PosQBoss = CFrame["new"](5211.021484375, 1004.3577885938, 758.18475341797)
			PosB = CFrame["new"](5821.8979492188, 1019.0950927734, -73.719230651855)
		elseif _G["FindBoss"] == "Kilo Admiral" then
			bMon = "Kilo Admiral"
			Qname = "MarineTreeIsland"
			Qdata = 3
			PosQBoss = CFrame["new"](2179.3010253906, 28.731239318848, -6739.9741210938)
			PosB = CFrame["new"](2764.2233886719, 432.46154785156, -7144.4580078125)
		elseif _G["FindBoss"] == "Captain Elephant" then
			bMon = "Captain Elephant"
			Qname = "DeepForestIsland"
			Qdata = 3
			PosQBoss = CFrame["new"](-13232.682617188, 332.40396118164, -7626.01171875)
			PosB = CFrame["new"](-13376.7578125, 433.28689575195, -8071.392578125)
		elseif _G["FindBoss"] == "Beautiful Pirate" then
			bMon = "Beautiful Pirate"
			Qname = "DeepForestIsland2"
			Qdata = 3
			PosQBoss = CFrame["new"](-12682.096679688, 390.88653564453, -9902.1240234375)
			PosB = CFrame["new"](5283.609375, 22.56223487854, -110.78285217285)
		elseif _G["FindBoss"] == "Cake Queen" then
			bMon = "Cake Queen"
			Qname = "IceCreamIslandQuest"
			Qdata = 3
			PosQBoss = CFrame["new"](-819.376709, 64.9259796, -10967.2832, -0.766061664, 0, .642767608, 0, 1, 0, -0.642767608, 0, -0.766061664)
			PosB = CFrame["new"](-678.648804, 381.353943, -11114.2012, -0.908641815, .00149294338, .41757378, .00837114919, .999857843, .0146408929, -0.417492568, .0167988986, -0.90852499)
		elseif _G["FindBoss"] == "Longma" then
			bMon = "Longma"
			Qdata = nil
			PosQBoss = CFrame["new"](-10238.875976563, 389.7912902832, -9549.7939453125)
			PosB = CFrame["new"](-10238.875976563, 389.7912902832, -9549.7939453125)
		elseif _G["FindBoss"] == "Soul Reaper" then
			bMon = "Soul Reaper"
			Qdata = nil
			PosQBoss = CFrame["new"](-9524.7890625, 315.80429077148, 6655.7192382813)
			PosB = CFrame["new"](-9524.7890625, 315.80429077148, 6655.7192382813)
		end
	end
end
QuestBeta = function()
	local L_171_ = {}
	L_171_[1] = QuestB()
	return {
		[0] = _G["FindBoss"];
		[1] = bMon,
		[2] = Qdata,
		[3] = Qname;
		[4] = PosB,
		[5] = PosQBoss
	}
end
QuestCheck = function()
	Mon, Qname, Qdata, PosM, NameMon, PosQ = nil, nil, nil, nil, nil, nil
	local L_172_ = {}
	L_172_[2] = game["Players"]["LocalPlayer"]["Data"]["Level"]["Value"]
	if World1 then
		if L_172_[2] == 1 or L_172_[2] <= 9 then
			if tostring(L_1_["LiveTeam"]()) == "Marines" then
				Mon = "Trainee"
				Qname = "MarineQuest"
				Qdata = 1
				NameMon = "Trainee"
				PosM = CFrame["new"](-2709.67944, 24.5206585, 2104.24585, -0.744724929, -3.97967455e-08, -0.667371571, 4.32403588e-08, 1, -1.07884304e-07, .667371571, -1.09201515e-07, -0.744724929)
				PosQ = CFrame["new"](-2709.67944, 24.5206585, 2104.24585, -0.744724929, -3.97967455e-08, -0.667371571, 4.32403588e-08, 1, -1.07884304e-07, .667371571, -1.09201515e-07, -0.744724929)
			elseif tostring(L_1_["LiveTeam"]()) == "Pirates" then
				Mon = "Bandit"
				Qdata = 1
				Qname = "BanditQuest1"
				NameMon = "Bandit"
				PosM = CFrame["new"](1045.9626464844, 27.002508163452, 1560.8203125)
				PosQ = CFrame["new"](1045.9626464844, 27.002508163452, 1560.8203125)
			end
		elseif L_172_[2] == 10 or L_172_[2] <= 14 then
			Mon = "Monkey"
			Qdata = 1
			Qname = "JungleQuest"
			NameMon = "Monkey"
			PosQ = CFrame["new"](-1598.08911, 35.5501175, 153.377838, 0, 0, 1, 0, 1, 0, -1, 0, 0)
			PosM = CFrame["new"](-1448.5180664062, 67.853012084961, 11.465796470642)
		elseif L_172_[2] == 15 or L_172_[2] <= 29 then
			Mon = "Gorilla"
			Qdata = 2
			Qname = "JungleQuest"
			NameMon = "Gorilla"
			PosQ = CFrame["new"](-1598.08911, 35.5501175, 153.377838, 0, 0, 1, 0, 1, 0, -1, 0, 0)
			PosM = CFrame["new"](-1129.8836669922, 40.46354675293, -525.42370605469)
		elseif L_172_[2] == 30 or L_172_[2] <= 39 then
			Mon = "Pirate"
			Qdata = 1
			Qname = "BuggyQuest1"
			NameMon = "Pirate"
			PosQ = CFrame["new"](-1141.07483, 4.10001802, 3831.5498, .965929627, 0, -0.258804798, 0, 1, 0, .258804798, 0, .965929627)
			PosM = CFrame["new"](-1103.5134277344, 13.752052307129, 3896.0910644531)
		elseif L_172_[2] == 40 or L_172_[2] <= 59 then
			Mon = "Brute"
			Qdata = 2
			Qname = "BuggyQuest1"
			NameMon = "Brute"
			PosQ = CFrame["new"](-1141.07483, 4.10001802, 3831.5498, .965929627, 0, -0.258804798, 0, 1, 0, .258804798, 0, .965929627)
			PosM = CFrame["new"](-1140.0837402344, 14.809885025024, 4322.9213867188)
		elseif L_172_[2] == 60 or L_172_[2] <= 74 then
			Mon = "Desert Bandit"
			Qdata = 1
			Qname = "DesertQuest"
			NameMon = "Desert Bandit"
			PosQ = CFrame["new"](894.488647, 5.14000702, 4392.43359, .819155693, 0, -0.573571265, 0, 1, 0, .573571265, 0, .819155693)
			PosM = CFrame["new"](924.7998046875, 6.4486746788025, 4481.5859375)
		elseif L_172_[2] == 75 or L_172_[2] <= 89 then
			Mon = "Desert Officer"
			Qdata = 2
			Qname = "DesertQuest"
			NameMon = "Desert Officer"
			PosQ = CFrame["new"](894.488647, 5.14000702, 4392.43359, .819155693, 0, -0.573571265, 0, 1, 0, .573571265, 0, .819155693)
			PosM = CFrame["new"](1608.2822265625, 8.6142244338989, 4371.0073242188)
		elseif L_172_[2] == 90 or L_172_[2] <= 99 then
			Mon = "Snow Bandit"
			Qdata = 1
			Qname = "SnowQuest"
			NameMon = "Snow Bandit"
			PosQ = CFrame["new"](1389.74451, 88.1519318, -1298.90796, -0.342042685, 0, .939684391, 0, 1, 0, -0.939684391, 0, -0.342042685)
			PosM = CFrame["new"](1354.3479003906, 87.272773742676, -1393.9465332031)
		elseif L_172_[2] == 100 or L_172_[2] <= 119 then
			Mon = "Snowman"
			Qdata = 2
			Qname = "SnowQuest"
			NameMon = "Snowman"
			PosQ = CFrame["new"](1389.74451, 88.1519318, -1298.90796, -0.342042685, 0, .939684391, 0, 1, 0, -0.939684391, 0, -0.342042685)
			PosM = CFrame["new"](6241.9951171875, 51.522083282471, -1243.9771728516)
		elseif L_172_[2] == 120 or L_172_[2] <= 149 then
			Mon = "Chief Petty Officer"
			Qdata = 1
			Qname = "MarineQuest2"
			NameMon = "Chief Petty Officer"
			PosQ = CFrame["new"](-5039.58643, 27.3500385, 4324.68018, 0, 0, -1, 0, 1, 0, 1, 0, 0)
			PosM = CFrame["new"](-4881.2309570312, 22.652044296265, 4273.7524414062)
		elseif L_172_[2] == 150 or L_172_[2] <= 174 then
			Mon = "Sky Bandit"
			Qdata = 1
			Qname = "SkyQuest"
			NameMon = "Sky Bandit"
			PosQ = CFrame["new"](-4839.53027, 716.368591, -2619.44165, .866007268, 0, .500031412, 0, 1, 0, -0.500031412, 0, .866007268)
			PosM = CFrame["new"](-4953.20703125, 295.74420166016, -2899.2290039062)
		elseif L_172_[2] == 175 or L_172_[2] <= 189 then
			Mon = "Dark Master"
			Qdata = 2
			Qname = "SkyQuest"
			NameMon = "Dark Master"
			PosQ = CFrame["new"](-4839.53027, 716.368591, -2619.44165, .866007268, 0, .500031412, 0, 1, 0, -0.500031412, 0, .866007268)
			PosM = CFrame["new"](-5259.8447265625, 391.39767456055, -2229.0354003906)
		elseif L_172_[2] == 190 or L_172_[2] <= 209 then
			Mon = "Prisoner"
			Qdata = 1
			Qname = "PrisonerQuest"
			NameMon = "Prisoner"
			PosQ = CFrame["new"](5308.93115, 1.65517521, 475.120514, -0.0894274712, -5.00292918e-09, -0.995993316, 1.60817859e-09, 1, -5.16744869e-09, .995993316, -2.06384709e-09, -0.0894274712)
			PosM = CFrame["new"](5098.9736328125, -0.3204058110714, 474.23733520508)
		elseif L_172_[2] == 210 or L_172_[2] <= 249 then
			Mon = "Dangerous Prisoner"
			Qdata = 2
			Qname = "PrisonerQuest"
			NameMon = "Dangerous Prisoner"
			PosQ = CFrame["new"](5308.93115, 1.65517521, 475.120514, -0.0894274712, -5.00292918e-09, -0.995993316, 1.60817859e-09, 1, -5.16744869e-09, .995993316, -2.06384709e-09, -0.0894274712)
			PosM = CFrame["new"](5654.5634765625, 15.633401870728, 866.29919433594)
		elseif L_172_[2] == 250 or L_172_[2] <= 274 then
			Mon = "Toga Warrior"
			Qdata = 1
			Qname = "ColosseumQuest"
			NameMon = "Toga Warrior"
			PosQ = CFrame["new"](-1580.04663, 6.35000277, -2986.47534, -0.515037298, 0, -0.857167721, 0, 1, 0, .857167721, 0, -0.515037298)
			PosM = CFrame["new"](-1820.21484375, 51.683856964111, -2740.6650390625)
		elseif L_172_[2] == 275 or L_172_[2] <= 299 then
			Mon = "Gladiator"
			Qdata = 2
			Qname = "ColosseumQuest"
			NameMon = "Gladiator"
			PosQ = CFrame["new"](-1580.04663, 6.35000277, -2986.47534, -0.515037298, 0, -0.857167721, 0, 1, 0, .857167721, 0, -0.515037298)
			PosM = CFrame["new"](-1292.8381347656, 56.380882263184, -3339.0314941406)
		elseif L_172_[2] == 300 or L_172_[2] <= 324 then
			Boubty = false
			Mon = "Military Soldier"
			Qdata = 1
			Qname = "MagmaQuest"
			NameMon = "Military Soldier"
			PosQ = CFrame["new"](-5313.37012, 10.9500084, 8515.29395, -0.499959469, 0, .866048813, 0, 1, 0, -0.866048813, 0, -0.499959469)
			PosM = CFrame["new"](-5411.1645507812, 11.081554412842, 8454.29296875)
		elseif L_172_[2] == 325 or L_172_[2] <= 374 then
			Mon = "Military Spy"
			Qdata = 2
			Qname = "MagmaQuest"
			NameMon = "Military Spy"
			PosQ = CFrame["new"](-5313.37012, 10.9500084, 8515.29395, -0.499959469, 0, .866048813, 0, 1, 0, -0.866048813, 0, -0.499959469)
			PosM = CFrame["new"](-5802.8681640625, 86.262413024902, 8828.859375)
		elseif L_172_[2] == 375 or L_172_[2] <= 399 then
			Mon = "Fishman Warrior"
			Qdata = 1
			Qname = "FishmanQuest"
			NameMon = "Fishman Warrior"
			PosQ = CFrame["new"](61122.65234375, 18.497442245483, 1569.3997802734)
			PosM = CFrame["new"](60878.30078125, 18.482830047607, 1543.7574462891)
			if _G["Level"] and (PosQ["Position"] - game["Players"]["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] > 10000 then
				replicated["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](61163.8515625, 11.6796875, 1819.7841796875))
			end
		elseif L_172_[2] == 400 or L_172_[2] <= 449 then
			Mon = "Fishman Commando"
			Qdata = 2
			Qname = "FishmanQuest"
			NameMon = "Fishman Commando"
			PosQ = CFrame["new"](61122.65234375, 18.497442245483, 1569.3997802734)
			PosM = CFrame["new"](61922.6328125, 18.482830047607, 1493.9343261719)
			if _G["Level"] and (PosQ["Position"] - game["Players"]["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] > 10000 then
				replicated["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](61163.8515625, 11.6796875, 1819.7841796875))
			end
		elseif L_172_[2] == 450 or L_172_[2] <= 474 then
			Mon = "God's Guard"
			Qdata = 1
			Qname = "SkyExp1Quest"
			NameMon = "God's Guard"
			PosQ = CFrame["new"](-4721.88867, 843.874695, -1949.96643, .996191859, 0, -0.0871884301, 0, 1, 0, .0871884301, 0, .996191859)
			PosM = CFrame["new"](-4710.04296875, 845.27697753906, -1927.3079833984)
			if _G["Level"] and (PosQ["Position"] - game["Players"]["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] > 10000 then
				replicated["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](-4607.82275, 872.54248, -1667.55688))
			end
		elseif L_172_[2] == 475 or L_172_[2] <= 524 then
			Mon = "Shanda"
			Qdata = 2
			Qname = "SkyExp1Quest"
			NameMon = "Shanda"
			PosQ = CFrame["new"](-7859.09814, 5544.19043, -381.476196, -0.422592998, 0, .906319618, 0, 1, 0, -0.906319618, 0, -0.422592998)
			PosM = CFrame["new"](-7678.4897460938, 5566.4038085938, -497.21560668945)
			if _G["Level"] and (PosQ["Position"] - game["Players"]["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] > 10000 then
				replicated["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](-7894.6176757813, 5547.1416015625, -380.29119873047))
			end
		elseif L_172_[2] == 525 or L_172_[2] <= 549 then
			Mon = "Royal Squad"
			Qdata = 1
			Qname = "SkyExp2Quest"
			NameMon = "Royal Squad"
			PosQ = CFrame["new"](-7906.81592, 5634.6626, -1411.99194, 0, 0, -1, 0, 1, 0, 1, 0, 0)
			PosM = CFrame["new"](-7624.2524414062, 5658.1333007812, -1467.3542480469)
		elseif L_172_[2] == 550 or L_172_[2] <= 624 then
			Mon = "Royal Soldier"
			Qdata = 2
			Qname = "SkyExp2Quest"
			NameMon = "Royal Soldier"
			PosQ = CFrame["new"](-7906.81592, 5634.6626, -1411.99194, 0, 0, -1, 0, 1, 0, 1, 0, 0)
			PosM = CFrame["new"](-7836.7534179688, 5645.6640625, -1790.6236572266)
		elseif L_172_[2] == 625 or L_172_[2] <= 649 then
			Mon = "Galley Pirate"
			Qdata = 1
			Qname = "FountainQuest"
			NameMon = "Galley Pirate"
			PosQ = CFrame["new"](5259.81982, 37.3500175, 4050.0293, .087131381, 0, .996196866, 0, 1, 0, -0.996196866, 0, .087131381)
			PosM = CFrame["new"](5551.0219726562, 78.901351928711, 3930.4128417969)
		elseif L_172_[2] >= 650 then
			Mon = "Galley Captain"
			Qdata = 2
			Qname = "FountainQuest"
			NameMon = "Galley Captain"
			PosQ = CFrame["new"](5259.81982, 37.3500175, 4050.0293, .087131381, 0, .996196866, 0, 1, 0, -0.996196866, 0, .087131381)
			PosM = CFrame["new"](5441.9516601562, 42.502059936523, 4950.09375)
		end
	elseif World2 then
		if L_172_[2] == 700 or L_172_[2] <= 724 then
			Mon = "Raider"
			Qdata = 1
			Qname = "Area1Quest"
			NameMon = "Raider"
			PosQ = CFrame["new"](-429.543518, 71.7699966, 1836.18188, -0.22495985, 0, -0.974368095, 0, 1, 0, .974368095, 0, -0.22495985)
			PosM = CFrame["new"](-728.32672119141, 52.779319763184, 2345.7705078125)
		elseif L_172_[2] == 725 or L_172_[2] <= 774 then
			Mon = "Mercenary"
			Qdata = 2
			Qname = "Area1Quest"
			NameMon = "Mercenary"
			PosQ = CFrame["new"](-429.543518, 71.7699966, 1836.18188, -0.22495985, 0, -0.974368095, 0, 1, 0, .974368095, 0, -0.22495985)
			PosM = CFrame["new"](-1004.3244018555, 80.158866882324, 1424.6193847656)
		elseif L_172_[2] == 775 or L_172_[2] <= 799 then
			Mon = "Swan Pirate"
			Qdata = 1
			Qname = "Area2Quest"
			NameMon = "Swan Pirate"
			PosQ = CFrame["new"](638.43811, 71.769989, 918.282898, .139203906, 0, .99026376, 0, 1, 0, -0.99026376, 0, .139203906)
			PosM = CFrame["new"](1068.6643066406, 137.61428833008, 1322.1060791016)
		elseif L_172_[2] == 800 or L_172_[2] <= 874 then
			Mon = "Factory Staff"
			Qname = "Area2Quest"
			Qdata = 2
			NameMon = "Factory Staff"
			PosQ = CFrame["new"](632.698608, 73.1055908, 918.666321, -0.0319722369, 8.96074881e-10, -0.999488771, 1.36326533e-10, 1, 8.92172336e-10, .999488771, -1.07732087e-10, -0.0319722369)
			PosM = CFrame["new"](73.078674316406, 81.863441467285, -27.470672607422)
		elseif L_172_[2] == 875 or L_172_[2] <= 899 then
			Mon = "Marine Lieutenant"
			Qdata = 1
			Qname = "MarineQuest3"
			NameMon = "Marine Lieutenant"
			PosQ = CFrame["new"](-2440.79639, 71.7140732, -3216.06812, .866007268, 0, .500031412, 0, 1, 0, -0.500031412, 0, .866007268)
			PosM = CFrame["new"](-2821.3723144531, 75.897277832031, -3070.0891113281)
		elseif L_172_[2] == 900 or L_172_[2] <= 949 then
			Mon = "Marine Captain"
			Qdata = 2
			Qname = "MarineQuest3"
			NameMon = "Marine Captain"
			PosQ = CFrame["new"](-2440.79639, 71.7140732, -3216.06812, .866007268, 0, .500031412, 0, 1, 0, -0.500031412, 0, .866007268)
			PosM = CFrame["new"](-1861.2310791016, 80.176582336426, -3254.6975097656)
		elseif L_172_[2] == 950 or L_172_[2] <= 974 then
			Mon = "Zombie"
			Qdata = 1
			Qname = "ZombieQuest"
			NameMon = "Zombie"
			PosQ = CFrame["new"](-5497.06152, 47.5923004, -795.237061, -0.29242146, 0, -0.95628953, 0, 1, 0, .95628953, 0, -0.29242146)
			PosM = CFrame["new"](-5657.7768554688, 78.969734191895, -928.68701171875)
		elseif L_172_[2] == 975 or L_172_[2] <= 999 then
			Mon = "Vampire"
			Qdata = 2
			Qname = "ZombieQuest"
			NameMon = "Vampire"
			PosQ = CFrame["new"](-5497.06152, 47.5923004, -795.237061, -0.29242146, 0, -0.95628953, 0, 1, 0, .95628953, 0, -0.29242146)
			PosM = CFrame["new"](-6037.66796875, 32.184638977051, -1340.6597900391)
		elseif L_172_[2] == 1000 or L_172_[2] <= 1049 then
			Mon = "Snow Trooper"
			Qdata = 1
			Qname = "SnowMountainQuest"
			NameMon = "Snow Trooper"
			PosQ = CFrame["new"](609.858826, 400.119904, -5372.25928, -0.374604106, 0, .92718488, 0, 1, 0, -0.92718488, 0, -0.374604106)
			PosM = CFrame["new"](549.14733886719, 427.38705444336, -5563.6987304688)
		elseif L_172_[2] == 1050 or L_172_[2] <= 1099 then
			Mon = "Winter Warrior"
			Qdata = 2
			Qname = "SnowMountainQuest"
			NameMon = "Winter Warrior"
			PosQ = CFrame["new"](609.858826, 400.119904, -5372.25928, -0.374604106, 0, .92718488, 0, 1, 0, -0.92718488, 0, -0.374604106)
			PosM = CFrame["new"](1142.7451171875, 475.63980102539, -5199.4165039062)
		elseif L_172_[2] == 1100 or L_172_[2] <= 1124 then
			Mon = "Lab Subordinate"
			Qdata = 1
			Qname = "IceSideQuest"
			NameMon = "Lab Subordinate"
			PosQ = CFrame["new"](-6064.06885, 15.2422857, -4902.97852, .453972578, 0, -0.891015649, 0, 1, 0, .891015649, 0, .453972578)
			PosM = CFrame["new"](-5707.4716796875, 15.951709747314, -4513.3920898438)
		elseif L_172_[2] == 1125 or L_172_[2] <= 1174 then
			Mon = "Horned Warrior"
			Qdata = 2
			Qname = "IceSideQuest"
			NameMon = "Horned Warrior"
			PosQ = CFrame["new"](-6064.06885, 15.2422857, -4902.97852, .453972578, 0, -0.891015649, 0, 1, 0, .891015649, 0, .453972578)
			PosM = CFrame["new"](-6341.3666992188, 15.951770782471, -5723.162109375)
		elseif L_172_[2] == 1175 or L_172_[2] <= 1199 then
			Mon = "Magma Ninja"
			Qdata = 1
			Qname = "FireSideQuest"
			NameMon = "Magma Ninja"
			PosQ = CFrame["new"](-5428.03174, 15.0622921, -5299.43457, -0.882952213, 0, .469463557, 0, 1, 0, -0.469463557, 0, -0.882952213)
			PosM = CFrame["new"](-5449.6728515625, 76.658744812012, -5808.2006835938)
		elseif L_172_[2] == 1200 or L_172_[2] <= 1249 then
			Mon = "Lava Pirate"
			Qdata = 2
			Qname = "FireSideQuest"
			NameMon = "Lava Pirate"
			PosQ = CFrame["new"](-5428.03174, 15.0622921, -5299.43457, -0.882952213, 0, .469463557, 0, 1, 0, -0.469463557, 0, -0.882952213)
			PosM = CFrame["new"](-5213.3315429688, 49.737880706787, -4701.451171875)
		elseif L_172_[2] == 1250 or L_172_[2] <= 1274 then
			Mon = "Ship Deckhand"
			Qdata = 1
			Qname = "ShipQuest1"
			NameMon = "Ship Deckhand"
			PosQ = CFrame["new"](1037.80127, 125.092171, 32911.6016)
			PosM = CFrame["new"](1212.0111083984, 150.79205322266, 33059.24609375)
			if _G["Level"] and (PosQ["Position"] - game["Players"]["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] > 500 then
				replicated["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](923.21252441406, 126.9760055542, 32852.83203125))
			end
		elseif L_172_[2] == 1275 or L_172_[2] <= 1299 then
			Mon = "Ship Engineer"
			Qdata = 2
			Qname = "ShipQuest1"
			NameMon = "Ship Engineer"
			PosQ = CFrame["new"](1037.80127, 125.092171, 32911.6016)
			PosM = CFrame["new"](919.47863769531, 43.544013977051, 32779.96875)
			if _G["Level"] and (PosQ["Position"] - game["Players"]["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] > 500 then
				replicated["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](923.21252441406, 126.9760055542, 32852.83203125))
			end
		elseif L_172_[2] == 1300 or L_172_[2] <= 1324 then
			Mon = "Ship Steward"
			Qdata = 1
			Qname = "ShipQuest2"
			NameMon = "Ship Steward"
			PosQ = CFrame["new"](968.80957, 125.092171, 33244.125)
			PosM = CFrame["new"](919.43853759766, 129.55599975586, 33436.03515625)
			if _G["Level"] and (PosQ["Position"] - game["Players"]["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] > 500 then
				replicated["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](923.21252441406, 126.9760055542, 32852.83203125))
			end
		elseif L_172_[2] == 1325 or L_172_[2] <= 1349 then
			Mon = "Ship Officer"
			Qdata = 2
			Qname = "ShipQuest2"
			NameMon = "Ship Officer"
			PosQ = CFrame["new"](968.80957, 125.092171, 33244.125)
			PosM = CFrame["new"](1036.0179443359, 181.4390411377, 33315.7265625)
			if _G["Level"] and (PosQ["Position"] - game["Players"]["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] > 500 then
				replicated["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](923.21252441406, 126.9760055542, 32852.83203125))
			end
		elseif L_172_[2] == 1350 or L_172_[2] <= 1374 then
			Mon = "Arctic Warrior"
			Qdata = 1
			Qname = "FrostQuest"
			NameMon = "Arctic Warrior"
			PosQ = CFrame["new"](5667.6582, 26.7997818, -6486.08984, -0.933587909, 0, -0.358349502, 0, 1, 0, .358349502, 0, -0.933587909)
			PosM = CFrame["new"](5966.24609375, 62.970020294189, -6179.3828125)
			if _G["Level"] and (PosQ["Position"] - game["Players"]["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] > 1000 then
				BTP(PosM)
			end
		elseif L_172_[2] == 1375 or L_172_[2] <= 1424 then
			Mon = "Snow Lurker"
			Qdata = 2
			Qname = "FrostQuest"
			NameMon = "Snow Lurker"
			PosQ = CFrame["new"](5667.6582, 26.7997818, -6486.08984, -0.933587909, 0, -0.358349502, 0, 1, 0, .358349502, 0, -0.933587909)
			PosM = CFrame["new"](5407.0737304688, 69.194374084473, -6880.8803710938)
		elseif L_172_[2] == 1425 or L_172_[2] <= 1449 then
			Mon = "Sea Soldier"
			Qdata = 1
			Qname = "ForgottenQuest"
			NameMon = "Sea Soldier"
			PosQ = CFrame["new"](-3054.44458, 235.544281, -10142.8193, .990270376, 0, -0.13915664, 0, 1, 0, .13915664, 0, .990270376)
			PosM = CFrame["new"](-3028.2236328125, 64.674514770508, -9775.4267578125)
		elseif L_172_[2] >= 1450 then
			Mon = "Water Fighter"
			Qdata = 2
			Qname = "ForgottenQuest"
			NameMon = "Water Fighter"
			PosQ = CFrame["new"](-3054.44458, 235.544281, -10142.8193, .990270376, 0, -0.13915664, 0, 1, 0, .13915664, 0, .990270376)
			PosM = CFrame["new"](-3352.9013671875, 285.01556396484, -10534.841796875)
		end
	elseif World3 then
		if L_172_[2] == 1500 or L_172_[2] <= 1524 then
			Mon = "Pirate Millionaire"
			Qdata = 1
			Qname = "PiratePortQuest"
			NameMon = "Pirate Millionaire"
			PosQ = CFrame["new"](-712.82727050781, 98.577049255371, 5711.9541015625)
			PosM = CFrame["new"](-712.82727050781, 98.577049255371, 5711.9541015625)
		elseif L_172_[2] == 1525 or L_172_[2] <= 1574 then
			Mon = "Pistol Billionaire"
			Qdata = 2
			Qname = "PiratePortQuest"
			NameMon = "Pistol Billionaire"
			PosQ = CFrame["new"](-723.43316650391, 147.42906188965, 5931.9931640625)
			PosM = CFrame["new"](-723.43316650391, 147.42906188965, 5931.9931640625)
		elseif L_172_[2] == 1575 or L_172_[2] <= 1599 then
			Mon = "Dragon Crew Warrior"
			Qdata = 1
			Qname = "DragonCrewQuest"
			NameMon = "Dragon Crew Warrior"
			PosQ = CFrame["new"](6735.12061, 127.107239, -711.085754, -0.474887252, .0169004519, -0.879884422, -0.00234961393, .999787629, .020471612, .880043507, .0117890798, -0.474746734)
			PosM = CFrame["new"](6735.12061, 127.107239, -711.085754, -0.474887252, .0169004519, -0.879884422, -0.00234961393, .999787629, .020471612, .880043507, .0117890798, -0.474746734)
		elseif L_172_[2] == 1600 or L_172_[2] <= 1624 then
			Mon = "Dragon Crew Archer"
			Qname = "DragonCrewQuest"
			Qdata = 2
			NameMon = "Dragon Crew Archer"
			PosQ = CFrame["new"](6955.8974609375, 546.66589355469, 309.04013061523)
			PosM = CFrame["new"](6955.8974609375, 546.66589355469, 309.04013061523)
		elseif L_172_[2] == 1625 or L_172_[2] <= 1649 then
			Mon = "Hydra Enforcer"
			Qname = "VenomCrewQuest"
			Qdata = 1
			NameMon = "Hydra Enforcer"
			PosQ = CFrame["new"](4620.6157226562, 1002.2954711914, 399.08688354492)
			PosM = CFrame["new"](4620.6157226562, 1002.2954711914, 399.08688354492)
		elseif L_172_[2] == 1650 or L_172_[2] <= 1699 then
			Mon = "Venomous Assailant"
			Qname = "VenomCrewQuest"
			Qdata = 2
			NameMon = "Venomous Assailant"
			PosQ = CFrame["new"](4697.5918, 1100.65137, 946.401978, .579397917, -4.19689783e-10, .81504482, -1.49287818e-10, 1, 6.21053986e-10, -0.81504482, -4.81513662e-10, .579397917)
			PosM = CFrame["new"](4697.5918, 1100.65137, 946.401978, .579397917, -4.19689783e-10, .81504482, -1.49287818e-10, 1, 6.21053986e-10, -0.81504482, -4.81513662e-10, .579397917)
		elseif L_172_[2] == 1700 or L_172_[2] <= 1724 then
			Mon = "Marine Commodore"
			Qdata = 1
			Qname = "MarineTreeIsland"
			NameMon = "Marine Commodore"
			PosQ = CFrame["new"](2180.54126, 27.8156815, -6741.5498, -0.965929747, 0, .258804798, 0, 1, 0, -0.258804798, 0, -0.965929747)
			PosM = CFrame["new"](2286.0078125, 73.133918762207, -7159.8090820312)
		elseif L_172_[2] == 1725 or L_172_[2] <= 1774 then
			Mon = "Marine Rear Admiral"
			NameMon = "Marine Rear Admiral"
			Qname = "MarineTreeIsland"
			Qdata = 2
			PosQ = CFrame["new"](2179.98828125, 28.731239318848, -6740.0551757813)
			PosM = CFrame["new"](3656.7736816406, 160.52406311035, -7001.5986328125)
		elseif L_172_[2] == 1775 or L_172_[2] <= 1799 then
			Mon = "Fishman Raider"
			Qdata = 1
			Qname = "DeepForestIsland3"
			NameMon = "Fishman Raider"
			PosQ = CFrame["new"](-10581.6563, 330.872955, -8761.18652, -0.882952213, 0, .469463557, 0, 1, 0, -0.469463557, 0, -0.882952213)
			PosM = CFrame["new"](-10407.526367188, 331.76263427734, -8368.5166015625)
		elseif L_172_[2] == 1800 or L_172_[2] <= 1824 then
			Mon = "Fishman Captain"
			Qdata = 2
			Qname = "DeepForestIsland3"
			NameMon = "Fishman Captain"
			PosQ = CFrame["new"](-10581.6563, 330.872955, -8761.18652, -0.882952213, 0, .469463557, 0, 1, 0, -0.469463557, 0, -0.882952213)
			PosM = CFrame["new"](-10994.701171875, 352.38140869141, -9002.1103515625)
		elseif L_172_[2] == 1825 or L_172_[2] <= 1849 then
			Mon = "Forest Pirate"
			Qdata = 1
			Qname = "DeepForestIsland"
			NameMon = "Forest Pirate"
			PosQ = CFrame["new"](-13234.04, 331.488495, -7625.40137, .707134247, 0, -0.707079291, 0, 1, 0, .707079291, 0, .707134247)
			PosM = CFrame["new"](-13274.478515625, 332.37814331055, -7769.5805664062)
		elseif L_172_[2] == 1850 or L_172_[2] <= 1899 then
			Mon = "Mythological Pirate"
			Qdata = 2
			Qname = "DeepForestIsland"
			NameMon = "Mythological Pirate"
			PosQ = CFrame["new"](-13234.04, 331.488495, -7625.40137, .707134247, 0, -0.707079291, 0, 1, 0, .707079291, 0, .707134247)
			PosM = CFrame["new"](-13680.607421875, 501.08154296875, -6991.189453125)
		elseif L_172_[2] == 1900 or L_172_[2] <= 1924 then
			Mon = "Jungle Pirate"
			Qdata = 1
			Qname = "DeepForestIsland2"
			NameMon = "Jungle Pirate"
			PosQ = CFrame["new"](-12680.3818, 389.971039, -9902.01953, -0.0871315002, 0, .996196866, 0, 1, 0, -0.996196866, 0, -0.0871315002)
			PosM = CFrame["new"](-12256.16015625, 331.73828125, -10485.836914062)
		elseif L_172_[2] == 1925 or L_172_[2] <= 1974 then
			Mon = "Musketeer Pirate"
			Qdata = 2
			Qname = "DeepForestIsland2"
			NameMon = "Musketeer Pirate"
			PosQ = CFrame["new"](-12680.3818, 389.971039, -9902.01953, -0.0871315002, 0, .996196866, 0, 1, 0, -0.996196866, 0, -0.0871315002)
			PosM = CFrame["new"](-13457.904296875, 391.54565429688, -9859.177734375)
		elseif L_172_[2] == 1975 or L_172_[2] <= 1999 then
			Mon = "Reborn Skeleton"
			Qdata = 1
			Qname = "HauntedQuest1"
			NameMon = "Reborn Skeleton"
			PosQ = CFrame["new"](-9479.2168, 141.215088, 5566.09277, 0, 0, 1, 0, 1, 0, -1, 0, 0)
			PosM = CFrame["new"](-8763.7236328125, 165.72299194336, 6159.8618164062)
		elseif L_172_[2] == 2000 or L_172_[2] <= 2024 then
			Mon = "Living Zombie"
			Qdata = 2
			Qname = "HauntedQuest1"
			NameMon = "Living Zombie"
			PosQ = CFrame["new"](-9479.2168, 141.215088, 5566.09277, 0, 0, 1, 0, 1, 0, -1, 0, 0)
			PosM = CFrame["new"](-10144.131835938, 138.6266784668, 5838.0888671875)
		elseif L_172_[2] == 2025 or L_172_[2] <= 2049 then
			Mon = "Demonic Soul"
			Qdata = 1
			Qname = "HauntedQuest2"
			NameMon = "Demonic Soul"
			PosQ = CFrame["new"](-9516.99316, 172.017181, 6078.46533, 0, 0, -1, 0, 1, 0, 1, 0, 0)
			PosM = CFrame["new"](-9505.8720703125, 172.10482788086, 6158.9931640625)
		elseif L_172_[2] == 2050 or L_172_[2] <= 2074 then
			Mon = "Possessed Mummy"
			Qdata = 2
			Qname = "HauntedQuest2"
			NameMon = "Possessed Mummy"
			PosQ = CFrame["new"](-9516.99316, 172.017181, 6078.46533, 0, 0, -1, 0, 1, 0, 1, 0, 0)
			PosM = CFrame["new"](-9582.0224609375, 6.2515273094177, 6205.478515625)
		elseif L_172_[2] == 2075 or L_172_[2] <= 2099 then
			Mon = "Peanut Scout"
			Qdata = 1
			Qname = "NutsIslandQuest"
			NameMon = "Peanut Scout"
			PosQ = CFrame["new"](-2104.3908691406, 38.104167938232, -10194.21875, 0, 0, -1, 0, 1, 0, 1, 0, 0)
			PosM = CFrame["new"](-2143.2419433594, 47.721984863281, -10029.995117188)
		elseif L_172_[2] == 2100 or L_172_[2] <= 2124 then
			Mon = "Peanut President"
			Qdata = 2
			Qname = "NutsIslandQuest"
			NameMon = "Peanut President"
			PosQ = CFrame["new"](-2104.3908691406, 38.104167938232, -10194.21875, 0, 0, -1, 0, 1, 0, 1, 0, 0)
			PosM = CFrame["new"](-1859.3540039062, 38.103168487549, -10422.4296875)
		elseif L_172_[2] == 2125 or L_172_[2] <= 2149 then
			Mon = "Ice Cream Chef"
			Qdata = 1
			Qname = "IceCreamIslandQuest"
			NameMon = "Ice Cream Chef"
			PosQ = CFrame["new"](-820.64825439453, 65.819526672363, -10965.795898438, 0, 0, -1, 0, 1, 0, 1, 0, 0)
			PosM = CFrame["new"](-872.24658203125, 65.81957244873, -10919.95703125)
		elseif L_172_[2] == 2150 or L_172_[2] <= 2199 then
			Mon = "Ice Cream Commander"
			Qdata = 2
			Qname = "IceCreamIslandQuest"
			NameMon = "Ice Cream Commander"
			PosQ = CFrame["new"](-820.64825439453, 65.819526672363, -10965.795898438, 0, 0, -1, 0, 1, 0, 1, 0, 0)
			PosM = CFrame["new"](-558.06103515625, 112.04895782471, -11290.774414062)
		elseif L_172_[2] == 2200 or L_172_[2] <= 2224 then
			Mon = "Cookie Crafter"
			Qdata = 1
			Qname = "CakeQuest1"
			NameMon = "Cookie Crafter"
			PosQ = CFrame["new"](-2021.32007, 37.7982254, -12028.7295, .957576931, -8.80302053e-08, .288177818, 6.9301187e-08, 1, 7.51931211e-08, -0.288177818, -5.2032135e-08, .957576931)
			PosM = CFrame["new"](-2374.13671875, 37.798263549805, -12125.30859375)
		elseif L_172_[2] == 2225 or L_172_[2] <= 2249 then
			Mon = "Cake Guard"
			Qdata = 2
			Qname = "CakeQuest1"
			NameMon = "Cake Guard"
			PosQ = CFrame["new"](-2021.32007, 37.7982254, -12028.7295, .957576931, -8.80302053e-08, .288177818, 6.9301187e-08, 1, 7.51931211e-08, -0.288177818, -5.2032135e-08, .957576931)
			PosM = CFrame["new"](-1598.3070068359, 43.773197174072, -12244.581054688)
		elseif L_172_[2] == 2250 or L_172_[2] <= 2274 then
			Mon = "Baking Staff"
			Qdata = 1
			Qname = "CakeQuest2"
			NameMon = "Baking Staff"
			PosQ = CFrame["new"](-1927.91602, 37.7981339, -12842.5391, -0.96804446, 4.22142143e-08, .250778586, 4.74911062e-08, 1, 1.49904711e-08, -0.250778586, 2.64211941e-08, -0.96804446)
			PosM = CFrame["new"](-1887.8099365234, 77.618507385254, -12998.350585938)
		elseif L_172_[2] == 2275 or L_172_[2] <= 2299 then
			Mon = "Head Baker"
			Qdata = 2
			Qname = "CakeQuest2"
			NameMon = "Head Baker"
			PosQ = CFrame["new"](-1927.91602, 37.7981339, -12842.5391, -0.96804446, 4.22142143e-08, .250778586, 4.74911062e-08, 1, 1.49904711e-08, -0.250778586, 2.64211941e-08, -0.96804446)
			PosM = CFrame["new"](-2216.1882324219, 82.884521484375, -12869.293945312)
		elseif L_172_[2] == 2300 or L_172_[2] <= 2324 then
			Mon = "Cocoa Warrior"
			Qdata = 1
			Qname = "ChocQuest1"
			NameMon = "Cocoa Warrior"
			PosQ = CFrame["new"](233.22836303711, 29.876001358032, -12201.233398438)
			PosM = CFrame["new"](-21.553283691406, 80.574996948242, -12352.387695313)
		elseif L_172_[2] == 2325 or L_172_[2] <= 2349 then
			Mon = L_1_[2]({
				"Chocolate Bar Battle";
				"r"
			})
			Qdata = 2
			Qname = "ChocQuest1"
			NameMon = L_1_[2]({
				"Chocolate Bar Battle",
				"r"
			})
			PosQ = CFrame["new"](233.22836303711, 29.876001358032, -12201.233398438)
			PosM = CFrame["new"](582.59057617188, 77.188095092773, -12463.162109375)
		elseif L_172_[2] == 2350 or L_172_[2] <= 2374 then
			Mon = "Sweet Thief"
			Qdata = 1
			Qname = "ChocQuest2"
			NameMon = "Sweet Thief"
			PosQ = CFrame["new"](150.50663757324, 30.693693161011, -12774.502929688)
			PosM = CFrame["new"](165.1884765625, 76.058853149414, -12600.836914062)
		elseif L_172_[2] == 2375 or L_172_[2] <= 2399 then
			Mon = "Candy Rebel"
			Qdata = 2
			Qname = "ChocQuest2"
			NameMon = "Candy Rebel"
			PosQ = CFrame["new"](150.50663757324, 30.693693161011, -12774.502929688)
			PosM = CFrame["new"](134.86563110352, 77.247680664062, -12876.547851562)
		elseif L_172_[2] == 2400 or L_172_[2] <= 2449 then
			Mon = "Candy Pirate"
			Qdata = 1
			Qname = "CandyQuest1"
			NameMon = "Candy Pirate"
			PosQ = CFrame["new"](-1150.0400390625, 20.378934860229, -14446.334960938)
			PosM = CFrame["new"](-1310.5003662109, 26.016523361206, -14562.404296875)
		elseif L_172_[2] == 2450 or L_172_[2] <= 2474 then
			Mon = "Isle Outlaw"
			Qdata = 1
			Qname = "TikiQuest1"
			NameMon = "Isle Outlaw"
			PosQ = CFrame["new"](-16548.8164, 55.6059914, -172.8125, .213092566, 0, -0.977032006, 0, 1, 0, .977032006, 0, .213092566)
			PosM = CFrame["new"](-16479.900390625, 226.6117401123, -300.31143188477)
		elseif L_172_[2] == 2475 or L_172_[2] <= 2499 then
			Mon = "Island Boy"
			Qdata = 2
			Qname = "TikiQuest1"
			NameMon = "Island Boy"
			PosQ = CFrame["new"](-16548.8164, 55.6059914, -172.8125, .213092566, 0, -0.977032006, 0, 1, 0, .977032006, 0, .213092566)
			PosM = CFrame["new"](-16849.396484375, 192.86505126953, -150.78532409668)
		elseif L_172_[2] == 2500 or L_172_[2] <= 2524 then
			Mon = "Sun-kissed Warrior"
			Qdata = 1
			Qname = "TikiQuest2"
			NameMon = "kissed Warrior"
			PosM = CFrame["new"](-16347, 64, 984)
			PosQ = CFrame["new"](-16538, 55, 1049)
		elseif L_172_[2] == 2525 or L_172_[2] <= 2550 then
			Mon = "Isle Champion"
			Qdata = 2
			Qname = "TikiQuest2"
			NameMon = "Isle Champion"
			PosQ = CFrame["new"](-16541.0215, 57.3082275, 1051.46118, .0410757065, 0, -0.999156058, 0, 1, 0, .999156058, 0, .0410757065)
			PosM = CFrame["new"](-16602.1015625, 130.38734436035, 1087.2456054688)
		elseif L_172_[2] >= 2551 and L_172_[2] <= 2574 then
			Mon = "Serpent Hunter"
			Qdata = 1
			Qname = "TikiQuest3"
			NameMon = "Serpent Hunter"
			PosQ = CFrame["new"](-16679.4785, 176.7473, 1474.3995)
			PosM = CFrame["new"](-16679.4785, 176.7473, 1474.3995)
		elseif L_172_[2] >= 2575 and L_172_[2] <= 2599 then
			Mon = "Skull Slayer"
			Qdata = 2
			Qname = "TikiQuest3"
			NameMon = "Skull Slayer"
			PosQ = CFrame["new"](-16759.5898, 71.2837, 1595.3399)
			PosM = CFrame["new"](-16759.5898, 71.2837, 1595.3399)
		elseif L_172_[2] >= 2600 and L_172_[2] <= 2624 then
			Mon = "Reef Bandit"
			Qdata = 1
			Qname = "SubmergedQuest1"
			NameMon = "Reef Bandit"
			PosQ = CFrame["new"](10882.264, -2086.322, 10034.226)
			PosM = CFrame["new"](10736.6191, -2087.8439, 9338.4882)
		elseif L_172_[2] >= 2625 and L_172_[2] <= 2649 then
			Mon = "Coral Pirate"
			Qdata = 2
			Qname = "SubmergedQuest1"
			NameMon = "Coral Pirate"
			PosQ = CFrame["new"](10882.264, -2086.322, 10034.226)
			PosM = CFrame["new"](10965.1025, -2158.8842, 9177.2597)
		elseif L_172_[2] >= 2650 and L_172_[2] <= 2674 then
			Mon = "Sea Chanter"
			Qdata = 1
			Qname = "SubmergedQuest2"
			NameMon = "Sea Chanter"
			PosQ = CFrame["new"](10882.264, -2086.322, 10034.226)
			PosM = CFrame["new"](10621.0342, -2087.844, 10102.0332)
		elseif L_172_[2] >= 2675 and L_172_[2] <= 2699 then
			Mon = "Ocean Prophet"
			Qdata = 2
			Qname = "SubmergedQuest2"
			NameMon = "Ocean Prophet"
			PosQ = CFrame["new"](10882.264, -2086.322, 10034.226)
			PosM = CFrame["new"](11056.1445, -2001.6717, 10117.4493)
		elseif L_172_[2] >= 2700 and L_172_[2] <= 2724 then
			Mon = "High Disciple"
			Qdata = 1
			Qname = "SubmergedQuest3"
			NameMon = "High Disciple"
			PosQ = CFrame["new"](9636.52441, -1992.19507, 9609.52832)
			PosM = CFrame["new"](9828.087890625, -1940.9089355469, 9693.0634765625)
		elseif L_172_[2] >= 2725 then
			Mon = "Grand Devotee"
			Qdata = 2
			Qname = "SubmergedQuest3"
			NameMon = "Grand Devotee"
			PosQ = CFrame["new"](9636.52441, -1992.19507, 9609.52832)
			PosM = CFrame["new"](9557.5849609375, -1928.0404052734, 9859.1826171875)
		end
	end
end
MaterialMon = function(L_170_arg0)
	MMon, MPos, SP = nil, nil, "Default"
	SelectMaterial = L_170_arg0 or (getgenv())["SelectMaterial"] or _G["SelectMaterial"]
	if not SelectMaterial then return end
	local L_173_ = {}
	L_173_[2] = game["Players"]["LocalPlayer"]
	L_173_[1] = L_173_[2]["Character"] and L_173_[2]["Character"]:FindFirstChild("HumanoidRootPart")
	if not L_173_[1] then
		return
	end
	shouldRequestEntrance = function(L_174_arg0, L_175_arg1)
		local L_176_ = {}
		L_176_[4], L_176_[1] = L_174_arg0, L_175_arg1
		L_176_[2] = (L_173_[1]["Position"] - L_176_[4])["Magnitude"]
		-- requestEntrance only works near the portal door: fly there first, never invoke from 10,000+ studs every tick
		if L_176_[2] <= 150 and (not MPos or (MPos["Position"] - L_173_[1]["Position"])["Magnitude"] > 400) then
			if os.clock() - (L_1_["_lastReqEntrance"] or 0) >= 3 then
				L_1_["_lastReqEntrance"] = os.clock()
				pcall(function() replicated["Remotes"]["CommF_"]:InvokeServer("requestEntrance", L_176_[4]) end)
			end
		end
	end
	if World1 then
		if SelectMaterial == "Angel Wings" then
			local L_177_ = {}
			MMon = {
				"Shanda",
				"Royal Squad",
				"Royal Soldier";
				"Wysper",
				"Thunder God"
			}
			MPos = CFrame["new"](-4698, 845, -1912)
			SP = "Default"
			L_177_[1] = Vector3["new"](-4607.82275, 872.54248, -1667.55688)
			shouldRequestEntrance(L_177_[1], 10000)
		elseif SelectMaterial == L_1_[2]({
			"Leather + Scrap Meta";
			"l"
		}) then
			MMon = {
				"Brute",
				"Pirate"
			}
			MPos = CFrame["new"](-1145, 15, 4350)
			SP = "Default"
		elseif SelectMaterial == "Magma Ore" then
			MMon = {
				"Military Soldier";
				"Military Spy";
				"Magma Admiral"
			}
			MPos = CFrame["new"](-5815, 84, 8820)
			SP = "Default"
		elseif SelectMaterial == "Fish Tail" then
			local L_178_ = {}
			MMon = {
				"Fishman Warrior",
				"Fishman Commando";
				"Fishman Lord"
			}
			MPos = CFrame["new"](61123, 19, 1569)
			SP = "Default"
			L_178_[1] = Vector3["new"](61163.8515625, 5.342342376709, 1819.7841796875)
			shouldRequestEntrance(L_178_[1], 17000)
		end
	elseif World2 then
		if SelectMaterial == L_1_[2]({
			"Leather + Scrap Meta";
			"l"
		}) then
			MMon = {
				"Marine Captain"
			}
			MPos = CFrame["new"](-2010.5059814453, 73.001159667969, -3326.6208496094)
			SP = "Default"
		elseif SelectMaterial == "Magma Ore" then
			MMon = {
				"Magma Ninja",
				"Lava Pirate"
			}
			MPos = CFrame["new"](-5428, 78, -5959)
			SP = "Default"
		elseif SelectMaterial == "Ectoplasm" then
			local L_179_ = {}
			MMon = {
				"Ship Deckhand",
				"Ship Engineer",
				"Ship Steward",
				"Ship Officer"
			}
			MPos = CFrame["new"](911.35827636719, 125.95812988281, 33159.5390625)
			SP = "Default"
			L_179_[1] = Vector3["new"](61163.8515625, 5.342342376709, 1819.7841796875)
			shouldRequestEntrance(L_179_[1], 18000)
		elseif SelectMaterial == "Mystic Droplet" then
			MMon = {
				"Water Fighter"
			}
			MPos = CFrame["new"](-3385, 239, -10542)
			SP = "Default"
		elseif SelectMaterial == "Radioactive Material" then
			MMon = {
				"Factory Staff"
			}
			MPos = CFrame["new"](295, 73, -56)
			SP = "Default"
		elseif SelectMaterial == "Vampire Fang" then
			MMon = {
				"Vampire"
			}
			MPos = CFrame["new"](-6033, 7, -1317)
			SP = "Default"
		end
	elseif World3 then
		if SelectMaterial == "Scrap Metal" then
			MMon = {
				"Jungle Pirate",
				"Forest Pirate"
			}
			MPos = CFrame["new"](-11975.78515625, 331.77340698242, -10620.030273438)
			SP = "Default"
		elseif SelectMaterial == "Fish Tail" then
			MMon = {
				"Fishman Raider",
				"Fishman Captain"
			}
			MPos = CFrame["new"](-10993, 332, -8940)
			SP = "Default"
		elseif SelectMaterial == "Conjured Cocoa" then
			MMon = {
				L_1_[2]({
					"Chocolate Bar Battle",
					"r"
				}),
				"Cocoa Warrior"
			}
			MPos = CFrame["new"](620.63446044922, 78.936447143555, -12581.369140625)
			SP = "Default"
		elseif SelectMaterial == "Dragon Scale" then
			MMon = {
				"Dragon Crew Archer";
				"Dragon Crew Warrior"
			}
			MPos = CFrame["new"](6594, 383, 139)
			SP = "Default"
		elseif SelectMaterial == "Gunpowder" then
			MMon = {
				"Pistol Billionaire"
			}
			MPos = CFrame["new"](-84.855690002441, 85.620613098145, 6132.0087890625)
			SP = "Default"
		elseif SelectMaterial == "Mini Tusk" then
			MMon = {
				"Mythological Pirate"
			}
			MPos = CFrame["new"](-13545, 470, -6917)
			SP = "Default"
		elseif SelectMaterial == "Demonic Wisp" then
			MMon = {
				"Demonic Soul"
			}
			MPos = CFrame["new"](-9495.6806640625, 453.58624267578, 5977.3486328125)
			SP = "Default"
		end
	end
end
QuestNeta = function()
	local L_180_ = {}
	L_180_[2] = QuestCheck()
	return {
		[1] = Mon,
		[2] = Qdata;
		[3] = Qname,
		[4] = PosM;
		[5] = NameMon,
		[6] = PosQ
	}
end
-- ===================== REDZ UI & NEXUS STELLA LOGO =====================
CoreGui = game:GetService("CoreGui")
HttpService = game:GetService("HttpService")
UserInputService = game:GetService("UserInputService")

local REDZ_URL = "https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/NexusStella/RedzUI.lua"
local OFFICIAL_REDZ_URL = "https://raw.githubusercontent.com/nhat0258/Redz-UI-Library/main/Main.lua"
local USING_PATCHED_REDZ = false

pcall(function()
	if makefolder and isfolder and not isfolder("RedzConfig") then makefolder("RedzConfig") end
end)

local function LoadRedz()
	local ok, lib = pcall(function()
		return loadstring(game:HttpGet(REDZ_URL))()
	end)
	if ok and type(lib) == "table" and type(lib.MakeWindow) == "function" then
		USING_PATCHED_REDZ = true
		return lib
	end
	-- Fallback: official Redz V5 (treats SaveFolder as a FILE path, so pass a .json file inside RedzConfig)
	local official = loadstring(game:HttpGet(OFFICIAL_REDZ_URL))()
	local origMakeWindow = official.MakeWindow
	official.MakeWindow = function(self, configs)
		configs = configs or {}
		if configs.SaveFolder == "RedzConfig" then
			configs.SaveFolder = "RedzConfig/NexusStella.json"
		end
		local win = origMakeWindow(self, configs)
		local visible = true
		win.IsVisible = function() return visible end
		win.SetVisible = function(_, state)
			state = not not state
			if state ~= visible then
				visible = state
				pcall(function() win:Minimize() end)
			end
		end
		return win
	end
	return official
end

RedzLib = LoadRedz()
L_1_[16] = RedzLib

WindowName = "Nexus Stella ⭐"
Window = RedzLib:MakeWindow({
	Title = WindowName,
	SubTitle = "By nhat0258",
	SaveFolder = "RedzConfig"
})
L_1_[38] = Window

do
	local _origMakeTab = Window.MakeTab
	Window.MakeTab = function(self, ...)
		local tab = _origMakeTab(self, ...)
		if type(tab) == "table" and type(tab.AddToggle) == "function" and not tab.__nexusStopHook then
			tab.__nexusStopHook = true
			local _origAddToggle = tab.AddToggle
			tab.AddToggle = function(tSelf, cfg)
				if type(cfg) == "table" then
					local userCb = cfg.Callback or cfg[6]
					local pendingInit = true
					cfg.Callback = function(val, ...)
						local wasInit = pendingInit
						pendingInit = false
						L_1_["_cbIsInit"] = wasInit
						if userCb then userCb(val, ...) end
						L_1_["_cbIsInit"] = false
						if val == false then
							local mv = L_1_["Move"]
							if mv and not mv.Closed then
								if not mv.IsAnyFarmFlagOn() then
									if mv.ActiveTarget then mv:StopFlight("Toggle OFF (no farm active)") end
									table["clear"](L_1_["MagnetTargets"])
								elseif mv.ActiveTarget then
									mv.OneShot = false
								end
							end
						end
					end
				end
				return _origAddToggle(tSelf, cfg)
			end
		end
		return tab
	end
end

Settings = {
	UIHidden = false,
	LogoX = 0.1,
	LogoY = 0.1,
}

local SETTINGS_FILE = "RedzConfig/NexusUI.json"
pcall(function()
	if makefolder and not isfolder("RedzConfig") then makefolder("RedzConfig") end
end)

function SaveSettings()
	pcall(function()
		if writefile then
			writefile(SETTINGS_FILE, HttpService:JSONEncode(Settings))
		end
	end)
end

function LoadSettings()
	pcall(function()
		if isfile and readfile and isfile(SETTINGS_FILE) then
			local data = HttpService:JSONDecode(readfile(SETTINGS_FILE))
			if type(data) == "table" then
				for k, v in pairs(data) do
					Settings[k] = v
				end
			end
		end
	end)
end
LoadSettings()

local function ResolveGuiParent()
	if type(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and hui then return hui end
	end
	local okCore = pcall(function()
		local f = Instance.new("Folder")
		f.Parent = CoreGui
		f:Destroy()
	end)
	if okCore then return CoreGui end
	return plr:WaitForChild("PlayerGui")
end

local function SetWindowVisible(visible)
	Settings.UIHidden = not visible
	if type(Window.SetVisible) == "function" then
		Window:SetVisible(visible)
	else
		local redzGui = Window.ScreenGui or CoreGui:FindFirstChild("redz Library V5")
		if redzGui then
			redzGui.Enabled = visible
		end
	end
	SaveSettings()
end

function ToggleUI()
	SetWindowVisible(Settings.UIHidden == true)
end

function CreateLogo()
	local guiParent = ResolveGuiParent()
	if guiParent:FindFirstChild("NexusLogoGui") then
		guiParent:FindFirstChild("NexusLogoGui"):Destroy()
	end
	if CoreGui:FindFirstChild("NexusLogoGui") then
		CoreGui:FindFirstChild("NexusLogoGui"):Destroy()
	end

	local ScreenGui = Instance.new("ScreenGui")
	ScreenGui.Name = "NexusLogoGui"
	ScreenGui.ResetOnSpawn = false
	ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	ScreenGui.DisplayOrder = 10000
	if syn and type(syn.protect_gui) == "function" then
		pcall(syn.protect_gui, ScreenGui)
	end
	ScreenGui.Parent = guiParent
	L_1_["LogoGui"] = ScreenGui

	local LogoButton = Instance.new("ImageButton")
	LogoButton.Name = "Logo"
	LogoButton.Parent = ScreenGui
	LogoButton.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	LogoButton.BackgroundTransparency = 0.25
	LogoButton.Position = UDim2.new(tonumber(Settings.LogoX) or 0.1, 0, tonumber(Settings.LogoY) or 0.1, 0)
	LogoButton.Size = UDim2.new(0, 50, 0, 50)
	LogoButton.Active = true
	LogoButton.AutoButtonColor = true
	LogoButton.Image = "rbxassetid://13347535978"

	local UICorner = Instance.new("UICorner")
	UICorner.CornerRadius = UDim.new(0, 12)
	UICorner.Parent = LogoButton

	local UIStroke = Instance.new("UIStroke")
	UIStroke.Parent = LogoButton
	UIStroke.Color = Color3.fromRGB(255, 255, 255)
	UIStroke.Thickness = 1
	UIStroke.Transparency = 0.5

	task.spawn(function()
		local ok, imgAsset = pcall(function()
			if not (isfile and writefile and getcustomasset) then return nil end
			local fileName = "RedzConfig/NexusLogo_ATx.png"
			local url = "https://raw.githubusercontent.com/nguyennhlat2004/Roblox-Api/main/ATx.png"
			if not isfile(fileName) then
				writefile(fileName, game:HttpGet(url))
			end
			return getcustomasset(fileName)
		end)
		if ok and imgAsset and ScreenGui.Parent then
			LogoButton.Image = imgAsset
		end
	end)

	-- Smooth drag (mouse + touch) with click-vs-drag threshold
	local dragging, dragInput, dragStart, startPos, moved = false, nil, nil, nil, false
	LogoButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			moved = false
			dragStart = input.Position
			startPos = LogoButton.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					if moved then
						Settings.LogoX = LogoButton.Position.X.Scale
						Settings.LogoY = LogoButton.Position.Y.Scale
						SaveSettings()
					end
				end
			end)
		end
	end)
	LogoButton.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and input == dragInput and dragStart and startPos then
			local delta = input.Position - dragStart
			if math.abs(delta.X) + math.abs(delta.Y) > 6 then
				moved = true
			end
			if moved then
				LogoButton.Position = UDim2.new(
					startPos.X.Scale, startPos.X.Offset + delta.X,
					startPos.Y.Scale, startPos.Y.Offset + delta.Y
				)
			end
		end
	end)

	LogoButton.MouseButton1Click:Connect(function()
		if moved then return end
		ToggleUI()
	end)
end

CreateLogo()
if Settings.UIHidden then
	task.defer(SetWindowVisible, false)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not gameProcessed and input.KeyCode == Enum.KeyCode.RightControl then
		ToggleUI()
	end
end)

RedzLib.OnClose = function()
	shouldTween = false
	(getgenv())["OnFarm"] = false
	if L_1_["LogoGui"] then pcall(function() L_1_["LogoGui"]:Destroy() end) end
	pcall(ShutdownMovement)
end

pcall(function()
	(getgenv()).NexusStellaCleanup = RedzLib.OnClose;
	(getgenv()).NexusStella = {
		Window = Window,
		RedzLib = RedzLib,
		Settings = Settings,
		ToggleUI = ToggleUI,
		SetVisible = SetWindowVisible,
		SaveSettings = SaveSettings,
		Move = L_1_["Move"],
		FlyToAndWait = FlyToAndWait,
		StopMovement = StopMovement,
		GetBoneCount = GetBoneCount,
		IsRaidActive = IsRaidActive,
		GetEnemyRoot = L_1_["GetEnemyRoot"],
		GetEnemyHP = L_1_["GetEnemyHP"],
		GetSeaSurfaceY = L_1_["GetSeaSurfaceY"],
		ShrinkHitbox = L_1_["ShrinkHitbox"],
		NearPos = L_1_["NearPos"],
		OwnsItem = L_1_["OwnsItem"],
		GetToolMastery = L_1_["GetToolMastery"],
		TrainWithWeapon = L_1_["TrainWithWeapon"],
		StopTraining = L_1_["StopTraining"],
	}
end)
-- =================== END REDZ UI & NEXUS STELLA LOGO ===================
L_1_[93] = {
	["Info"] = L_1_[38]:MakeTab({
		["Title"] = "Tab Home";
		["Icon"] = "Info"
	});
	["Main"] = L_1_[38]:MakeTab({
		["Title"] = "Tab Farming";
		["Icon"] = L_1_[2]({
			"rbxassetid://7733960";
			"981"
		})
	}),
	["Settings"] = L_1_[38]:MakeTab({
		["Title"] = "Tab Setting",
		["Icon"] = L_1_[2]({
			"rbxassetid://7734053";
			"495"
		})
	});
	["Fish"] = L_1_[38]:MakeTab({
		["Title"] = "Tab Fishing";
		["Icon"] = L_1_[2]({
			"rbxassetid://1276640";
			"59821666"
		})
	}),
	["Quests"] = L_1_[38]:MakeTab({
		["Title"] = "Tab Quest And Item";
		["Icon"] = L_1_[2]({
			"rbxassetid://1307562",
			"2619"
		})
	}),
	["SeaEvent"] = L_1_[38]:MakeTab({
		["Title"] = "Tab Sea Event";
		["Icon"] = "waves"
	});
	["Race"] = L_1_[38]:MakeTab({
		["Title"] = "Tab Mirage And Race",
		["Icon"] = L_1_[2]({
			"rbxassetid://1116288",
			"9532"
		})
	}),
	["Prehistoric"] = L_1_[38]:MakeTab({
		["Title"] = "Tab Volcano Event";
		["Icon"] = "tent"
	}),
	["Esp"] = L_1_[38]:MakeTab({
		["Title"] = "Tab Stats And Esp";
		["Icon"] = L_1_[2]({
			"rbxassetid://7040410";
			"130"
		})
	});
	["Raids"] = L_1_[38]:MakeTab({
		["Title"] = "Tab Fruit And Raid";
		["Icon"] = L_1_[2]({
			"rbxassetid://1115598";
			"6081"
		})
	}),
	["Combat"] = L_1_[38]:MakeTab({
		["Title"] = "Tab Local Player",
		["Icon"] = L_1_[2]({
			"rbxassetid://1307565",
			"1575"
		})
	}),
	["Travel"] = L_1_[38]:MakeTab({
		["Title"] = "Tab Teleport";
		["Icon"] = "locate"
	});
	["Shop"] = L_1_[38]:MakeTab({
		["Title"] = "Tab Shopping";
		["Icon"] = L_1_[2]({
			"rbxassetid://6031265",
			"976"
		})
	}),
	["Misc"] = L_1_[38]:MakeTab({
		["Title"] = "Tab Miscellaneous",
		["Icon"] = L_1_[2]({
			"rbxassetid://1070978",
			"3577"
		})
	})
}
L_1_[93]["Info"]:AddSection("Information")
L_1_[93]["Info"]:AddParagraph({
	["Title"] = "Nexus Stella ⭐ | By nhat0258",
	["Content"] = "Community Discord: discord.gg/kDtgT229"
})
L_1_[93]["Info"]:AddButton({
	["Name"] = "Copy Discord Invite",
	["Description"] = "Copy https://discord.gg/kDtgT229 to clipboard",
	["Callback"] = function()
		pcall(function()
			if setclipboard then setclipboard("https://discord.gg/kDtgT229") end
		end)
	end
})
L_1_[93]["Info"]:AddSection("Status Server")
Time = L_1_[93]["Info"]:AddParagraph({
	["Title"] = "Time Zone";
	["Content"] = ""
})
function UpdateOS()
	local L_190_ = {}
	L_190_[6] = os["date"]("*t")
	L_190_[4] = L_190_[6]["hour"] % 24
	L_190_[3] = L_190_[4] < 12 and "AM" or "PM"
	L_190_[8] = string["format"]("%02i:%02i:%02i %s", (L_190_[4] - 1) % 12 + 1, L_190_[6]["min"], L_190_[6]["sec"], L_190_[3])
	L_190_[11] = string["format"]("%02d/%02d/%04d", L_190_[6]["day"], L_190_[6]["month"], L_190_[6]["year"])
	L_190_[9] = game:GetService("LocalizationService")
	L_190_[1] = game:GetService("Players")
	L_190_[10] = L_190_[1]["LocalPlayer"]
	L_190_[12] = L_190_[10]["Name"]
	if not(getgenv())["countryRegionCode"] then
		L_190_[7], L_190_[2] = pcall(function()
			return L_190_[9]:GetCountryRegionForPlayerAsync(L_190_[10])
		end)
		if L_190_[7] then
			(getgenv())["countryRegionCode"] = L_190_[2]
		else
			(getgenv())["countryRegionCode"] = "Unknown"
		end
	else
		L_190_[2] = (getgenv())["countryRegionCode"]
	end
	Time:SetDesc(L_190_[11] .. (" - " .. (L_190_[8] .. (" [ " .. (L_190_[2] .. " ]")))))
end
spawn(function()
	while true do
		UpdateOS()
		wait(1)
	end
end)
Timmessss = L_1_[93]["Info"]:AddParagraph({
	["Title"] = "Time",
	["Content"] = ""
})
function UpdateTime()
	local L_191_ = {}
	L_191_[1] = math["floor"](workspace["DistributedGameTime"] + .5)
	L_191_[3] = math["floor"](L_191_[1] / 3600) % 24
	L_191_[2] = math["floor"](L_191_[1] / 60) % 60
	L_191_[4] = math["floor"](L_191_[1] / 1) % 60
	Timmessss:SetDesc(L_191_[3] .. (" Hour (h) " .. (L_191_[2] .. (" Minute (m) " .. (L_191_[4] .. " Second (s) ")))))
end
spawn(function()
	while true do
		UpdateTime()
		wait(1)
	end
end)
Miragecheck = L_1_[93]["Info"]:AddParagraph({
	["Title"] = "Mirage Island";
	["Content"] = "Status: "
})
L_1_[77] = ""
spawn(function()
	pcall(function()
		while true do
			local L_192_ = {}
			wait(1)
			L_192_[3] = game["Workspace"]["_WorldOrigin"]["Locations"]:FindFirstChild("Mirage Island") ~= nil
			L_192_[1] = L_192_[3] and "✅️" or "❌️"
			if L_192_[1] ~= L_1_[77] then
				Miragecheck:SetDesc("Status: " .. L_192_[1])
				L_1_[77] = L_192_[1]
			end
		end
	end)
end)
Kitsunecheck = L_1_[93]["Info"]:AddParagraph({
	["Title"] = "Kitsune Island",
	["Content"] = "Status: "
})
spawn(function()
	local L_193_ = {}
	L_193_[1] = ""
	while task["wait"](1) do
		local L_194_ = {}
		L_194_[2] = (game:GetService("Workspace"))["Map"]:FindFirstChild("KitsuneIsland") and "✅️" or "❌️"
		if L_194_[2] ~= L_193_[1] then
			Kitsunecheck:SetDesc("Status: " .. L_194_[2])
			L_193_[1] = L_194_[2]
		end
	end
end)
CPrehistoriccheck = L_1_[93]["Info"]:AddParagraph({
	["Title"] = "Prehistoric Island",
	["Desc"] = "Status: "
})
task["spawn"](function()
	local L_195_ = {}
	L_195_[2] = ""
	while task["wait"](1) do
		local L_196_ = {}
		L_196_[1] = game["Workspace"]["_WorldOrigin"]["Locations"]:FindFirstChild("Prehistoric Island") and "✅️" or "❌️"
		if L_196_[1] ~= L_195_[2] then
			CPrehistoriccheck:SetDesc("Status: " .. L_196_[1])
			L_195_[2] = L_196_[1]
		end
	end
end)
FrozenIsland = L_1_[93]["Info"]:AddParagraph({
	["Title"] = "Frozen Dimension";
	["Content"] = "Status: "
})
spawn(function()
	local L_197_ = {}
	L_197_[2] = ""
	while wait(1) do
		local L_198_ = {}
		L_198_[2] = game["Workspace"]["_WorldOrigin"]["Locations"]:FindFirstChild("Frozen Dimension") and "✅️" or "❌️"
		if L_198_[2] ~= L_197_[2] then
			FrozenIsland:SetDesc("Status: " .. L_198_[2])
			L_197_[2] = L_198_[2]
		end
	end
end)
MobCakePrince = L_1_[93]["Info"]:AddParagraph({
	["Title"] = "Dimension Killed",
	["Content"] = ""
})
spawn(function()
	while wait(1) do
		local L_199_ = {}
		L_199_[2] = (game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("CakePrinceSpawner")
		L_199_[3] = "Cake Prince: ✅️"
		if string["len"](tostring(L_199_[2] or "")) >= 86 then
			local L_200_ = {}
			L_200_[1] = string["sub"](L_199_[2], 39, 41)
			L_199_[3] = "Kill: " .. L_200_[1]
		end
		MobCakePrince:SetDesc(L_199_[3])
	end
end)
CheckRip = L_1_[93]["Info"]:AddParagraph({
	["Title"] = "Rip_Indra";
	["Content"] = "Status: "
})
spawn(function()
	local L_201_ = {}
	L_201_[2] = ""
	while wait(1) do
		local L_202_ = {}
		L_202_[1] = (game:GetService("ReplicatedStorage")):FindFirstChild("rip_indra True Form") or (game:GetService("Workspace"))["Enemies"]:FindFirstChild("rip_indra") and "✅️" or "❌️"
		if L_202_[1] ~= L_201_[2] then
			CheckRip:SetDesc("Status: " .. L_202_[1])
			L_201_[2] = L_202_[1]
		end
	end
end)
CheckDoughKing = L_1_[93]["Info"]:AddParagraph({
	["Title"] = "Dough King";
	["Content"] = "Status: "
})
spawn(function()
	local L_203_ = {}
	L_203_[1] = ""
	while wait(1) do
		local L_204_ = {}
		L_204_[2] = (game:GetService("ReplicatedStorage")):FindFirstChild("Dough King") or (game:GetService("Workspace"))["Enemies"]:FindFirstChild("Dough King") and "✅️" or "❌️"
		if L_204_[2] ~= L_203_[1] then
			CheckDoughKing:SetDesc("Status: " .. L_204_[2])
			L_203_[1] = L_204_[2]
		end
	end
end)
EliteHunter = L_1_[93]["Info"]:AddParagraph({
	["Title"] = "Elite Hunter";
	["Content"] = "Status: "
})
spawn(function()
	local L_205_ = {}
	L_205_[1] = ""
	while wait(1) do
		local L_206_ = {}
		L_206_[3] = ((game:GetService("ReplicatedStorage")):FindFirstChild("Diablo") or (game:GetService("ReplicatedStorage")):FindFirstChild("Deandre") or (game:GetService("ReplicatedStorage")):FindFirstChild("Urban") or (game:GetService("Workspace"))["Enemies"]:FindFirstChild("Diablo") or (game:GetService("Workspace"))["Enemies"]:FindFirstChild("Deandre") or (game:GetService("Workspace"))["Enemies"]:FindFirstChild("Urban")) and "✅️" or "❌️"
		L_206_[1] = (game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("EliteHunter", "Progress")
		if L_206_[3] ~= L_205_[1] then
			EliteHunter:SetDesc("Status: " .. (L_206_[3] .. (" | Killed: " .. L_206_[1])))
			L_205_[1] = L_206_[3]
		end
	end
end)
FM = L_1_[93]["Info"]:AddParagraph({
	["Title"] = "Full Moon",
	["Content"] = ""
})
task["spawn"](function()
	while task["wait"](1) do
		local L_207_ = {}
		L_207_[1] = (game:GetService("Lighting"))["Sky"]["MoonTextureId"]
		L_207_[3] = "Moon: 0/5"
		if L_207_[1] == L_1_[2]({
			"http://www.roblox.co";
			"m/asset/?id=97091494";
			"31"
		}) then
			L_207_[3] = "Moon: 5/5"
		elseif L_207_[1] == L_1_[2]({
			"http://www.roblox.co";
			"m/asset/?id=97091490";
			"52"
		}) then
			L_207_[3] = "Moon: 4/5"
		elseif L_207_[1] == L_1_[2]({
			"http://www.roblox.co";
			"m/asset/?id=97091437",
			"33"
		}) then
			L_207_[3] = "Moon: 3/5"
		elseif L_207_[1] == L_1_[2]({
			"http://www.roblox.co";
			"m/asset/?id=97091504",
			"01"
		}) then
			L_207_[3] = "Moon: 2/5"
		elseif L_207_[1] == L_1_[2]({
			"http://www.roblox.co",
			"m/asset/?id=97091496",
			"80"
		}) then
			L_207_[3] = "Moon: 1/5"
		end
		FM:SetDesc(L_207_[3])
	end
end)
LegendarySword = L_1_[93]["Info"]:AddParagraph({
	["Title"] = "Legendary Sword",
	["Content"] = "Status: "
})
spawn(function()
	local L_208_ = {}
	L_208_[1] = ""
	while wait(1) do
		local L_209_ = {}
		L_209_[1] = L_1_[2]({
			"Not Found Legend Swo",
			"rds"
		})
		if (game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("LegendarySwordDealer", "1") then
			L_209_[1] = "Shisui"
		elseif (game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("LegendarySwordDealer", "2") then
			L_209_[1] = "Wando"
		elseif (game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("LegendarySwordDealer", "3") then
			L_209_[1] = "Saddi"
		end
		LegendarySword:SetDesc(L_209_[1])
	end
end)
StatusBone = L_1_[93]["Info"]:AddParagraph({
	["Title"] = "Bone";
	["Content"] = ""
})
task["spawn"](function()
	while task["wait"](1) do
		pcall(function()
			StatusBone:SetDesc("You Have: " .. tostring(GetBoneCount()) .. " Bones")
		end)
	end
end)
L_1_[5] = replicated["Modules"]["Net"][L_1_[2]({
	"RF/SubmarineWorkerSp",
	"eak"
})]
WeaponDropdown = L_1_[93]["Main"]:AddDropdown({
	["Name"] = "Select Weapon",
	["Options"] = {
		"Melee";
		"Sword",
		"Blox Fruit";
		"Gun"
	},
	["Default"] = "Melee";
	["Callback"] = function(L_210_arg0)
		local L_211_ = {}
		L_211_[1] = L_210_arg0
		_G["ChooseWP"] = L_211_[1]
		if not L_1_["_trainingWeapon"] then
			local best, bestMas = nil, -1
			local function scan(container)
				if not container then return end
				for _, t in ipairs(container:GetChildren()) do
					if t:IsA("Tool") and t["ToolTip"] == L_211_[1] then
						local lv = t:FindFirstChild("Level")
						local mas = (lv and tonumber(lv["Value"])) or 0
						if mas > bestMas then best, bestMas = t, mas end
					end
				end
			end
			scan(plr["Backpack"])
			scan(plr["Character"])
			_G["SelectWeapon"] = best and best["Name"] or nil
		end
	end
})
AttackDropdown = L_1_[93]["Main"]:AddDropdown({
	["Name"] = "Select Fast Attack Delay";
	["Options"] = {
		"Normal Attack",
		"Fast Attack",
		"Super Fast Attack";
		"Ragebait Attack"
	};
	["Default"] = "Fast Attack",
	["Callback"] = function(L_224_arg0)
		local L_225_ = {}
		L_225_[2] = (L_224_arg0 == "KuKi Attack") and "Ragebait Attack" or L_224_arg0
		_G[L_1_[2]({
			"RagebaitAttack_Mo",
			"de"
		})] = L_225_[2]
	end
})
L_1_[54] = {
	["Normal Attack"] = .25,
	["Fast Attack"] = .15;
	["Super Fast Attack"] = .05,
	["Ragebait Attack"] = .1
}
_G["Fast_Delay"] = L_1_[54][_G["RagebaitAttack_Mode"]] or .15
spawn(function()
	while task["wait"](.1) do
		pcall(function()
			if _G[L_1_[2]({
				"RagebaitAttack_Mo";
				"de"
			})] and L_1_[54][_G[L_1_[2]({
				"RagebaitAttack_Mo",
				"de"
			})]] then
				_G["Fast_Delay"] = L_1_[54][_G[L_1_[2]({
					"RagebaitAttack_Mo";
					"de"
				})]]
			end
		end)
	end
end)
L_1_[93]["Main"]:AddSection({
	"Farming"
})
FarmLevel = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Farm Level",
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_226_arg0)
		local L_227_ = {}
		L_227_[2] = L_226_arg0
		_G["Level"] = L_227_[2]
		if not L_227_[2] then
			alreadyTeleported = false
			teleporting = false
		end
	end
})
L_1_[44] = false
L_1_[133] = false
L_1_[112] = function()
	local L_228_ = {}
	L_228_[3] = plr["Character"]
	if not L_228_[3] then
		return false
	end
	L_228_[4] = L_228_[3]:FindFirstChild("HumanoidRootPart")
	if not L_228_[4] then
		return false
	end
	L_228_[2] = Vector3["new"](11520.801757812, 0, 9829.513671875)
	L_228_[5] = Vector3["new"](L_228_[4]["Position"]["X"], 0, L_228_[4]["Position"]["Z"])
	return (L_228_[5] - L_228_[2])["Magnitude"] < 2000
end
task["spawn"](function()
	while task["wait"](Sec) do
		if _G["Level"] then
			pcall(function()
				local L_229_ = {}
				L_229_[5] = plr["Character"] or plr["CharacterAdded"]:Wait()
				L_229_[6] = L_229_[5]:WaitForChild("HumanoidRootPart")
				L_229_[7] = plr["Data"]["Level"]["Value"]
				if plr["Team"] == nil then
					L_1_["EnsureTeam"]("Pirates")
					return
				end
				L_229_[2] = L_1_[112]()
				L_229_[1] = plr["PlayerGui"]["Main"]["Quest"]
				L_229_[3] = L_229_[1]["Visible"] and L_229_[1]["Container"]["QuestTitle"]["Title"]["Text"] or ""
				if L_229_[7] >= 2600 and (not L_229_[2] and (not L_1_[133] and not L_1_[44])) then
					local L_230_ = {}
					L_1_[133] = true
					L_230_[1] = CFrame["new"](-16269.7041, 25.2288494, 1373.65955, .997390985, 1.47309942e-09, -0.0721890926, -4.00651912e-09, .99999994, -2.51183763e-09, .0721890852, 5.75363091e-10, .997390926)
					L_1_["Move"].Status = "Farm Level: flying to Submarine NPC"
					if not FlyToAndWait(L_230_[1], 8, nil, function() return _G["Level"] end) or not _G["Level"] then
						L_1_[133] = false
						return
					end
					task["wait"](1)
					pcall(function()
						local L_231_ = {}
						L_231_[2] = {
							L_1_[2]({
								"TravelToSubmergedIsl",
								"and"
							})
						};
						((game:GetService("ReplicatedStorage"))["Modules"]["Net"]:FindFirstChild(L_1_[2]({
							"RF/SubmarineWorkerSp",
							"eak"
						}))):InvokeServer(unpack(L_231_[2]))
					end)
					L_230_[4] = tick()
					repeat
						local L_232_ = {}
						task["wait"](.5)
						L_232_[1] = L_1_[112]()
						L_232_[2] = (L_229_[6]["Position"] - L_230_[1]["Position"])["Magnitude"] > 50
						if L_232_[1] or L_232_[2] then
							break
						end
					until not _G["Level"] or tick() - L_230_[4] > 15
					task["wait"](2)
					L_1_[44] = true
					L_1_[133] = false
				elseif L_229_[2] or L_229_[7] < 2600 then
					-- Non-sticky latch: leveling up to 2600 on Tiki now travels to Submerged Island without re-toggling!
					L_1_[44] = (L_229_[7] < 2600) or (L_229_[2] == true)
					L_1_[133] = false
					local qNow = QuestNeta()
					if not qNow[3] or not qNow[6] then
						L_1_["Move"].Status = "Farm Level: no quest data for Lv " .. tostring(L_229_[7])
						return
					end
					if L_229_[1]["Visible"] and qNow[5] and not L_1_["QuestHasMob"](tostring(L_229_[3]), qNow[5]) then
						replicated["Remotes"]["CommF_"]:InvokeServer("AbandonQuest")
						task["wait"](.2)
					end
					if not L_229_[1]["Visible"] then
						local L_233_ = {}
						L_233_[2] = qNow[6]
					L_1_["Move"].Status = "Farm Level: flying to Quest NPC"
					if FlyToAndWait(L_233_[2], 8, nil, function() return _G["Level"] end) and _G["Level"] then
							pcall(function()
								replicated["Remotes"]["CommF_"]:InvokeServer("StartQuest", qNow[3], qNow[2])
							end)
							task["wait"](0.6)
						end
					else
					local L_234_ = {}
					local qData = QuestNeta()
					L_234_[3] = qData[1]
					local posM_CF = qData[4]
					L_234_[2] = false
					local bestMob, bestDist = nil, math.huge
					for _, cand in pairs(workspace["Enemies"]:GetChildren()) do
						local cRoot = cand:FindFirstChild("HumanoidRootPart")
						if cRoot and L_1_[4]["Alive"](cand) and cand["Name"] == L_234_[3] then
							local refPos = posM_CF and posM_CF["Position"] or L_229_[6]["Position"]
							local d = (cRoot["Position"] - refPos)["Magnitude"]
							if d < bestDist then bestDist, bestMob = d, cand end
						end
					end
					if bestMob then
						local L_237_ = { [1] = bestMob }
						L_234_[2] = true
						repeat
							task["wait"](Sec)
							L_1_[4]["Kill"](L_237_[1], _G["Level"])
						until not _G["Level"] or not L_237_[1]["Parent"] or L_237_[1]["Humanoid"]["Health"] <= 0 or not L_229_[1]["Visible"]
					end
						if not L_234_[2] then
							local pm = (QuestNeta())[4]
							if pm then
								L_1_["Move"].Status = "Farm Level: waiting mob spawn at PosM"
								_tp(pm, true)
							else
								L_1_["Move"].Status = "Farm Level: no quest data for Lv " .. tostring(L_229_[7])
							end
						end
					end
				end
			end)
		else
			L_1_[133] = false
			L_1_[44] = false
		end
	end
end)
ClosetMons = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Farm Nearest",
	["Description"] = "Attacks the closest alive NPC to your character (sorted by real distance)",
	["Default"] = false,
	["Callback"] = function(v)
		_G["AutoFarmNear"] = v
		if not v then L_1_["NearestTarget"] = nil end
	end
})
L_1_[93]["Main"]:AddToggle({
	["Name"] = "Nearest: Ignore Bosses",
	["Default"] = true,
	["Callback"] = function(v) _G["NearestNoBoss"] = v end
})
L_1_[93]["Main"]:AddSlider({
	["Name"] = "Nearest Max Range (studs)",
	["Min"] = 200, ["Max"] = 10000, ["Default"] = 1500,
	["Callback"] = function(v) _G["NearestRange"] = tonumber(v) or 1500 end
})
task["spawn"](function()
	local seaNames = {
		Shark = true, Terrorshark = true, Piranha = true, ["Sea Beast"] = true, Leviathan = true,
		FishBoat = true, PirateBrigade = true, PirateGrandBrigade = true, GhostShip = true,
	}
	local nearestBossSet = { Diablo = true, Deandre = true, Urban = true }
	for _, bn in ipairs(BossList or {}) do nearestBossSet[bn] = true end
	local function isValidNearest(m, myPos, maxR)
		if not m or not m["Parent"] or not m:IsA("Model") then return false end
		if m:GetAttribute("IsBoat") or seaNames[m["Name"]] then return false end
		if _G["NearestNoBoss"] and nearestBossSet[m["Name"]] then return false end
		local h = m:FindFirstChildOfClass("Humanoid") or m:FindFirstChild("Humanoid")
		local r = m:FindFirstChild("HumanoidRootPart")
		if not h or not r or h["Health"] <= 0 then return false end
		return (r["Position"] - myPos)["Magnitude"] <= maxR
	end
	while task["wait"](0.15) do
		if not _G["AutoFarmNear"] then
			L_1_["NearestTarget"] = nil
		else
			pcall(function()
				local char = plr["Character"]
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if not hrp then return end
				local myPos = hrp["Position"]
				local maxR = tonumber(_G["NearestRange"]) or 1500
				local best, bestD = nil, math["huge"]
				for _, m in ipairs(workspace["Enemies"]:GetChildren()) do
					if isValidNearest(m, myPos, maxR) then
						local d = (m["HumanoidRootPart"]["Position"] - myPos)["Magnitude"]
						if d < bestD then bestD, best = d, m end
					end
				end
				local cur = L_1_["NearestTarget"]
				if cur and isValidNearest(cur, myPos, maxR) then
					local curD = (cur["HumanoidRootPart"]["Position"] - myPos)["Magnitude"]
					if best and best ~= cur and (bestD + 75) < curD then cur = best end
				else
					cur = best
				end
				L_1_["NearestTarget"] = cur
				if cur then
					PosMonName = cur["Name"]
					L_1_[4]["Kill"](cur, _G["AutoFarmNear"])
				else
					L_1_["Move"].Status = "Nearest: no valid NPC within " .. tostring(maxR) .. " studs"
				end
			end)
		end
	end
end)
FactoryRaids = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Factory Raid";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_243_arg0)
		local L_244_ = {}
		L_244_[2] = L_243_arg0
		_G["AutoFactory"] = L_244_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["AutoFactory"] then
				local L_245_ = {}
				L_245_[2] = GetConnectionEnemies("Core")
				if L_245_[2] then
					repeat
						wait()
						EquipWeapon(_G["SelectWeapon"])
						_tp(CFrame["new"](448.46756, 199.356781, -441.389252))
					until L_245_[2]["Humanoid"]["Health"] <= 0 or _G["AutoFactory"] == false
				else
					_tp(CFrame["new"](448.46756, 199.356781, -441.389252))
				end
			end
		end)
	end
end)
CastleRaids = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Pirate Raid",
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_246_arg0)
		local L_247_ = {}
		L_247_[1] = L_246_arg0
		_G["AutoRaidCastle"] = L_247_[1]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["AutoRaidCastle"] then
			pcall(function()
				local L_248_ = {}
				L_248_[1] = CFrame["new"](-5496.17432, 313.768921, -2841.53027, .924894512, 7.37058015e-09, .380223751, 3.5881019e-08, 1, -1.06665446e-07, -0.380223751, 1.12297109e-07, .924894512)
				if ((CFrame["new"](-5539.3115234375, 313.80053710938, -2972.3723144531))["Position"] - Root["Position"])["Magnitude"] <= 500 then
					for L_249_forvar0, L_250_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
						local L_251_ = {}
						L_251_[3], L_251_[2] = L_249_forvar0, L_250_forvar1
						if L_251_[2]:FindFirstChild("HumanoidRootPart") and (L_251_[2]:FindFirstChild("Humanoid") and L_251_[2]["Humanoid"]["Health"] > 0) then
							if L_251_[2]["Name"] then
								if (L_251_[2]["HumanoidRootPart"]["Position"] - Root["Position"])["Magnitude"] <= 2000 then
									repeat
										wait()
										L_1_[4]["Kill"](L_251_[2], _G["AutoRaidCastle"])
									until not _G["AutoRaidCastle"] or not L_251_[2]["Parent"] or L_251_[2]["Humanoid"]["Health"] <= 0 or not workspace["Enemies"]:FindFirstChild(L_251_[2]["Name"])
								end
							end
						end
					end
				else
					local L_252_ = {}
					L_252_[1] = {
						"Galley Pirate",
						"Galley Captain";
						"Raider";
						"Mercenary";
						"Vampire",
						"Zombie";
						"Snow Trooper";
						"Winter Warrior";
						"Lab Subordinate";
						"Horned Warrior",
						"Magma Ninja",
						"Lava Pirate",
						"Ship Deckhand",
						"Ship Engineer",
						"Ship Steward";
						"Ship Officer",
						"Arctic Warrior";
						"Snow Lurker",
						"Sea Soldier";
						"Water Fighter"
					}
					for L_253_forvar0 = 1, #L_252_[1], 1 do
						local L_254_ = {}
						L_254_[1] = L_253_forvar0
						if replicated:FindFirstChild(L_252_[1][L_254_[1]]) then
							for L_255_forvar0, L_256_forvar1 in pairs(replicated:GetChildren()) do
								local L_257_ = {}
								L_257_[1], L_257_[3] = L_255_forvar0, L_256_forvar1
								if table["find"](L_252_[1], L_257_[3]["Name"]) then
									_tp(L_248_[1])
								end
							end
						end
					end
				end
			end)
		end
	end
end)
Ecto = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Farm Ectoplasm",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_258_arg0)
		local L_259_ = {}
		L_259_[1] = L_258_arg0
		_G["AutoEctoplasm"] = L_259_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["AutoEctoplasm"] then
				local L_260_ = {}
				L_260_[3] = {
					"Ship Deckhand";
					"Ship Engineer";
					"Ship Steward",
					"Ship Officer";
					"Arctic Warrior"
				}
				L_260_[2] = GetConnectionEnemies(L_260_[3])
				if L_1_[4]["Alive"](L_260_[2]) then
					repeat
						wait()
						L_1_[4]["Kill"](L_260_[2], _G["AutoEctoplasm"])
					until not _G["AutoEctoplasm"] or not L_260_[2]["Parent"] or L_260_[2]["Humanoid"]["Health"] <= 0
				else
					replicated["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](923.21252441406, 126.9760055542, 32852.83203125))
				end
			end
		end)
	end
end)
L_1_[93]["Main"]:AddSection({
	"Christmas Multi"
})
L_1_[125] = function()
	local L_261_ = {}
	L_261_[1] = _G["SelectedGiftMap"]
	pcall(function()
		if plr["PlayerGui"]["Main"]["Quest"]["Visible"] then
			replicated["Remotes"]["CommF_"]:InvokeServer("AbandonQuest")
			task["wait"](.5)
		end
		if L_261_[1] == "GiftMap1" then
			local L_262_ = {}
			L_262_[2] = {
				[1] = "requestEntrance",
				[2] = Vector3["new"](3864.6879882812, 6.7369995117188, -1926.2139892578)
			};
			(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_262_[2]))
			task["wait"](2)
		elseif L_261_[1] == "GiftMap2" then
			task["spawn"](function()
				local L_263_ = {}
				L_263_[1] = (game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]
				pcall(function()
					L_263_[1]:InvokeServer("SetLastSpawnPoint", "Ship")
				end)
				pcall(function()
					L_263_[1]:InvokeServer("requestEntrance", Vector3["new"](-6508.558, 89.035, -132.84))
				end)
			end)
			task["wait"](2)
		elseif L_261_[1] == "GiftMap3" then
			task["spawn"](function()
				local L_264_ = {}
				L_264_[1] = (game:GetService("Players"))["LocalPlayer"]
				L_264_[3] = L_264_[1]["Character"] and L_264_[1]["Character"]:FindFirstChild("HumanoidRootPart")
				if L_264_[3] then
					L_264_[3]["CFrame"] = CFrame["new"](28286.35546875, 14895.301757812, 102.62469482422)
				end
				if not(game:GetService("Workspace"))["Map"]:FindFirstChild("Temple of Time") and World3 then
					local L_265_ = {}
					L_265_[2] = (game:GetService("ReplicatedStorage")):FindFirstChild("MapStash")
					if L_265_[2] and L_265_[2]:FindFirstChild("Temple of Time") then
						pcall(function()
							L_265_[2]["Temple of Time"]["Parent"] = workspace["Map"]
						end)
					end
				end
				task["wait"](.5)
				_tp(CFrame["new"](28611.2988, 14896.1572, 105.400009, .608379722, 0, .793646157, 0, 1, 0, -0.793646157, 0, .608379722))
				task["wait"](1.5)
				pcall(function()
					local L_266_ = {}
					L_266_[2] = {
						[1] = "RaceV4Progress",
						[2] = "TeleportBack"
					};
					(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_266_[2]))
				end)
				_G["EntranceDone"] = true
			end)
			task["wait"](2)
		end
	end)
end
L_1_[136] = (game:GetService("Players"))["LocalPlayer"]
L_1_[18] = game:GetService("ReplicatedStorage")
L_1_[84] = false
L_1_[40] = false
L_1_[70] = false
_G["MasterAutoLevel"] = false
_G["MasterAutoCandy"] = false
_G["Level"] = false
_G["AutoFarmCandy"] = false
_G["AutoTPAndCollect"] = false
_G["EntranceDone"] = false
_G["IsProcessingRemote"] = false
_G["GiftWarnTime"] = 300
L_1_[139] = function()
	local L_267_ = {}
	L_267_[1] = 7200
	return L_267_[1] - os["time"]() % L_267_[1]
end
L_1_[124] = function()
	local L_268_ = {}
	L_268_[3] = L_1_[136]["Character"]
	if not L_268_[3] then
		return false
	end
	L_268_[2] = L_268_[3]:FindFirstChild("HumanoidRootPart")
	if not L_268_[2] then
		return false
	end
	L_268_[1] = Vector3["new"](11520.801757812, 0, 9829.513671875)
	L_268_[4] = Vector3["new"](L_268_[2]["Position"]["X"], 0, L_268_[2]["Position"]["Z"])
	return (L_268_[4] - L_268_[1])["Magnitude"] < 2000
end
L_1_[93]["Main"]:AddDropdown({
	["Name"] = L_1_[2]({
		"Select Time Stop Far",
		"m (Minutes)"
	});
	["Options"] = {
		"1",
		"2",
		"3",
		"4";
		"5",
		"6";
		"7";
		"8";
		"9";
		"10"
	},
	["Default"] = "5",
	["Callback"] = function(L_269_arg0)
		local L_270_ = {}
		L_270_[2] = L_269_arg0
		_G["GiftWarnTime"] = tonumber(L_270_[2]) * 60
	end
})
L_1_[93]["Main"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Farm Level + Co";
		"llect Gift"
	});
	["Description"] = L_1_[2]({
		"Select Time And Sele",
		"ct Island Gift"
	}),
	["Default"] = false,
	["Callback"] = function(L_271_arg0)
		local L_272_ = {}
		L_272_[1] = L_271_arg0
		_G["MasterAutoLevel"] = L_272_[1]
		if not L_272_[1] then
			_G["Level"] = false
			_G["AutoTPAndCollect"] = false
			_G["EntranceDone"] = false
			_G["IsProcessingRemote"] = false
			pcall(function()
				L_1_[18]["Remotes"]["CommF_"]:InvokeServer("AbandonQuest")
			end)
			L_1_[84] = false
			L_1_[40] = false
		end
	end
})
task["spawn"](function()
	local L_273_ = {}
	L_273_[2] = false
	while task["wait"](.5) do
		if _G["MasterAutoLevel"] then
			local L_274_ = {}
			L_274_[2] = L_1_[139]()
			L_274_[5] = _G["GiftWarnTime"] or 300
			L_274_[1] = workspace:FindFirstChild("_WorldOrigin")
			L_274_[4] = L_274_[1] and (L_274_[1]:FindFirstChild("Present") and L_274_[1]["Present"]:FindFirstChild("Box"))
			if L_274_[4] or L_274_[2] <= L_274_[5] then
				_G["Level"] = false
				_G["AutoTPAndCollect"] = true
				if not _G["EntranceDone"] and not _G["IsProcessingRemote"] then
					_G["IsProcessingRemote"] = true
					task["spawn"](function()
						pcall(function()
							L_1_[125]()
						end)
						_G["EntranceDone"] = true
						_G["IsProcessingRemote"] = false
					end)
				end
				if _G["EntranceDone"] then
					pcall(function()
						if L_274_[4] then
							local L_275_ = {}
							L_273_[2] = false
							_tp(L_274_[4]["CFrame"] * CFrame["new"](0, 3, 0))
							L_275_[1] = L_274_[4]:FindFirstChildWhichIsA("ProximityPrompt", true)
							if L_275_[1] then
								fireproximityprompt(L_275_[1])
							end
							keypress(Enum["KeyCode"]["E"])
							task["wait"](.1)
							keyrelease(Enum["KeyCode"]["E"])
						elseif _G["SelectedGiftMap"] and (L_1_[6][_G["SelectedGiftMap"]] and not L_273_[2]) then
							_tp(L_1_[6][_G["SelectedGiftMap"]])
							L_273_[2] = true
						end
					end)
				end
			else
				if not _G["Level"] then
					_G["Level"] = true
					_G["AutoTPAndCollect"] = false
					_G["EntranceDone"] = false
					_G["IsProcessingRemote"] = false
					L_273_[2] = false
				end
			end
		end
	end
end)
L_1_[93]["Main"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Farm Candy + Co";
		"llect Gift"
	}),
	["Description"] = L_1_[2]({
		"Select Time And Sele";
		"ct Island Gift"
	}),
	["Default"] = false;
	["Callback"] = function(L_276_arg0)
		local L_277_ = {}
		L_277_[1] = L_276_arg0
		_G["MasterAutoCandy"] = L_277_[1]
		if not L_277_[1] then
			_G["AutoFarmCandy"] = false
			_G["AutoTPAndCollect"] = false
			_G["EntranceDone"] = false
			_G["IsProcessingRemote"] = false
			L_1_[84] = false
			L_1_[40] = false
			pcall(function()
				L_1_[18]["Remotes"]["CommF_"]:InvokeServer("AbandonQuest")
			end)
		end
	end
})
task["spawn"](function()
	local L_278_ = {}
	L_278_[2] = false
	while task["wait"](.5) do
		if _G["MasterAutoCandy"] then
			local L_279_ = {}
			L_279_[2] = L_1_[139]()
			L_279_[5] = _G["GiftWarnTime"] or 300
			L_279_[1] = workspace:FindFirstChild("_WorldOrigin")
			L_279_[4] = L_279_[1] and (L_279_[1]:FindFirstChild("Present") and L_279_[1]["Present"]:FindFirstChild("Box"))
			if L_279_[4] or L_279_[2] <= L_279_[5] then
				if _G["AutoFarmCandy"] then
					_G["AutoFarmCandy"] = false
				end
				_G["AutoTPAndCollect"] = true
				if not _G["EntranceDone"] and not _G["IsProcessingRemote"] then
					_G["IsProcessingRemote"] = true
					task["spawn"](function()
						pcall(function()
							L_1_[125]()
						end)
						task["wait"](1)
						_G["EntranceDone"] = true
						_G["IsProcessingRemote"] = false
					end)
				end
				if _G["EntranceDone"] then
					pcall(function()
						if L_279_[4] then
							local L_280_ = {}
							L_278_[2] = false
							_tp(L_279_[4]["CFrame"] * CFrame["new"](0, 3, 0))
							L_280_[1] = L_279_[4]:FindFirstChildWhichIsA("ProximityPrompt", true)
							if L_280_[1] then
								fireproximityprompt(L_280_[1])
							end
							keypress(Enum["KeyCode"]["E"])
							task["wait"](.1)
							keyrelease(Enum["KeyCode"]["E"])
						elseif _G["SelectedGiftMap"] and (L_1_[6][_G["SelectedGiftMap"]] and not L_278_[2]) then
							_tp(L_1_[6][_G["SelectedGiftMap"]])
							L_278_[2] = true
						end
					end)
				end
			else
				_G["AutoTPAndCollect"] = false
				_G["EntranceDone"] = false
				_G["IsProcessingRemote"] = false
				L_278_[2] = false
				if not _G["AutoFarmCandy"] then
					_G["AutoFarmCandy"] = true
				end
			end
		end
	end
end)
task["spawn"](function()
	while task["wait"](.1) do
		if _G["MasterAutoCandy"] and _G["AutoFarmCandy"] then
			pcall(function()
				local L_281_ = {}
				L_281_[3] = L_1_[136]["Character"] or L_1_[136]["CharacterAdded"]:Wait()
				L_281_[4] = L_281_[3]:WaitForChild("HumanoidRootPart")
				L_281_[1] = L_1_[136]["Data"]["Level"]["Value"]
				L_281_[5] = L_1_[124]()
				if L_281_[1] >= 2600 and (not L_281_[5] and (not L_1_[40] and not L_1_[84])) then
					local L_282_ = {}
					L_1_[40] = true
					L_282_[3] = CFrame["new"](-16269.7041, 25.2288494, 1373.65955)
					L_282_[1] = 0
					repeat
						task["wait"](.5)
						_tp(L_282_[3])
						L_282_[1] = L_282_[1] + 1
						if not _G["AutoFarmCandy"] or not _G["MasterAutoCandy"] then
							break
						end
					until (L_281_[4]["Position"] - L_282_[3]["Position"])["Magnitude"] <= 8 or L_282_[1] > 20
					if _G["AutoFarmCandy"] and _G["MasterAutoCandy"] then
						task["wait"](1)
						pcall(function()
							local L_283_ = {}
							L_283_[1] = {
								L_1_[2]({
									"TravelToSubmergedIsl";
									"and"
								})
							};
							(L_1_[18]["Modules"]["Net"]:FindFirstChild(L_1_[2]({
								"RF/SubmarineWorkerSp";
								"eak"
							}))):InvokeServer(unpack(L_283_[1]))
						end)
						task["wait"](2)
						L_1_[84] = true
					end
					L_1_[40] = false
				elseif L_281_[5] or L_281_[1] < 2600 then
					local L_284_ = {}
					L_1_[84] = true
					L_1_[40] = false
					L_284_[3] = nil
					L_284_[2] = 1000
					for L_285_forvar0, L_286_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
						local L_287_ = {}
						L_287_[1], L_287_[2] = L_285_forvar0, L_286_forvar1
						if L_287_[2]:FindFirstChild("Humanoid") and (L_287_[2]["Humanoid"]["Health"] > 0 and L_287_[2]:FindFirstChild("HumanoidRootPart")) then
							local L_288_ = {}
							L_288_[2] = (L_281_[4]["Position"] - L_287_[2]["HumanoidRootPart"]["Position"])["Magnitude"]
							if L_288_[2] < L_284_[2] then
								L_284_[2] = L_288_[2]
								L_284_[3] = L_287_[2]
							end
						end
					end
					if L_284_[3] then
						repeat
							task["wait"]()
							if not _G["AutoFarmCandy"] or not _G["MasterAutoCandy"] then
								break
							end
							_tp(L_284_[3]["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 10, 0))
							L_1_[4]["Kill"](L_284_[3], _G["AutoFarmCandy"])
						until not _G["AutoFarmCandy"] or not L_284_[3]["Parent"] or L_284_[3]["Humanoid"]["Health"] <= 0 or (L_281_[4]["Position"] - L_284_[3]["HumanoidRootPart"]["Position"])["Magnitude"] > 1100
					else
						local L_289_ = {}
						L_289_[2] = (QuestNeta())[4]
						if L_289_[2] and _G["AutoFarmCandy"] then
							_tp(L_289_[2])
						end
					end
				end
			end)
		else
			L_1_[40] = false
			L_1_[84] = false
		end
	end
end)
L_1_[93]["Main"]:AddSection({
	"Christmas Event"
})
Countdown = L_1_[93]["Main"]:AddParagraph({
	["Title"] = "Time Gift Christmas";
	["Content"] = ""
})
L_1_[79] = 7200
L_1_[127] = function()
	local L_290_ = {}
	L_290_[1] = os["time"]()
	L_290_[3] = L_290_[1] % L_1_[79]
	return L_1_[79] - L_290_[3]
end
L_1_[135] = function()
	local L_291_ = {}
	L_291_[2] = L_1_[127]()
	if L_291_[2] <= 0 then
		Countdown:SetDesc("Ready!")
		return
	end
	L_291_[3] = math["floor"](L_291_[2] / 3600)
	L_291_[4] = math["floor"]((L_291_[2] % 3600) / 60)
	L_291_[1] = L_291_[2] % 60
	Countdown:SetDesc(string["format"]("%02d:%02d:%02d", L_291_[3], L_291_[4], L_291_[1]))
end
task["spawn"](function()
	while true do
		L_1_[135]()
		task["wait"](1)
	end
end)
L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Farm Candy",
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_292_arg0)
		local L_293_ = {}
		L_293_[1] = L_292_arg0
		_G["AutoFarmCandy"] = L_293_[1]
		if not L_293_[1] then
			L_1_[84] = false
			L_1_[40] = false
		end
	end
})
L_1_[109] = false
L_1_[107] = false
spawn(function()
	while wait(Sec) do
		if _G["AutoFarmCandy"] then
			pcall(function()
				local L_294_ = {}
				L_294_[1] = L_1_[136]["Character"] or L_1_[136]["CharacterAdded"]:Wait()
				L_294_[5] = L_294_[1]:WaitForChild("HumanoidRootPart")
				L_294_[2] = L_1_[136]["Data"]["Level"]["Value"]
				L_294_[4] = L_1_[124]()
				if L_294_[2] >= 2600 and (not L_294_[4] and (not L_1_[107] and not L_1_[109])) then
					local L_295_ = {}
					L_1_[107] = true
					L_295_[3] = CFrame["new"](-16269.7041, 25.2288494, 1373.65955, .997390985, 1.47309942e-09, -0.0721890926, -4.00651912e-09, .99999994, -2.51183763e-09, .0721890852, 5.75363091e-10, .997390926)
					L_295_[4] = 0
					repeat
						task["wait"](Sec)
						_tp(L_295_[3])
						L_295_[4] = L_295_[4] + 1
					until not _G["AutoFarmCandy"] or (L_294_[5]["Position"] - L_295_[3]["Position"])["Magnitude"] <= 8 or L_295_[4] > 20
					if not _G["AutoFarmCandy"] then
						L_1_[107] = false
						return
					end
					task["wait"](1)
					pcall(function()
						local L_296_ = {}
						L_296_[1] = {
							L_1_[2]({
								"TravelToSubmergedIsl";
								"and"
							})
						};
						((game:GetService("ReplicatedStorage"))["Modules"]["Net"]:FindFirstChild(L_1_[2]({
							"RF/SubmarineWorkerSp",
							"eak"
						}))):InvokeServer(unpack(L_296_[1]))
					end)
					L_295_[2] = tick()
					repeat
						local L_297_ = {}
						task["wait"](.5)
						L_297_[3] = L_1_[124]()
						L_297_[1] = (L_294_[5]["Position"] - L_295_[3]["Position"])["Magnitude"] > 50
						if L_297_[3] or L_297_[1] then
							break
						end
					until not _G["AutoFarmCandy"] or tick() - L_295_[2] > 15
					task["wait"](2)
					L_1_[109] = true
					L_1_[107] = false
				elseif L_294_[4] or L_294_[2] < 2600 then
					local L_298_ = {}
					L_1_[109] = true
					L_1_[107] = false
					L_298_[3] = nil
					L_298_[2] = 1000
					for L_299_forvar0, L_300_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
						local L_301_ = {}
						L_301_[2], L_301_[3] = L_299_forvar0, L_300_forvar1
						if L_301_[3]:FindFirstChild("Humanoid") and (L_301_[3]["Humanoid"]["Health"] > 0 and L_301_[3]:FindFirstChild("HumanoidRootPart")) then
							local L_302_ = {}
							L_302_[1] = (L_294_[5]["Position"] - L_301_[3]["HumanoidRootPart"]["Position"])["Magnitude"]
							if L_302_[1] < L_298_[2] then
								L_298_[2] = L_302_[1]
								L_298_[3] = L_301_[3]
							end
						end
					end
					if L_298_[3] then
						repeat
							task["wait"]()
							_tp(L_298_[3]["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 10, 0))
							L_1_[4]["Kill"](L_298_[3], _G["AutoFarmCandy"])
						until not _G["AutoFarmCandy"] or not L_298_[3]["Parent"] or L_298_[3]["Humanoid"]["Health"] <= 0 or (L_294_[5]["Position"] - L_298_[3]["HumanoidRootPart"]["Position"])["Magnitude"] > 1100
					else
						local L_303_ = {}
						L_303_[2] = (QuestNeta())[4]
						if L_303_[2] then
							_tp(L_303_[2])
						end
					end
				end
			end)
		end
	end
end)
L_1_[58] = CFrame["new"](521.277832, 9.30464935, -3339.21753, .563576221, 0, .82606405, 0, 1, 0, -0.82606405, 0, .563576221)
L_1_[28] = CFrame["new"](-5405.59082, 8.06555939, 1451.85144, -0.987686276, 0, .156449571, 0, 1, 0, -0.156449571, 0, -0.987686276)
L_1_[94] = CFrame["new"](-1093.90479, 59.8575134, -14520.4658, -1, 0, 0, 0, 1, 0, 0, 0, -1)
L_1_[6] = {
	["GiftMap1"] = L_1_[58],
	["GiftMap2"] = L_1_[28],
	["GiftMap3"] = L_1_[94]
}
L_1_[93]["Main"]:AddDropdown({
	["Name"] = "Select Island Gift";
	["Options"] = {
		"GiftMap1",
		"GiftMap2",
		"GiftMap3"
	},
	["Callback"] = function(L_304_arg0)
		local L_305_ = {}
		L_305_[1] = L_304_arg0
		_G["SelectedGiftMap"] = L_305_[1]
	end
})
L_1_[93]["Main"]:AddToggle({
	["Name"] = L_1_[2]({
		"Teleport To Island G";
		"ift"
	});
	["Default"] = false;
	["Callback"] = function(L_306_arg0)
		local L_307_ = {}
		L_307_[2] = L_306_arg0
		_G["AutoTP_Gift"] = L_307_[2]
	end
})
task["spawn"](function()
	while task["wait"](1) do
		if _G["AutoTP_Gift"] and _G["SelectedGiftMap"] then
			local L_308_ = {}
			L_308_[1] = L_1_[6][_G["SelectedGiftMap"]]
			if L_308_[1] then
				_tp(L_308_[1])
			end
		end
	end
end)
L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto TP Gift",
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_309_arg0)
		local L_310_ = {}
		L_310_[1] = L_309_arg0
		_G["AutoTPGift"] = L_310_[1]
	end
})
L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Collect Gift",
	["Description"] = "Select Map",
	["Default"] = false;
	["Callback"] = function(L_311_arg0)
		local L_312_ = {}
		L_312_[1] = L_311_arg0
		_G["AutoTPAndCollect"] = L_312_[1]
	end
})
task["spawn"](function()
	local L_313_ = {}
	L_313_[2] = false
	while task["wait"](.3) do
		local L_314_ = {}
		if not _G["AutoTPAndCollect"] then
			L_313_[2] = false
			continue
		end
		L_314_[3] = game["Players"]["LocalPlayer"]
		L_314_[7] = L_314_[3]["Character"]
		L_314_[1] = L_314_[7] and L_314_[7]:FindFirstChild("HumanoidRootPart")
		if not L_314_[1] then
			continue
		end
		L_314_[5] = workspace:FindFirstChild("_WorldOrigin")
		if not L_314_[5] then
			continue
		end
		L_314_[2] = L_314_[5]:FindFirstChild("Present")
		L_314_[6] = L_314_[2] and L_314_[2]:FindFirstChild("Box")
		if L_314_[6] then
			L_313_[2] = false
			_tp(L_314_[6]["CFrame"] * CFrame["new"](0, 3, 0))
			task["wait"](.2)
			for L_315_forvar0 = 1, 3, 1 do
				keypress(Enum["KeyCode"]["E"])
				task["wait"](.1)
				keyrelease(Enum["KeyCode"]["E"])
			end
		elseif not L_313_[2] and _G["SelectedGiftMap"] then
			local L_316_ = {}
			L_316_[1] = L_1_[6][_G["SelectedGiftMap"]]
			if L_316_[1] then
				_tp(L_316_[1])
				L_313_[2] = true
			end
		end
	end
end)
L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Winter Gacha";
	["Description"] = "100 Candy";
	["Default"] = false;
	["Callback"] = function(L_317_arg0)
		local L_318_ = {}
		L_318_[2] = L_317_arg0
		_G["AutoGachaCandy"] = L_318_[2]
	end
})
task["spawn"](function()
	while task["wait"](1) do
		if _G["AutoGachaCandy"] then
			pcall(function()
				local L_319_ = {}
				L_319_[1] = {
					[1] = "Cousin";
					[2] = "F2PXmasWeek2Gacha25"
				};
				(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_319_[1]))
			end)
		end
	end
end)
L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Open Gift";
	["Default"] = false,
	["Callback"] = function(L_320_arg0)
		local L_321_ = {}
		L_321_[2] = L_320_arg0
		_G["AutoOpenGift"] = L_321_[2]
	end
})
task["spawn"](function()
	while task["wait"](.5) do
		if not _G["AutoOpenGift"] then
			continue
		end
		pcall(function()
			local L_322_ = {}
			L_322_[3] = (game:GetService("Players"))["LocalPlayer"]
			L_322_[1] = L_322_[3]["Character"]
			L_322_[2] = L_322_[3]["Backpack"]
			if not L_322_[1] or not L_322_[2] then
				return
			end
			for L_323_forvar0, L_324_forvar1 in pairs(L_322_[1]:GetChildren()) do
				local L_325_ = {}
				L_325_[1], L_325_[2] = L_323_forvar0, L_324_forvar1
				if L_325_[2]:IsA("Tool") and L_325_[2]["Name"]:find("Holiday Gift") then
					local L_326_ = {}
					L_326_[1] = L_325_[2]:FindFirstChild("ConsumeEvent")
					if L_326_[1] then
						L_326_[1]:InvokeServer("Use")
					end
					return
				end
			end
			for L_327_forvar0, L_328_forvar1 in pairs(L_322_[2]:GetChildren()) do
				local L_329_ = {}
				L_329_[2], L_329_[3] = L_327_forvar0, L_328_forvar1
				if L_329_[3]:IsA("Tool") and L_329_[3]["Name"]:find("Holiday Gift") then
					local L_330_ = {}
					L_329_[3]["Parent"] = L_322_[1]
					task["wait"](.15)
					L_330_[2] = L_329_[3]:FindFirstChild("ConsumeEvent")
					if L_330_[2] then
						L_330_[2]:InvokeServer("Use")
					end
					return
				end
			end
		end)
	end
end)
L_1_[93]["Main"]:AddDropdown({
	["Name"] = "Select Holiday Gift",
	["Options"] = {
		L_1_[2]({
			"Uncommon Holiday Gif",
			"t"
		});
		"Rare Holiday Gift";
		L_1_[2]({
			"Legendary Holiday Gi",
			"ft"
		});
		L_1_[2]({
			"Mythical Holiday Gif";
			"t"
		})
	};
	["Default"] = "";
	["Callback"] = function(L_331_arg0)
		local L_332_ = {}
		L_332_[1] = L_331_arg0
		_G["SelectedGift"] = L_332_[1]
	end
})
L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto UnStore Gift";
	["Default"] = false,
	["Callback"] = function(L_333_arg0)
		local L_334_ = {}
		L_334_[2] = L_333_arg0
		_G["AutoUnStoreGift"] = L_334_[2]
	end
})
spawn(function()
	while task["wait"](1) do
		if _G["AutoUnStoreGift"] and _G["SelectedGift"] then
			pcall(function()
				local L_335_ = {}
				L_335_[1] = {
					[1] = "UnstoreHolidayGift",
					[2] = _G["SelectedGift"]
				};
				(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_335_[1]))
			end)
		end
	end
end)
AutoStoreGift = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Store Gift",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_336_arg0)
		local L_337_ = {}
		L_337_[2] = L_336_arg0
		_G["AutoStoreGift"] = L_337_[2]
	end
})
spawn(function()
	while wait() do
		if _G["AutoStoreGift"] then
			pcall(function()
				local L_338_ = {}
				L_338_[1] = {
					[1] = "StoreHolidayGift"
				};
				(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_338_[1]))
			end)
		end
	end
end)
L_1_[93]["Main"]:AddSection({
	"Christmas Shop"
})
L_1_[93]["Main"]:AddButton({
	["Name"] = "Buy 200 Frangments",
	["Description"] = "50 Candy",
	["Callback"] = function()
		pcall(function()
			local L_339_ = {}
			L_339_[1] = {
				[1] = "Candies";
				[2] = "Buy";
				[3] = 2;
				[4] = 1
			};
			(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_339_[1]))
		end)
	end
})
L_1_[93]["Main"]:AddButton({
	["Name"] = "Buy 500 Frangments",
	["Description"] = "100 Candy",
	["Callback"] = function()
		pcall(function()
			local L_340_ = {}
			L_340_[2] = {
				[1] = "Candies";
				[2] = "Buy";
				[3] = 2,
				[4] = 2
			};
			(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_340_[2]))
		end)
	end
})
L_1_[93]["Main"]:AddButton({
	["Name"] = L_1_[2]({
		"Buy x2 EXP ( 15 Minu",
		"tes )"
	});
	["Description"] = "75 Candy",
	["Callback"] = function()
		pcall(function()
			local L_341_ = {}
			L_341_[1] = {
				[1] = "Candies",
				[2] = "Buy";
				[3] = 1,
				[4] = 1
			};
			(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_341_[1]))
		end)
	end
})
L_1_[93]["Main"]:AddButton({
	["Name"] = "Buy Stats Refund";
	["Description"] = "75 Candy",
	["Callback"] = function()
		pcall(function()
			local L_342_ = {}
			L_342_[1] = {
				[1] = "Candies";
				[2] = "Buy";
				[3] = 1,
				[4] = 2
			};
			(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_342_[1]))
		end)
	end
})
L_1_[93]["Main"]:AddButton({
	["Name"] = "Buy Race Reroll",
	["Description"] = "100 Candy",
	["Callback"] = function()
		pcall(function()
			local L_343_ = {}
			L_343_[2] = {
				[1] = "Candies";
				[2] = "Buy";
				[3] = 1,
				[4] = 3
			};
			(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_343_[2]))
		end)
	end
})
L_1_[93]["Main"]:AddSection({
	"Christmas Items"
})
L_1_[93]["Main"]:AddButton({
	["Name"] = "Buy Elf Hat",
	["Description"] = "250 Candy";
	["Callback"] = function()
		pcall(function()
			local L_344_ = {}
			L_344_[1] = {
				[1] = "Candies";
				[2] = "Buy",
				[3] = 3;
				[4] = 1
			};
			(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_344_[1]))
		end)
	end
})
L_1_[93]["Main"]:AddButton({
	["Name"] = "Buy Santa Hat";
	["Description"] = "500 Candy",
	["Callback"] = function()
		pcall(function()
			local L_345_ = {}
			L_345_[2] = {
				[1] = "Candies",
				[2] = "Buy",
				[3] = 3,
				[4] = 2
			};
			(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_345_[2]))
		end)
	end
})
L_1_[93]["Main"]:AddButton({
	["Name"] = "Buy Sleigh",
	["Description"] = "1000 Candy",
	["Callback"] = function()
		pcall(function()
			local L_346_ = {}
			L_346_[2] = {
				[1] = "Candies";
				[2] = "Buy";
				[3] = 3,
				[4] = 3
			};
			(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_346_[2]))
		end)
	end
})
L_1_[93]["Main"]:AddSection({
	"Collect Chest"
})
ChestTW = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Farm Chest",
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_347_arg0)
		local L_348_ = {}
		L_348_[2] = L_347_arg0
		_G["AutoFarmChest"] = L_348_[2]
	end
})
L_1_["_chestCooldown"] = L_1_["_chestCooldown"] or {}
task["spawn"](function()
	while task["wait"](Sec) do
		if _G["AutoFarmChest"] then
			pcall(function()
				if plr["Team"] == nil then L_1_["EnsureTeam"]("Pirates") return end
				local char = plr["Character"]
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if not hrp then return end
				local myPos = hrp["Position"]
				local now = os.clock()
				local list = (game:GetService("CollectionService")):GetTagged("_ChestTagged")
				local best, bestD = nil, math["huge"]
				for _, c in ipairs(list) do
					if c and c["Parent"] and not c:GetAttribute("IsDisabled") then
						local cdUntil = L_1_["_chestCooldown"][c]
						local islOk = (typeof(SelectedIsland) ~= "Instance") or c:IsDescendantOf(SelectedIsland)
						if (not cdUntil or now >= cdUntil) and islOk then
							local okP, pv = pcall(function() return c:GetPivot() end)
							if okP and pv then
								local d = (pv["Position"] - myPos)["Magnitude"]
								if d < bestD then best, bestD = c, d end
							end
						end
					end
				end
				if best then
					local cf = best:GetPivot()
					L_1_["Move"].ArriveDist = 0.8 -- must actually touch the chest TouchInterest, not hover 5m above!
					L_1_["Move"].Status = "Chest: flying to " .. tostring(best["Name"])
					L_1_["_chestTrack"] = L_1_["_chestTrack"] or {}
					local tr = L_1_["_chestTrack"]
					if tr.chest ~= best then tr.chest, tr.since = best, now end
					_tp(cf, true)
					-- If sitting on chest >1.2s or >12s traveling without IsDisabled clearing, skip it for 12s
					if (bestD < 6 and now - tr.since > 1.2) or (now - tr.since > 15) then
						L_1_["_chestCooldown"][best] = now + 12
						tr.chest = nil
					end
				else
					L_1_["Move"].Status = "Chest: no chests left in server"
				end
			end)
		end
	end
end)
ChestBP = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Chest Bypass";
	["Description"] = "Instant-touch nearest tagged chest with TouchInterest; skips emptied chests";
	["Default"] = false,
	["Callback"] = function(v) _G["AutoChestBP"] = v end
})
task["spawn"](function()
	while task["wait"](0.15) do
		if _G["AutoChestBP"] then
			pcall(function()
				if plr["Team"] == nil then L_1_["EnsureTeam"]("Pirates") return end
				if L_1_["Move"].Closed then return end
				local char = plr["Character"]
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if not hrp then return end
				local now = os.clock()
				L_1_["_chestCooldown"] = L_1_["_chestCooldown"] or {}
				local best, bestD = nil, math["huge"]
				for _, c in ipairs((game:GetService("CollectionService")):GetTagged("_ChestTagged")) do
					if c and c["Parent"] and not c:GetAttribute("IsDisabled") then
						local cd = L_1_["_chestCooldown"][c]
						if not cd or now >= cd then
							local hasTouch = c:FindFirstChildWhichIsA("TouchTransmitter", true) ~= nil
							local okP, pv = pcall(function() return c:GetPivot() end)
							if okP and pv and hasTouch then
								local d = (pv["Position"] - hrp["Position"])["Magnitude"]
								if d < bestD then best, bestD = c, d end
							end
						end
					end
				end
				if best then
					local cf = best:GetPivot()
					hrp["CFrame"] = cf
					hrp["AssemblyLinearVelocity"] = Vector3["zero"]
					L_1_["_chestCooldown"][best] = now + 8
					task["wait"](0.2)
					if char:FindFirstChild("HumanoidRootPart") then
						char["HumanoidRootPart"]["CFrame"] = cf * CFrame["new"](0, 4, 0)
					end
				end
			end)
		end
	end
end)
StopI = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Stop Items";
	["Description"] = "",
	["Default"] = true,
	["Callback"] = function(L_367_arg0)
		local L_368_ = {}
		L_368_[1] = L_367_arg0
		_G["StopWhenChalice"] = L_368_[1]
	end
})
spawn(function()
	while wait(.2) do
		if _G["StopWhenChalice"] and (_G["AutoFarmChest"] or _G["AutoChestBP"]) then
			pcall(function()
				if L_1_["OwnsItem"]("God's Chalice") or L_1_["OwnsItem"]("Sweet Chalice") or L_1_["OwnsItem"]("Fist of Darkness") then
					pcall(function() if ChestBP and ChestBP.Set then ChestBP:Set(false) end end)
					_G["AutoFarmChest"] = false
					_G["AutoChestBP"] = false
					if L_1_["Move"].ActiveTarget then L_1_["Move"]:StopFlight("Stop Items: rare item obtained") end
				end
			end)
		end
	end
end)
L_1_[93]["Main"]:AddSection({
	"Collect Berry"
})
Berry = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Farm Berry";
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_369_arg0)
		local L_370_ = {}
		L_370_[2] = L_369_arg0
		_G["AutoBerry"] = L_370_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["AutoBerry"] then
			local L_371_ = {}
			L_371_[7] = game:GetService("CollectionService")
			L_371_[1] = game:GetService("Players")
			L_371_[3] = L_371_[1]["LocalPlayer"]
			L_371_[5] = L_371_[7]:GetTagged("BerryBush")
			L_371_[6], L_371_[4] = math["huge"], nil
			for L_372_forvar0 = 1, #L_371_[5], 1 do
				local L_373_ = {}
				L_373_[1] = L_372_forvar0
				L_373_[2] = L_371_[5][L_373_[1]]
				for L_374_forvar0, L_375_forvar1 in pairs(L_373_[2]:GetAttributes()) do
					local L_376_ = {}
					L_376_[1], L_376_[2] = L_374_forvar0, L_375_forvar1
					if not BerryArray or table["find"](BerryArray, L_376_[2]) then
						_tp(L_373_[2]["Parent"]:GetPivot())
						for L_377_forvar0 = 1, #L_371_[5], 1 do
							local L_378_ = {}
							L_378_[1] = L_377_forvar0
							L_378_[2] = L_371_[5][L_378_[1]]
							for L_379_forvar0, L_380_forvar1 in pairs(L_378_[2]:GetChildren()) do
								local L_381_ = {}
								L_381_[2], L_381_[1] = L_379_forvar0, L_380_forvar1
								if L_381_[1] and (not BerryArray or table["find"](BerryArray, L_381_[1]["Name"])) then
									pcall(function()
										if L_381_[1].GetPivot then _tp(L_381_[1]:GetPivot()) end
										local prompt = L_381_[1]:FindFirstChildOfClass("ProximityPrompt") or L_381_[1]:FindFirstChild("ProximityPrompt", true)
										if prompt and fireproximityprompt then fireproximityprompt(prompt) end
									end)
								end
							end
						end
					end
				end
			end
		end
	end
end)
BerryH = L_1_[93]["Main"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Farm Berry + Ho",
		"p"
	}),
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_382_arg0)
		local L_383_ = {}
		L_383_[1] = L_382_arg0
		_G["AutoBerryH"] = L_383_[1]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["AutoBerryH"] then
			local L_384_ = {}
			L_384_[5] = game:GetService("CollectionService")
			L_384_[1] = game:GetService("Players")
			L_384_[4] = L_384_[1]["LocalPlayer"]
			L_384_[3] = L_384_[5]:GetTagged("BerryBush")
			if #L_384_[3] == 0 then
				local L_385_ = {}
				L_385_[3] = game:GetService("TeleportService")
				L_385_[1] = {}
				L_385_[5], L_385_[2] = pcall(function()
					L_385_[1] = (game:GetService("HttpService")):JSONDecode(game:HttpGet(L_1_[2]({
						"https://games.roblox";
						".com/v1/games/"
					}) .. (game["PlaceId"] .. L_1_[2]({
						"/servers/Public?sort",
						"Order=Asc&limit=100"
					}))))
				end)
				if L_385_[5] and L_385_[1]["data"] then
					for L_386_forvar0, L_387_forvar1 in pairs(L_385_[1]["data"]) do
						local L_388_ = {}
						L_388_[2], L_388_[1] = L_386_forvar0, L_387_forvar1
						if L_388_[1]["playing"] < L_388_[1]["maxPlayers"] and L_388_[1]["id"] ~= game["JobId"] then
							L_385_[3]:TeleportToPlaceInstance(game["PlaceId"], L_388_[1]["id"], L_384_[4])
							break
						end
					end
				end
			else
				for L_389_forvar0 = 1, #L_384_[3], 1 do
					local L_390_ = {}
					L_390_[1] = L_389_forvar0
					L_390_[3] = L_384_[3][L_390_[1]]
					for L_391_forvar0, L_392_forvar1 in pairs(L_390_[3]:GetAttributes()) do
						local L_393_ = {}
						L_393_[3], L_393_[2] = L_391_forvar0, L_392_forvar1
						if not BerryArray or table["find"](BerryArray, L_393_[2]) then
							_tp(L_390_[3]["Parent"]:GetPivot())
							for L_394_forvar0 = 1, #L_384_[3], 1 do
								local L_395_ = {}
								L_395_[1] = L_394_forvar0
								L_395_[3] = L_384_[3][L_395_[1]]
								for L_396_forvar0, L_397_forvar1 in pairs(L_395_[3]:GetChildren()) do
									local L_398_ = {}
									L_398_[2], L_398_[3] = L_396_forvar0, L_397_forvar1
									if L_398_[3] and (not BerryArray or table["find"](BerryArray, L_398_[3]["Name"])) then
										pcall(function()
											if L_398_[3].GetPivot then _tp(L_398_[3]:GetPivot()) end
											local prompt = L_398_[3]:FindFirstChildOfClass("ProximityPrompt") or L_398_[3]:FindFirstChild("ProximityPrompt", true)
											if prompt and fireproximityprompt then fireproximityprompt(prompt) end
										end)
									end
								end
							end
						end
					end
				end
			end
		end
	end
end)
L_1_[93]["Main"]:AddSection({
	"Farm Mob"
})
if World1 then
	L_1_[93]["Main"]:AddDropdown({
		["Name"] = "Select Mob",
		["Default"] = false,
		["Options"] = {
			"Bandit";
			"Monkey";
			"Gorilla";
			"Pirate";
			"Brute";
			"Desert Bandit";
			"Desert Officer",
			"Snow Bandit";
			"Snowman";
			"Chief Petty Officer";
			"Sky Bandit",
			"Dark Master",
			"Toga Warrior";
			"Gladiator",
			"Military Soldier";
			"Military Spy",
			"Fishman Warrior";
			"Fishman Commando",
			"God's Guard";
			"Shanda",
			"Royal Squad";
			"Royal Soldier",
			"Galley Pirate";
			"Galley Captain"
		},
		["Callback"] = function(L_399_arg0)
			local L_400_ = {}
			L_400_[1] = L_399_arg0;
			(getgenv())["SelectMob"] = L_400_[1]
		end
	})
end
if World2 then
	L_1_[93]["Main"]:AddDropdown({
		["Name"] = "Select Mob";
		["Default"] = false;
		["Options"] = {
			"Raider";
			"Mercenary";
			"Swan Pirate";
			"Factory Staff",
			"Marine Lieutenant",
			"Marine Captain",
			"Zombie";
			"Vampire";
			"Snow Trooper",
			"Winter Warrior";
			"Lab Subordinate";
			"Horned Warrior",
			"Magma Ninja",
			"Lava Pirate";
			"Ship Deckhand";
			"Ship Engineer";
			"Ship Steward";
			"Ship Officer";
			"Arctic Warrior";
			"Snow Lurker";
			"Sea Soldier";
			"Water Fighter"
		};
		["Callback"] = function(L_401_arg0)
			local L_402_ = {}
			L_402_[2] = L_401_arg0;
			(getgenv())["SelectMob"] = L_402_[2]
		end
	})
end
if World3 then
	L_1_[93]["Main"]:AddDropdown({
		["Name"] = "Select Mob",
		["Default"] = false,
		["Options"] = {
			"Pirate Millionaire";
			"Dragon Crew Warrior",
			"Dragon Crew Archer";
			"Female Islander",
			"Giant Islander";
			"Marine Commodore";
			"Marine Rear Admiral",
			"Fishman Raider",
			"Fishman Captain",
			"Forest Pirate",
			"Mythological Pirate",
			"Jungle Pirate",
			"Musketeer Pirate";
			"Reborn Skeleton",
			"Living Zombie",
			"Demonic Soul";
			"Possessed Mummy";
			"Peanut Scout";
			"Peanut President",
			"Ice Cream Chef",
			"Ice Cream Commander";
			"Cookie Crafter";
			"Cake Guard";
			"Baking Staff";
			"Head Baker";
			"Cocoa Warrior",
			L_1_[2]({
				"Chocolate Bar Battle";
				"r"
			}),
			"Sweet Thief",
			"Candy Rebel",
			"Candy Pirate",
			"Snow Demon",
			"Isle Outlaw",
			"Island Boy",
			"Sun-kissed Warrior",
			"Isle Champion"
		};
		["Callback"] = function(L_403_arg0)
			local L_404_ = {}
			L_404_[1] = L_403_arg0;
			(getgenv())["SelectMob"] = L_404_[1]
		end
	})
end
L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Kill Mob";
	["Default"] = false,
	["Callback"] = function(L_405_arg0)
		local L_406_ = {}
		L_406_[2] = L_405_arg0
		_G["AutoKillMob"] = L_406_[2]
	end
})
spawn(function()
	while wait() do
		if _G["AutoKillMob"] then
			pcall(function()
				if (game:GetService("Workspace"))["Enemies"]:FindFirstChild((getgenv())["SelectMob"]) then
					for L_407_forvar0, L_408_forvar1 in pairs((game:GetService("Workspace"))["Enemies"]:GetChildren()) do
						local L_409_ = {}
						L_409_[3], L_409_[1] = L_407_forvar0, L_408_forvar1
						if L_409_[1]["Name"] == (getgenv())["SelectMob"] then
							if L_409_[1]:FindFirstChild("Humanoid") and (L_409_[1]:FindFirstChild("HumanoidRootPart") and L_409_[1]["Humanoid"]["Health"] > 0) then
								repeat
									(game:GetService("RunService"))["Heartbeat"]:Wait()
									L_1_[4]["Kill"](L_409_[1], _G["AutoKillMob"])
								until not _G["AutoKillMob"] or not L_409_[1]["Parent"] or L_409_[1]["Humanoid"]["Health"] <= 0
							end
						end
					end
				end
			end)
		end
	end
end)
L_1_[93]["Main"]:AddSection({
	"Farm All Island"
})
L_1_[65] = {
	["Pirates"] = {
		["CFrame"] = CFrame["new"](-2709.67944, 24.5206585, 2104.24585, -0.744724929, -3.97967455e-08, -0.667371571, 4.32403588e-08, 1, -1.07884304e-07, .667371571, -1.09201515e-07, -0.744724929),
		["Mobs"] = {
			"Bandit"
		}
	};
	["Marine"] = {
		["CFrame"] = CFrame["new"](-2709.67944, 24.5206585, 2104.24585, -0.744724929, -3.97967455e-08, -0.667371571, 4.32403588e-08, 1, -1.07884304e-07, .667371571, -1.09201515e-07, -0.744724929),
		["Mobs"] = {
			"Trainee"
		}
	};
	["Jungle"] = {
		["CFrame"] = CFrame["new"](-1600, 36, 150);
		["Mobs"] = {
			"Monkey";
			"Gorilla"
		}
	};
	["Pirate Village"] = {
		["CFrame"] = CFrame["new"](-1100, 4, 3850),
		["Mobs"] = {
			"Pirate",
			"Brute"
		}
	};
	["Desert"] = {
		["CFrame"] = CFrame["new"](1090, 7, 4370);
		["Mobs"] = {
			"Desert Bandit";
			"Desert Officer"
		}
	};
	["Frozen Village"] = {
		["CFrame"] = CFrame["new"](1200, 28, -1500);
		["Mobs"] = {
			"Snow Bandit";
			"Snowman"
		}
	};
	["Marine Fortress"] = {
		["CFrame"] = CFrame["new"](-4500, 20, 4250),
		["Mobs"] = {
			"Chief Petty Officer"
		}
	};
	["Skylands Lower"] = {
		["CFrame"] = CFrame["new"](-5000, 700, -2500),
		["Mobs"] = {
			"Sky Bandit",
			"Dark Master"
		}
	};
	["Prison"] = {
		["CFrame"] = CFrame["new"](4875, 6, 735),
		["Mobs"] = {
			"Prisoner",
			"Dangerous Prisoner"
		}
	};
	["Colosseum"] = {
		["CFrame"] = CFrame["new"](-1500, 60, -290),
		["Mobs"] = {
			"Toga Warrior";
			"Gladiator"
		}
	},
	["Magma Village"] = {
		["CFrame"] = CFrame["new"](-5200, 8, 8400);
		["Mobs"] = {
			"Military Soldier";
			"Military Spy"
		}
	};
	["Underwater City"] = {
		["CFrame"] = CFrame["new"](61160, 5, 1819),
		["Mobs"] = {
			"Fishman Warrior";
			"Fishman Commando"
		}
	};
	["Skylands Upper"] = {
		["CFrame"] = CFrame["new"](-7880, 5545, -380);
		["Mobs"] = {
			"Shanda";
			"Royal Squad";
			"Royal Soldier"
		}
	}
}
L_1_[32] = {
	["Kingdom of Rose"] = {
		["CFrame"] = CFrame["new"](-321, 73, 297);
		["Mobs"] = {
			"Raider";
			"Mercenary",
			"Swan Pirate";
			"Factory Staff"
		}
	},
	["Green Zone"] = {
		["CFrame"] = CFrame["new"](-2447, 73, -3211);
		["Mobs"] = {
			"Marine Lieutenant",
			"Marine Captain"
		}
	};
	["Graveyard Island"] = {
		["CFrame"] = CFrame["new"](-9515, 142, 5536);
		["Mobs"] = {
			"Zombie";
			"Vampire"
		}
	},
	["Snow Mountain"] = {
		["CFrame"] = CFrame["new"](561, 401, -5306),
		["Mobs"] = {
			"Snow Trooper";
			"Winter Warrior"
		}
	};
	["Hot and Cold (Cold)"] = {
		["CFrame"] = CFrame["new"](-6026, 15, -5062),
		["Mobs"] = {
			"Lab Subordinate",
			"Horned Warrior"
		}
	},
	["Hot and Cold (Hot)"] = {
		["CFrame"] = CFrame["new"](-5478, 15, -5240);
		["Mobs"] = {
			"Magma Ninja",
			"Lava Pirate"
		}
	},
	["Cursed Ship"] = {
		["CFrame"] = CFrame["new"](902, 126, 33071),
		["Mobs"] = {
			"Ship Deckhand",
			"Ship Engineer",
			"Ship Steward",
			"Ship Officer"
		}
	},
	["Ice Castle"] = {
		["CFrame"] = CFrame["new"](6137, 294, -6747);
		["Mobs"] = {
			"Arctic Warrior",
			"Snow Lurker"
		}
	};
	["Forgotten Island"] = {
		["CFrame"] = CFrame["new"](-3043, 238, -10191);
		["Mobs"] = {
			"Sea Soldier",
			"Water Fighter"
		}
	}
}
L_1_[98] = {
	["Port Town"] = {
		["CFrame"] = CFrame["new"](-290, 44, 5450);
		["Mobs"] = {
			"Pirate Millionaire";
			"Pistol Billionaire"
		}
	};
	["Hydra Island"] = {
		["CFrame"] = CFrame["new"](5228, 604, 345),
		["Mobs"] = {
			"Dragon Crew Warrior";
			"Dragon Crew Archer";
			"Female Islander";
			"Giant Islander",
			"Training Dummy"
		}
	};
	["Great Tree"] = {
		["CFrame"] = CFrame["new"](2682, 1682, -7190),
		["Mobs"] = {
			"Marine Commodore",
			"Marine Rear Admiral"
		}
	};
	["Floating Turtle"] = {
		["CFrame"] = CFrame["new"](-12000, 331, -8500),
		["Mobs"] = {
			"Forest Pirate",
			"Mythological Pirate",
			"Jungle Pirate";
			"Musketeer Pirate",
			"Fishman Raider",
			"Fishman Captain"
		}
	},
	["Haunted Castle"] = {
		["CFrame"] = CFrame["new"](-9515, 142, 5536),
		["Mobs"] = {
			"Reborn Skeleton";
			"Living Zombie";
			"Demonic Soul",
			"Possessed Mummy"
		}
	};
	["Sea of Treats"] = {
		["CFrame"] = CFrame["new"](-1145, 13, -14450),
		["Mobs"] = {
			"Peanut Scout";
			"Peanut President";
			"Ice Cream Commander";
			"Cookie Crafter";
			"Cake Guard",
			"Baking Staff",
			"Head Baker",
			"Cocoa Warrior";
			L_1_[2]({
				"Chocolate Bar Battle",
				"r"
			}),
			"Sweet Thief";
			"Candy Rebel"
		}
	};
	["Tiki Outpost"] = {
		["CFrame"] = CFrame["new"](-16200, 90, -17300);
		["Mobs"] = {
			"Isle Outlaw";
			"Island Boy",
			"Sun-kissed Warrior",
			"Isle Champion"
		}
	},
	["Submerged Island"] = {
		["CFrame"] = CFrame["new"](-3200, -10, -10000);
		["Mobs"] = {
			"Reef Bandit";
			"Coral Pirate",
			"Sea Chanter";
			"Ocean Prophet";
			"High Disciple",
			"Grand Devotee"
		}
	}
}
if World1 then
	L_1_[93]["Main"]:AddDropdown({
		["Name"] = "Select Island",
		["Options"] = {
			"Pirates",
			"Marine",
			"Jungle";
			"Pirate Village",
			"Desert";
			"Frozen Village";
			"Marine Fortress";
			"Skylands Lower",
			"Prison",
			"Colosseum",
			"Magma Village";
			"Underwater City",
			"Skylands Upper"
		};
		["Callback"] = function(L_410_arg0)
			local L_411_ = {}
			L_411_[1] = L_410_arg0
			_G["SelectIsland"] = L_411_[1]
		end
	})
end
if World2 then
	L_1_[93]["Main"]:AddDropdown({
		["Name"] = "Select Island",
		["Options"] = {
			"Kingdom of Rose",
			"Green Zone",
			"Graveyard Island";
			"Snow Mountain";
			"Hot and Cold (Cold)",
			"Hot and Cold (Hot)",
			"Cursed Ship",
			"Ice Castle";
			"Forgotten Island"
		},
		["Callback"] = function(L_412_arg0)
			local L_413_ = {}
			L_413_[1] = L_412_arg0
			_G["SelectIsland"] = L_413_[1]
		end
	})
end
if World3 then
	L_1_[93]["Main"]:AddDropdown({
		["Name"] = "Select Island";
		["Options"] = {
			"Port Town";
			"Hydra Island";
			"Great Tree";
			"Floating Turtle",
			"Haunted Castle";
			"Sea of Treats";
			"Tiki Outpost";
			"Submerged Island"
		},
		["Callback"] = function(L_414_arg0)
			local L_415_ = {}
			L_415_[2] = L_414_arg0
			_G["SelectIsland"] = L_415_[2]
		end
	})
end
if World1 then
	L_1_[60] = L_1_[65]
elseif World2 then
	L_1_[60] = L_1_[32]
elseif World3 then
	L_1_[60] = L_1_[98]
end
L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Farm All Island",
	["Default"] = false;
	["Callback"] = function(L_416_arg0)
		local L_417_ = {}
		L_417_[1] = L_416_arg0
		_G["AutoFarmIsland"] = L_417_[1]
	end
})
task["spawn"](function()
	while task["wait"](.2) do
		local L_418_ = {}
		if not _G["AutoFarmIsland"] then
			continue
		end
		if not _G["SelectIsland"] then
			continue
		end
		if not L_1_[60] then
			continue
		end
		L_418_[1] = L_1_[60][_G["SelectIsland"]]
		if not L_418_[1] then
			continue
		end
		L_418_[3] = L_418_[1]["CFrame"]
		L_418_[2] = L_418_[1]["Mobs"]
		L_418_[5] = {}
		for L_419_forvar0, L_420_forvar1 in ipairs(L_418_[2]) do
			local L_421_ = {}
			L_421_[3], L_421_[1] = L_419_forvar0, L_420_forvar1
			L_418_[5][L_421_[1]] = true
		end
		L_418_[4] = false
		for L_422_forvar0, L_423_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
			local L_424_ = {}
			L_424_[3], L_424_[2] = L_422_forvar0, L_423_forvar1
			if L_418_[5][L_424_[2]["Name"]] and (L_424_[2]:FindFirstChild("Humanoid") and (L_424_[2]:FindFirstChild("HumanoidRootPart") and L_424_[2]["Humanoid"]["Health"] > 0)) then
				L_418_[4] = true
				repeat
					task["wait"]()
					_tp(L_424_[2]["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 10, 0))
					L_1_[4]["Kill"](L_424_[2], true)
				until not _G["AutoFarmIsland"] or not L_424_[2]["Parent"] or L_424_[2]["Humanoid"]["Health"] <= 0
			end
		end
		if not L_418_[4] then
			_tp(L_418_[3])
		end
	end
end)
L_1_[93]["Main"]:AddSection({
	"Farm Elite Hunter"
})
Process = L_1_[93]["Main"]:AddParagraph({
	["Title"] = "Elites Process ";
	["Content"] = ""
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			Process:SetDesc("Elite Procress :  " .. L_1_[18]["Remotes"]["CommF_"]:InvokeServer("EliteHunter", "Progress"))
		end)
	end
end)
EliteHunter = L_1_[93]["Main"]:AddParagraph({
	["Title"] = "Elite Spawn";
	["Content"] = "Status: "
})
spawn(function()
	local L_425_ = {}
	L_425_[2] = ""
	while wait(1) do
		local L_426_ = {}
		L_426_[3] = ((game:GetService("ReplicatedStorage")):FindFirstChild("Diablo") or (game:GetService("ReplicatedStorage")):FindFirstChild("Deandre") or (game:GetService("ReplicatedStorage")):FindFirstChild("Urban") or (game:GetService("Workspace"))["Enemies"]:FindFirstChild("Diablo") or (game:GetService("Workspace"))["Enemies"]:FindFirstChild("Deandre") or (game:GetService("Workspace"))["Enemies"]:FindFirstChild("Urban")) and "✅️" or "❌️"
		L_426_[1] = (game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("EliteHunter", "Progress")
		if L_426_[3] ~= L_425_[2] then
			EliteHunter:SetDesc("Status: " .. (L_426_[3] .. (" | Killed: " .. L_426_[1])))
			L_425_[2] = L_426_[3]
		end
	end
end)
EliteQ = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Farm Elite";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_427_arg0)
		local L_428_ = {}
		L_428_[1] = L_427_arg0
		_G["FarmEliteHunt"] = L_428_[1]
	end
})
spawn(function()
	while wait(1) do
		pcall(function()
			if _G["FarmEliteHunt"] then
				local L_429_ = {}
				L_429_[2] = L_1_[136]["PlayerGui"]["Main"]["Quest"]
				L_429_[3] = L_429_[2]["Container"]["QuestTitle"]["Title"]["Text"]
				if not L_429_[2]["Visible"] then
					local L_430_ = {}
					L_430_[2] = L_1_[18]["Remotes"]["CommF_"]:InvokeServer("EliteHunter")
					if L_430_[2] == nil or string["find"](L_430_[2], "Cooldown") then
						wait(10)
						return
					end
					task["wait"](1)
				else
					local L_431_ = {}
					L_431_[2] = nil
					for L_432_forvar0, L_433_forvar1 in pairs({
						"Diablo";
						"Urban",
						"Deandre"
					}) do
						local L_434_ = {}
						L_434_[2], L_434_[3] = L_432_forvar0, L_433_forvar1
						if string["find"](L_429_[3], L_434_[3]) then
							L_431_[2] = L_434_[3]
							break
						end
					end
					if L_431_[2] then
						local L_435_ = {}
						L_435_[2] = nil
						for L_436_forvar0, L_437_forvar1 in pairs(L_1_[18]:GetChildren()) do
							local L_438_ = {}
							L_438_[2], L_438_[3] = L_436_forvar0, L_437_forvar1
							if L_438_[3]["Name"] == L_431_[2] and L_438_[3]:FindFirstChild("HumanoidRootPart") then
								L_435_[2] = L_438_[3]
								break
							end
						end
						for L_439_forvar0, L_440_forvar1 in pairs(Enemies:GetChildren()) do
							local L_441_ = {}
							L_441_[1], L_441_[3] = L_439_forvar0, L_440_forvar1
							if L_441_[3]["Name"] == L_431_[2] and L_1_[4]["Alive"](L_441_[3]) then
								L_435_[2] = L_441_[3]
								break
							end
						end
						if L_435_[2] and L_435_[2]:FindFirstChild("HumanoidRootPart") then
							_tp(L_435_[2]["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 30, 0))
							repeat
								wait()
								L_1_[4]["Kill"](L_435_[2], _G["FarmEliteHunt"])
							until not _G["FarmEliteHunt"] or not L_435_[2]["Parent"] or L_435_[2]["Humanoid"]["Health"] <= 0 or not L_429_[2]["Visible"]
						else
							wait(5)
						end
					else
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("AbandonQuest")
					end
				end
			end
		end)
	end
end)
EliteH = L_1_[93]["Main"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Farm Elite + Ho";
		"p"
	}),
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_442_arg0)
		local L_443_ = {}
		L_443_[2] = L_442_arg0
		_G["FarmEliteH"] = L_443_[2]
	end
})
L_1_[35] = function()
	local L_444_ = {}
	L_444_[5] = game:GetService("HttpService")
	L_444_[3] = game:GetService("TeleportService")
	L_444_[2] = L_1_[2]({
		"https://games.roblox",
		".com/v1/games/"
	})
	L_444_[1] = game["PlaceId"]
	L_444_[4] = {}
	L_444_[8] = ""
	L_444_[7] = false
	repeat
		local L_445_ = {}
		L_445_[3], L_445_[2] = pcall(function()
			return game:HttpGet(L_444_[2] .. (L_444_[1] .. (L_1_[2]({
				"/servers/Public?sort",
				"Order=Asc&limit=100&",
				"cursor="
			}) .. L_444_[8])))
		end)
		if L_445_[3] and L_445_[2] then
			local L_446_ = {}
			L_446_[2] = L_444_[5]:JSONDecode(L_445_[2])
			if L_446_[2]["data"] then
				for L_447_forvar0, L_448_forvar1 in pairs(L_446_[2]["data"]) do
					local L_449_ = {}
					L_449_[2], L_449_[1] = L_447_forvar0, L_448_forvar1
					if L_449_[1]["playing"] < L_449_[1]["maxPlayers"] and L_449_[1]["id"] ~= game["JobId"] then
						L_444_[7] = true
						L_444_[3]:TeleportToPlaceInstance(L_444_[1], L_449_[1]["id"])
						break
					end
				end
				L_444_[8] = L_446_[2]["nextPageCursor"] or ""
			end
		end
	until not L_444_[8] or L_444_[7]
end
spawn(function()
	while task["wait"](1) do
		pcall(function()
			if _G["FarmEliteH"] then
				local L_450_ = {}
				L_450_[2] = L_1_[136]["PlayerGui"]["Main"]["Quest"]
				L_450_[1] = L_450_[2]["Container"]["QuestTitle"]["Title"]["Text"]
				if not L_450_[2]["Visible"] then
					local L_451_ = {}
					L_451_[1] = L_1_[18]["Remotes"]["CommF_"]:InvokeServer("EliteHunter")
					if L_451_[1] == nil or string["find"](L_451_[1], "Cooldown") then
						L_1_[35]()
						return
					end
					task["wait"](1)
				else
					local L_452_ = {}
					L_452_[1] = nil
					for L_453_forvar0, L_454_forvar1 in pairs({
						"Diablo",
						"Urban",
						"Deandre"
					}) do
						local L_455_ = {}
						L_455_[3], L_455_[1] = L_453_forvar0, L_454_forvar1
						if string["find"](L_450_[1], L_455_[1]) then
							L_452_[1] = L_455_[1]
							break
						end
					end
					if L_452_[1] then
						local L_456_ = {}
						L_456_[1] = nil
						for L_457_forvar0, L_458_forvar1 in pairs(L_1_[18]:GetChildren()) do
							local L_459_ = {}
							L_459_[1], L_459_[2] = L_457_forvar0, L_458_forvar1
							if L_459_[2]["Name"] == L_452_[1] and L_459_[2]:FindFirstChild("HumanoidRootPart") then
								L_456_[1] = L_459_[2]
								break
							end
						end
						for L_460_forvar0, L_461_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
							local L_462_ = {}
							L_462_[3], L_462_[1] = L_460_forvar0, L_461_forvar1
							if L_462_[1]["Name"] == L_452_[1] and L_1_[4]["Alive"](L_462_[1]) then
								L_456_[1] = L_462_[1]
								break
							end
						end
						if L_456_[1] and L_456_[1]:FindFirstChild("HumanoidRootPart") then
							_tp(L_456_[1]["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 30, 0))
							repeat
								wait()
								L_1_[4]["Kill"](L_456_[1], _G["FarmEliteH"])
							until not _G["FarmEliteH"] or not L_456_[1]["Parent"] or L_456_[1]["Humanoid"]["Health"] <= 0 or not L_450_[2]["Visible"]
						else
							task["wait"](5)
							L_1_[35]()
						end
					else
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("AbandonQuest")
						task["wait"](1)
						L_1_[35]()
					end
				end
			end
		end)
	end
end)
L_1_[93]["Main"]:AddSection({
	"Farm Rip Indra"
})
L_1_[93]["Main"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Attack Rip Indr",
		"a"
	}),
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_463_arg0)
		local L_464_ = {}
		L_464_[1] = L_463_arg0
		_G["AutoRipIngay"] = L_464_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["AutoRipIngay"] then
				local L_465_ = {}
				L_465_[2] = GetConnectionEnemies("rip_indra")
				if not GetWP("Dark Dagger") or not GetIn("Valkyrie") and L_465_[2] then
					repeat
						wait()
						L_1_[4]["Kill"](L_465_[2], _G["AutoRipIngay"])
					until not _G["AutoRipIngay"] or not L_465_[2]["Parent"] or L_465_[2]["Humanoid"]["Health"] <= 0
				else
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](-5097.93164, 316.447021, -3142.66602, -0.405007899, -4.31682743e-08, .914313197, -1.90943332e-08, 1, 3.8755779e-08, -0.914313197, -1.76180437e-09, -0.405007899))
					wait(.1)
					_tp(CFrame["new"](-5344.822265625, 423.98541259766, -2725.0930175781))
				end
			end
		end)
	end
end)
L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Unlocked Haki";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_466_arg0)
		local L_467_ = {}
		L_467_[1] = L_466_arg0
		_G["AutoUnHaki"] = L_467_[1]
	end
})
AuraSkin = function(L_468_arg0)
	local L_469_ = {}
	L_469_[2] = L_468_arg0
	L_469_[1] = {
		[1] = {
			["StorageName"] = L_469_[2];
			["Type"] = "AuraSkin",
			["Context"] = "Equip"
		}
	};
	(((L_1_[18]:WaitForChild("Modules")):WaitForChild("Net")):WaitForChild("RF/FruitCustomizerRF")):InvokeServer(unpack(L_469_[1]))
end
VaildColor = function(inst)
	if inst and inst["BrickColor"] then
		return tostring(inst["BrickColor"]) == "Lime green"
	end
	return false -- MUST return false, not nil (`nil == false` is false in Lua -> killed AutoUnHaki!)
end
HakiCalculate = function(L_472_arg0)
	local L_473_ = {}
	L_473_[1] = L_472_arg0
	L_473_[3] = {
		["Really red"] = "Pure Red",
		["Oyster"] = "Snow White";
		["Hot pink"] = "Winter Sky"
	}
	if L_473_[1] and L_473_[1]["BrickColor"] then
		return L_473_[3][tostring(L_473_[1]["BrickColor"])]
	end
end
spawn(function()
	while wait(Sec) do
		if _G["AutoUnHaki"] then
			pcall(function()
				local L_474_ = {}
				L_474_[2] = workspace["Map"]["Boat Castle"]:FindFirstChild("Summoner")
				if L_474_[2] and L_474_[2]:FindFirstChild("Circle") then
					for L_475_forvar0, L_476_forvar1 in pairs((L_474_[2]:FindFirstChild("Circle")):GetChildren()) do
						local L_477_ = {}
						L_477_[1], L_477_[2] = L_475_forvar0, L_476_forvar1
						if L_477_[2]["Name"] == "Part" then
							local L_478_ = {}
							L_478_[1] = L_477_[2]:FindFirstChild("Part")
							if not VaildColor(L_478_[1]) then
								local skin = HakiCalculate(L_478_[1]) or HakiCalculate(L_477_[2])
								if skin then pcall(AuraSkin, skin) end
								local padStart = os.clock()
								if L_1_["GoNear"]((L_478_[1] and L_478_[1]["CFrame"] or L_477_[2]["CFrame"]) * CFrame["new"](0, 3, 0), "AutoUnHaki", 20, 4) then
									repeat
										task["wait"](0.2)
										_tp((L_478_[1] or L_477_[2])["CFrame"] * CFrame["new"](0, 2, 0), true)
									until VaildColor(L_478_[1]) or not _G["AutoUnHaki"] or (os.clock() - padStart > 12)
								end
							end
						end
					end
				end
			end)
		end
	end
end)
L_1_[93]["Main"]:AddSection({
	"Farming Cake"
})
MobKilled = L_1_[93]["Main"]:AddParagraph({
	["Title"] = "Cake Princes :";
	["Content"] = ""
})
spawn(function()
	while wait(.2) do
		pcall(function()
			local L_479_ = {}
			L_479_[1] = string["match"](L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CakePrinceSpawner"), "%d+")
			if L_479_[1] then
				MobKilled:SetDesc(" Killed : " .. 500 - L_479_[1])
			end
		end)
	end
end)
Cake = L_1_[93]["Main"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Farm Cake Princ",
		"e"
	}),
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_480_arg0)
		local L_481_ = {}
		L_481_[2] = L_480_arg0
		_G["Auto_Cake_Prince"] = L_481_[2]
	end
})
spawn(function()
	while task["wait"]() do
		if _G["Auto_Cake_Prince"] and not _G["AutoRaidCastle"] then
			pcall(function()
				local L_482_ = {}
				L_482_[4] = game["Players"]["LocalPlayer"]
				L_482_[6] = L_482_[4]["Character"] and L_482_[4]["Character"]:FindFirstChild("HumanoidRootPart")
				L_482_[3] = L_482_[4]["PlayerGui"]["Main"]["Quest"]
				L_482_[5] = workspace["Enemies"]
				L_482_[1] = workspace["Map"]:FindFirstChild("CakeLoaf")
				L_482_[7] = L_482_[1] and L_482_[1]:FindFirstChild("BigMirror")
				if not L_482_[6] then
					return
				end
				if _G["AcceptQuestC"] and (L_482_[3] and not L_482_[3]["Visible"]) then
					local L_483_ = {}
					L_483_[4] = CFrame["new"](-1927.92, 37.8, -12842.54)
					_tp(L_483_[4])
					while (L_483_[4]["Position"] - L_482_[6]["Position"])["Magnitude"] > 50 do
						task["wait"](.2)
					end
					L_483_[1] = math["random"](1, 4)
					L_483_[3] = {
						[1] = {
							"StartQuest",
							"CakeQuest2",
							2
						};
						[2] = {
							"StartQuest";
							"CakeQuest2";
							1
						};
						[3] = {
							"StartQuest";
							"CakeQuest1",
							1
						};
						[4] = {
							"StartQuest";
							"CakeQuest1";
							2
						}
					}
					pcall(function()
						game["ReplicatedStorage"]["Remotes"]["CommF_"]:InvokeServer(unpack(L_483_[3][L_483_[1]]))
					end)
				end
				if not L_482_[1] then
					_tp(CFrame["new"](-2077, 252, -12373))
					task["wait"](2)
					return
				end
				if L_482_[7] and (L_482_[7]["Other"]["Transparency"] == 0 or L_482_[5]:FindFirstChild("Cake Prince")) then
					local L_484_ = {}
					L_484_[1] = GetConnectionEnemies("Cake Prince")
					if L_484_[1] then
						repeat
							task["wait"]()
							L_1_[4]["Kill2"](L_484_[1], _G["Auto_Cake_Prince"])
						until not _G["Auto_Cake_Prince"] or not L_484_[1]["Parent"] or L_484_[1]["Humanoid"]["Health"] <= 0
					else
						_tp(CFrame["new"](-2151.82, 149.32, -12404.91))
					end
				else
					local L_485_ = {}
					L_485_[3] = {
						"Cookie Crafter",
						"Cake Guard",
						"Baking Staff";
						"Head Baker"
					}
					L_485_[2] = GetConnectionEnemies(L_485_[3])
					if L_485_[2] then
						repeat
							task["wait"]()
							L_1_[4]["Kill"](L_485_[2], _G["Auto_Cake_Prince"])
						until not _G["Auto_Cake_Prince"] or not L_485_[2]["Parent"] or L_485_[2]["Humanoid"]["Health"] <= 0 or L_482_[7] and L_482_[7]["Other"]["Transparency"] == 0
					else
						_tp(CFrame["new"](-2077, 252, -12373))
					end
				end
			end)
		end
	end
end)
CakeQ = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Accept Quests";
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_486_arg0)
		local L_487_ = {}
		L_487_[2] = L_486_arg0
		_G["AcceptQuestC"] = L_487_[2]
	end
})
CakeSM = L_1_[93]["Main"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Summon Cake Pri",
		"nce"
	}),
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_488_arg0)
		local L_489_ = {}
		L_489_[1] = L_488_arg0
		_G["AutoSpawnCP"] = L_489_[1]
	end
})
spawn(function()
	while task["wait"](2) do
		if _G["AutoSpawnCP"] then
			pcall(function()
				local L_490_ = {}
				L_490_[3] = game["ReplicatedStorage"]["Remotes"]["CommF_"]
				L_490_[4] = workspace["Enemies"]
				L_490_[1] = workspace["Map"]["CakeLoaf"]:FindFirstChild("BigMirror")
				if not L_490_[1] then
					return
				end
				if L_490_[4]:FindFirstChild("Cake Prince") then
					return
				end
				if L_490_[1]["Other"]["Transparency"] == 0 then
					return
				end
				L_490_[3]:InvokeServer("CakePrinceSpawner", true)
			end)
		end
	end
end)
L_1_[93]["Main"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Dough King [Ful";
		"ly]"
	}),
	["Default"] = false;
	["Callback"] = function(L_491_arg0)
		local L_492_ = {}
		L_492_[1] = L_491_arg0
		_G["AutoDoughKing"] = L_492_[1]
	end
})
spawn(function()
	while wait() do
		if _G["AutoDoughKing"] then
			pcall(function()
				if not workspace["Map"]["CakeLoaf"]:FindFirstChild("RedDoor") then
					if GetBP("Red Key") then
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CakeScientist", "Check")
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("RaidsNpc", "Check")
					end
				elseif workspace["Map"]["CakeLoaf"]:FindFirstChild("RedDoor") then
					if GetBP("Red Key") then
						repeat
							task["wait"]()
							_tp(CFrame["new"](-2681.97998, 64.3921585, -12853.7363, .149007782, -1.87902192e-08, .98883605, 3.60619588e-08, 1, 1.35681812e-08, -0.98883605, 3.36376011e-08, .149007782))
						until not(getgenv())["AutoDoughKing"] or (L_1_[136]["Character"]["HumanoidRootPart"]["CFrame"] - CFrame["new"](-2681.97998, 64.3921585, -12853.7363, .149007782, -1.87902192e-08, .98883605, 3.60619588e-08, 1, 1.35681812e-08, -0.98883605, 3.36376011e-08, .149007782))["Magnitude"] <= 5
						EquipWeapon("Red Key")
					end
				elseif GetConnectionEnemies("Dough King") then
					local L_493_ = {}
					L_493_[1] = GetConnectionEnemies("Dough King")
					if L_493_[1] then
						repeat
							task["wait"]()
							L_1_[4]["Kill"](L_493_[1], _G["AutoDoughKing"])
						until not _G["AutoDoughKing"] or not L_493_[1]["Parent"] or L_493_[1]["Humanoid"]["Health"] <= 0
					else
						_tp(CFrame["new"](-1943.6765136719, 251.50956726074, -12337.880859375))
					end
				end
				if GetBP("Sweet Chalice") then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CakePrinceSpawner", true)
					_G["AutoAttackDoughKing"] = true
				else
					_G["AutoAttackDoughKing"] = false
				end
				if GetBP("God's Chalice") and GetM("Conjured Cocoa") >= 10 then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("SweetChaliceNpc")
				end
				if not L_1_[136]["Backpack"]:FindFirstChild("God's Chalice") or L_1_[136]["Character"]:FindFirstChild("God's Chalice") then
					_G["FarmEliteHunt"] = true
				else
					_G["FarmEliteHunt"] = false
				end
				if GetM("Conjured Cocoa") <= 10 then
					local L_494_ = {}
					L_494_[2] = GetConnectionEnemies({
						"Cocoa Warrior";
						L_1_[2]({
							"Chocolate Bar Battle";
							"r"
						})
					})
					if L_494_[2] then
						repeat
							task["wait"]()
							L_1_[4]["Kill"](L_494_[2], _G["AutoDoughKing"])
						until _G["AutoDoughKing"] == false or not L_494_[2]["Parent"] or L_494_[2]["Humanoid"]["Health"] <= 0
					else
						_tp(CFrame["new"](402.71890258789, 81.060501098633, -12259.54296875))
					end
				end
			end)
		end
	end
end)
L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Farm Dough King",
	["Default"] = false;
	["Callback"] = function(L_495_arg0)
		local L_496_ = {}
		L_496_[2] = L_495_arg0
		_G["AutoAttackDoughKing"] = L_496_[2]
	end
})
spawn(function()
	while wait() do
		if _G["AutoAttackDoughKing"] then
			pcall(function()
				local L_497_ = {}
				L_497_[1] = GetConnectionEnemies("Dough King")
				if L_497_[1] then
					repeat
						task["wait"]()
						L_1_[4]["Kill"](L_497_[1], _G["AutoAttackDoughKing"])
					until not _G["AutoAttackDoughKing"] or not L_497_[1]["Parent"] or L_497_[1]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](-1943.6765, 251.5095, -12337.8809))
				end
			end)
		end
	end
end)
L_1_[93]["Main"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Farm Dough King";
		" + Hop"
	}),
	["Default"] = false,
	["Callback"] = function(L_498_arg0)
		local L_499_ = {}
		L_499_[2] = L_498_arg0
		_G["AutoHop_Dough"] = L_499_[2]
	end
})
L_1_[116] = function()
	pcall(function()
		local L_500_ = {}
		L_500_[3] = game:GetService("HttpService")
		L_500_[1] = {}
		L_500_[2] = game:HttpGet(L_1_[2]({
			"https://games.roblox",
			".com/v1/games/"
		}) .. (game["PlaceId"] .. L_1_[2]({
			"/servers/Public?sort";
			"Order=Asc&limit=100"
		})))
		L_500_[5] = L_500_[3]:JSONDecode(L_500_[2])
		for L_501_forvar0, L_502_forvar1 in pairs(L_500_[5]["data"]) do
			local L_503_ = {}
			L_503_[2], L_503_[3] = L_501_forvar0, L_502_forvar1
			if L_503_[3]["playing"] < L_503_[3]["maxPlayers"] then
				table["insert"](L_500_[1], L_503_[3]["id"])
			end
		end
		if #L_500_[1] > 0 then
			(game:GetService("TeleportService")):TeleportToPlaceInstance(game["PlaceId"], L_500_[1][math["random"](1, #L_500_[1])], game["Players"]["LocalPlayer"])
		end
	end)
end
spawn(function()
	while task["wait"]() do
		if _G["AutoHop_Dough"] then
			pcall(function()
				local L_504_ = {}
				L_504_[2] = GetConnectionEnemies("Dough King")
				if L_504_[2] then
					repeat
						task["wait"]()
						L_1_[4]["Kill"](L_504_[2], _G["AutoHop_Dough"])
					until not _G["AutoHop_Dough"] or not L_504_[2]["Parent"] or L_504_[2]["Humanoid"]["Health"] <= 0
				else
					local L_505_ = {}
					_tp(CFrame["new"](-1943.6765, 251.5095, -12337.8809))
					task["wait"](2)
					L_505_[1] = GetConnectionEnemies("Dough King")
					if not L_505_[1] and _G["AutoHop_Dough"] then
						L_1_[116]()
					end
				end
			end)
		end
	end
end)
L_1_[93]["Main"]:AddSection({
	"Unlocked Dungeon"
})
DouD = L_1_[93]["Main"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Unlock Dough du";
		"ngeon"
	}),
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_506_arg0)
		local L_507_ = {}
		L_507_[1] = L_506_arg0
		_G["Doughv2"] = L_507_[1]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["Doughv2"] then
			pcall(function()
				if not workspace["Map"]["CakeLoaf"]:FindFirstChild("RedDoor") then
					if GetBP("Red Key") then
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CakeScientist", "Check")
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("RaidsNpc", "Check")
					end
				elseif workspace["Map"]["CakeLoaf"]:FindFirstChild("RedDoor") then
					if GetBP("Red Key") then
						repeat
							wait()
							_tp(CFrame["new"](-2681.97998, 64.3921585, -12853.7363, .149007782, -1.87902192e-08, .98883605, 3.60619588e-08, 1, 1.35681812e-08, -0.98883605, 3.36376011e-08, .149007782))
						until not _G["Doughv2"] or (L_1_[136]["Character"]["HumanoidRootPart"]["CFrame"] - CFrame["new"](-2681.97998, 64.3921585, -12853.7363, .149007782, -1.87902192e-08, .98883605, 3.60619588e-08, 1, 1.35681812e-08, -0.98883605, 3.36376011e-08, .149007782))["Magnitude"] <= 5
						EquipWeapon("Red Key")
					end
				elseif GetConnectionEnemies("Dough King") then
					local L_508_ = {}
					L_508_[2] = GetConnectionEnemies("Dough King")
					if L_508_[2] then
						repeat
							wait()
							L_1_[4]["Kill"](L_508_[2], _G["Doughv2"])
						until not _G["Doughv2"] or not L_508_[2]["Parent"] or L_508_[2]["Humanoid"]["Health"] <= 0
					else
						_tp(CFrame["new"](-1943.6765136719, 251.50956726074, -12337.880859375))
					end
				end
				if GetBP("Sweet Chalice") then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CakePrinceSpawner", true)
					_G["AutoMiror"] = true
				else
					_G["AutoMiror"] = false
				end
				if GetBP("God's Chalice") and GetM("Conjured Cocoa") >= 10 then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("SweetChaliceNpc")
				end
				if not L_1_[136]["Backpack"]:FindFirstChild("God's Chalice") or L_1_[136]["Character"]:FindFirstChild("God's Chalice") then
					_G["FarmEliteHunt"] = true
				else
					_G["FarmEliteHunt"] = false
				end
				if GetM("Conjured Cocoa") <= 10 then
					local L_509_ = {}
					L_509_[2] = {
						"Cocoa Warrior";
						L_1_[2]({
							"Chocolate Bar Battle";
							"r"
						})
					}
					L_509_[3] = GetConnectionEnemies(L_509_[2])
					if L_509_[3] then
						repeat
							wait()
							L_1_[4]["Kill"](L_509_[3], _G["Doughv2"])
						until _G["Doughv2"] == false or not L_509_[3]["Parent"] or L_509_[3]["Humanoid"]["Health"] <= 0
					else
						_tp(CFrame["new"](402.71890258789, 81.060501098633, -12259.54296875))
					end
				end
			end)
		end
	end
end)
PhoD = L_1_[93]["Main"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Unlock Phoenix ";
		"dungeon"
	});
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_510_arg0)
		local L_511_ = {}
		L_511_[2] = L_510_arg0
		_G["AutoPhoenixF"] = L_511_[2]
	end
})
spawn(function()
	while wait(.1) do
		if _G["AutoPhoenixF"] then
			pcall(function()
				if GetBP("Bird-Bird: Phoenix") then
					if L_1_[136]["Backpack"]:FindFirstChild(L_1_[136]["Data"]["DevilFruit"]["Value"]) then
						if (L_1_[136]["Backpack"]:FindFirstChild(L_1_[136]["Data"]["DevilFruit"]["Value"]))["Level"]["Value"] >= 400 then
							_tp(CFrame["new"](-2812.7670898438, 254.80346679688, -12595.560546875))
							if ((CFrame["new"](-2812.7670898438, 254.80346679688, -12595.560546875))["Position"] - L_1_[136]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 10 then
								L_1_[18]["Remotes"]["CommF_"]:InvokeServer("SickScientist", "Check")
								L_1_[18]["Remotes"]["CommF_"]:InvokeServer("SickScientist", "Heal")
							end
						end
					elseif L_1_[136]["Character"]:FindFirstChild(L_1_[136]["Data"]["DevilFruit"]["Value"]) then
						if (L_1_[136]["Character"]:FindFirstChild(L_1_[136]["Data"]["DevilFruit"]["Value"]))["Level"]["Value"] >= 400 then
							_tp(CFrame["new"](-2812.7670898438, 254.80346679688, -12595.560546875))
							if ((CFrame["new"](-2812.7670898438, 254.80346679688, -12595.560546875))["Position"] - L_1_[136]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 10 then
								L_1_[18]["Remotes"]["CommF_"]:InvokeServer("SickScientist", "Check")
								L_1_[18]["Remotes"]["CommF_"]:InvokeServer("SickScientist", "Heal")
							end
						end
					end
				end
			end)
		end
	end
end)
L_1_[93]["Main"]:AddSection({
	"Farming Bone"
})
CheckingBone = L_1_[93]["Main"]:AddParagraph({
	["Title"] = " Bones :",
	["Content"] = ""
})
task["spawn"](function()
	while task["wait"](0.5) do
		pcall(function()
			CheckingBone:SetDesc(" Bones : " .. tostring(GetBoneCount()))
		end)
	end
end)
L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Farm Bone";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_512_arg0)
		local L_513_ = {}
		L_513_[1] = L_512_arg0
		_G["AutoFarm_Bone"] = L_513_[1]
	end
})
spawn(function()
	local L_514_ = {}
	L_514_[1] = game["Players"]["LocalPlayer"]
	L_514_[3] = {
		"Reborn Skeleton";
		"Living Zombie",
		"Demonic Soul",
		"Possessed Mummy"
	}
	while wait(.5) do
		if not _G["AutoFarm_Bone"] then
			continue
		end
		pcall(function()
			local L_515_ = {}
			L_515_[3] = L_514_[1]["Character"]
			L_515_[5] = L_515_[3] and L_515_[3]:FindFirstChild("HumanoidRootPart")
			if not L_515_[5] then
				return
			end
			L_515_[1] = L_514_[1]["PlayerGui"]:FindFirstChild("Main") and L_514_[1]["PlayerGui"]["Main"]:FindFirstChild("Quest")
			L_515_[2] = GetConnectionEnemies(L_514_[3])
			if _G["AcceptQuestB"] and (L_515_[1] and not L_515_[1]["Visible"]) then
				local L_516_ = {}
				L_516_[1] = CFrame["new"](-9516.99316, 172.01718, 6078.46533)
				_tp(L_516_[1])
				repeat
					wait(2)
				until not _G["AutoFarm_Bone"] or (L_516_[1]["Position"] - L_515_[5]["Position"])["Magnitude"] <= 50
				if not _G["AutoFarm_Bone"] then
					return
				end
				L_516_[2] = {
					{
						"StartQuest";
						"HauntedQuest2";
						2
					};
					{
						"StartQuest",
						"HauntedQuest2";
						1
					};
					{
						"StartQuest";
						"HauntedQuest1";
						1
					},
					{
						"StartQuest",
						"HauntedQuest1",
						2
					}
				}
				game["ReplicatedStorage"]["Remotes"]["CommF_"]:InvokeServer(unpack(L_516_[2][math["random"](1, #L_516_[2])]))
			end
			if L_515_[2] then
				repeat
					wait()
					L_1_[4]["Kill"](L_515_[2], true)
				until not _G["AutoFarm_Bone"] or not L_515_[2]["Parent"] or L_515_[2]["Humanoid"]["Health"] <= 0
			else
				_tp(CFrame["new"](-9495.6806640625, 453.58624267578, 5977.3486328125))
			end
		end)
	end
end)
BoneQ = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Accept Quests",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_517_arg0)
		local L_518_ = {}
		L_518_[1] = L_517_arg0
		_G["AcceptQuestB"] = L_518_[1]
	end
})
L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Soul Reaper",
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_519_arg0)
		local L_520_ = {}
		L_520_[2] = L_519_arg0
		_G["AutoHytHallow"] = L_520_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["AutoHytHallow"] then
			pcall(function()
				local L_521_ = {}
				L_521_[2] = GetConnectionEnemies("Soul Reaper")
				if L_521_[2] then
					repeat
						task["wait"]()
						L_1_[4]["Kill"](L_521_[2], _G["AutoHytHallow"])
					until L_521_[2]["Humanoid"]["Health"] <= 0 or _G["AutoHytHallow"] == false
				else
					if not GetBP("Hallow Essence") then
						repeat
							task["wait"](.1)
							L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Bones", "Buy", 1, 1)
						until _G["AutoHytHallow"] == false or GetBP("Hallow Essence")
					else
						repeat
							wait(.1)
							_tp(CFrame["new"](-8932.322265625, 146.83154296875, 6062.55078125))
						until _G["AutoHytHallow"] == false or L_1_[136]["Character"]["HumanoidRootPart"]["CFrame"] == CFrame["new"](-8932.322265625, 146.83154296875, 6062.55078125)
						EquipWeapon("Hallow Essence")
					end
				end
			end)
		end
	end
end)
RanBone = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Random Bones",
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_522_arg0)
		local L_523_ = {}
		L_523_[1] = L_522_arg0
		_G["Auto_Random_Bone"] = L_523_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Auto_Random_Bone"] then
				repeat
					task["wait"]()
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Bones", "Buy", 1, 1)
				until not _G["Auto_Random_Bone"]
			end
		end)
	end
end)
Lucky = L_1_[93]["Main"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Try Luck Graves",
		"tone"
	}),
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_524_arg0)
		local L_525_ = {}
		L_525_[2] = L_524_arg0
		_G["TryLucky"] = L_525_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["TryLucky"] then
			local L_526_ = {}
			L_526_[1] = CFrame["new"](-8761.3154296875, 164.85829162598, 6161.1567382813)
			if L_1_[136]["Character"]["HumanoidRootPart"]["CFrame"] ~= L_526_[1] then
				_tp(CFrame["new"](-8761.3154296875, 164.85829162598, 6161.1567382813))
			elseif L_1_[136]["Character"]["HumanoidRootPart"]["CFrame"] == L_526_[1] then
				L_1_[18]["Remotes"]["CommF_"]:InvokeServer("gravestoneEvent", 1)
			end
		end
	end
end)
Pray = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Pray Gravestone";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_527_arg0)
		local L_528_ = {}
		L_528_[2] = L_527_arg0
		_G["Praying"] = L_528_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["Praying"] then
			local L_529_ = {}
			L_529_[2] = CFrame["new"](-8761.3154296875, 164.85829162598, 6161.1567382813)
			if L_1_[136]["Character"]["HumanoidRootPart"]["CFrame"] ~= L_529_[2] then
				_tp(CFrame["new"](-8761.3154296875, 164.85829162598, 6161.1567382813))
			elseif L_1_[136]["Character"]["HumanoidRootPart"]["CFrame"] == L_529_[2] then
				L_1_[18]["Remotes"]["CommF_"]:InvokeServer("gravestoneEvent", 2)
			end
		end
	end
end)
L_1_[93]["Main"]:AddSection({
	"Tyrant of the Skies"
})
TyrantStatus = L_1_[93]["Main"]:AddParagraph({
	["Title"] = "Boss Spawn",
	["Content"] = ""
})
spawn(function()
	pcall(function()
		while wait(1) do
			if workspace["Enemies"]:FindFirstChild("Tyrant of the Skies") then
				TyrantStatus:SetDesc("✅")
			else
				TyrantStatus:SetDesc("❌")
			end
		end
	end)
end)
EyeStatus = L_1_[93]["Main"]:AddParagraph({
	["Title"] = "Check Status Eyes",
	["Content"] = ""
})
function Check_Eye()
	local L_530_ = {}
	L_530_[4] = workspace["Map"]["TikiOutpost"]["IslandModel"]
	L_530_[1] = {
		L_530_[4]["Eye1"];
		L_530_[4]["Eye2"],
		L_530_[4]["IslandChunks"]["E"]["Eye3"];
		L_530_[4]["IslandChunks"]["E"]["Eye4"]
	}
	L_530_[3] = 0
	for L_531_forvar0, L_532_forvar1 in ipairs(L_530_[1]) do
		local L_533_ = {}
		L_533_[2], L_533_[3] = L_531_forvar0, L_532_forvar1
		if L_533_[3] and L_533_[3]["Transparency"] ~= 1 then
			L_530_[3] += 1
		end
	end
	L_530_[2] = L_530_[3] == 4
	return L_530_[3], L_530_[2]
end
task["spawn"](function()
	local L_534_ = {}
	L_534_[2] = false
	while task["wait"](1) do
		local L_535_ = {}
		L_535_[1], L_535_[2] = Check_Eye()
		EyeStatus:SetDesc("Eyes: " .. (L_535_[1] .. "/4"))
		if L_535_[2] and not L_534_[2] then
			L_534_[2] = true
		elseif not L_535_[2] then
			L_534_[2] = false
		end
	end
end)
FarmTyrant = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Farm Boss";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_536_arg0)
		local L_537_ = {}
		L_537_[2] = L_536_arg0
		_G["FarmTyrant"] = L_537_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["FarmTyrant"] then
			pcall(function()
				local L_538_ = {}
				if not L_1_[136]["Character"] then
					return
				end
				L_538_[3] = L_1_[136]["Character"]:FindFirstChild("HumanoidRootPart")
				if not L_538_[3] then
					return
				end
				L_538_[1] = Vector3["new"](-16268.287, 152.616, 1390.773)
				if (L_538_[3]["Position"] - L_538_[1])["Magnitude"] > 5 then
					_tp(CFrame["new"](L_538_[1]))
					repeat
						wait()
					until not _G["FarmTyrant"] or L_1_[136]["Character"] and (L_1_[136]["Character"]:FindFirstChild("HumanoidRootPart") and (L_1_[136]["Character"]["HumanoidRootPart"]["Position"] - L_538_[1])["Magnitude"] <= 5)
				end
				L_538_[4] = workspace["Enemies"]:FindFirstChild("Tyrant of the Skies")
				if L_538_[4] and (L_538_[4]:FindFirstChild("Humanoid") and L_538_[4]["Humanoid"]["Health"] > 0) then
					repeat
						if not _G["FarmTyrant"] then
							break
						end
						if L_1_[4] and L_1_[4]["Kill"] then
							L_1_[4]["Kill"](L_538_[4], _G["FarmTyrant"])
						end
						wait()
					until not _G["FarmTyrant"] or not L_538_[4]["Parent"] or L_538_[4]["Humanoid"]["Health"] <= 0
					return
				end
				L_538_[5] = {
					"Serpent Hunter";
					"Skull Slayer",
					"Isle Champion";
					"Sun-kissed Warrior"
				}
				for L_539_forvar0, L_540_forvar1 in ipairs(L_538_[5]) do
					local L_541_ = {}
					L_541_[1], L_541_[2] = L_539_forvar0, L_540_forvar1
					if not _G["FarmTyrant"] then
						break
					end
					for L_542_forvar0, L_543_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
						local L_544_ = {}
						L_544_[2], L_544_[3] = L_542_forvar0, L_543_forvar1
						if not _G["FarmTyrant"] then
							break
						end
						if L_544_[3] and (L_544_[3]["Name"] == L_541_[2] and (L_544_[3]:FindFirstChild("HumanoidRootPart") and (L_544_[3]:FindFirstChild("Humanoid") and L_544_[3]["Humanoid"]["Health"] > 0))) then
							if (L_538_[3]["Position"] - L_544_[3]["HumanoidRootPart"]["Position"])["Magnitude"] > 5000 then
								local L_545_ = {}
								_tp(L_544_[3]["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 30, 0))
								L_545_[2] = tick()
								repeat
									wait()
									L_538_[3] = L_1_[136]["Character"] and L_1_[136]["Character"]:FindFirstChild("HumanoidRootPart")
								until not _G["FarmTyrant"] or not L_538_[3] or (L_538_[3]["Position"] - L_544_[3]["HumanoidRootPart"]["Position"])["Magnitude"] <= 6 or tick() - L_545_[2] > 8
							end
							repeat
								if not _G["FarmTyrant"] then
									break
								end
								if L_1_[4] and L_1_[4]["Kill"] then
									L_1_[4]["Kill"](L_544_[3], _G["FarmTyrant"])
								end
								wait()
							until not _G["FarmTyrant"] or not L_544_[3]["Parent"] or L_544_[3]["Humanoid"]["Health"] <= 0
						end
					end
				end
			end)
		end
	end
end)
FarmPhaBinh = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Summon Boss";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_546_arg0)
		local L_547_ = {}
		L_547_[2] = L_546_arg0
		_G["FarmPhaBinh"] = L_547_[2]
	end
})
L_1_[100] = function(L_548_arg0)
	local L_549_ = {}
	L_549_[2] = L_548_arg0
	L_549_[1] = game:GetService("VirtualInputManager")
	local kc_549 = (typeof(L_549_[2]) == "EnumItem") and L_549_[2] or Enum.KeyCode[tostring(L_549_[2])]
	if kc_549 then
		L_549_[1]:SendKeyEvent(true, kc_549, false, game)
		wait(.05)
		L_549_[1]:SendKeyEvent(false, kc_549, false, game)
	end
end
L_1_[3] = function(L_550_arg0)
	local L_551_ = {}
	L_551_[4] = L_550_arg0
	L_551_[2] = L_1_[136]["Character"]
	L_551_[3] = L_1_[136]["Backpack"]
	if not(L_551_[2] and (L_551_[2]:FindFirstChild("Humanoid") and L_551_[2]["Humanoid"]["Health"] > 0)) then
		return
	end
	for L_552_forvar0, L_553_forvar1 in pairs(L_551_[3]:GetChildren()) do
		local L_554_ = {}
		L_554_[3], L_554_[2] = L_552_forvar0, L_553_forvar1
		if L_554_[2]:IsA("Tool") and L_554_[2]["ToolTip"] == L_551_[4] then
			L_554_[2]["Parent"] = L_551_[2]
			wait(.12)
			for L_555_forvar0, L_556_forvar1 in ipairs({
				"Z",
				"X",
				"C",
				"V",
				"F"
			}) do
				local L_557_ = {}
				L_557_[1], L_557_[2] = L_555_forvar0, L_556_forvar1
				if not _G["FarmPhaBinh"] then
					break
				end
				pcall(function()
					L_1_[100](L_557_[2])
				end)
				wait(.12)
			end
			L_554_[2]["Parent"] = L_551_[3]
			break
		end
	end
end
L_1_[101] = {
	CFrame["new"](-16332.526367188, 158.07200622559, 1440.3249511719);
	CFrame["new"](-16288.609375, 158.16700744629, 1470.3680419922),
	CFrame["new"](-16245.412109375, 158.43699645996, 1463.3659667969);
	CFrame["new"](-16212.46875, 158.16700744629, 1466.3439941406),
	CFrame["new"](-16211.946289062, 158.07200622559, 1322.3979492188);
	CFrame["new"](-16260.921875, 154.92100524902, 1323.6159667969),
	CFrame["new"](-16297.059570312, 159.32299804688, 1317.2239990234);
	CFrame["new"](-16335.096679688, 159.33399963379, 1324.8859863281)
}
spawn(function()
	while wait(Sec) do
		if _G["FarmPhaBinh"] then
			pcall(function()
				if not(L_1_[136] and (L_1_[136]["Character"] and (L_1_[136]["Character"]:FindFirstChild("HumanoidRootPart") and (L_1_[136]["Character"]:FindFirstChild("Humanoid") and L_1_[136]["Character"]["Humanoid"]["Health"] > 0)))) then
					return
				end
				for L_558_forvar0, L_559_forvar1 in ipairs(L_1_[101]) do
					local L_560_ = {}
					L_560_[3], L_560_[5] = L_558_forvar0, L_559_forvar1
					if not _G["FarmPhaBinh"] then
						break
					end
					_tp(L_560_[5])
					L_560_[1] = false
					L_560_[2] = tick()
					while tick() - L_560_[2] < 12 and (not L_560_[1] and _G["FarmPhaBinh"]) do
						local L_561_ = {}
						L_561_[2] = L_1_[136]["Character"] and L_1_[136]["Character"]:FindFirstChild("HumanoidRootPart")
						if not L_561_[2] then
							break
						end
						L_561_[3] = (L_561_[2]["Position"] - L_560_[5]["Position"])["Magnitude"]
						if L_561_[3] <= 3 then
							L_560_[1] = true
							break
						end
						wait(.1)
					end
					if _G["FarmPhaBinh"] and L_560_[1] then
						L_1_[3]("Melee")
						L_1_[3]("Sword")
						L_1_[3]("Gun")
					end
				end
			end)
		end
	end
end)
L_1_[93]["Main"]:AddSection({
	"Farm Material"
})
Test = L_1_[93]["Main"]:AddDropdown({
	["Name"] = "Choose Material";
	["Description"] = "",
	["Options"] = MaterialList;
	["Default"] = false;
	["Callback"] = function(L_562_arg0)
		local L_563_ = {}
		L_563_[2] = L_562_arg0;
		(getgenv())["SelectMaterial"] = L_563_[2]
	end
})
Toggle = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Materials";
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_564_arg0)
		local L_565_ = {}
		L_565_[1] = L_564_arg0;
		(getgenv())["AutoMaterial"] = L_565_[1]
	end
})
task["spawn"](function()
	while task["wait"](Sec) do
		if (getgenv())["AutoMaterial"] then
			pcall(function()
				if plr["Team"] == nil then L_1_["EnsureTeam"]("Pirates") return end
				MaterialMon((getgenv())["SelectMaterial"])
				if type(MMon) ~= "table" or #MMon == 0 then
					L_1_["Move"].Status = "Material: select a material first"
					return
				end
				local want = {}
				for _, n in ipairs(MMon) do want[n] = true end
				local char = plr["Character"]
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if not hrp then return end
				local best, bestD = nil, math["huge"]
				for _, m in ipairs(workspace["Enemies"]:GetChildren()) do
					if want[m["Name"]] and L_1_["GetEnemyHP"](m) > 0 then
						local r = L_1_["GetEnemyRoot"](m)
						if r then
							local d = (r["Position"] - hrp["Position"])["Magnitude"]
							if d < bestD then best, bestD = m, d end
						end
					end
				end
				if best then
					repeat
						task["wait"]()
						L_1_[4]["Kill"](best, (getgenv())["AutoMaterial"])
					until not (getgenv())["AutoMaterial"] or not best["Parent"] or L_1_["GetEnemyHP"](best) <= 0
				else
					-- Fly to NEAREST matching EnemySpawn (never iterate all spawns overwriting _tp in 1 tick)
					local wo = workspace:FindFirstChild("_WorldOrigin")
					local spawns = wo and wo:FindFirstChild("EnemySpawns")
					local bestCF, bestSD = MPos, MPos and (MPos["Position"] - hrp["Position"])["Magnitude"] or math["huge"]
					if spawns then
						for _, sp in ipairs(spawns:GetChildren()) do
							for _, nm in ipairs(MMon) do
								if string["find"](sp["Name"], nm, 1, true) then
									local spPos = sp["Position"]
									local d = (spPos - hrp["Position"])["Magnitude"]
									if d < bestSD then bestSD, bestCF = d, sp["CFrame"] end
									break
								end
							end
						end
					end
					if bestCF then
						L_1_["Move"].ArriveDist = 5
						L_1_["Move"].Status = "Material: waiting spawn (" .. tostring(MMon[1]) .. ")"
						_tp(bestCF * CFrame["new"](0, 25, 0), true)
					end
				end
			end)
		end
	end
end)
L_1_[93]["Main"]:AddSection({
	"Farm Boss"
})
BossDropdown = L_1_[93]["Main"]:AddDropdown({
	["Name"] = "Select Boss";
	["Description"] = "";
	["Options"] = BossList,
	["Default"] = false;
	["Callback"] = function(L_582_arg0)
		local L_583_ = {}
		L_583_[1] = L_582_arg0
		_G["FindBoss"] = L_583_[1]
	end
})
FarmBoss = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Farm Boss";
	["Description"] = "Farms selected boss; optional boss quest (works on bosses without quests like The Saw / Mob Leader)";
	["Default"] = false,
	["Callback"] = function(v) _G["FarmBoss"] = v end
})
task["spawn"](function()
	while task["wait"](Sec) do
		if _G["FarmBoss"] then
			pcall(function()
				if type(_G["FindBoss"]) ~= "string" or _G["FindBoss"] == "" then return end
				local qb = QuestBeta() -- populates bMon even on the very first tick
				local targetName = qb[1] or _G["FindBoss"]
				if not targetName then return end
				local qGui = plr["PlayerGui"]["Main"]["Quest"]
				local qTitle = tostring(qGui["Container"]["QuestTitle"]["Title"]["Text"])
				local hasBossQuest = _G["AcceptQuestBoss"] and qb[2] ~= nil and qb[3] ~= nil and qb[5] ~= nil
				if hasBossQuest then
					if qGui["Visible"] and not L_1_["QuestHasMob"](qTitle, targetName) then
						L_1_["SafeCommF"]("AbandonQuest")
						task["wait"](0.2)
					end
					if not qGui["Visible"] then
						if L_1_["GoNear"](qb[5], "FarmBoss", 30, 6) then
							L_1_["SafeCommF"]("StartQuest", qb[3], qb[2])
							task["wait"](0.5)
						end
						return
					end
				end
				local boss = GetConnectionEnemies(targetName)
				if boss then
					repeat
						task["wait"]()
						L_1_[4]["Kill"](boss, _G["FarmBoss"])
					until not _G["FarmBoss"] or not boss["Parent"] or L_1_["GetEnemyHP"](boss) <= 0 or (hasBossQuest and not qGui["Visible"])
				else
					local posB = qb[5] or qb[4]
					local rsBoss = replicated:FindFirstChild(targetName)
					local rsRoot = rsBoss and L_1_["GetEnemyRoot"](rsBoss)
					if rsRoot then posB = rsRoot["CFrame"] end
					if posB then
						L_1_["Move"].ArriveDist = 5
						_tp(posB * CFrame["new"](0, 25, 0), true)
					end
				end
			end)
		end
	end
end)
BossQ = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Accept Quests";
	["Description"] = "",
	["Default"] = true;
	["Callback"] = function(L_593_arg0)
		local L_594_ = {}
		L_594_[2] = L_593_arg0
		_G["AcceptQuestBoss"] = L_594_[2]
	end
})
FarmAllBoss = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Farm All Boss",
	["Default"] = false;
	["Callback"] = function(L_595_arg0)
		local L_596_ = {}
		L_596_[1] = L_595_arg0
		_G["AutoFarmAllBoss"] = L_596_[1]
	end
})
task["spawn"](function()
	while task["wait"](.3) do
		if _G["AutoFarmAllBoss"] then
			pcall(function()
				local L_597_ = {}
				L_597_[5] = game["Players"]["LocalPlayer"]
				if not L_597_[5]["Character"] or not L_597_[5]["Character"]:FindFirstChild("HumanoidRootPart") then
					return
				end
				L_597_[4] = L_597_[5]["Character"]["HumanoidRootPart"]
				L_597_[1], L_597_[2] = nil, math["huge"]
				for L_598_forvar0, L_599_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
					local L_600_ = {}
					L_600_[3], L_600_[1] = L_598_forvar0, L_599_forvar1
					if L_600_[1]:FindFirstChild("HumanoidRootPart") and (L_600_[1]:FindFirstChild("Humanoid") and L_600_[1]["Humanoid"]["Health"] > 0) then
						if table["find"](BossList, L_600_[1]["Name"]) then
							local L_601_ = {}
							L_601_[2] = (L_597_[4]["Position"] - L_600_[1]["HumanoidRootPart"]["Position"])["Magnitude"]
							if L_601_[2] < L_597_[2] then
								L_597_[1] = L_600_[1]
								L_597_[2] = L_601_[2]
							end
						end
					end
				end
				if L_597_[1] and L_597_[1]:FindFirstChild("HumanoidRootPart") then
					local L_602_ = {}
					L_602_[3] = L_597_[1]["HumanoidRootPart"]
					L_602_[2] = L_597_[1]["Humanoid"]
					repeat
						local L_603_ = {}
						task["wait"](.1)
						if not _G["AutoFarmAllBoss"] then
							break
						end
						L_603_[1] = L_602_[3]["CFrame"] * CFrame["new"](0, 5, 0)
						if L_1_[4] and typeof(L_1_[4]["Kill"]) == "function" then
							L_1_[4]["Kill"](L_597_[1], true)
						end
					until not L_597_[1]["Parent"] or L_602_[2]["Health"] <= 0 or not _G["AutoFarmAllBoss"]
				end
			end)
		end
	end
end)
L_1_[93]["Main"]:AddSection({
	"Farming Mastery"
})
L_1_[17] = {
	"Cake",
	"Bone"
}
L_1_[74] = L_1_[93]["Main"]:AddDropdown({
	["Name"] = "Choose Island";
	["Description"] = "",
	["Options"] = L_1_[17],
	["Default"] = false;
	["Callback"] = function(L_604_arg0)
		local L_605_ = {}
		L_605_[1] = L_604_arg0
		SelectIsland = L_605_[1]
	end
})
L_1_[137] = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Mastery Fruits";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_606_arg0)
		local L_607_ = {}
		L_607_[2] = L_606_arg0
		_G["FarmMastery_Dev"] = L_607_[2]
	end
})
spawn(function()
	RunSer["RenderStepped"]:Connect(function()
		pcall(function()
			if _G["FarmMastery_Dev"] or _G["FarmMastery_G"] or _G["FarmMastery_S"] then
				for L_608_forvar0, L_609_forvar1 in pairs(L_1_[136]["PlayerGui"]["Notifications"]:GetChildren()) do
					local L_610_ = {}
					L_610_[3], L_610_[1] = L_608_forvar0, L_609_forvar1
					if L_610_[1]["Name"] == "NotificationTemplate" then
						if string["find"](L_610_[1]["Text"], "Skill locked!") then
							L_610_[1]:Destroy()
						end
					end
				end
			end
		end)
	end)
end)
spawn(function()
	while wait(Sec) do
		if _G["FarmMastery_Dev"] then
			pcall(function()
				if SelectIsland == "Cake" then
					local L_611_ = {}
					L_611_[2] = GetConnectionEnemies(L_1_[122])
					if L_611_[2] then
						HealthM = (L_611_[2]["Humanoid"]["MaxHealth"] * 70) / 100
						repeat
							wait()
							MousePos = L_611_[2]["HumanoidRootPart"]["Position"]
							L_1_[4]["Mas"](L_611_[2], _G["FarmMastery_Dev"])
						until _G["FarmMastery_Dev"] == false or L_611_[2]["Humanoid"]["Health"] <= 0 or not L_611_[2]["Parent"]
					else
						_tp(CFrame["new"](-1943.6765136719, 251.50956726074, -12337.880859375))
					end
				elseif SelectIsland == "Bone" then
					local L_612_ = {}
					L_612_[1] = GetConnectionEnemies(L_1_[95])
					if L_612_[1] then
						HealthM = (L_612_[1]["Humanoid"]["MaxHealth"] * 70) / 100
						repeat
							wait()
							MousePos = L_612_[1]["HumanoidRootPart"]["Position"]
							L_1_[4]["Mas"](L_612_[1], _G["FarmMastery_Dev"])
						until _G["FarmMastery_Dev"] == false or L_612_[1]["Humanoid"]["Health"] <= 0 or not L_612_[1]["Parent"]
					else
						_tp(CFrame["new"](-9495.6806640625, 453.58624267578, 5977.3486328125))
					end
				end
			end)
		end
	end
end)
L_1_[46] = L_1_[93]["Main"]:AddToggle({
	["Name"] = "Auto Mastery Gun",
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_613_arg0)
		local L_614_ = {}
		L_614_[1] = L_613_arg0
		_G["FarmMastery_G"] = L_614_[1]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["FarmMastery_G"] then
			pcall(function()
				if SelectIsland == "Cake" then
					local L_615_ = {}
					L_615_[2] = GetConnectionEnemies(L_1_[122])
					if L_615_[2] then
						HealthM = (L_615_[2]["Humanoid"]["MaxHealth"] * 70) / 100
						repeat
							local L_616_ = {}
							wait()
							MousePos = L_615_[2]["HumanoidRootPart"]["Position"]
							L_1_[4]["Masgun"](L_615_[2], _G["FarmMastery_G"])
							L_1_["FireGunM1"](L_615_[2])
						until _G["FarmMastery_G"] == false or L_615_[2]["Humanoid"]["Health"] <= 0 or not L_615_[2]["Parent"]
						SoulGuitar = false
					else
						_tp(CFrame["new"](-1943.6765136719, 251.50956726074, -12337.880859375))
					end
				elseif SelectIsland == "Bone" then
					local L_617_ = {}
					L_617_[2] = GetConnectionEnemies(L_1_[95])
					if L_617_[2] then
						HealthM = (L_617_[2]["Humanoid"]["MaxHealth"] * 70) / 100
						repeat
							local L_618_ = {}
							wait()
							MousePos = L_617_[2]["HumanoidRootPart"]["Position"]
							L_1_[4]["Masgun"](L_617_[2], _G["FarmMastery_G"])
							L_1_["FireGunM1"](L_617_[2])
						until _G["FarmMastery_G"] == false or L_617_[2]["Humanoid"]["Health"] <= 0 or not L_617_[2]["Parent"]
						SoulGuitar = false
					else
						_tp(CFrame["new"](-9495.6806640625, 453.58624267578, 5977.3486328125))
					end
				end
			end)
		end
	end
end)
L_1_[29] = L_1_[93]["Main"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Mastery All Swo",
		"rd"
	}),
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_619_arg0)
		local L_620_ = {}
		L_620_[2] = L_619_arg0
		_G["FarmMastery_S"] = L_620_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["FarmMastery_S"] then
				if SelectIsland == "Cake" then
					for L_621_forvar0, L_622_forvar1 in next, L_1_[18]["Remotes"]["CommF_"]:InvokeServer("getInventory") do
						local L_623_ = {}
						L_623_[3], L_623_[2] = L_621_forvar0, L_622_forvar1
						if type(L_623_[2]) == "table" then
							if L_623_[2]["Type"] == "Sword" then
								SwordName = L_623_[2]["Name"]
								if tonumber(L_623_[2]["Mastery"]) >= 1 or tonumber(L_623_[2]["Mastery"]) <= 599 then
									local L_624_ = {}
									L_624_[2] = GetConnectionEnemies(L_1_[122])
									if GetBP(SwordName) then
										if L_624_[2] then
											repeat
												wait()
												L_1_[4]["Sword"](L_624_[2], _G["FarmMastery_S"])
											until _G["FarmMastery_S"] == false or not L_624_[2]["Parent"] or L_624_[2]["Humanoid"]["Health"] <= 0
										else
											_tp(CFrame["new"](-1943.6765136719, 251.50956726074, -12337.880859375))
										end
									else
										L_1_[18]["Remotes"]["CommF_"]:InvokeServer("LoadItem", SwordName)
									end
								elseif tonumber(L_623_[2]["Mastery"]) >= 600 then
									if GetBP(SwordName) then
										return nil
									else
										L_1_[18]["Remotes"]["CommF_"]:InvokeServer("LoadItem", SwordName)
									end
								end
								break
							end
						end
					end
				elseif SelectIsland == "Bone" then
					for L_625_forvar0, L_626_forvar1 in next, L_1_[18]["Remotes"]["CommF_"]:InvokeServer("getInventory") do
						local L_627_ = {}
						L_627_[2], L_627_[1] = L_625_forvar0, L_626_forvar1
						if type(L_627_[1]) == "table" then
							if L_627_[1]["Type"] == "Sword" then
								SwordName = L_627_[1]["Name"]
								if tonumber(L_627_[1]["Mastery"]) >= 1 or tonumber(L_627_[1]["Mastery"]) <= 599 then
									local L_628_ = {}
									L_628_[2] = GetConnectionEnemies(L_1_[95])
									if GetBP(SwordName) then
										if L_628_[2] then
											repeat
												wait()
												L_1_[4]["Sword"](L_628_[2], _G["FarmMastery_S"])
											until _G["FarmMastery_S"] == false or not L_628_[2]["Parent"] or L_628_[2]["Humanoid"]["Health"] <= 0
										else
											_tp(CFrame["new"](-9495.6806640625, 453.58624267578, 5977.3486328125))
										end
									else
										L_1_[18]["Remotes"]["CommF_"]:InvokeServer("LoadItem", SwordName)
									end
								elseif tonumber(L_627_[1]["Mastery"]) >= 600 then
									if GetBP(SwordName) then
										return nil
									else
										L_1_[18]["Remotes"]["CommF_"]:InvokeServer("LoadItem", SwordName)
									end
								end
								break
							end
						end
					end
				end
			end
		end)
	end
end)
L_1_[93]["Settings"]:AddSection({
	"Settings / Configure"
})
Initialize = L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Fast Attack",
	["Description"] = "",
	["Default"] = true,
	["Callback"] = function(L_629_arg0)
		local L_630_ = {}
		L_630_[2] = L_629_arg0
		_G["Seriality"] = L_630_[2]
	end
})
L_1_[93]["Settings"]:AddSection({ "Movement (Pvp-And-Sea)" })
if _G["FarmDistanceY"] == nil then _G["FarmDistanceY"] = 20 end
if _G["LookDownFarm"] == nil then _G["LookDownFarm"] = true end
if _G["SilentAimFarm"] == nil then _G["SilentAimFarm"] = true end
L_1_[93]["Settings"]:AddSection({ "Combat & Aim (v3.3)" })
L_1_[93]["Settings"]:AddSlider({
	["Name"] = "Farm Hover Height (Y + n)",
	["Min"] = 8, ["Max"] = 60, ["Increment"] = 1, ["Default"] = 20,
	["Callback"] = function(v) _G["FarmDistanceY"] = L_1_["Num"](v, 20) end
})
if _G["MasteryHealthPct"] == nil then _G["MasteryHealthPct"] = 70 end
L_1_[93]["Settings"]:AddSlider({
	["Name"] = "Mastery Switch HP (%)",
	["Min"] = 10, ["Max"] = 100, ["Increment"] = 5, ["Default"] = 70,
	["Callback"] = function(v) _G["MasteryHealthPct"] = L_1_["Num"](v, 70) end
})
L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Look Down While Farming",
	["Description"] = "Faces the target below you so directional fruit/sword/gun skills hit instead of firing at the horizon",
	["Default"] = true,
	["Callback"] = function(v) _G["LookDownFarm"] = v end
})
L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Farm Silent Aim (RS.Mouse)",
	["Description"] = "Hooks require(ReplicatedStorage.Mouse).Hit/Target while farming (pure Lua, zero game remote overhead)",
	["Default"] = true,
	["Callback"] = function(v) _G["SilentAimFarm"] = v end
})
MoveStatusPara = L_1_[93]["Settings"]:AddParagraph({
	["Title"] = "Movement Status",
	["Content"] = "Idle"
})
task["spawn"](function()
	while not L_1_["Move"].Closed do
		local mv = L_1_["Move"]
		local mode = mv:IsFlying() and "FLYING" or "IDLE"
		local tgt = "none"
		if mv.ActiveTarget then
			local p = mv.ActiveTarget["Position"]
			local _, r = pcall(function()
				local h = plr["Character"] and plr["Character"]:FindFirstChild("HumanoidRootPart")
				return h and (h["Position"] - p)["Magnitude"] or 0
			end)
			tgt = string.format("(%.0f, %.0f, %.0f) rem=%s m [%s]", p["X"], p["Y"], p["Z"], tostring(type(r) == "number" and math.floor(r) or "?"), mv.OneShot and "one-shot" or "stream")
		end
		pcall(function()
			local extra = ""
			if _G["Raiding"] then extra = extra .. "\nRaid: " .. tostring(L_1_["RaidStatus"] or "-") end
			if L_1_["SeaStatus"] and L_1_["SeaStatus"] ~= "Idle" then extra = extra .. "\nSea: " .. tostring(L_1_["SeaStatus"]) end
			MoveStatusPara:SetDesc(mode .. " | " .. tostring(mv.Status) .. "\nTarget: " .. tgt .. " | Last stop: " .. tostring(mv.StopReason) .. extra)
		end)
		task["wait"](0.25)
	end
end)
L_1_[93]["Settings"]:AddButton({
	["Name"] = "Stop All Fly / Tween NOW",
	["Callback"] = function() StopMovement() end
})
L_1_[93]["Settings"]:AddSlider({
	["Name"] = "Farm Fly Speed",
	["Min"] = 100, ["Max"] = 600, ["Default"] = 320,
	["Callback"] = function(v) (getgenv())["FarmFlySpeed"] = tonumber(v) or 320 end
})
L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Boost Long-Range Travel (>2000m)", ["Default"] = true,
	["Callback"] = function(v) L_1_["Move"].BoostLongRange = v end
})
L_1_[93]["Settings"]:AddSlider({
	["Name"] = "Long-Range Fly Speed",
	["Min"] = 320, ["Max"] = 1200, ["Default"] = 600,
	["Callback"] = function(v) L_1_["Move"].LongRangeSpeed = tonumber(v) or 600 end
})
L_1_[93]["Settings"]:AddToggle({
	["Name"] = "CFrame Walk", ["Default"] = false,
	["Callback"] = function(v) ToggleCFrameWalk(v) end
})
L_1_[93]["Settings"]:AddSlider({
	["Name"] = "CFrame Walk Speed",
	["Min"] = 16, ["Max"] = 350, ["Default"] = 25,
	["Callback"] = function(v) L_1_["Move"].CFrameSpeed = tonumber(v) or 25 end
})
L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Infinite Jump", ["Default"] = false,
	["Callback"] = function(v) L_1_["Move"].InfiniteJump = v end
})
Bringmob = L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Bring Mobs";
	["Description"] = "",
	["Default"] = true,
	["Callback"] = function(L_631_arg0)
		local L_632_ = {}
		L_632_[2] = L_631_arg0
		_B = L_632_[2]
	end
})
L_1_[93]["Settings"]:AddDropdown({
	["Name"] = "Bring Mob Mode";
	["Description"] = "Adjust Range";
	["Default"] = "350";
	["Options"] = {
		"250";
		"300";
		"350",
		"400";
		"450";
		"500"
	},
	["Callback"] = function(L_633_arg0)
		local L_634_ = {}
		L_634_[2] = L_633_arg0
		_G["BringRange"] = tonumber(L_634_[2])
	end
})
L_1_[93]["Settings"]:AddDropdown({
	["Name"] = "Bring Mob Speed";
	["Description"] = "Adjust Speed";
	["Default"] = "300";
	["Options"] = {
		"250";
		"300",
		"350";
		"400";
		"450";
		"500"
	},
	["Callback"] = function(L_635_arg0)
		local L_636_ = {}
		L_636_[2] = L_635_arg0
		_G["SpeedB"] = tonumber(L_636_[2])
	end
})
L_1_[93]["Settings"]:AddDropdown({
	["Name"] = "Bring Mob Max",
	["Description"] = "Adjust Mob";
	["Default"] = "6",
	["Options"] = {
		"2";
		"3";
		"4";
		"5";
		"6"
	};
	["Callback"] = function(L_637_arg0)
		local L_638_ = {}
		L_638_[1] = L_637_arg0
		_G["MobM"] = tonumber(L_638_[1])
	end
})
L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Auto Hop Server",
	["Default"] = false;
	["Callback"] = function(L_639_arg0)
		local L_640_ = {}
		L_640_[2] = L_639_arg0
		_G["AutoHopServer"] = L_640_[2]
		if not L_640_[2] then
			_G["HopTimer"] = nil
		end
	end
})
_G["HopDelay"] = _G["HopDelay"] or 1800
spawn(function()
	while wait(1) do
		if _G["AutoHopServer"] then
			pcall(function()
				if not _G["HopTimer"] then
					_G["HopTimer"] = tick()
				end
				if tick() - _G["HopTimer"] >= _G["HopDelay"] then
					_G["HopTimer"] = tick()
					local queueTp = (syn and syn["queue_on_teleport"]) or queue_on_teleport or queueteleport
					if queueTp then
						pcall(queueTp, "loadstring(game:HttpGet('https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/NexusStella.lua'))()")
					end;
					(game:GetService("TeleportService")):Teleport(game["PlaceId"], game["Players"]["LocalPlayer"])
				end
			end)
		end
	end
end)
L_1_[93]["Settings"]:AddSlider({
	["Name"] = "Hop Delay (Minutes)";
	["Min"] = 5,
	["Max"] = 120;
	["Default"] = 30;
	["Increment"] = 1;
	["Callback"] = function(L_641_arg0)
		local L_642_ = {}
		L_642_[1] = L_641_arg0
		_G["HopDelay"] = L_642_[1] * 60
	end
})
L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Auto Set Spawn Point";
	["Default"] = false,
	["Callback"] = function(L_643_arg0)
		local L_644_ = {}
		L_644_[1] = L_643_arg0;
		(getgenv())["Set"] = L_644_[1]
		if L_644_[1] then
			pcall(function()
				(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("SetSpawnPoint")
			end)
		end
	end
})
BusuAura = L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Auto Turn on Buso",
	["Description"] = "",
	["Default"] = true;
	["Callback"] = function(L_645_arg0)
		local L_646_ = {}
		L_646_[1] = L_645_arg0
		Boud = L_646_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if Boud then
				local L_647_ = {}
				L_647_[2] = {
					"HasBuso",
					"Buso"
				}
				if not L_1_[136]["Character"]:FindFirstChild(L_647_[2][1]) then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer(L_647_[2][2])
				end
			end
		end)
	end
end)
L_1_[93]["Settings"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Haki Observatio",
		"n"
	}),
	["Default"] = false;
	["Callback"] = function(L_648_arg0)
		local L_649_ = {}
		L_649_[2] = L_648_arg0;
		(getgenv())["Observation"] = L_649_[2]
	end
})
task["spawn"](function()
	while task["wait"](1.2) do
		if (getgenv())["Observation"] then
			pcall(function()
				(game:GetService("ReplicatedStorage"))["Remotes"]["CommE"]:FireServer("Ken", true)
			end)
		end
	end
end)
RaceV3Aura = L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Auto Turn on Race V3";
	["Description"] = "",
	["Default"] = false;
	["Flag"] = "AutoTurnonRaceV3";
	["Callback"] = function(L_650_arg0)
		local L_651_ = {}
		L_651_[1] = L_650_arg0
		_G["RaceClickAutov3"] = L_651_[1]
	end
})
spawn(function()
	while wait(.2) do
		pcall(function()
			if _G["RaceClickAutov3"] then
				L_1_[18]["Remotes"]["CommE"]:FireServer("ActivateAbility")
				local t0 = os.clock()
				repeat task["wait"](0.25) until not _G["RaceClickAutov3"] or (os.clock() - t0 >= 30)
			end
		end)
	end
end)
RaceV4Aura = L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Auto Turn on Race V4",
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_652_arg0)
		local L_653_ = {}
		L_653_[2] = L_652_arg0
		_G["RaceClickAutov4"] = L_653_[2]
	end
})
spawn(function()
	while wait(.2) do
		pcall(function()
			if _G["RaceClickAutov4"] then
				local chV4 = L_1_[136]["Character"]
				local reV4 = chV4 and chV4:FindFirstChild("RaceEnergy")
				if reV4 and reV4["Value"] == 1 and not chV4:FindFirstChild("RaceTransformed") then
					L_1_["PressKey"]("Y", 0.08)
					task["wait"](0.8)
				end
			end
		end)
	end
end)
L_1_[45] = game["Players"]["LocalPlayer"];
(getgenv())["WalkSpeedValue"] = 30
_G["WalkSpeedEnabled"] = false
L_1_[19] = function(L_654_arg0)
	local L_655_ = {}
	L_655_[1] = L_654_arg0
	if L_655_[1] then
		if _G["WalkSpeedEnabled"] then
			L_655_[1]["WalkSpeed"] = tonumber((getgenv())["WalkSpeedValue"]) or 30
		end
		if L_1_["SpeedConn"] then pcall(function() L_1_["SpeedConn"]:Disconnect() end) end
		L_1_["SpeedConn"] = (L_655_[1]:GetPropertyChangedSignal("WalkSpeed")):Connect(function()
			if _G["WalkSpeedEnabled"] and L_655_[1]["WalkSpeed"] ~= (tonumber((getgenv())["WalkSpeedValue"]) or 30) then
				L_655_[1]["WalkSpeed"] = tonumber((getgenv())["WalkSpeedValue"]) or 30
			end
		end)
	end
end
L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Auto Speed";
	["Default"] = false,
	["Callback"] = function(L_656_arg0)
		local L_657_ = {}
		L_657_[2] = L_656_arg0
		_G["WalkSpeedEnabled"] = L_657_[2]
		L_657_[1] = L_1_[45]["Character"] and L_1_[45]["Character"]:FindFirstChild("Humanoid")
		if L_657_[1] then
			if L_657_[2] then
				L_1_[19](L_657_[1])
			else
				L_657_[1]["WalkSpeed"] = 16
			end
		end
	end
})
L_1_[93]["Settings"]:AddSlider({
	["Name"] = "Speed Value";
	["Min"] = 26,
	["Max"] = 300,
	["Default"] = (getgenv())["WalkSpeedValue"];
	["Callback"] = function(L_658_arg0)
		local L_659_ = {}
		L_659_[3] = L_658_arg0;
		(getgenv())["WalkSpeedValue"] = L_659_[3]
		L_659_[1] = L_1_[45]["Character"] and L_1_[45]["Character"]:FindFirstChild("Humanoid")
		if _G["WalkSpeedEnabled"] and L_659_[1] then
			L_659_[1]["WalkSpeed"] = L_659_[3]
		end
	end
})
L_1_[45]["CharacterAdded"]:Connect(function(L_660_arg0)
	local L_661_ = {}
	L_661_[2] = L_660_arg0
	L_661_[3] = L_661_[2]:WaitForChild("Humanoid", 5)
	if _G["WalkSpeedEnabled"] then
		L_1_[19](L_661_[3])
	end
end)
if L_1_[45]["Character"] then
	local L_662_ = {}
	L_662_[2] = L_1_[45]["Character"]:FindFirstChild("Humanoid")
	if _G["WalkSpeedEnabled"] then
		L_1_[19](L_662_[2])
	end
end
L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Auto Jump";
	["Default"] = false;
	["Callback"] = function(L_663_arg0)
		local L_664_ = {}
		L_664_[2] = L_663_arg0
		_G["JumpEnabled"] = L_664_[2]
		if L_1_[45]["Character"] then
			local L_665_ = {}
			L_665_[1] = L_1_[45]["Character"]:FindFirstChild("Humanoid")
			if L_665_[1] then
				L_665_[1]["JumpPower"] = L_664_[2] and (tonumber((getgenv())["JumpValue"]) or 50) or 50
			end
		end
	end
})
L_1_[93]["Settings"]:AddSlider({
	["Name"] = "Jump Value",
	["Min"] = 50;
	["Max"] = 500,
	["Default"] = (getgenv())["JumpValue"],
	["Callback"] = function(L_666_arg0)
		local L_667_ = {}
		L_667_[1] = L_666_arg0;
		(getgenv())["JumpValue"] = L_667_[1]
		if _G["JumpEnabled"] and L_1_[45]["Character"] then
			local L_668_ = {}
			L_668_[2] = L_1_[45]["Character"]:FindFirstChild("Humanoid")
			if L_668_[2] then
				L_668_[2]["JumpPower"] = L_667_[1]
			end
		end
	end
})
RandomAround = L_1_[93]["Settings"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Turn on Spin Po";
		"sition"
	});
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_669_arg0)
		local L_670_ = {}
		L_670_[1] = L_669_arg0
		RandomCFrame = L_670_[1]
	end
})
Byp = L_1_[93]["Settings"]:AddToggle({
	["Name"] = L_1_[2]({
		"Turn on Bypass Telep";
		"ort"
	}),
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_671_arg0)
		local L_672_ = {}
		L_672_[1] = L_671_arg0
		_G["Bypass"] = L_672_[1]
	end
})
SafeModes = L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Panic Mode";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_673_arg0)
		local L_674_ = {}
		L_674_[1] = L_673_arg0
		_G["Safemode"] = L_674_[1]
	end
})
spawn(function()
	while task["wait"](Sec) do
		pcall(function()
			if _G["Safemode"] then
				local L_675_ = {}
				L_675_[1] = (L_1_[45]["Character"]["Humanoid"]["Health"] / L_1_[45]["Character"]["Humanoid"]["MaxHealth"]) * 100
				if L_675_[1] < Num_self then
					shouldTween = true
					_tp(Root["CFrame"] * CFrame["new"](0, 500, 0))
				else
					shouldTween = false
				end
			end
		end)
	end
end)
DisableHitVFX = L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Remove Hit VFX";
	["Description"] = L_1_[2]({
		"Removes slash and sw";
		"ord visual effects f";
		"or better visibility"
	});
	["Default"] = false,
	["Callback"] = function(L_676_arg0)
		local L_677_ = {}
		L_677_[2] = L_676_arg0
		_G["DestroyHit"] = L_677_[2]
	end
})
L_1_[1] = {
	"SlashHit";
	"CurvedRing";
	"SwordSlash";
	"SlashTail"
}
task["spawn"](function()
	while task["wait"](Sec) do
		if _G["DestroyHit"] then
			pcall(function()
				for L_678_forvar0, L_679_forvar1 in pairs(workspace["_WorldOrigin"]:GetChildren()) do
					local L_680_ = {}
					L_680_[1], L_680_[2] = L_678_forvar0, L_679_forvar1
					if table["find"](L_1_[1], L_680_[2]["Name"]) then
						L_680_[2]:Destroy()
					end
				end
			end)
		end
	end
end)
RmvVFX = L_1_[93]["Settings"]:AddToggle({
	["Name"] = L_1_[2]({
		"Remove Death & Respa",
		"wned VFX"
	});
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_681_arg0)
		local L_682_ = {}
		L_682_[2] = L_681_arg0
		RDeath = L_682_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if RDeath then
				if L_1_[18]["Effect"]["Container"]:FindFirstChild("Death") then
					L_1_[18]["Effect"]["Container"]["Death"]:Destroy()
				end
				if L_1_[18]["Effect"]["Container"]:FindFirstChild("Respawn") then
					L_1_[18]["Effect"]["Container"]["Respawn"]:Destroy()
				end
			end
		end)
	end
end)
DisblesNotify = L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Disable Notify";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_683_arg0)
		local L_684_ = {}
		L_684_[2] = L_683_arg0
		RemoveDamage = L_684_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if RemoveDamage then
				L_1_[18]["Assets"]["GUI"]["DamageCounter"]["Enabled"] = false
				L_1_[45]["PlayerGui"]["Notifications"]["Enabled"] = false
			else
				L_1_[18]["Assets"]["GUI"]["DamageCounter"]["Enabled"] = true
				L_1_[45]["PlayerGui"]["Notifications"]["Enabled"] = true
			end
		end)
	end
end)
L_1_[93]["Settings"]:AddToggle({
	["Name"] = "Anti AFK",
	["Default"] = true;
	["Callback"] = function(L_685_arg0)
		local L_686_ = {}
		L_686_[1] = L_685_arg0
		if L_686_[1] then
			local L_687_ = {}
			L_687_[1] = game:GetService("VirtualUser")
			repeat
				wait()
			until game:IsLoaded();
			(game:GetService("Players"))["LocalPlayer"]["Idled"]:Connect(function()
				L_687_[1]:Button2Down(Vector2["new"](0, 0), workspace["CurrentCamera"]["CFrame"])
				wait(1)
				L_687_[1]:Button2Up(Vector2["new"](0, 0), workspace["CurrentCamera"]["CFrame"])
			end)
		end
	end
})
L_1_[93]["Settings"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Anti - Admin Jo";
		"in Server"
	}),
	["Description"] = "";
	["Default"] = true,
	["Callback"] = function(L_688_arg0)
		local L_689_ = {}
		L_689_[1] = L_688_arg0;
		(getgenv())["HopServerAdmin"] = L_689_[1]
	end
})
spawn(function()
	while wait() do
		pcall(function()
			if (getgenv())["HopServerAdmin"] then
				for L_690_forvar0, L_691_forvar1 in pairs(game["Players"]:GetPlayers()) do
					local L_692_ = {}
					L_692_[2], L_692_[3] = L_690_forvar0, L_691_forvar1
					L_692_[4] = {
						"red_game43",
						"rip_indra",
						"Axiore";
						"Polkster";
						"wenlocktoad";
						"Daigrock";
						"toilamvidamme";
						"oofficialnoobie",
						"Uzoth";
						"Azarth";
						"arlthmetic",
						"Death_King",
						"Lunoven",
						"TheGreateAced",
						"rip_fud",
						"drip_mama";
						"layandikit12",
						"Hingoi"
					}
					if table["find"](L_692_[4], L_692_[3]["Name"]) then
						Hop()
					end
				end
			end
		end)
	end
end)
L_1_[93]["Settings"]:AddToggle({
	["Name"] = "No Clip";
	["Default"] = false,
	["Callback"] = function(L_693_arg0)
		local L_694_ = {}
		L_694_[1] = L_693_arg0;
		(getgenv())["NoClip"] = L_694_[1]
	end
})
spawn(function()
	pcall(function()
		(game:GetService("RunService"))["Stepped"]:Connect(function()
			if (getgenv())["NoClip"] then
				for L_695_forvar0, L_696_forvar1 in pairs(game["Players"]["LocalPlayer"]["Character"]:GetDescendants()) do
					local L_697_ = {}
					L_697_[1], L_697_[2] = L_695_forvar0, L_696_forvar1
					if L_697_[2]:IsA("BasePart") or L_697_[2]:IsA("Part") then
						L_697_[2]["CanCollide"] = false
					end
				end
			end
		end)
	end)
end)
L_1_[93]["Esp"]:AddSection({
	"Stats Upgrade"
})
StatusSelect = L_1_[93]["Esp"]:AddSlider({
	["Name"] = "Stats Value",
	["Description"] = "",
	["Default"] = 10,
	["Min"] = 0,
	["Max"] = 1000,
	["Rounding"] = 1,
	["Callback"] = function(L_698_arg0)
		local L_699_ = {}
		L_699_[2] = L_698_arg0
		pSats = L_699_[2]
	end
})
StatsUpg = L_1_[93]["Esp"]:AddToggle({
	["Name"] = "Auto Melee",
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_700_arg0)
		local L_701_ = {}
		L_701_[2] = L_700_arg0
		_G["Auto_Melee"] = L_701_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Auto_Melee"] then
				statsSetings("Melee", pSats)
			end
		end)
	end
end)
StatsUpg = L_1_[93]["Esp"]:AddToggle({
	["Name"] = "Auto Swords";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_702_arg0)
		local L_703_ = {}
		L_703_[2] = L_702_arg0
		_G["Auto_Sword"] = L_703_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Auto_Sword"] then
				statsSetings("Sword", pSats)
			end
		end)
	end
end)
StatsUpg = L_1_[93]["Esp"]:AddToggle({
	["Name"] = "Auto Gun",
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_704_arg0)
		local L_705_ = {}
		L_705_[1] = L_704_arg0
		_G["Auto_Gun"] = L_705_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Auto_Gun"] then
				statsSetings("Gun", pSats)
			end
		end)
	end
end)
StatsUpg = L_1_[93]["Esp"]:AddToggle({
	["Name"] = "Auto Blox Fruit",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_706_arg0)
		local L_707_ = {}
		L_707_[2] = L_706_arg0
		_G["Auto_DevilFruit"] = L_707_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Auto_DevilFruit"] then
				statsSetings("Devil", pSats)
			end
		end)
	end
end)
StatsUpg = L_1_[93]["Esp"]:AddToggle({
	["Name"] = "Auto Defense",
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_708_arg0)
		local L_709_ = {}
		L_709_[1] = L_708_arg0
		_G["Auto_Defense"] = L_709_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Auto_Defense"] then
				statsSetings("Defense", pSats)
			end
		end)
	end
end)
L_1_[93]["Fish"]:AddSection({
	"Fishing"
})
L_1_[93]["Fish"]:AddDropdown({
	["Name"] = "Select Fishing Rod";
	["Description"] = "",
	["Options"] = {
		"Fishing Rod";
		"Gold Rod";
		"Shark Rod",
		"Shell Rod",
		"Treasure Rod"
	},
	["Default"] = "Fishing Rod";
	["Callback"] = function(L_710_arg0)
		local L_711_ = {}
		L_711_[2] = L_710_arg0
		_G["SelectedRod"] = L_711_[2]
	end
})
BaitDropdown = L_1_[93]["Fish"]:AddDropdown({
	["Name"] = "Select Bait",
	["Description"] = "";
	["Options"] = {
		"Basic Bait";
		"Kelp Bait",
		"Good Bait";
		"Abyssal Bait",
		"Frozen Bait";
		"Epic Bait",
		"Carnivore Bait"
	};
	["Default"] = "Basic Bait";
	["Callback"] = function(L_712_arg0)
		local L_713_ = {}
		L_713_[2] = L_712_arg0
		_G["SelectedBait"] = L_713_[2]
		if _G["AutoBuyBait"] then
			pcall(function()
				L_1_[64]["RFCraft"]:InvokeServer("Craft", _G["SelectedBait"], {})
			end)
		end
	end
})
BuyBaitToggle = L_1_[93]["Fish"]:AddToggle({
	["Name"] = "Auto Buy Bait",
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_714_arg0)
		local L_715_ = {}
		L_715_[1] = L_714_arg0
		_G["AutoBuyBait"] = L_715_[1]
		if L_715_[1] then
			pcall(function()
				L_1_[64]["RFCraft"]:InvokeServer("Craft", _G["SelectedBait"], {})
			end)
		end
	end
})
task["spawn"](function()
	while task["wait"](2) do
		if _G["AutoBuyBait"] and _G["SelectedBait"] then
			pcall(function()
				L_1_[64]["RFCraft"]:InvokeServer("Craft", _G["SelectedBait"], {})
			end)
		end
	end
end)
FishingToggle = L_1_[93]["Fish"]:AddToggle({
	["Name"] = "Auto Fishing",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_716_arg0)
		local L_717_ = {}
		L_717_[2] = L_716_arg0
		_G["AutoFishing"] = L_717_[2]
	end
})
L_1_[59] = game:GetService("Players")
L_1_[57] = L_1_[59]["LocalPlayer"]
L_1_[80] = game:GetService("Workspace")
L_1_[56] = game:GetService("ReplicatedStorage")
L_1_[21] = 60
pcall(function()
	L_1_[13] = L_1_[56]:WaitForChild("FishReplicated", 10)
	if not L_1_[13] then return end
	L_1_[27] = L_1_[13]:WaitForChild("FishingRequest", 10)
	local fc = L_1_[13]:WaitForChild("FishingClient", 10)
	local cfg = fc and fc:WaitForChild("Config", 10)
	local util = L_1_[56]:WaitForChild("Util", 10)
	local gwh = util and util:WaitForChild(L_1_[2]({ "GetWaterHeightAtLoca"; "tion" }), 10)
	if cfg then L_1_[111] = require(cfg) L_1_[21] = (L_1_[111]["Rod"] and L_1_[111]["Rod"]["MaxLaunchDistance"]) or 60 end
	if gwh then L_1_[7] = require(gwh) end
end)
task["spawn"](function()
	while task["wait"](.5) do
		if _G["AutoFishing"] then
			pcall(function()
				local L_718_ = {}
				L_718_[3] = L_1_[57]["Character"] or L_1_[57]["CharacterAdded"]:Wait()
				L_718_[2] = L_718_[3]:FindFirstChild("HumanoidRootPart")
				if not L_718_[2] then
					return
				end
				L_718_[1] = L_718_[3]:FindFirstChildOfClass("Tool")
				if _G["SelectedRod"] and (not L_718_[1] or L_718_[1]["Name"] ~= _G["SelectedRod"]) then
					local L_719_ = {}
					L_719_[2] = L_1_[57]["Backpack"]:FindFirstChild(_G["SelectedRod"])
					if L_719_[2] then
						L_718_[3]["Humanoid"]:EquipTool(L_719_[2])
						L_718_[1] = L_719_[2]
					end
				end
				if L_718_[1] and L_1_[27] then
					local L_720_ = {}
					L_720_[3] = (L_1_[7] and L_1_[7](L_718_[2]["Position"])) or L_1_["GetSeaSurfaceY"]()
					L_720_[5], L_720_[6] = L_1_[80]:FindPartOnRayWithIgnoreList(Ray["new"](L_718_[3]["Head"]["Position"], L_718_[2]["CFrame"]["LookVector"] * L_1_[21]), {
						L_718_[3];
						L_1_[80]["Characters"];
						L_1_[80]["Enemies"]
					})
					L_720_[7] = L_720_[6] and Vector3["new"](L_720_[6]["X"], math["max"](L_720_[6]["Y"], L_720_[3]), L_720_[6]["Z"])
					L_720_[4] = L_718_[1]:GetAttribute("State")
					L_720_[1] = L_718_[1]:GetAttribute("ServerState")
					if L_720_[7] and (L_720_[4] == "ReeledIn" or L_720_[1] == "ReeledIn") then
						L_1_[27]:InvokeServer("StartCasting")
						task["wait"]()
						L_1_[27]:InvokeServer("CastLineAtLocation", L_720_[7], 100, true)
					elseif L_720_[1] == "Biting" or L_720_[4] == "Biting" then
						L_1_[27]:InvokeServer("Catching", true)
						local tBite = os.clock()
						repeat
							task["wait"](0.15)
							if not L_718_[1]["Parent"] then break end
							L_1_[27]:InvokeServer("Catching", true)
							local prog = tonumber(L_718_[1]:GetAttribute("Progress") or L_718_[1]:GetAttribute("CatchProgress")) or 0
							local sNow = L_718_[1]:GetAttribute("ServerState") or L_718_[1]:GetAttribute("State")
							if prog >= 1 or sNow == "ReeledIn" then break end
						until not _G["AutoFishing"] or (os.clock() - tBite > 2.5)
						if _G["AutoFishing"] then pcall(function() L_1_[27]:InvokeServer("Catch", 1) end) end
					end
				end
			end)
		end
	end
end)
FishingQ = L_1_[93]["Fish"]:AddToggle({
	["Name"] = "Auto Quest Fishing",
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_721_arg0)
		local L_722_ = {}
		L_722_[2] = L_721_arg0
		_G["AutoFishingQuest"] = L_722_[2]
	end
})
L_1_[62] = game:GetService("Players")
L_1_[68] = L_1_[62]["LocalPlayer"]
L_1_[14] = game:GetService("ReplicatedStorage")
L_1_[72] = L_1_[14]["Modules"]["Net"]:WaitForChild(L_1_[2]({
	"RF/JobsRemoteFunctio";
	"n"
}))
L_1_[31] = function()
	local L_723_ = {}
	L_723_[2] = L_1_[68]["PlayerGui"]:FindFirstChild("Quest") or L_1_[68]["PlayerGui"]:FindFirstChild("QuestGui")
	if L_723_[2] and (L_723_[2]:FindFirstChild("Container") and L_723_[2]["Container"]:FindFirstChild("QuestTitle")) then
		return true
	end
	return false
end
task["spawn"](function()
	while task["wait"](1) do
		if _G["AutoFishingQuest"] then
			pcall(function()
				if not L_1_[31]() then
					L_1_[72]:InvokeServer("FishingNPC", "Angler", "AskQuest")
				end
			end)
		end
	end
end)
QuestToggle = L_1_[93]["Fish"]:AddToggle({
	["Name"] = "Auto Complete Quest";
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_724_arg0)
		local L_725_ = {}
		L_725_[2] = L_724_arg0
		_G["AutoQuestComplete"] = L_725_[2]
		if L_725_[2] then
			pcall(function()
				L_1_[64]["RFJobsRemoteFunction"]:InvokeServer("FishingNPC", "FinishQuest")
			end)
		end
	end
})
task["spawn"](function()
	while task["wait"](5) do
		if _G["AutoQuestComplete"] then
			pcall(function()
				L_1_[64]["RFJobsRemoteFunction"]:InvokeServer("FishingNPC", "FinishQuest")
			end)
		end
	end
end)
SellFishToggle = L_1_[93]["Fish"]:AddToggle({
	["Name"] = "Auto Sell Fish";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_726_arg0)
		local L_727_ = {}
		L_727_[2] = L_726_arg0
		_G["AutoSellFish"] = L_727_[2]
		if L_727_[2] then
			pcall(function()
				L_1_[64]["RFJobsRemoteFunction"]:InvokeServer("FishingNPC", "SellFish")
			end)
		end
	end
})
task["spawn"](function()
	while task["wait"](5) do
		if _G["AutoSellFish"] then
			pcall(function()
				L_1_[64]["RFJobsRemoteFunction"]:InvokeServer("FishingNPC", "SellFish")
			end)
		end
	end
end)
SpamSkillZ = L_1_[93]["Fish"]:AddToggle({
	["Name"] = "Auto Spam Skill Z";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_728_arg0)
		local L_729_ = {}
		L_729_[1] = L_728_arg0
		_G["AutoSkillZ"] = L_729_[1]
	end
})
L_1_[132] = game:GetService("ReplicatedStorage")
L_1_[97] = L_1_[132]["Modules"]["Net"]:WaitForChild("RF/JobToolAbilities")
task["spawn"](function()
	while task["wait"](.5) do
		if _G["AutoSkillZ"] then
			pcall(function()
				L_1_[97]:InvokeServer("Z", true)
			end)
		end
	end
end)
TravelDress = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Quest Sea 2";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_730_arg0)
		local L_731_ = {}
		L_731_[2] = L_730_arg0
		_G["TravelDres"] = L_731_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["TravelDres"] then
				if L_1_[45]["Data"]["Level"]["Value"] >= 700 then
					if workspace["Map"]["Ice"]["Door"]["CanCollide"] == true and workspace["Map"]["Ice"]["Door"]["Transparency"] == 0 then
						if not GetBP("Key") then
							if L_1_["GoNear"](CFrame["new"](4849.3, 5.5, 743.9), "TravelDres", 25, 8) then
								L_1_["SafeCommF"]("DressrosaQuestProgress", "Detective")
							end
						else
							EquipWeapon("Key")
						end
						L_1_["GoNear"](CFrame["new"](1347.7124, 37.3751602, -1325.6488), "TravelDres", 20, 10)
					elseif workspace["Map"]["Ice"]["Door"]["CanCollide"] == false and workspace["Map"]["Ice"]["Door"]["Transparency"] == 1 then
						if Enemies:FindFirstChild("Ice Admiral") then
							for L_732_forvar0, L_733_forvar1 in pairs(Enemies:GetChildren()) do
								local L_734_ = {}
								L_734_[1], L_734_[2] = L_732_forvar0, L_733_forvar1
								if L_734_[2]["Name"] == "Ice Admiral" and L_1_[4]["Alive"](L_734_[2]) then
									repeat
										task["wait"]()
										L_1_[4]["Kill"](L_734_[2], _G["TravelDres"])
									until _G["TravelDres"] == false or L_734_[2]["Humanoid"]["Health"] <= 0
									L_1_["TravelSea"]("")
								end
							end
						else
							_tp(CFrame["new"](1347.7124, 37.3751602, -1325.6488))
						end
					else
						L_1_["TravelSea"]("")
					end
				end
			end
		end)
	end
end)
Zou = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Quest Sea 3";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_735_arg0)
		local L_736_ = {}
		L_736_[2] = L_735_arg0
		_G["AutoZou"] = L_736_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["AutoZou"] then
				if L_1_[45]["Data"]["Level"]["Value"] >= 1500 then
					if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BartiloQuestProgress", "Bartilo") == 3 then
						if (L_1_[18]["Remotes"]["CommF_"]:InvokeServer("GetUnlockables"))["FlamingoAccess"] ~= nil then
							L_1_["TravelSea"]("TravelZou")
							if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("ZQuestProgress", "Check") == 0 then
								local L_737_ = {}
								L_737_[2] = GetConnectionEnemies("rip_indra")
								if L_737_[2] then
									repeat
										wait()
										L_1_[4]["Kill"](L_737_[2], _G["AutoZou"])
									until not _G["AutoZou"] or not L_737_[2]["Parent"] or L_737_[2]["Humanoid"]["Health"] <= 0
									-- Was: Check=2; repeat ... until Check==1 (Check was NEVER set to 1 -> unbreakable infinite loop!)
									L_1_["TravelSea"]("TravelZou")
								else
									L_1_["SafeCommF"]("ZQuestProgress", "Check")
									wait(.1)
									L_1_["SafeCommF"]("ZQuestProgress", "Begin")
								end
							elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("ZQuestProgress", "Check") == 1 then
								L_1_["TravelSea"]("TravelZou")
							else
								local L_738_ = {}
								L_738_[1] = GetConnectionEnemies("Don Swan")
								if L_738_[1] then
									repeat
										wait()
										L_1_[4]["Kill"](L_738_[1], _G["AutoZou"])
									until not _G["AutoZou"] or not L_738_[1]["Parent"] or L_738_[1]["Humanoid"]["Health"] <= 0
								else
									L_1_["GoNear"](CFrame["new"](2288.802, 15.1870775, 863.034607), "AutoZou", 20, 10)
									if Root and L_1_["NearPos"](Root["Position"], CFrame["new"](2288.802, 15.1870775, 863.034607)["Position"], 12) then
										notween(CFrame["new"](2288.802, 15.1870775, 863.034607))
									end
								end
							end
						else
							if (L_1_[18]["Remotes"]["CommF_"]:InvokeServer("GetUnlockables"))["FlamingoAccess"] == nil then
								TabelDevilFruitStore = {}
								TabelDevilFruitOpen = {}
								for L_739_forvar0, L_740_forvar1 in pairs(L_1_[18]["Remotes"]["CommF_"]:InvokeServer("getInventoryFruits")) do
									local L_741_ = {}
									L_741_[1], L_741_[2] = L_739_forvar0, L_740_forvar1
									for L_742_forvar0, L_743_forvar1 in pairs(L_741_[2]) do
										local L_744_ = {}
										L_744_[3], L_744_[2] = L_742_forvar0, L_743_forvar1
										if L_744_[3] == "Name" then
											table["insert"](TabelDevilFruitStore, L_744_[2])
										end
									end
								end
								for L_745_forvar0, L_746_forvar1 in next, (game["ReplicatedStorage"]:WaitForChild("Remotes"))["CommF_"]:InvokeServer("GetFruits") do
									local L_747_ = {}
									L_747_[3], L_747_[1] = L_745_forvar0, L_746_forvar1
									if L_747_[1]["Price"] >= 1000000 then
										table["insert"](TabelDevilFruitOpen, L_747_[1]["Name"])
									end
								end
								for L_748_forvar0, L_749_forvar1 in pairs(TabelDevilFruitOpen) do
									local L_750_ = {}
									L_750_[3], L_750_[1] = L_748_forvar0, L_749_forvar1
									for L_751_forvar0, L_752_forvar1 in pairs(TabelDevilFruitStore) do
										local L_753_ = {}
										L_753_[2], L_753_[3] = L_751_forvar0, L_752_forvar1
										if L_750_[1] == L_753_[3] and (L_1_[18]["Remotes"]["CommF_"]:InvokeServer("GetUnlockables"))["FlamingoAccess"] == nil then
if not L_1_["HasPhysicalFruit"](L_753_[3]) then
											if os.clock() - (L_1_["_lastTrevorLoad"] or 0) >= 2 then
												L_1_["_lastTrevorLoad"] = os.clock()
												L_1_["SafeCommF"]("LoadFruit", L_753_[3])
											end
											else
												L_1_["TalkTrevorThrottled"]()
											end
										end
									end
								end
								L_1_["TalkTrevorThrottled"]()
							end
						end
					else
						if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BartiloQuestProgress", "Bartilo") == 0 then
							if string["find"](L_1_[45]["PlayerGui"]["Main"]["Quest"]["Container"]["QuestTitle"]["Title"]["Text"], "Swan Pirates") and (string["find"](L_1_[45]["PlayerGui"]["Main"]["Quest"]["Container"]["QuestTitle"]["Title"]["Text"], "50") and L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == true) then
								local L_754_ = {}
								L_754_[1] = GetConnectionEnemies("Swan Pirate")
								if L_754_[1] then
									pcall(function()
										repeat
											wait()
											L_1_[4]["Kill"](L_754_[1], _G["AutoZou"])
										until not L_754_[1]["Parent"] or L_754_[1]["Humanoid"]["Health"] <= 0 or _G["AutoZou"] == false or L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == false
									end)
								else
									_tp(CFrame["new"](1057.92761, 137.614319, 1242.08069))
								end
							else
								_tp(CFrame["new"](-456.28952, 73.0200958, 299.895966))
							end
						elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BartiloQuestProgress", "Bartilo") == 1 then
							local L_755_ = {}
							L_755_[2] = GetConnectionEnemies("Jeremy")
							if L_755_[2] then
								repeat
									wait()
									L_1_[4]["Kill"](L_755_[2], _G["AutoZou"])
								until not L_755_[2]["Parent"] or L_755_[2]["Humanoid"]["Health"] <= 0 or _G["AutoZou"] == false
							else
								_tp(CFrame["new"](2099.88159, 448.931, 648.997375))
							end
						elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BartiloQuestProgress", "Bartilo") == 2 then
							L_1_["GoNear"](CFrame["new"](-1836, 11, 1714), "AutoZou", 20, 10)
							if Root and L_1_["NearPos"](Root["Position"], CFrame["new"](-1836, 11, 1714)["Position"], 12) then
								notween(CFrame["new"](-1836, 11, 1714))
							end
							notween(CFrame["new"](-1850.49329, 13.1789551, 1750.89685))
							wait(.1)
							notween(CFrame["new"](-1858.87305, 19.3777466, 1712.01807))
							wait(.1)
							notween(CFrame["new"](-1803.94324, 16.5789185, 1750.89685))
							wait(.1)
							notween(CFrame["new"](-1858.55835, 16.8604317, 1724.79541))
							wait(.1)
							notween(CFrame["new"](-1869.54224, 15.987854, 1681.00659))
							wait(.1)
							notween(CFrame["new"](-1800.0979, 16.4978027, 1684.52368))
							wait(.1)
							notween(CFrame["new"](-1819.26343, 14.795166, 1717.90625))
							wait(.1)
							notween(CFrame["new"](-1813.51843, 14.8604736, 1724.79541))
						end
					end
				end
			end
		end)
	end
end)
L_1_[93]["Quests"]:AddSection({
	"Tushita + Yama"
})
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Tushita Sword",
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_756_arg0)
		local L_757_ = {}
		L_757_[2] = L_756_arg0
		_G["Auto_Tushita"] = L_757_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Auto_Tushita"] then
				if workspace["Map"]["Turtle"]:FindFirstChild("TushitaGate") then
					if not GetBP("Holy Torch") then
						_tp(CFrame["new"](5148.03613, 162.352493, 910.548218))
						wait(.7)
					else
						EquipWeapon("Holy Torch")
						task["wait"](1)
						repeat
							task["wait"]()
							_tp(CFrame["new"](-10752, 417, -9366))
						until not _G["Auto_Tushita"] or ((CFrame["new"](-10752, 417, -9366))["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 10
						wait(.7)
						repeat
							task["wait"]()
							_tp(CFrame["new"](-11672, 334, -9474))
						until not _G["Auto_Tushita"] or ((CFrame["new"](-11672, 334, -9474))["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 10
						wait(.7)
						repeat
							task["wait"]()
							_tp(CFrame["new"](-12132, 521, -10655))
						until not _G["Auto_Tushita"] or ((CFrame["new"](-12132, 521, -10655))["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 10
						wait(.7)
						repeat
							task["wait"]()
							_tp(CFrame["new"](-13336, 486, -6985))
						until not _G["Auto_Tushita"] or ((CFrame["new"](-13336, 486, -6985))["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 10
						wait(.7)
						repeat
							task["wait"]()
							_tp(CFrame["new"](-13489, 332, -7925))
						until not _G["Auto_Tushita"] or ((CFrame["new"](-13489, 332, -7925))["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 10
					end
				else
					local L_758_ = {}
					L_758_[1] = GetConnectionEnemies("Longma")
					if L_758_[1] then
						repeat
							task["wait"]()
							L_1_[4]["Kill"](L_758_[1], _G["Auto_Tushita"])
						until L_758_[1]["Humanoid"]["Health"] <= 0 or not _G["Auto_Tushita"] or not L_758_[1]["Parent"]
					else
						if L_1_[18]:FindFirstChild("Longma") then
							_tp((L_1_[18]:FindFirstChild("Longma"))["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 40, 0))
						end
					end
				end
			end
		end)
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Yama Sword";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_759_arg0)
		local L_760_ = {}
		L_760_[2] = L_759_arg0
		_G["Auto_Yama"] = L_760_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Auto_Yama"] then
				if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("EliteHunter", "Progress") < 30 then
					_G["FarmEliteHunt"] = true
				elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("EliteHunter", "Progress") > 30 then
					_G["FarmEliteHunt"] = false
					if (workspace["Map"]["Waterfall"]["SealedKatana"]["Handle"]["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] >= 20 then
						local L_761_ = {}
						_tp(workspace["Map"]["Waterfall"]["SealedKatana"]["Handle"]["CFrame"])
						L_761_[1] = GetConnectionEnemies("Ghost")
						if L_761_[1] then
							repeat
								wait()
								L_1_[4]["Kill"](L_761_[1], _G["Auto_Yama"])
							until L_761_[1]["Humanoid"]["Health"] <= 0 or not L_761_[1]["Parent"] or not _G["Auto_Yama"]
							fireclickdetector(workspace["Map"]["Waterfall"]["SealedKatana"]["Handle"]["ClickDetector"])
						end
					end
				end
			end
		end)
	end
end)
L_1_[93]["Quests"]:AddSection({
	"Skull Guitars / Misc"
})
CheckSoul = L_1_[93]["Quests"]:AddParagraph({
	["Title"] = L_1_[2]({
		" Skull Guitar Quests",
		" "
	}),
	["Content"] = ""
})
spawn(function()
	while wait(.2) do
		pcall(function()
			if Quest1 == true then
				CheckSoul:SetDesc(L_1_[2]({
					" Quest Number : Ques";
					"t1"
				}))
			elseif Quest2 == true then
				CheckSoul:SetDesc(L_1_[2]({
					" Quest Number : Ques";
					"t2"
				}))
			elseif Quest3 == true then
				CheckSoul:SetDesc(L_1_[2]({
					" Quest Number : Ques",
					"t3"
				}))
			elseif Quest4 == true then
				CheckSoul:SetDesc(L_1_[2]({
					" Quest Number : Ques",
					"t4"
				}))
			elseif GetWP("Skull Guitar") then
				CheckSoul:SetDesc(L_1_[2]({
					" Quest Number : Coll";
					"ect!!"
				}))
			else
				CheckSoul:SetDesc(L_1_[2]({
					" Quest Number : No Q";
					"uest!!"
				}))
			end
		end)
	end
end)
L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Skull Guitar",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_762_arg0)
		local L_763_ = {}
		L_763_[2] = L_762_arg0
		_G["Auto_Soul_Guitar"] = L_763_[2]
	end
})
task["spawn"](function()
	while wait() do
		if _G["Auto_Soul_Guitar"] then
			pcall(function()
				local L_764_ = {}
				L_764_[2] = GetConnectionEnemies("Living Zombie")
				if L_764_[2] then
					L_764_[2]["HumanoidRootPart"]["CFrame"] = CFrame["new"](-10138.397460938, 138.65246582031, 5902.8920898438)
					L_764_[2]["Head"]["CanCollide"] = false
					L_764_[2]["Humanoid"]["Sit"] = false
					L_764_[2]["HumanoidRootPart"]["CanCollide"] = false
					L_764_[2]["Humanoid"]["JumpPower"] = 0
					L_764_[2]["Humanoid"]["WalkSpeed"] = 0
					if L_764_[2]["Humanoid"]:FindFirstChild("Animator") then
						(L_764_[2]["Humanoid"]:FindFirstChild("Animator")):Destroy()
					end
				end
			end)
		end
	end
end)
function getT(L_765_arg0)
	local L_766_ = {}
	L_766_[3] = L_765_arg0
	if L_766_[3] == 1 then
		L_766_[2] = workspace["Map"]["Haunted Castle"]["Tablet"]["Segment1"]["Line"]["Rotation"]
	elseif L_766_[3] == 3 then
		L_766_[2] = workspace["Map"]["Haunted Castle"]["Tablet"]["Segment3"]["Line"]["Rotation"]
	elseif L_766_[3] == 4 then
		L_766_[2] = workspace["Map"]["Haunted Castle"]["Tablet"]["Segment4"]["Line"]["Rotation"]
	elseif L_766_[3] == 7 then
		L_766_[2] = workspace["Map"]["Haunted Castle"]["Tablet"]["Segment7"]["Line"]["Rotation"]
	elseif L_766_[3] == 10 then
		L_766_[2] = workspace["Map"]["Haunted Castle"]["Tablet"]["Segment10"]["Line"]["Rotation"]
	end
	if L_766_[2] then
		return L_766_[2]["Z"]
	end
end
function getRT(L_767_arg0)
	local L_768_ = {}
	L_768_[1] = L_767_arg0
	L_768_[2] = workspace["Map"]["Haunted Castle"]["Trophies"]["Quest"]
	for L_769_forvar0, L_770_forvar1 in pairs(L_768_[2]:GetChildren()) do
		local L_771_ = {}
		L_771_[3], L_771_[1] = L_769_forvar0, L_770_forvar1
		if L_768_[1] == 1 and (L_771_[1]["Name"] == "Trophy1" and L_771_[1]:FindFirstChild("Handle")) then
			L_768_[4] = L_771_[1]["Handle"]["Rotation"]
		elseif L_768_[1] == 2 and (L_771_[1]["Name"] == "Trophy2" and L_771_[1]:FindFirstChild("Handle")) then
			L_768_[4] = L_771_[1]["Handle"]["Rotation"]
		elseif L_768_[1] == 3 and (L_771_[1]["Name"] == "Trophy3" and L_771_[1]:FindFirstChild("Handle")) then
			L_768_[4] = L_771_[1]["Handle"]["Rotation"]
		elseif L_768_[1] == 4 and (L_771_[1]["Name"] == "Trophy4" and L_771_[1]:FindFirstChild("Handle")) then
			L_768_[4] = L_771_[1]["Handle"]["Rotation"]
		elseif L_768_[1] == 5 and (L_771_[1]["Name"] == "Trophy5" and L_771_[1]:FindFirstChild("Handle")) then
			L_768_[4] = L_771_[1]["Handle"]["Rotation"]
		end
		if L_768_[4] then
			return L_768_[4]["Z"]
		end
	end
end
GetFirePlacard = function(L_772_arg0, L_773_arg1)
	local L_774_ = {}
	L_774_[3], L_774_[1] = L_772_arg0, L_773_arg1
	if tostring(workspace["Map"]["Haunted Castle"]["Placard" .. L_774_[3]][L_774_[1]]["Indicator"]["BrickColor"]) ~= "Pearl" then
		fireclickdetector(workspace["Map"]["Haunted Castle"]["Placard" .. L_774_[3]][L_774_[1]]["ClickDetector"])
	end
end
spawn(function()
	repeat
		task["wait"]()
	until _G["Auto_Soul_Guitar"]
	while wait(Sec) do
		pcall(function()
			if _G["Auto_Soul_Guitar"] then
				if World3 and not GetWP("Skull Guitar") then
					if (plr["Data"]["Level"]["Value"] or 0) < 2300 then
						L_1_["Move"].Status = "Soul Guitar: requires Level 2300+"
						return
					end
					local moonId = tostring(Getmoon())
					if not string["find"](moonId, "9709149431") and tonumber(Lighting:GetAttribute("MoonPhase")) ~= 5 then
						L_1_["Move"].Status = "Soul Guitar: waiting Full Moon"
						return
					end
					L_1_["_sgProg"] = L_1_["SafeCommF"]("GuitarPuzzleProgress", "Check")
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("gravestoneEvent", 2)
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("gravestoneEvent", 2, true)
					if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("GuitarPuzzleProgress", "Check") == nil then
						_tp(CFrame["new"](-8655.0166015625, 141.31669616699, 6160.0224609375))
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("gravestoneEvent", 2)
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("gravestoneEvent", 2, true)
					elseif (L_1_["_sgProg"] or L_1_["SafeCommF"]("GuitarPuzzleProgress", "Check"))["Swamp"] == false then
						local L_775_ = {}
						Quest1 = true
						Quest2 = false
						Quest3 = false
						Quest4 = false
						L_775_[1] = GetConnectionEnemies("Living Zombie")
						if L_775_[1] then
							repeat
								task["wait"]()
								L_1_[4]["Kill"](L_775_[1], _G["Auto_Soul_Guitar"])
							until not _G["Auto_Soul_Guitar"] or L_775_[1]["Humanoid"]["Health"] <= 0 or not L_775_[1]["Parent"] or workspace["Map"]["Haunted Castle"]["SwampWater"]["Color"] ~= Color3["fromRGB"](117, 0, 0)
						else
							_tp(CFrame["new"](-10170.727539062, 138.65246582031, 5934.2651367188))
						end
					elseif (L_1_["_sgProg"] or L_1_["SafeCommF"]("GuitarPuzzleProgress", "Check"))["Gravestones"] == false then
						Quest1 = false
						Quest2 = true
						Quest3 = false
						Quest4 = false
						if not L_1_["GoNear"](CFrame["new"](-9531.5, 142.1, 6037.5), "Auto_Soul_Guitar", 25, 35) then return end
					GetFirePlacard("7", "Left")
						GetFirePlacard("6", "Left")
						GetFirePlacard("5", "Left")
						GetFirePlacard("4", "Right")
						GetFirePlacard("3", "Left")
						GetFirePlacard("2", "Right")
						GetFirePlacard("1", "Right")
					elseif (L_1_["_sgProg"] or L_1_["SafeCommF"]("GuitarPuzzleProgress", "Check"))["Ghost"] == false then
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("GuitarPuzzleProgress", "Ghost")
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("GuitarPuzzleProgress", "Ghost", true)
					elseif (L_1_["_sgProg"] or L_1_["SafeCommF"]("GuitarPuzzleProgress", "Check"))["Trophies"] == false then
						Quest1 = false
						Quest2 = false
					Quest3 = true
					Quest4 = false
					if not L_1_["GoNear"](CFrame["new"](-9530.2, 246.5, 6105.8), "Auto_Soul_Guitar", 25, 35) then return end
						_tp(CFrame["new"](-9532.8232421875, 6.471667766571, 6078.068359375))
						repeat
							local L_776_ = {}
							wait()
							L_776_[3] = getRT(1)
							L_776_[2] = getT(1)
							if L_776_[3] and L_776_[2] then
								fireclickdetector(workspace["Map"]["Haunted Castle"]["Tablet"]["Segment1"]:FindFirstChild("ClickDetector"))
							end
						until L_776_[3] == L_776_[2]
						repeat
							local L_777_ = {}
							wait()
							L_777_[3] = getRT(2)
							L_777_[2] = getT(3)
							if L_777_[3] and L_777_[2] then
								fireclickdetector(workspace["Map"]["Haunted Castle"]["Tablet"]["Segment3"]:FindFirstChild("ClickDetector"))
							end
						until L_777_[3] == L_777_[2]
						repeat
							local L_778_ = {}
							wait()
							L_778_[3] = getRT(3)
							L_778_[2] = getT(4)
							if L_778_[3] and L_778_[2] then
								fireclickdetector(workspace["Map"]["Haunted Castle"]["Tablet"]["Segment4"]:FindFirstChild("ClickDetector"))
							end
						until L_778_[3] == L_778_[2]
						repeat
							local L_779_ = {}
							wait()
							L_779_[1] = getRT(4)
							L_779_[3] = getT(7)
							if L_779_[1] and L_779_[3] then
								fireclickdetector(workspace["Map"]["Haunted Castle"]["Tablet"]["Segment7"]:FindFirstChild("ClickDetector"))
							end
						until L_779_[1] == L_779_[3]
						repeat
							local L_780_ = {}
							wait()
							L_780_[3] = getRT(5)
							L_780_[1] = getT(10)
							if L_780_[3] and L_780_[1] then
								fireclickdetector(workspace["Map"]["Haunted Castle"]["Tablet"]["Segment10"]:FindFirstChild("ClickDetector"))
							end
						until L_780_[3] == L_780_[1]
						repeat
							wait()
							fireclickdetector(workspace["Map"]["Haunted Castle"]["Tablet"]["Segment2"]:FindFirstChild("ClickDetector"))
							fireclickdetector(workspace["Map"]["Haunted Castle"]["Tablet"]["Segment5"]:FindFirstChild("ClickDetector"))
							fireclickdetector(workspace["Map"]["Haunted Castle"]["Tablet"]["Segment6"]:FindFirstChild("ClickDetector"))
							fireclickdetector(workspace["Map"]["Haunted Castle"]["Tablet"]["Segment8"]:FindFirstChild("ClickDetector"))
							fireclickdetector(workspace["Map"]["Haunted Castle"]["Tablet"]["Segment9"]:FindFirstChild("ClickDetector"))
						until workspace["Map"]["Haunted Castle"]["Tablet"]["Segment2"]["Line"]["Rotation"]["Z"] == 0 or workspace["Map"]["Haunted Castle"]["Tablet"]["Segment5"]["Line"]["Rotation"]["Z"] == 0 or workspace["Map"]["Haunted Castle"]["Tablet"]["Segment6"]["Line"]["Rotation"]["Z"] == 0 or workspace["Map"]["Haunted Castle"]["Tablet"]["Segment8"]["Line"]["Rotation"]["Z"] == 0 or workspace["Map"]["Haunted Castle"]["Tablet"]["Segment9"]["Line"]["Rotation"]["Z"] == 0
					elseif (L_1_["_sgProg"] or L_1_["SafeCommF"]("GuitarPuzzleProgress", "Check"))["Pipes"] == false then
						Quest1 = false
						Quest2 = false
						Quest3 = false
						Quest4 = true
						if not L_1_["GoNear"](CFrame["new"](-9547.5, 139.1, 6284.5), "Auto_Soul_Guitar", 25, 35) then return end
						_tp(workspace["Map"]["Haunted Castle"]["Lab Puzzle"]["ColorFloor"]["Model"]["Part3"]["CFrame"], true)
						fireclickdetector(workspace["Map"]["Haunted Castle"]["Lab Puzzle"]["ColorFloor"]["Model"]["Part3"]["ClickDetector"])
						_tp(workspace["Map"]["Haunted Castle"]["Lab Puzzle"]["ColorFloor"]["Model"]["Part4"]["CFrame"])
						fireclickdetector(workspace["Map"]["Haunted Castle"]["Lab Puzzle"]["ColorFloor"]["Model"]["Part4"]["ClickDetector"])
						fireclickdetector(workspace["Map"]["Haunted Castle"]["Lab Puzzle"]["ColorFloor"]["Model"]["Part4"]["ClickDetector"])
						fireclickdetector(workspace["Map"]["Haunted Castle"]["Lab Puzzle"]["ColorFloor"]["Model"]["Part4"]["ClickDetector"])
						_tp(workspace["Map"]["Haunted Castle"]["Lab Puzzle"]["ColorFloor"]["Model"]["Part6"]["CFrame"])
						fireclickdetector(workspace["Map"]["Haunted Castle"]["Lab Puzzle"]["ColorFloor"]["Model"]["Part6"]["ClickDetector"])
						fireclickdetector(workspace["Map"]["Haunted Castle"]["Lab Puzzle"]["ColorFloor"]["Model"]["Part6"]["ClickDetector"])
						_tp(workspace["Map"]["Haunted Castle"]["Lab Puzzle"]["ColorFloor"]["Model"]["Part8"]["CFrame"])
						fireclickdetector(workspace["Map"]["Haunted Castle"]["Lab Puzzle"]["ColorFloor"]["Model"]["Part8"]["ClickDetector"])
						_tp(workspace["Map"]["Haunted Castle"]["Lab Puzzle"]["ColorFloor"]["Model"]["Part10"]["CFrame"])
						fireclickdetector(workspace["Map"]["Haunted Castle"]["Lab Puzzle"]["ColorFloor"]["Model"]["Part10"]["ClickDetector"])
						fireclickdetector(workspace["Map"]["Haunted Castle"]["Lab Puzzle"]["ColorFloor"]["Model"]["Part10"]["ClickDetector"])
						fireclickdetector(workspace["Map"]["Haunted Castle"]["Lab Puzzle"]["ColorFloor"]["Model"]["Part10"]["ClickDetector"])
					end
				end
			end
		end)
	end
end)
L_1_[93]["Quests"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Farm Material S";
		"kull Guitar"
	}),
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_781_arg0)
		local L_782_ = {}
		L_782_[1] = L_781_arg0
		_G["AutoMatSoul"] = L_782_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["AutoMatSoul"] and GetWP("Skull Guitar") == false then
				if GetM("Bones") >= 250 and (GetM("Ectoplasm") >= 500 and GetM("Dark Fragment") >= 1) then
					-- 'true' only CHECKS eligibility; calling without 'true' actually purchases Skull Guitar
					L_1_["SafeCommF"]("soulGuitarBuy")
				else
					if GetM("Ectoplasm") <= 250 then
						if _G["AutoMatSoul"] and World2 then
							local L_783_ = {}
							L_783_[1] = {
								"Ship Deckhand",
								"Ship Engineer",
								"Ship Steward",
								"Ship Officer",
								"Arctic Warrior"
							}
							L_783_[3] = GetConnectionEnemies(L_783_[1])
							if L_783_[3] then
								repeat
									task["wait"]()
									L_1_[4]["Kill"](L_783_[3], _G["AutoMatSoul"])
								until not _G["AutoMatSoul"] or not L_783_[3]["Parent"] or L_783_[3]["Humanoid"]["Health"] <= 0
							else
								L_1_[18]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](923.21252441406, 126.9760055542, 32852.83203125))
							end
						else
							L_1_["TravelSea"]("")
						end
					elseif GetM("Dark Fragment") < 1 then
						if _G["AutoMatSoul"] and World2 then
							local L_784_ = {}
							L_784_[1] = GetConnectionEnemies("Darkbeard")
							if L_784_[1] then
								repeat
									task["wait"]()
									L_1_[4]["Kill"](L_784_[1], _G["AutoMatSoul"])
								until _G["AutoMatSoul"] == false or not L_784_[1]["Parent"] or L_784_[1]["Humanoid"]["Health"] <= 0
							else
								_tp(CFrame["new"](3798.4575195313, 13.826690673828, -3399.806640625))
							end
						else
							L_1_["TravelSea"]("")
						end
						if not GetConnectionEnemies("Darkbeard") then
							Hop()
						end
					elseif GetM("Bones") < 250 then
						if _G["AutoMatSoul"] and World3 then
							local L_785_ = {}
							L_785_[2] = {
								"Reborn Skeleton",
								"Living Zombie";
								"Demonic Soul";
								"Possessed Mummy"
							}
							L_785_[3] = GetConnectionEnemies(L_785_[2])
							if L_785_[3] then
								repeat
									task["wait"]()
									L_1_[4]["Kill"](L_785_[3], _G["AutoMatSoul"])
								until not _G["AutoMatSoul"] or not L_785_[3]["Parent"] or L_785_[3]["Humanoid"]["Health"] <= 0
							else
								_tp(CFrame["new"](-9504.8564453125, 172.14292907715, 6057.259765625))
							end
						else
							L_1_["TravelSea"]("")
						end
					end
				end
			end
		end)
	end
end)
L_1_[93]["Quests"]:AddSection({
	"Cursed Dual Katana"
})
CheckCDK = L_1_[93]["Quests"]:AddParagraph({
	["Title"] = L_1_[2]({
		" Number Cursed dual ";
		"katana quests "
	}),
	["Content"] = "Quest Numbers :"
})
spawn(function()
	while wait(.2) do
		if QuestYama_1 == true then
			CheckCDK:SetDesc(L_1_[2]({
				" Quest Numbers : yam",
				"a quest 1"
			}))
		elseif QuestYama_2 == true then
			CheckCDK:SetDesc(L_1_[2]({
				" Quest Numbers : yam",
				"a quest 2"
			}))
		elseif QuestYama_3 == true then
			CheckCDK:SetDesc(L_1_[2]({
				" Quest Numbers : yam",
				"a quest 3"
			}))
		elseif QuestTushita_1 == true then
			CheckCDK:SetDesc(L_1_[2]({
				" Quest Numbers : tus",
				"hita quest 1"
			}))
		elseif QuestTushita_2 == true then
			CheckCDK:SetDesc(L_1_[2]({
				" Quest Numbers : tus",
				"hita quest 2"
			}))
		elseif QuestTushita_3 == true then
			CheckCDK:SetDesc(L_1_[2]({
				" Quest Numbers: tush",
				"ita quest 2"
			}))
		elseif GetWP("Cursed Dual Katana") then
			CheckCDK:SetDesc(L_1_[2]({
				" Quest Numbers: CDK ";
				"done!!"
			}))
		end
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Get CDK [ Last ";
		"Quest ]"
	}),
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_786_arg0)
		local L_787_ = {}
		L_787_[1] = L_786_arg0
		_G["CDK"] = L_787_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["CDK"] then
				local L_788_ = {}
				L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress", "Good")
				L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress", "Evil")
				L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "StartTrial", "Boss")
				L_788_[1] = GetConnectionEnemies("Cursed Skeleton Boss")
				if L_788_[1] then
					repeat
						wait()
						if L_1_[45]["Character"]:FindFirstChild("Yama") or L_1_[45]["Backpack"]:FindFirstChild("Yama") then
							EquipWeapon("Yama")
						elseif L_1_[45]["Character"]:FindFirstChild("Tushita") or L_1_[45]["Backpack"]:FindFirstChild("Tushita") then
							EquipWeapon("Tushita")
						end
						_tp(L_788_[1]["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 20, 0))
					until not _G["CDK"] or not L_788_[1]["Parent"] or L_788_[1]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](-12318.193359375, 601.95184326172, -6538.662109375))
					wait(.5)
					_tp(workspace["Map"]["Turtle"]["Cursed"]["BossDoor"]["CFrame"])
				end
			end
		end)
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Yama CDK",
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_789_arg0)
		local L_790_ = {}
		L_790_[2] = L_789_arg0
		_G["CDK_YM"] = L_790_[2]
	end
})
spawn(function()
	while wait() do
		pcall(function()
			if _G["CDK_YM"] then
				if tostring(L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "OpenDoor")) ~= "opened" then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "OpenDoor")
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "OpenDoor", true)
				else
					if (L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Finished"] == nil then
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "StartTrial", "Evil")
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "StartTrial", "Evil")
					elseif (L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Finished"] == false then
						if tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Evil"]) == -3 then
							QuestYama_1 = true
							QuestYama_2 = false
							QuestYama_3 = false
							repeat
								task["wait"]()
								if not workspace["Enemies"]:FindFirstChild("Forest Pirate") then
									_tp(CFrame["new"](-13223.521484375, 428.19381713867, -7766.0678710938))
								else
									local L_791_ = {}
									L_791_[2] = GetConnectionEnemies("Forest Pirate")
									if L_791_[2] then
										_tp((workspace["Enemies"]:FindFirstChild("Forest Pirate"))["HumanoidRootPart"]["CFrame"])
									end
								end
							until tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Evil"]) == 1 or not _G["CDK_YM"]
						elseif tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Evil"]) == -4 then
							QuestYama_1 = false
							QuestYama_2 = true
							QuestYama_3 = false
							for L_792_forvar0, L_793_forvar1 in pairs((game:GetService("Players"))["LocalPlayer"]["QuestHaze"]:GetChildren()) do
								local L_794_ = {}
								L_794_[2], L_794_[1] = L_792_forvar0, L_793_forvar1
								for L_795_forvar0, L_796_forvar1 in pairs(L_1_[22]) do
									local L_797_ = {}
									L_797_[1], L_797_[2] = L_795_forvar0, L_796_forvar1
									if string["find"](L_797_[1], L_794_[1]["Name"]) and L_794_[1]["Value"] > 0 then
										if (L_797_[2]["Position"] - Root["Position"])["Magnitude"] <= 1000 and workspace["Enemies"]:FindFirstChild(L_797_[1]) then
											for L_798_forvar0, L_799_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
												local L_800_ = {}
												L_800_[1], L_800_[2] = L_798_forvar0, L_799_forvar1
												if L_800_[2]:FindFirstChild("HumanoidRootPart") and (L_800_[2]:FindFirstChild("Humanoid") and ((L_800_[2]:FindFirstChild("Humanoid"))["Health"] > 0 and L_800_[2]:FindFirstChild("HazeESP"))) then
													repeat
														wait()
														L_1_[4]["Kill"](L_800_[2], _G["CDK_YM"])
													until not _G["CDK_YM"] or tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Evil"]) == 2 or not L_800_[2]:FindFirstChild("HazeESP") or L_800_[2]["Humanoid"]["Health"] <= 0
												end
											end
										else
											_tp(L_797_[2])
										end
									end
								end
							end
						elseif tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Evil"]) == -5 then
							QuestYama_1 = false
							QuestYama_2 = false
							QuestYama_3 = true
							if workspace["Map"]:FindFirstChild("HellDimension") then
								if (Root["Position"] - workspace["Map"]["HellDimension"]["Spawn"]["Position"])["Magnitude"] <= 1000 then
									for L_801_forvar0, L_802_forvar1 in pairs(workspace["Map"]["HellDimension"]["Exit"]:GetChildren()) do
										local L_803_ = {}
										L_803_[1], L_803_[2] = L_801_forvar0, L_802_forvar1
										if tonumber(L_803_[1]) == 2 then
											repeat
												task["wait"]()
												Root["CFrame"] = workspace["Map"]["HellDimension"]["Exit"]["CFrame"]
											until not _G["CDK_YM"] or tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Evil"]) == 3
										end
									end
									EquipWeapon(_G["SelectWeapon"])
									if tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Evil"]) ~= 3 then
										repeat
											task["wait"]()
											repeat
												task["wait"]()
												_tp(workspace["Map"]["HellDimension"]["Torch1"]["Particles"]["CFrame"])
												for L_804_forvar0, L_805_forvar1 in pairs(workspace["Map"]["HellDimension"]:GetDescendants()) do
													local L_806_ = {}
													L_806_[3], L_806_[1] = L_804_forvar0, L_805_forvar1
													if L_806_[1]:IsA("ProximityPrompt") then
														fireproximityprompt(L_806_[1])
													end
												end
											until (workspace["Map"]["HellDimension"]["Torch1"]["Particles"]["Position"] - Root["Position"])["Magnitude"] < 5
											wait(2)
											_G["T1Yama"] = true
										until not _G["CDK_YM"] or _G["T1Yama"] or tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Evil"]) == 3
										repeat
											task["wait"]()
											repeat
												task["wait"]()
												_tp(workspace["Map"]["HellDimension"]["Torch2"]["Particles"]["CFrame"])
												for L_807_forvar0, L_808_forvar1 in pairs(workspace["Map"]["HellDimension"]:GetDescendants()) do
													local L_809_ = {}
													L_809_[1], L_809_[2] = L_807_forvar0, L_808_forvar1
													if L_809_[2]:IsA("ProximityPrompt") then
														fireproximityprompt(L_809_[2])
													end
												end
											until (workspace["Map"]["HellDimension"]["Torch2"]["Particles"]["Position"] - Root["Position"])["Magnitude"] < 5
											wait(2)
											_G["T2Yama"] = true
										until _G["T2Yama"] or _G["CDK_YM"] == false or tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Evil"]) == 3
										repeat
											wait()
											repeat
												task["wait"]()
												_tp(workspace["Map"]["HellDimension"]["Torch3"]["Particles"]["CFrame"])
												for L_810_forvar0, L_811_forvar1 in pairs(workspace["Map"]["HellDimension"]:GetDescendants()) do
													local L_812_ = {}
													L_812_[1], L_812_[2] = L_810_forvar0, L_811_forvar1
													if L_812_[2]:IsA("ProximityPrompt") then
														fireproximityprompt(L_812_[2])
													end
												end
											until (workspace["Map"]["HellDimension"]["Torch3"]["Particles"]["Position"] - Root["Position"])["Magnitude"] < 5
											wait(2)
											_G["T3Yama"] = true
										until _G["T3Yama"] or _G["CDK_YM"] == false or tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Evil"]) == 3
									end
									for L_813_forvar0, L_814_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
										local L_815_ = {}
										L_815_[1], L_815_[3] = L_813_forvar0, L_814_forvar1
										if ((L_815_[3]:FindFirstChild("HumanoidRootPart"))["Position"] - workspace["Map"]["HellDimension"]["Spawn"]["Position"])["Magnitude"] <= 300 then
											if L_815_[3]:FindFirstChild("HumanoidRootPart") and (L_815_[3]:FindFirstChild("Humanoid") and (L_815_[3]:FindFirstChild("Humanoid"))["Health"] > 0) then
												repeat
													task["wait"]()
													L_1_[4]["Kill"](L_815_[3], _G["CDK_YM"])
												until not _G["CDK_YM"] or L_815_[3]["Humanoid"]["Health"] <= 0 or not L_815_[3]["Parent"] or tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Evil"]) == 3
											end
										end
									end
								end
							end
						end
					end
				end
			end
		end)
	end
end)
spawn(function()
	while wait() do
		pcall(function()
			if _G["CDK_YM"] then
				if tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Evil"]) == -5 then
					if not workspace["Map"]:FindFirstChild("HellDimension") or (Root["Position"] - workspace["Map"]["HellDimension"]["Spawn"]["Position"])["Magnitude"] > 1000 then
						local L_816_ = {}
						L_816_[2] = GetConnectionEnemies("Soul Reaper")
						if L_816_[2] then
							repeat
								task["wait"]()
								_tp(L_816_[2]["HumanoidRootPart"]["CFrame"])
							until L_816_[2]["Humanoid"]["Health"] <= 0 or not _G["CDK_YM"] or not L_816_[2]["Parent"] or tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Evil"]) == 3 or workspace["Map"]:FindFirstChild("HellDimension") and (Root["Position"] - workspace["Map"]["HellDimension"]["Spawn"]["Position"])["Magnitude"] <= 1000
						elseif L_1_[45]["Backpack"]:FindFirstChild("Hallow Essence") or L_1_[45]["Character"]:FindFirstChild("Hallow Essence") then
							repeat
								_tp(CFrame["new"](-8932.322265625, 146.83154296875, 6062.55078125))
								task["wait"]()
							until ((CFrame["new"](-8932.322265625, 146.83154296875, 6062.55078125))["Position"] - Root["Position"])["Magnitude"] <= 8
							EquipWeapon("Hallow Essence")
						elseif L_1_[18]:FindFirstChild("Soul Reaper") and (L_1_[18]:FindFirstChild("Soul Reaper"))["Humanoid"]["Health"] > 0 then
							_tp((L_1_[18]:FindFirstChild("Soul Reaper"))["HumanoidRootPart"]["CFrame"])
						else
							if GetBoneCount() < 50 and (not workspace["Enemies"]:FindFirstChild("Soul Reaper") and (not L_1_[18]:FindFirstChild("Soul Reaper") and not workspace["Map"]:FindFirstChild("HellDimension"))) then
								if workspace["Enemies"]:FindFirstChild("Reborn Skeleton") or workspace["Enemies"]:FindFirstChild("Living Zombie") or workspace["Enemies"]:FindFirstChild("Domenic Soul") or workspace["Enemies"]:FindFirstChild("Possessed Mummy") then
									for L_817_forvar0, L_818_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
										local L_819_ = {}
										L_819_[3], L_819_[1] = L_817_forvar0, L_818_forvar1
										if L_819_[1]["Name"] == "Reborn Skeleton" or L_819_[1]["Name"] == "Living Zombie" or L_819_[1]["Name"] == "Demonic Soul" or L_819_[1]["Name"] == "Possessed Mummy" then
											if L_819_[1]:FindFirstChild("HumanoidRootPart") and (L_819_[1]:FindFirstChild("Humanoid") and (L_819_[1]:FindFirstChild("Humanoid"))["Health"] > 0) then
												repeat
													task["wait"]()
													L_1_[4]["Kill"](L_819_[1], _G["CDK_YM"])
												until not _G["CDK_YM"] or L_819_[1]["Humanoid"]["Health"] <= 0 or not L_819_[1]["Parent"]
											end
										end
									end
								else
									_tp(CFrame["new"](-9515.2255859375, 164.00622558594, 5785.3833007812))
								end
							else
								L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Bones", "Buy", 1, 1)
							end
						end
					end
				end
			end
		end)
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Tushita CDK";
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_820_arg0)
		local L_821_ = {}
		L_821_[1] = L_820_arg0
		_G["CDK_TS"] = L_821_[1]
	end
})
spawn(function()
	while wait() do
		pcall(function()
			if _G["CDK_TS"] then
				if tostring(L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "OpenDoor")) ~= "opened" then
					wait(.7)
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "OpenDoor")
					wait(.3)
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "OpenDoor", true)
				else
					if (L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Finished"] == nil then
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "StartTrial", "Good")
					elseif (L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Finished"] == false then
						if tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Good"]) == -3 then
							QuestTushita_1 = true
							QuestTushita_2 = false
							QuestTushita_3 = false
							repeat
								wait()
								_tp(CFrame["new"](-4602.5107421875, 16.446542739868, -2880.998046875))
							until ((CFrame["new"](-4602.5107421875, 16.446542739868, -2880.998046875))["Position"] - (game:GetService("Players"))["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 3 or not _G["CDK_TS"] or tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Good"]) == 1
							if ((CFrame["new"](-4602.5107421875, 16.446542739868, -2880.998046875))["Position"] - (game:GetService("Players"))["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 10 then
								wait(.7)
								L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "BoatQuest", workspace["NPCs"]:FindFirstChild("Luxury Boat Dealer"), "Check")
								wait(.5)
								L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "BoatQuest", workspace["NPCs"]:FindFirstChild("Luxury Boat Dealer"))
							end
							wait(1)
							repeat
								wait()
								_tp(CFrame["new"](4001.1853027344, 10.089399337769, -2654.86328125))
							until ((CFrame["new"](4001.1853027344, 10.089399337769, -2654.86328125))["Position"] - (game:GetService("Players"))["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 3 or not _G["CDK_TS"] or tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Good"]) == 1
							if ((CFrame["new"](4001.1853027344, 10.089399337769, -2654.86328125))["Position"] - (game:GetService("Players"))["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 10 then
								wait(.7)
								L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "BoatQuest", workspace["NPCs"]:FindFirstChild("Luxury Boat Dealer"), "Check")
								wait(.5)
								L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "BoatQuest", workspace["NPCs"]:FindFirstChild("Luxury Boat Dealer"))
							end
							wait(1)
							repeat
								wait()
								_tp(CFrame["new"](-9530.763671875, 7.2452087402344, -8375.5087890625))
							until ((CFrame["new"](-9530.763671875, 7.2452087402344, -8375.5087890625))["Position"] - (game:GetService("Players"))["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 3 or not _G["CDK_TS"] or tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Good"]) == 1
							if ((CFrame["new"](-9530.763671875, 7.2452087402344, -8375.5087890625))["Position"] - (game:GetService("Players"))["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 10 then
								wait(.7)
								L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "BoatQuest", workspace["NPCs"]:FindFirstChild("Luxury Boat Dealer"), "Check")
								wait(.5)
								L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "BoatQuest", workspace["NPCs"]:FindFirstChild("Luxury Boat Dealer"))
							end
							wait(1)
						elseif tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Good"]) == -4 then
							QuestTushita_1 = false
							QuestTushita_2 = true
							QuestTushita_3 = false
							repeat
								wait()
								_G["AutoRaidCastle"] = true
							until not _G["CDK_TS"] or tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Good"]) == 2
							_G["AutoRaidCastle"] = false
						elseif tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Good"]) == -5 then
							QuestTushita_1 = false
							QuestTushita_2 = false
							QuestTushita_3 = true
							if workspace["Enemies"]:FindFirstChild("Cake Queen") then
								for L_822_forvar0, L_823_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
									local L_824_ = {}
									L_824_[1], L_824_[3] = L_822_forvar0, L_823_forvar1
									if L_824_[3]["Name"] == "Cake Queen" then
										if L_824_[3]:FindFirstChild("Humanoid") and (L_824_[3]:FindFirstChild("HumanoidRootPart") and L_824_[3]["Humanoid"]["Health"] > 0) then
											repeat
												wait()
												L_1_[4]["Kill"](L_824_[3], _G["CDK_TS"])
											until not _G["CDK_TS"] or not L_824_[3]["Parent"] or L_824_[3]["Humanoid"]["Health"] <= 0 or tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Good"]) == 3
										end
									end
								end
							elseif L_1_[18]:FindFirstChild("Cake Queen") and (L_1_[18]:FindFirstChild("Cake Queen"))["Humanoid"]["Health"] > 0 then
								_tp((L_1_[18]:FindFirstChild("Cake Queen"))["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 30, 0))
							else
								if (game["Players"]["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"] - workspace["Map"]["HeavenlyDimension"]["Spawn"]["Position"])["Magnitude"] <= 1000 then
									for L_825_forvar0, L_826_forvar1 in pairs(workspace["Map"]["HeavenlyDimension"]["Exit"]:GetChildren()) do
										local L_827_ = {}
										L_827_[3], L_827_[2] = L_825_forvar0, L_826_forvar1
										Ex = L_827_[3]
									end
									if Ex == 2 then
										repeat
											wait()
											game["Players"]["LocalPlayer"]["Character"]["HumanoidRootPart"]["CFrame"] = workspace["Map"]["HeavenlyDimension"]["Exit"]["CFrame"]
										until not _G["CDK_TS"] or tonumber((L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CDKQuest", "Progress"))["Good"]) == 3
									end
									repeat
										wait()
										repeat
											wait()
											_tp(CFrame["new"](-22529.6171875, 5275.7739257812, 3873.5712890625))
											for L_828_forvar0, L_829_forvar1 in pairs(workspace["Map"]["HeavenlyDimension"]:GetDescendants()) do
												local L_830_ = {}
												L_830_[1], L_830_[2] = L_828_forvar0, L_829_forvar1
												if L_830_[2]:IsA("ProximityPrompt") then
													fireproximityprompt(L_830_[2])
												end
											end
										until ((CFrame["new"](-22529.6171875, 5275.7739257812, 3873.5712890625))["Position"] - game["Players"]["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] < 5
										wait(2)
										_G["DoneT1"] = true
									until not _G["CDK_TS"] or _G["DoneT1"]
									repeat
										wait()
										repeat
											wait()
											_tp(CFrame["new"](-22637.291015625, 5281.365234375, 3749.2885742188))
											for L_831_forvar0, L_832_forvar1 in pairs(workspace["Map"]["HeavenlyDimension"]:GetDescendants()) do
												local L_833_ = {}
												L_833_[2], L_833_[1] = L_831_forvar0, L_832_forvar1
												if L_833_[1]:IsA("ProximityPrompt") then
													fireproximityprompt(L_833_[1])
												end
											end
										until ((CFrame["new"](-22637.291015625, 5281.365234375, 3749.2885742188))["Position"] - game["Players"]["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] < 5
										wait(2)
										_G["DoneT2"] = true
									until _G["DoneT2"] or _G["CDK_TS"] == false
									repeat
										wait()
										repeat
											task["wait"]()
											_tp(CFrame["new"](-22791.14453125, 5277.1655273438, 3764.5700683594))
											for L_834_forvar0, L_835_forvar1 in pairs(workspace["Map"]["HeavenlyDimension"]:GetDescendants()) do
												local L_836_ = {}
												L_836_[2], L_836_[3] = L_834_forvar0, L_835_forvar1
												if L_836_[3]:IsA("ProximityPrompt") then
													fireproximityprompt(L_836_[3])
												end
											end
										until ((CFrame["new"](-22791.14453125, 5277.1655273438, 3764.5700683594))["Position"] - game["Players"]["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] < 5
										wait(2)
										_G["DoneT3"] = true
									until _G["DoneT3"] or _G["CDK_TS"] == false
									for L_837_forvar0, L_838_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
										local L_839_ = {}
										L_839_[2], L_839_[1] = L_837_forvar0, L_838_forvar1
										if ((L_839_[1]:FindFirstChild("HumanoidRootPart"))["Position"] - (CFrame["new"](-22695.7012, 5270.93652, 3814.42847, .11794927, 3.32185834e-08, .99301964, -8.73070718e-08, 1, -2.30819008e-08, -0.99301964, -8.3975138e-08, .11794927))["Position"])["Magnitude"] <= 300 then
											if L_839_[1]:FindFirstChild("HumanoidRootPart") and (L_839_[1]:FindFirstChild("Humanoid") and (L_839_[1]:FindFirstChild("Humanoid"))["Health"] > 0) then
												repeat
													wait()
													L_1_[4]["Kill"](L_839_[1], _G["CDK_TS"])
												until not _G["CDK_TS"] or L_839_[1]["Humanoid"]["Health"] <= 0 or not L_839_[1]["Parent"]
											end
										end
									end
								end
							end
						end
					end
				end
			end
		end)
	end
end)
L_1_[93]["Quests"]:AddSection({
	L_1_[2]({
		"True Triple Katana S";
		"word"
	})
})
L_1_[93]["Quests"]:AddButton({
	["Name"] = "Buy Legendary Sword";
	["Description"] = "",
	["Callback"] = function()
		L_1_[18]["Remotes"]["CommF_"]:InvokeServer("LegendarySwordDealer", "1")
		L_1_[18]["Remotes"]["CommF_"]:InvokeServer("LegendarySwordDealer", "2")
		L_1_[18]["Remotes"]["CommF_"]:InvokeServer("LegendarySwordDealer", "3")
	end
})
L_1_[93]["Quests"]:AddButton({
	["Name"] = L_1_[2]({
		"Buy True Triple Kata";
		"na Sword"
	}),
	["Description"] = "";
	["Callback"] = function()
		L_1_[18]["Remotes"]["CommF_"]:InvokeServer("MysteriousMan", "2")
	end
})
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = L_1_[2]({
		"Tween to Legendary S";
		"word Dealer"
	});
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_840_arg0)
		local L_841_ = {}
		L_841_[1] = L_840_arg0
		_G["Tp_LgS"] = L_841_[1]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["Tp_LgS"] then
			pcall(function()
				for L_842_forvar0, L_843_forvar1 in pairs(L_1_[18]["NPCs"]:GetChildren()) do
					local L_844_ = {}
					L_844_[2], L_844_[1] = L_842_forvar0, L_843_forvar1
					if L_844_[1]["Name"] == L_1_[2]({
						"Legendary Sword Deal",
						"er "
					}) then
						_tp(L_844_[1]["HumanoidRootPart"]["CFrame"])
					end
				end
			end)
		end
	end
end)
L_1_[93]["Quests"]:AddSection({
	"Pole / God Enal's"
})
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Pole V1";
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_845_arg0)
		local L_846_ = {}
		L_846_[1] = L_845_arg0
		_G["AutoPole"] = L_846_[1]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["AutoPole"] then
			pcall(function()
				local L_847_ = {}
				L_847_[2] = GetConnectionEnemies("Thunder God")
				if L_847_[2] then
					repeat
						task["wait"]()
						L_1_[4]["Kill"](L_847_[2], _G["AutoPole"])
					until not _G["AutoPole"] or not L_847_[2]["Parent"] or L_847_[2]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](-7994.984375, 5761.025390625, -2088.6479492188))
				end
			end)
		end
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Pole V2 [Beta]";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_848_arg0)
		local L_849_ = {}
		L_849_[1] = L_848_arg0
		_G["AutoPoleV2"] = L_849_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["AutoPoleV2"] then
				if not GetBP("Pole (1st Form)") then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("LoadItem", "Pole (1st Form)")
				end
				if not GetBP("Pole (2nd Form)") then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("LoadItem", "Pole (2nd Form)")
				end
				if GetBP("Pole (1st Form)") and L_1_["GetToolMastery"]("Pole (1st Form)") < 180 then
					L_1_["TrainWithWeapon"]("Pole (1st Form)", "Level", "AutoPoleV2")
				elseif GetBP("Pole (1st Form)") and L_1_["GetToolMastery"]("Pole (1st Form)") >= 180 then
					L_1_["StopTraining"]("Level", true)
				end
				if not GetBP("Rumble-Rumble") then
					return
				end
				if (GetBP("Rumble-Rumble"))["AwakenedMoves"]:FindFirstChild("Z") and ((GetBP("Rumble-Rumble"))["AwakenedMoves"]:FindFirstChild("X") and ((GetBP("Rumble-Rumble"))["AwakenedMoves"]:FindFirstChild("C") and ((GetBP("Rumble-Rumble"))["AwakenedMoves"]:FindFirstChild("V") and (GetBP("Rumble-Rumble"))["AwakenedMoves"]:FindFirstChild("F")))) then
					_G["SelectChip"] = nil
					_G["Raiding"] = false
					_G["Auto_Awakener"] = false
					if L_1_[45]["Data"]["Fragments"]["Value"] >= 5000 then
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Thunder God", "Talk")
						wait(Sec)
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Thunder God", "Sure")
					end
				elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Awakener", "Check") == nil or L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Awakener", "Check") == 0 then
					local L_850_ = {}
					_G["SelectChip"] = "Rumble"
					L_850_[1] = L_1_[18]["Remotes"]["CommF_"]:InvokeServer("RaidsNpc", "Select", _G["SelectChip"])
					if L_850_[1] then
						L_850_[1]:Stop()
					end
					_G["Raiding"] = true
					_G["Auto_Awakener"] = true
				end
			end
		end)
	end
end)
L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Saw Sword";
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_851_arg0)
		local L_852_ = {}
		L_852_[1] = L_851_arg0
		_G["AutoSaw"] = L_852_[1]
	end
})
spawn(function()
	while wait(.2) do
		pcall(function()
			if _G["AutoSaw"] then
				local L_853_ = {}
				L_853_[2] = GetConnectionEnemies("The Saw")
				if L_853_[2] then
					repeat
						task["wait"]()
						L_1_[4]["Kill"](L_853_[2], _G["AutoSaw"])
					until _G["AutoSaw"] == false or L_853_[2]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](-784.89715576172, 72.427383422852, 1603.5822753906))
				end
			end
		end)
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Saber Sword";
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_854_arg0)
		local L_855_ = {}
		L_855_[1] = L_854_arg0
		_G["AutoSaber"] = L_855_[1]
	end
})
spawn(function()
	while wait(.2) do
		pcall(function()
			if _G["AutoSaber"] and (L_1_[45]["Data"]["Level"]["Value"] >= 200 and (not L_1_[45]["Backpack"]:FindFirstChild("Saber") and not L_1_[45]["Character"]:FindFirstChild("Saber"))) then
				if workspace["Map"]["Jungle"]["Final"]["Part"]["Transparency"] == 0 then
					if workspace["Map"]["Jungle"]["QuestPlates"]["Door"]["Transparency"] == 0 then
						if ((CFrame["new"](-1612.55884, 36.9774132, 148.719543, .37091279, 3.0717151e-09, -0.928667724, 3.97099491e-08, 1, 1.91679348e-08, .928667724, -4.39869794e-08, .37091279))["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 100 then
							_tp(L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"])
							wait(.5)
							L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = workspace["Map"]["Jungle"]["QuestPlates"]["Plate1"]["Button"]["CFrame"]
							wait(.5)
							L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = workspace["Map"]["Jungle"]["QuestPlates"]["Plate2"]["Button"]["CFrame"]
							wait(.5)
							L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = workspace["Map"]["Jungle"]["QuestPlates"]["Plate3"]["Button"]["CFrame"]
							wait(.5)
							L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = workspace["Map"]["Jungle"]["QuestPlates"]["Plate4"]["Button"]["CFrame"]
							wait(.5)
							L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = workspace["Map"]["Jungle"]["QuestPlates"]["Plate5"]["Button"]["CFrame"]
							wait(.5)
						else
							_tp(CFrame["new"](-1612.55884, 36.9774132, 148.719543, .37091279, 3.0717151e-09, -0.928667724, 3.97099491e-08, 1, 1.91679348e-08, .928667724, -4.39869794e-08, .37091279))
						end
					else
						if workspace["Map"]["Desert"]["Burn"]["Part"]["Transparency"] == 0 then
							if L_1_[45]["Backpack"]:FindFirstChild("Torch") or L_1_[45]["Character"]:FindFirstChild("Torch") then
								EquipWeapon("Torch")
								firetouchinterest(L_1_[45]["Character"]["Torch"]["Handle"], workspace["Map"]["Desert"]["Burn"]["Fire"], 0)
								firetouchinterest(L_1_[45]["Character"]["Torch"]["Handle"], workspace["Map"]["Desert"]["Burn"]["Fire"], 1)
								_tp(CFrame["new"](1114.61475, 5.04679728, 4350.22803, -0.648466587, -1.28799094e-09, .761243105, -5.70652914e-10, 1, 1.20584542e-09, -0.761243105, 3.47544882e-10, -0.648466587))
							else
								_tp(CFrame["new"](-1610.00757, 11.5049858, 164.001587, .984807551, -0.167722285, -0.0449818149, .17364943, .951244235, .254912198, 3.42372805e-05, -0.258850515, .965917408))
							end
						else
							if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("ProQuestProgress", "SickMan") ~= 0 then
								L_1_[18]["Remotes"]["CommF_"]:InvokeServer("ProQuestProgress", "GetCup")
								wait(.5)
								EquipWeapon("Cup")
								wait(.5)
								L_1_[18]["Remotes"]["CommF_"]:InvokeServer("ProQuestProgress", "FillCup", L_1_[45]["Character"]["Cup"])
								wait(Sec)
								L_1_[18]["Remotes"]["CommF_"]:InvokeServer("ProQuestProgress", "SickMan")
							else
								if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("ProQuestProgress", "RichSon") == nil then
									L_1_[18]["Remotes"]["CommF_"]:InvokeServer("ProQuestProgress", "RichSon")
								elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("ProQuestProgress", "RichSon") == 0 then
									if workspace["Enemies"]:FindFirstChild("Mob Leader") or L_1_[18]:FindFirstChild("Mob Leader") then
										_tp(CFrame["new"](-2967.59521, -4.91089821, 5328.70703, .342208564, -0.0227849055, .939347804, .0251603816, .999569714, .0150796166, -0.939287126, .0184739735, .342634559))
										for L_856_forvar0, L_857_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
											local L_858_ = {}
											L_858_[2], L_858_[3] = L_856_forvar0, L_857_forvar1
											if L_858_[3]["Name"] == "Mob Leader" and L_1_[4]["Alive"](L_858_[3]) then
												repeat
													task["wait"]()
													L_1_[4]["Kill"](L_858_[3], _G["AutoSaber"])
												until L_858_[3]["Humanoid"]["Health"] <= 0 or _G["AutoSaber"] == false
											end
										end
									end
								elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("ProQuestProgress", "RichSon") == 1 then
									L_1_[18]["Remotes"]["CommF_"]:InvokeServer("ProQuestProgress", "RichSon")
									EquipWeapon("Relic")
									_tp(CFrame["new"](-1404.91504, 29.9773273, 3.80598116, .876514494, 5.66906877e-09, .481375456, 2.53851997e-08, 1, -5.79995607e-08, -0.481375456, 6.30572643e-08, .876514494))
								end
							end
						end
					end
				else
					if workspace["Enemies"]:FindFirstChild("Saber Expert") or L_1_[18]:FindFirstChild("Saber Expert") then
						for L_859_forvar0, L_860_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
							local L_861_ = {}
							L_861_[2], L_861_[1] = L_859_forvar0, L_860_forvar1
							if L_861_[1]["Name"] == "Saber Expert" and L_1_[4]["Alive"](L_861_[1]) then
								repeat
									task["wait"]()
									L_1_[4]["Kill"](L_861_[1], _G["AutoSaber"])
								until L_861_[1]["Humanoid"]["Health"] <= 0 or _G["AutoSaber"] == false
								if L_861_[1]["Humanoid"]["Health"] <= 0 then
									L_1_[18]["Remotes"]["CommF_"]:InvokeServer("ProQuestProgress", "PlaceRelic")
								end
							end
						end
					else
						_tp(CFrame["new"](-1401.85046, 29.9773273, 8.81916237, .85820812, 8.76083845e-08, .513301849, -8.55007443e-08, 1, -2.77243419e-08, -0.513301849, -2.00944328e-08, .85820812))
					end
				end
			end
		end)
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Cybrog";
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_862_arg0)
		local L_863_ = {}
		L_863_[1] = L_862_arg0
		_G["AutoColShad"] = L_863_[1]
	end
})
spawn(function()
	while wait(.2) do
		if _G["AutoColShad"] then
			pcall(function()
				local L_864_ = {}
				L_864_[2] = GetConnectionEnemies("Cyborg")
				if L_864_[2] then
					repeat
						task["wait"]()
						L_1_[4]["Kill"](L_864_[2], _G["AutoColShad"])
					until _G["AutoColShad"] == false or not L_864_[2]["Parent"] or L_864_[2]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](6094.0249023438, 73.770050048828, 3825.7348632813))
				end
			end)
		end
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Usoap's Hat",
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_865_arg0)
		local L_866_ = {}
		L_866_[2] = L_865_arg0
		_G["AutoGetUsoap"] = L_866_[2]
	end
})
spawn(function()
	while task["wait"](Sec) do
		pcall(function()
			if _G["AutoGetUsoap"] then
				for L_867_forvar0, L_868_forvar1 in pairs(workspace["Characters"]:GetChildren()) do
					local L_869_ = {}
					L_869_[3], L_869_[2] = L_867_forvar0, L_868_forvar1
					if L_869_[2]["Name"] ~= L_1_[45]["Name"] then
						if L_869_[2]["Humanoid"]["Health"] > 0 and (L_869_[2]:FindFirstChild("HumanoidRootPart") and (L_869_[2]["Parent"] and (Root["Position"] - L_869_[2]["HumanoidRootPart"]["Position"])["Magnitude"] <= 230)) then
							repeat
								task["wait"]()
								EquipWeapon(_G["SelectWeapon"])
								_tp(L_869_[2]["HumanoidRootPart"]["CFrame"] * CFrame["new"](1, 1, 2))
							until _G["AutoGetUsoap"] == false or L_869_[2]["Humanoid"]["Health"] <= 0 or not L_869_[2]["Parent"] or not L_869_[2]:FindFirstChild("HumanoidRootPart") or not L_869_[2]:FindFirstChild("Humanoid")
						end
					end
				end
			end
		end)
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Bisento V2";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_870_arg0)
		local L_871_ = {}
		L_871_[1] = L_870_arg0
		_G["Greybeard"] = L_871_[1]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["Greybeard"] then
			pcall(function()
				if not GetWP("Bisento") then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Bisento")
				elseif GetWP("Bisento") then
					local L_872_ = {}
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("LoadItem", "Bisento")
					L_872_[1] = GetConnectionEnemies("Greybeard")
					if L_872_[1] then
						repeat
							wait()
							L_1_[4]["Kill"](L_872_[1], _G["Greybeard"])
						until _G["Greybeard"] == false or not L_872_[1]["Parent"] or L_872_[1]["Humanoid"]["Health"] <= 0
					else
						_tp(CFrame["new"](-5023.3833007812, 28.652032852173, 4332.3818359375))
					end
				end
			end)
		end
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Warden Sword",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_873_arg0)
		local L_874_ = {}
		L_874_[1] = L_873_arg0
		_G["WardenBoss"] = L_874_[1]
	end
})
spawn(function()
	while wait(.1) do
		if _G["WardenBoss"] then
			pcall(function()
				local L_875_ = {}
				L_875_[2] = GetConnectionEnemies("Chief Warden")
				if L_875_[2] then
					repeat
						wait()
						L_1_[4]["Kill"](L_875_[2], _G["WardenBoss"])
					until _G["WardenBoss"] == false or not L_875_[2]["Parent"] or L_875_[2]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](5206.92578, .997753382, 814.976746, .342041343, -0.00062915677, .939684749, .00191645394, .999998152, -2.80422337e-05, -0.939682961, .00181045406, .342041939))
				end
			end)
		end
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Marine Coat",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_876_arg0)
		local L_877_ = {}
		L_877_[1] = L_876_arg0
		_G["MarinesCoat"] = L_877_[1]
	end
})
spawn(function()
	while wait(.1) do
		if _G["MarinesCoat"] then
			pcall(function()
				local L_878_ = {}
				L_878_[2] = GetConnectionEnemies("Vice Admiral")
				if L_878_[2] then
					repeat
						wait()
						L_1_[4]["Kill"](L_878_[2], _G["MarinesCoat"])
					until _G["MarinesCoat"] == false or not L_878_[2]["Parent"] or L_878_[2]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](-5006.5454101563, 88.032081604004, 4353.162109375))
				end
			end)
		end
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Swan Coat";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_879_arg0)
		local L_880_ = {}
		L_880_[1] = L_879_arg0
		_G["SwanCoat"] = L_880_[1]
	end
})
spawn(function()
	while wait(.1) do
		if _G["SwanCoat"] then
			pcall(function()
				local L_881_ = {}
				L_881_[2] = GetConnectionEnemies("Swan")
				if L_881_[2] then
					repeat
						wait()
						L_1_[4]["Kill"](L_881_[2], _G["SwanCoat"])
					until _G["SwanCoat"] == false or not L_881_[2]["Parent"] or L_881_[2]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](5325.09619, 7.03906584, 719.570679, -0.309060812, 0, .951042235, 0, 1, 0, -0.951042235, 0, -0.309060812))
				end
			end)
		end
	end
end)
L_1_[93]["Quests"]:AddSection({
	"Rengoku Sword"
})
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Rengoku Sword";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_882_arg0)
		local L_883_ = {}
		L_883_[2] = L_882_arg0
		_G["IceBossRen"] = L_883_[2]
	end
})
spawn(function()
	pcall(function()
		while wait(.1) do
			if _G["IceBossRen"] then
				local L_884_ = {}
				L_884_[1] = GetConnectionEnemies("Awakened Ice Admiral")
				if L_884_[1] then
					repeat
						task["wait"]()
						L_1_[4]["Kill"](L_884_[1], _G["IceBossRen"])
					until _G["IceBossRen"] == false or not L_884_[1]["Parent"] or L_884_[1]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](5668.9780273438, 28.519989013672, -6483.3520507813))
				end
			end
		end
	end)
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Key Rengoku",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_885_arg0)
		local L_886_ = {}
		L_886_[1] = L_885_arg0
		_G["KeysRen"] = L_886_[1]
	end
})
spawn(function()
	while wait(.1) do
		pcall(function()
			if _G["KeysRen"] then
				if L_1_[45]["Backpack"]:FindFirstChild(L_1_[138][3]) or L_1_[45]["Character"]:FindFirstChild(L_1_[138][3]) then
					EquipWeapon(L_1_[138][3])
					wait(.1)
					_tp(CFrame["new"](6571.1201171875, 299.23028564453, -6967.841796875))
				else
					local L_887_ = {}
					L_887_[1] = GetConnectionEnemies(L_1_[138])
					if L_887_[1] then
						repeat
							task["wait"]()
							L_1_[4]["Kill"](L_887_[1], _G["KeysRen"])
						until L_1_[45]["Backpack"]:FindFirstChild(L_1_[138][3]) or _G["KeysRen"] == false or not L_887_[1]["Parent"] or L_887_[1]["Humanoid"]["Health"] <= 0
					else
						_tp(CFrame["new"](5439.716796875, 84.420944213867, -6715.1635742188))
					end
				end
			end
		end)
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Dragon Trident";
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_888_arg0)
		local L_889_ = {}
		L_889_[2] = L_888_arg0
		_G["AutoTridentW2"] = L_889_[2]
	end
})
spawn(function()
	while wait(.1) do
		pcall(function()
			if _G["AutoTridentW2"] then
				local L_890_ = {}
				L_890_[2] = GetConnectionEnemies("Tide Keeper")
				if L_890_[2] then
					repeat
						task["wait"]()
						L_1_[4]["Kill"](L_890_[2], _G["AutoTridentW2"])
					until _G["AutoTridentW2"] == false or not L_890_[2]["Parent"] or L_890_[2]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](-3795.6423339844, 105.88877105713, -11421.307617188))
				end
			end
		end)
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Long Sword";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_891_arg0)
		local L_892_ = {}
		L_892_[1] = L_891_arg0
		_G["LongsWord"] = L_892_[1]
	end
})
spawn(function()
	while wait(.1) do
		pcall(function()
			if _G["LongsWord"] then
				local L_893_ = {}
				L_893_[2] = GetConnectionEnemies("Diamond")
				if L_893_[2] then
					repeat
						task["wait"]()
						L_1_[4]["Kill"](L_893_[2], _G["LongsWord"])
					until _G["LongsWord"] == false or not L_893_[2]["Parent"] or L_893_[2]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](-1576.7166748047, 198.59265136719, 13.724286079407))
				end
			end
		end)
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Black Spikey";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_894_arg0)
		local L_895_ = {}
		L_895_[1] = L_894_arg0
		_G["BlackSpikey"] = L_895_[1]
	end
})
spawn(function()
	while wait(.1) do
		if _G["BlackSpikey"] then
			pcall(function()
				local L_896_ = {}
				L_896_[1] = GetConnectionEnemies("Jeremy")
				if L_896_[1] then
					repeat
						wait()
						L_1_[4]["Kill"](L_896_[1], _G["BlackSpikey"])
					until _G["BlackSpikey"] == false or not L_896_[1]["Parent"] or L_896_[1]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](2006.9261474609, 448.95666503906, 853.98284912109))
				end
			end)
		end
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Dark Blade V3",
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_897_arg0)
		local L_898_ = {}
		L_898_[2] = L_897_arg0
		_G["DarkBladev3"] = L_898_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["DarkBladev3"] and World2 then
				if not GetBP("Dark Blade") then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("LoadItem", "Dark Blade")
				end
				if GetBP("Fist of Darkness") > 1 then
					if not workspace["Enemies"]:FindFirstChild("Darkbeard") then
						_tp(CFrame["new"](3677.08203125, 62.751937866211, -3144.8332519531))
					elseif GetConnectionEnemies("Darkbeard") and GetBP("Fist of Darkness") >= 1 then
						L_1_["GoNear"](CFrame["new"](-5719.3637695312, 48.505905151367, -782.97595214844), "DarkBladev3", 20, 10)
						fireclickdetector(workspace["Map"]["GraveIsland"]["Mountain"]["Rocks"]["Button"]["ClickDetector"])
					end
				else
					_G["AutoFarmChest"] = true
				end
			end
		end)
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Midnight Blade";
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_899_arg0)
		local L_900_ = {}
		L_900_[1] = L_899_arg0
		_G["AutoEcBoss"] = L_900_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["AutoEcBoss"] then
				if GetM("Ectoplasm") >= 99 then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Ectoplasm", "Buy", 3)
				elseif GetM("Ectoplasm") <= 99 then
					local L_901_ = {}
					L_901_[1] = GetConnectionEnemies("Cursed Captain")
					if L_901_[1] then
						repeat
							wait()
							L_1_[4]["Kill"](L_901_[1], _G["AutoEcBoss"])
						until not _G["AutoEcBoss"] or not L_901_[1]["Parent"] or L_901_[1]["Humanoid"]["Health"] <= 0
					else
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](923.21252441406, 126.9760055542, 32852.83203125))
						wait(.5)
						_tp(CFrame["new"](916.928589, 181.092773, 33422))
					end
				end
			end
		end)
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Darkbeard",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_902_arg0)
		local L_903_ = {}
		L_903_[1] = L_902_arg0
		_G["Auto_Def_DarkCoat"] = L_903_[1]
	end
})
spawn(function()
	while wait(.1) do
		if _G["Auto_Def_DarkCoat"] then
			pcall(function()
				if GetBP("Fist of Darkness") and not workspace["Enemies"]:FindFirstChild("Darkbeard") then
					_tp(CFrame["new"](3677.08203125, 62.751937866211, -3144.8332519531))
				elseif GetConnectionEnemies("Darkbeard") then
					local L_904_ = {}
					L_904_[1] = GetConnectionEnemies("Darkbeard")
					if L_904_[1] then
						repeat
							wait()
							L_1_[4]["Kill"](L_904_[1], _G["Auto_Def_DarkCoat"])
						until _G["Auto_Def_DarkCoat"] == false or not L_904_[1]["Parent"] or L_904_[1]["Humanoid"]["Health"] <= 0
					end
				elseif not GetBP("Fist of Darkness") and not GetConnectionEnemies("Darkbeard") then
					repeat
						wait(.1)
						_G["AutoFarmChest"] = true
					until not _G["Auto_Def_DarkCoat"] or GetBP("Fist of Darkness") or GetConnectionEnemies("Darkbeard")
					_G["AutoFarmChest"] = false
				end
			end)
		end
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Unlocked DonSwa",
		"n"
	});
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_905_arg0)
		local L_906_ = {}
		L_906_[1] = L_905_arg0
		_G["Auto_DonAcces"] = L_906_[1]
	end
})
spawn(function()
	while wait(.1) do
		if _G["Auto_DonAcces"] then
			pcall(function()
				if (L_1_[18]["Remotes"]["CommF_"]:InvokeServer("GetUnlockables"))["FlamingoAccess"] == nil and L_1_[45]["Data"]["Level"]["Value"] >= 1500 then
					FruitPrice = {}
					FruitStore = {}
					for L_907_forvar0, L_908_forvar1 in next, (L_1_[18]:WaitForChild("Remotes"))["CommF_"]:InvokeServer("GetFruits") do
						local L_909_ = {}
						L_909_[1], L_909_[3] = L_907_forvar0, L_908_forvar1
						if L_909_[3]["Price"] >= 1000000 then
							table["insert"](FruitPrice, L_909_[3]["Name"])
						end
					end
					for L_910_forvar0, L_911_forvar1 in pairs(L_1_[18]["Remotes"]["CommF_"]:InvokeServer("getInventoryFruits")) do
						local L_912_ = {}
						L_912_[2], L_912_[1] = L_910_forvar0, L_911_forvar1
						for L_913_forvar0, L_914_forvar1 in pairs(L_912_[1]) do
							local L_915_ = {}
							L_915_[2], L_915_[1] = L_913_forvar0, L_914_forvar1
							if L_915_[2] == "Name" then
								table["insert"](FruitStore, L_915_[1])
							end
						end
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Cousin", "Buy")
						for L_916_forvar0, L_917_forvar1 in pairs(FruitPrice) do
							local L_918_ = {}
							L_918_[2], L_918_[3] = L_916_forvar0, L_917_forvar1
							for L_919_forvar0, L_920_forvar1 in pairs(FruitStore) do
								local L_921_ = {}
								L_921_[3], L_921_[2] = L_919_forvar0, L_920_forvar1
								if L_918_[3] == L_921_[2] and (L_1_[18]["Remotes"]["CommF_"]:InvokeServer("GetUnlockables"))["FlamingoAccess"] == nil then
									_G["StoreF"] = false
									if not L_1_[45]["Backpack"]:FindFirstChild(FruitStore) then
										L_1_[18]["Remotes"]["CommF_"]:InvokeServer("LoadFruit", tostring(L_918_[3]))
									else
										L_1_["TalkTrevorThrottled"]()
									end
								end
							end
						end
						if (L_1_[18]["Remotes"]["CommF_"]:InvokeServer("GetUnlockables"))["FlamingoAccess"] ~= nil then
							_G["StoreF"] = true
							_G["Auto_DonAcces"] = false
						end
					end
				end
			end)
		end
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Swan Glasses",
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_922_arg0)
		local L_923_ = {}
		L_923_[1] = L_922_arg0
		_G["Auto_SwanGG"] = L_923_[1]
	end
})
spawn(function()
	while wait(.2) do
		if _G["Auto_SwanGG"] then
			pcall(function()
				local L_924_ = {}
				L_924_[2] = GetConnectionEnemies("Don Swan")
				if L_924_[2] then
					repeat
						wait()
						L_1_[4]["Kill"](L_924_[2], _G["Auto_SwanGG"])
					until _G["Auto_SwanGG"] == false or not L_924_[2]["Parent"] or L_924_[2]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](2286.2004394531, 15.177839279175, 863.8388671875))
				end
			end)
		end
	end
end)
L_1_[93]["Quests"]:AddSection({
	L_1_[2]({
		"Cavender + Twin Hook";
		"s + Bigmom"
	})
})
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Bigmom",
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_925_arg0)
		local L_926_ = {}
		L_926_[1] = L_925_arg0
		_G["AutoBigmom"] = L_926_[1]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["AutoBigmom"] then
			pcall(function()
				local L_927_ = {}
				L_927_[2] = GetConnectionEnemies("Cake Queen")
				if L_927_[2] then
					repeat
						task["wait"]()
						L_1_[4]["Kill"](L_927_[2], _G["AutoBigmom"])
					until not _G["AutoBigmom"] or not L_927_[2]["Parent"] or L_927_[2]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](-709.31329345703, 381.6005859375, -11011.396484375))
				end
			end)
		end
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Canvendish Swor";
		"d"
	});
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_928_arg0)
		local L_929_ = {}
		L_929_[1] = L_928_arg0
		_G["Auto_Cavender"] = L_929_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Auto_Cavender"] then
				local L_930_ = {}
				L_930_[1] = GetConnectionEnemies("Beautiful Pirate")
				if L_930_[1] then
					repeat
						wait()
						L_1_[4]["Kill"](L_930_[1], _G["Auto_Cavender"])
					until not _G["Auto_Cavender"] or L_930_[1]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](5283.609375, 22.56223487854, -110.78285217285))
				end
			end
		end)
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Twin Hooks",
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_931_arg0)
		local L_932_ = {}
		L_932_[2] = L_931_arg0
		_G["TwinHook"] = L_932_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["TwinHook"] then
				local L_933_ = {}
				L_933_[1] = GetConnectionEnemies("Captain Elephant")
				if L_933_[1] then
					repeat
						wait()
						L_1_[4]["Kill"](L_933_[1], _G["TwinHook"])
					until not _G["TwinHook"] or L_933_[1]["Humanoid"]["Health"] <= 0
				else
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](-12471.169921875, 374.94024658203, -7551.677734375))
					wait(.2)
					_tp(CFrame["new"](-13376.7578125, 433.28689575195, -8071.392578125))
				end
			end
		end)
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Serpent Bow",
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_934_arg0)
		local L_935_ = {}
		L_935_[1] = L_934_arg0
		_G["AutoSerpentBow"] = L_935_[1]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["AutoSerpentBow"] then
			local L_936_ = {}
			L_936_[1] = GetConnectionEnemies("Hydra Leader")
			if L_936_[1] then
				repeat
					wait()
					L_1_[4]["Kill"](L_936_[1], _G["AutoSerpentBow"])
				until not _G["AutoSerpentBow"] or not L_936_[1]["Parent"] or L_936_[1]["Humanoid"]["Health"] <= 0
			else
				_tp(CFrame["new"](5821.8979492188, 1019.0950927734, -73.719230651855))
			end
		end
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Lei Accessory";
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_937_arg0)
		local L_938_ = {}
		L_938_[2] = L_937_arg0
		_G["AutoKilo"] = L_938_[2]
	end
})
spawn(function()
	while wait(.2) do
		if _G["AutoKilo"] then
			pcall(function()
				local L_939_ = {}
				L_939_[1] = GetConnectionEnemies("Kilo Admiral")
				if L_939_[1] then
					repeat
						task["wait"]()
						L_1_[4]["Kill"](L_939_[1], _G["AutoKilo"])
					until not _G["AutoKilo"] or not L_939_[1]["Parent"] or L_939_[1]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](2764.2233886719, 432.46154785156, -7144.4580078125))
				end
			end)
		end
	end
end)
L_1_[93]["Quests"]:AddSection({
	"Buso/Aura Colours"
})
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Teleport Barist";
		"a Cousin"
	});
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_940_arg0)
		local L_941_ = {}
		L_941_[2] = L_940_arg0
		_G["Tp_MasterA"] = L_941_[2]
	end
})
spawn(function()
	while wait() do
		if _G["Tp_MasterA"] then
			pcall(function()
				for L_942_forvar0, L_943_forvar1 in pairs(L_1_[18]["NPCs"]:GetChildren()) do
					local L_944_ = {}
					L_944_[2], L_944_[1] = L_942_forvar0, L_943_forvar1
					if L_944_[1]["Name"] == "Barista Cousin" then
						_tp(L_944_[1]["HumanoidRootPart"]["CFrame"])
					end
				end
			end)
		end
	end
end)
L_1_[93]["Quests"]:AddButton({
	["Name"] = "Buy Buso Colors",
	["Description"] = "",
	["Callback"] = function()
		L_1_[18]["Remotes"]["CommF_"]:InvokeServer("ColorsDealer", "2")
	end
})
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Rainbow Colors",
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_945_arg0)
		local L_946_ = {}
		L_946_[2] = L_945_arg0
		_G["Auto_Rainbow_Haki"] = L_946_[2]
	end
})
spawn(function()
	pcall(function()
		while wait(Sec) do
			if _G["Auto_Rainbow_Haki"] then
				if L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == false then
					if _G["GetQFast"] then
						if L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == false then
							L_1_[18]["Remotes"]["CommF_"]:InvokeServer("HornedMan", "Bet")
						end
					else
						Rainbow1 = CFrame["new"](-11892.0703125, 930.57672119141, -8760.1591796875)
						if L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] ~= Rainbow1 then
							_tp(Rainbow1)
						elseif L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] == Rainbow1 then
							wait(1)
							L_1_[18]["Remotes"]["CommF_"]:InvokeServer("HornedMan", "Bet")
						end
					end
				elseif L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == true and string["find"](L_1_[45]["PlayerGui"]["Main"]["Quest"]["Container"]["QuestTitle"]["Title"]["Text"], "Stone") then
					local L_947_ = {}
					L_947_[1] = GetConnectionEnemies("Stone")
					if L_947_[1] then
						repeat
							wait()
							L_1_[4]["Kill"](L_947_[1], _G["Auto_Rainbow_Haki"])
						until _G["Auto_Rainbow_Haki"] == false or L_947_[1]["Humanoid"]["Health"] <= 0 or not L_947_[1]["Parent"] or L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == false
					else
						_tp(CFrame["new"](-1086.11621, 38.8425903, 6768.71436, .0231462717, -0.592676699, .805107772, 2.03251839e-05, .805323839, .592835128, -0.999732077, -0.0137055516, .0186523199))
					end
				elseif L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == true and string["find"](L_1_[45]["PlayerGui"]["Main"]["Quest"]["Container"]["QuestTitle"]["Title"]["Text"], "Hydra Leader") then
					local L_948_ = {}
					L_948_[2] = GetConnectionEnemies("Hydra Leader")
					if L_948_[2] then
						repeat
							task["wait"]()
							L_1_[4]["Kill"](L_948_[2], _G["Auto_Rainbow_Haki"])
						until _G["Auto_Rainbow_Haki"] == false or L_948_[2]["Humanoid"]["Health"] <= 0 or not L_948_[2]["Parent"] or L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == false
					else
						local L_949_ = {}
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](5643.4526367188, 1013.0858154297, -340.51025390625))
						L_949_[2] = Vector3["new"](5643.4526367188, 1013.0858154297, -340.51025390625)
						L_949_[1] = CFrame["new"](5821.8979492188, 1019.0950927734, -73.719230651855)
						if L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"]["Position"] == L_949_[2] then
							_tp(L_949_[1])
						end
					end
				elseif L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == true and string["find"](L_1_[45]["PlayerGui"]["Main"]["Quest"]["Container"]["QuestTitle"]["Title"]["Text"], "Kilo Admiral") then
					local L_950_ = {}
					L_950_[2] = GetConnectionEnemies("Kilo Admiral")
					if L_950_[2] then
						repeat
							task["wait"]()
							L_1_[4]["Kill"](L_950_[2], _G["Auto_Rainbow_Haki"])
						until _G["Auto_Rainbow_Haki"] == false or L_950_[2]["Humanoid"]["Health"] <= 0 or not L_950_[2]["Parent"] or L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == false
					else
						_tp(CFrame["new"](2877.61743, 423.558685, -7207.31006, -0.989591599, 0, -0.143904909, 0, 1.00000012, 0, .143904924, 0, -0.989591479))
					end
				elseif L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == true and string["find"](L_1_[45]["PlayerGui"]["Main"]["Quest"]["Container"]["QuestTitle"]["Title"]["Text"], "Captain Elephant") then
					local L_951_ = {}
					L_951_[2] = GetConnectionEnemies("Captain Elephant")
					if L_951_[2] then
						repeat
							task["wait"]()
							L_1_[4]["Kill"](L_951_[2], _G["Auto_Rainbow_Haki"])
						until _G["Auto_Rainbow_Haki"] == false or L_951_[2]["Humanoid"]["Health"] <= 0 or not L_951_[2]["Parent"] or L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == false
					else
						local L_952_ = {}
						L_952_[3] = Vector3["new"](-12471.169921875, 374.94024658203, -7551.677734375)
						L_952_[1] = CFrame["new"](-13376.7578125, 433.28689575195, -8071.392578125)
						if L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"]["Position"] ~= L_952_[3] then
							L_1_[18]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](-12471.169921875, 374.94024658203, -7551.677734375))
						elseif L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"]["Position"] == L_952_[3] then
							_tp(L_952_[1])
						end
					end
				elseif L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == true and string["find"](L_1_[45]["PlayerGui"]["Main"]["Quest"]["Container"]["QuestTitle"]["Title"]["Text"], "Beautiful Pirate") then
					local L_953_ = {}
					L_953_[2] = GetConnectionEnemies("Captain Elephant")
					if L_953_[2] then
						repeat
							task["wait"]()
							L_1_[4]["Kill"](L_953_[2], _G["Auto_Rainbow_Haki"])
						until _G["Auto_Rainbow_Haki"] == false or L_953_[2]["Humanoid"]["Health"] <= 0 or not L_953_[2]["Parent"] or L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == false
					else
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](5314.5463867188, 22.562219619751, -127.06755065918))
					end
				end
			end
		end
	end)
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = L_1_[2]({
		"Accept Rainbow Quest",
		" Faster"
	}),
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_954_arg0)
		local L_955_ = {}
		L_955_[1] = L_954_arg0
		_G["GetQFast"] = L_955_[1]
	end
})
L_1_[93]["Quests"]:AddSection({
	L_1_[2]({
		"Instinct / Observati";
		"on"
	})
})
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Farm Observatio",
		"n"
	}),
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_956_arg0)
		local L_957_ = {}
		L_957_[1] = L_956_arg0
		_G["obsFarm"] = L_957_[1]
	end
})
spawn(function()
	while wait(.2) do
		pcall(function()
			if _G["obsFarm"] then
				L_1_[18]["Remotes"]["CommE"]:FireServer("Ken", true)
				if L_1_[45]:GetAttribute("KenDodgesLeft") == 0 then
					KenTest = false
				elseif L_1_[45]:GetAttribute("KenDodgesLeft") > 0 then
					L_1_[18]["Remotes"]["CommE"]:FireServer("Ken", true)
					KenTest = true
				end
			end
		end)
	end
end)
spawn(function()
	while wait(.2) do
		pcall(function()
			if _G["obsFarm"] then
				if World1 then
					if workspace["Enemies"]:FindFirstChild("Galley Captain") then
						if KenTest then
							repeat
								wait()
								L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = (workspace["Enemies"]:FindFirstChild("Galley Captain"))["HumanoidRootPart"]["CFrame"] * CFrame["new"](3, 0, 0)
							until _G["obsFarm"] == false or KenTest == false
						else
							repeat
								wait()
								L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = (workspace["Enemies"]:FindFirstChild("Galley Captain"))["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 50, 0)
							until _G["obsFarm"] == false or KenTest
						end
					else
						_tp(CFrame["new"](5533.29785, 88.1079102, 4852.3916))
					end
				elseif World2 then
					if workspace["Enemies"]:FindFirstChild("Lava Pirate") then
						if KenTest then
							repeat
								wait()
								L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = (workspace["Enemies"]:FindFirstChild("Lava Pirate"))["HumanoidRootPart"]["CFrame"] * CFrame["new"](3, 0, 0)
							until _G["obsFarm"] == false or KenTest == false
						else
							repeat
								wait()
								L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = (workspace["Enemies"]:FindFirstChild("Lava Pirate"))["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 50, 0)
							until _G["obsFarm"] == false or KenTest
						end
					else
						_tp(CFrame["new"](-5478.39209, 15.9775667, -5246.9126))
					end
				elseif World3 then
					if workspace["Enemies"]:FindFirstChild("Venomous Assailant") then
						if KenTest then
							repeat
								wait()
								_tp((workspace["Enemies"]:FindFirstChild("Venomous Assailant"))["HumanoidRootPart"]["CFrame"] * CFrame["new"](3, 0, 0))
							until _G["obsFarm"] == false or KenTest == false
						else
							repeat
								wait()
								_tp((workspace["Enemies"]:FindFirstChild("Venomous Assailant"))["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 50, 0))
							until _G["obsFarm"] == false or KenTest
						end
					else
						_tp(CFrame["new"](4530.3540039063, 656.75695800781, -131.60952758789))
					end
				end
			end
		end)
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Observation V2";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_958_arg0)
		local L_959_ = {}
		L_959_[2] = L_958_arg0
		_G["AutoKenVTWO"] = L_959_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["AutoKenVTWO"] then
			pcall(function()
				local L_960_ = {}
				L_960_[1] = CFrame["new"](-12444.78515625, 332.40396118164, -7673.1806640625)
				L_960_[5] = "Kuy"
				L_960_[3] = CFrame["new"](-10920.125, 624.20275878906, -10266.995117188)
				L_960_[2] = CFrame["new"](-13277.568359375, 370.34185791016, -7821.1572265625)
				L_960_[4] = CFrame["new"](-13493.12890625, 318.89553833008, -8373.7919921875)
				if L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == true and string["find"](L_1_[45]["PlayerGui"]["Main"]["Quest"]["Container"]["QuestTitle"]["Title"]["Text"], L_1_[2]({
					"Defeat 50 Forest Pir";
					"ates"
				})) then
					local L_961_ = {}
					L_961_[1] = GetConnectionEnemies("Forest Pirate")
					if L_961_[1] then
						repeat
							wait()
							L_1_[4]["Kill"](L_961_[1], _G["AutoKenVTWO"])
						until not _G["AutoKenVTWO"] or L_961_[1]["Humanoid"]["Health"] <= 0 or L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == false
					else
						_tp(L_960_[2])
					end
				elseif L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == true then
					local L_962_ = {}
					L_962_[1] = GetConnectionEnemies("Captain Elephant")
					if L_962_[1] then
						repeat
							wait()
							L_1_[4]["Kill"](L_962_[1], _G["AutoKenVTWO"])
						until not _G["AutoKenVTWO"] or L_962_[1]["Humanoid"]["Health"] <= 0 or L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == false
					else
						_tp(L_960_[4])
					end
				elseif L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == false then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CitizenQuestProgress", "Citizen")
					wait(.1)
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("StartQuest", "CitizenQuest", 1)
				end
				if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CitizenQuestProgress", "Citizen") == 2 then
					_tp(CFrame["new"](-12513.51953125, 340.11373901367, -9873.048828125))
				end
				if not L_1_[45]["Backpack"]:FindFirstChild("Fruit Bowl") or not L_1_[45]["Character"]:FindFirstChild("Fruit Bowl") then
					if not GetBP("Fruit Bowl") then
						if not GetBP("Apple") then
							L_1_[18]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](-12471.169921875, 374.94024658203, -7551.677734375))
							for L_963_forvar0, L_964_forvar1 in pairs(workspace:GetDescendants()) do
								local L_965_ = {}
								L_965_[2], L_965_[3] = L_963_forvar0, L_964_forvar1
								if L_965_[3]["Name"] == "Apple" then
									L_965_[3]["Handle"]["CFrame"] = L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 1, 10)
									wait()
									firetouchinterest(L_1_[45]["Character"]["HumanoidRootPart"], L_965_[3]["Handle"], 0)
									wait()
								end
							end
						elseif not GetBP("Banana") then
							_tp(CFrame["new"](2286.0078125, 73.133918762207, -7159.8090820312))
							for L_966_forvar0, L_967_forvar1 in pairs(workspace:GetDescendants()) do
								local L_968_ = {}
								L_968_[2], L_968_[3] = L_966_forvar0, L_967_forvar1
								if L_968_[3]["Name"] == "Banana" then
									L_968_[3]["Handle"]["CFrame"] = L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 1, 10)
									wait()
									firetouchinterest(L_1_[45]["Character"]["HumanoidRootPart"], L_968_[3]["Handle"], 0)
									wait()
								end
							end
						elseif not GetBP("Pineapple") then
							_tp(CFrame["new"](-712.82727050781, 98.577049255371, 5711.9541015625))
							for L_969_forvar0, L_970_forvar1 in pairs(workspace:GetDescendants()) do
								local L_971_ = {}
								L_971_[1], L_971_[2] = L_969_forvar0, L_970_forvar1
								if L_971_[2]["Name"] == "Pineapple" then
									L_971_[2]["Handle"]["CFrame"] = L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 1, 10)
									wait()
									firetouchinterest(L_1_[45]["Character"]["HumanoidRootPart"], L_971_[2]["Handle"], 0)
									wait()
								end
							end
						end
					end
					if L_1_[45]["Backpack"]:FindFirstChild("Banana") and (L_1_[45]["Backpack"]:FindFirstChild("Apple") and L_1_[45]["Backpack"]:FindFirstChild("Pineapple")) or L_1_[45]:FindFirstChild("Banana") and (L_1_[45]:FindFirstChild("Apple") and L_1_[45]:FindFirstChild("Pineapple")) then
						repeat
							wait()
							_tp(L_960_[1])
						until _G["AutoKenVTWO"] == false or not Root or not Root["Parent"] or (Root["Position"] - L_960_[1]["Position"])["Magnitude"] <= 15
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CitizenQuestProgress", "Citizen")
					end
					if L_1_[45]["Backpack"]:FindFirstChild("Fruit Bowl") or L_1_[45]["Character"]:FindFirstChild("Fruit Bowl") then
						if L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] ~= L_960_[3] then
							_tp(L_960_[3])
						elseif L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] == L_960_[3] then
							L_1_[18]["Remotes"]["CommF_"]:InvokeServer("KenTalk2", "Start")
							wait(.1)
							L_1_[18]["Remotes"]["CommF_"]:InvokeServer("KenTalk2", "Buy")
						end
					end
				end
			end)
		end
	end
end)
Bartilo = L_1_[93]["Quests"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Done Bartilo Qu";
		"est"
	});
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_972_arg0)
		local L_973_ = {}
		L_973_[2] = L_972_arg0
		_G["Bartilo_Quest"] = L_973_[2]
	end
})
spawn(function()
	while wait(.1) do
		pcall(function()
			if _G["Bartilo_Quest"] and Lv >= 850 then
				local L_974_ = {}
				L_974_[2] = L_1_[45]["PlayerGui"]["Main"]["Quest"]
				if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BartiloQuestProgress", "Bartilo") == 0 then
					_G["Level"] = false
					if L_974_[2]["Visible"] == true then
						local L_975_ = {}
						L_975_[1] = GetConnectionEnemies("Swan Pirate")
						if L_975_[1] then
							local L_976_ = {}
							L_976_[2] = GetConnectionEnemies(L_1_[81])
							if L_976_[2] then
								repeat
									task["wait"]()
									if not string["find"](L_1_[45]["PlayerGui"]["Main"]["Quest"]["Container"]["QuestTitle"]["Title"]["Text"], "Swan Pirate") then
										L_1_[18]["Remotes"]["CommF_"]:InvokeServer("AbandonQuest")
									else
										L_1_[4]["Kill"](L_976_[2], _G["Bartilo_Quest"])
									end
								until _G["Bartilo_Quest"] == false or not L_976_[2]["Parent"] or L_976_[2]["Humanoid"]["Health"] <= 0 or L_974_[2]["Visible"] == false or not L_976_[2]:FindFirstChild("HumanoidRootPart")
							end
						else
							_tp(CFrame["nee"](970.369446, 142.653198, 1217.3667, .162079468, -4.85452638e-08, -0.986777723, 1.03357589e-08, 1, -4.74980872e-08, .986777723, -2.50063148e-09, .162079468))
						end
					else
						repeat
							wait()
							_tp(CFrame["new"](-461.533203, 72.3478546, 300.311096, .050853312, 0, -0.998706102, 0, 1, 0, .998706102, 0, .050853312))
						until ((CFrame["new"](-461.533203, 72.3478546, 300.311096, .050853312, 0, -0.998706102, 0, 1, 0, .998706102, 0, .050853312))["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 20 or _G["Bartilo_Quest"] == false
						if ((CFrame["new"](-461.533203, 72.3478546, 300.311096, .050853312, 0, -0.998706102, 0, 1, 0, .998706102, 0, .050853312))["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 1 then
							L_1_[18]["Remotes"]["CommF_"]:InvokeServer("StartQuest", "BartiloQuest", 1)
						end
					end
				elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BartiloQuestProgress", "Bartilo") == 1 then
					local L_977_ = {}
					_G["Level"] = false
					L_977_[2] = GetConnectionEnemies("Jeremy")
					if L_977_[2] then
						repeat
							task["wait"]()
							L_1_[4]["Kill"](L_977_[2], _G["Bartilo_Quest"])
						until _G["Bartilo_Quest"] == false or not L_977_[2]["Parent"] or L_977_[2]["Humanoid"]["Health"] <= 0 or L_974_[2]["Visible"] == false or not L_977_[2]:FindFirstChild("HumanoidRootPart")
					else
						_tp(CFrame["new"](2158.97412, 449.056244, 705.411682, -0.754199564, -4.17389057e-09, -0.656645238, -4.47752875e-08, 1, 4.50709301e-08, .656645238, 6.3393955e-08, -0.754199564))
					end
				elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BartiloQuestProgress", "Bartilo") == 2 then
					repeat
						wait()
						_tp(CFrame["new"](-1830.83972, 10.5578213, 1680.60229, .979988456, -2.02152783e-08, -0.199054286, 2.20792113e-08, 1, 7.1442483e-09, .199054286, -1.13962431e-08, .979988456))
					until ((CFrame["new"](-1830.83972, 10.5578213, 1680.60229, .979988456, -2.02152783e-08, -0.199054286, 2.20792113e-08, 1, 7.1442483e-09, .199054286, -1.13962431e-08, .979988456))["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 1 or _G["Bartilo_Quest"] == false
					wait(.5)
					L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = workspace["Map"]["Dressrosa"]["BartiloPlates"]["Plate1"]["CFrame"]
					wait(.5)
					L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = workspace["Map"]["Dressrosa"]["BartiloPlates"]["Plate2"]["CFrame"]
					wait(.5)
					L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = workspace["Map"]["Dressrosa"]["BartiloPlates"]["Plate3"]["CFrame"]
					wait(.5)
					L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = workspace["Map"]["Dressrosa"]["BartiloPlates"]["Plate4"]["CFrame"]
					wait(.5)
					L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = workspace["Map"]["Dressrosa"]["BartiloPlates"]["Plate5"]["CFrame"]
					wait(.5)
					L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = workspace["Map"]["Dressrosa"]["BartiloPlates"]["Plate6"]["CFrame"]
					wait(.5)
					L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = workspace["Map"]["Dressrosa"]["BartiloPlates"]["Plate7"]["CFrame"]
					wait(.5)
					L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = workspace["Map"]["Dressrosa"]["BartiloPlates"]["Plate8"]["CFrame"]
					wait(2.5)
				end
			end
		end)
	end
end)
CitizenQ = L_1_[93]["Quests"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Done Citizen Qu";
		"est"
	});
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_978_arg0)
		local L_979_ = {}
		L_979_[1] = L_978_arg0
		_G["CitizenQuest"] = L_979_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["CitizenQuest"] then
				if Lv >= 1800 and (L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CitizenQuestProgress"))["KilledBandits"] == false then
					if string["find"](L_1_[45]["PlayerGui"]["Main"]["Quest"]["Container"]["QuestTitle"]["Title"]["Text"], "Forest Pirate") and (string["find"](L_1_[45]["PlayerGui"]["Main"]["Quest"]["Container"]["QuestTitle"]["Title"]["Text"], "50") and L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == true) then
						local L_980_ = {}
						L_980_[1] = GetConnectionEnemies("Forest Pirate")
						if L_980_[1] then
							repeat
								task["wait"]()
								L_1_[4]["Kill"](L_980_[1], _G["CitizenQuest"])
							until _G["CitizenQuest"] == false or not L_980_[1]["Parent"] or L_980_[1]["Humanoid"]["Health"] <= 0 or L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == false
						else
							_tp(CFrame["new"](-13206.452148438, 425.89199829102, -7964.5537109375))
						end
					else
						_tp(CFrame["new"](-12443.8671875, 332.40396118164, -7675.4892578125))
						if (Vector3["new"](-12443.8671875, 332.40396118164, -7675.4892578125) - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 30 then
							wait(1.5)
							L_1_[18]["Remotes"]["CommF_"]:InvokeServer("StartQuest", "CitizenQuest", 1)
						end
					end
				elseif Lv >= 1800 and (L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CitizenQuestProgress"))["KilledBoss"] == false then
					local L_981_ = {}
					L_981_[2] = GetConnectionEnemies("Captain Elephant")
					if L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] and (string["find"](L_1_[45]["PlayerGui"]["Main"]["Quest"]["Container"]["QuestTitle"]["Title"]["Text"], "Captain Elephant") and L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == true) then
						if L_981_[2] then
							repeat
								task["wait"]()
								L_1_[4]["Kill"](L_981_[2], _G["CitizenQuest"])
							until _G["CitizenQuest"] == false or L_981_[2]["Humanoid"]["Health"] <= 0 or not L_981_[2]["Parent"] or L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == false
						else
							_tp(CFrame["new"](-13374.889648438, 421.27752685547, -8225.208984375))
						end
					else
						_tp(CFrame["new"](-12443.8671875, 332.40396118164, -7675.4892578125))
						if ((CFrame["new"](-12443.8671875, 332.40396118164, -7675.4892578125))["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 4 then
							wait(1.5)
							L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CitizenQuestProgress", "Citizen")
						end
					end
				elseif Lv >= 1800 and L_1_[18]["Remotes"]["CommF_"]:InvokeServer("CitizenQuestProgress", "Citizen") == 2 then
					_tp(CFrame["new"](-12512.138671875, 340.39279174805, -9872.8203125))
				end
			end
		end)
	end
end)
Q = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Training Dummy";
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_982_arg0)
		local L_983_ = {}
		L_983_[2] = L_982_arg0
		_G["DummyMan"] = L_983_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["DummyMan"] then
			pcall(function()
				if L_1_[45]["PlayerGui"]["Main"]["Quest"]["Visible"] == false then
					local L_984_ = {}
					L_984_[2] = {
						[1] = "ArenaTrainer"
					};
					((L_1_[18]:WaitForChild("Remotes")):WaitForChild("CommF_")):InvokeServer(unpack(L_984_[2]))
				else
					local L_985_ = {}
					L_985_[2] = GetConnectionEnemies("Training Dummy")
					if L_985_[2] then
						repeat
							wait()
							L_1_[4]["Kill"](L_985_[2], _G["DummyMan"])
						until not _G["DummyMan"] or not L_985_[2]["Parent"] or L_985_[2]["Humanoid"]["Health"] <= 0
					else
						_tp(CFrame["new"](3688.0051269531, 12.746943473816, 170.20953369141))
					end
				end
			end)
		end
	end
end)
L_1_[93]["Quests"]:AddSection({
	L_1_[2]({
		"Fighting Melee Style",
		"s"
	})
})
SuperHuman = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Superhuman";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_986_arg0)
		local L_987_ = {}
		L_987_[2] = L_986_arg0
		_G["Auto_SuperHuman"] = L_987_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Auto_SuperHuman"] then
				if GetBP("Superhuman") then
					L_1_["StopTraining"]("Level", true)
				else
					local beli = plr["Data"]["Beli"]["Value"]
					local frag = plr["Data"]["Fragments"]["Value"]
					local specs = {
						{ name = "Black Leg", beli = 150000, buy = function() return L_1_["SafeCommF"]("BuyBlackLeg") end },
						{ name = "Electro", beli = 500000, buy = function() return L_1_["SafeCommF"]("BuyElectro") end },
						{ name = "Fishman Karate", beli = 750000, buy = function() return L_1_["SafeCommF"]("BuyFishmanKarate") end },
						{ name = "Dragon Claw", frag = 1500, buy = function() return L_1_["SafeCommF"]("BlackbeardReward", "DragonClaw", "2") end },
					}
					local training = nil
					for _, sp in ipairs(specs) do
						local tool = GetBP(sp.name)
						if not tool then
							if (sp.beli and beli >= sp.beli) or (sp.frag and frag >= sp.frag) then sp.buy() end
							tool = GetBP(sp.name)
						end
						if tool and L_1_["GetToolMastery"](sp.name) < 300 then
							training = sp.name -- FIRST incomplete style wins; later styles NEVER overwrite _G.Level=false
							break
						end
					end
					if training then
						L_1_["TrainWithWeapon"](training, "Level", "Auto_SuperHuman")
					else
						L_1_["StopTraining"]("Level", true)
						L_1_["SafeCommF"]("BuySuperhuman")
					end
				end
			end
		end)
		if _G["AutoDeathStep"] then
			pcall(function()
				if L_1_[45]:FindFirstChild("WeaponAssetCache") then
					if not GetBP("Death Step") then
						if not GetBP("Black Leg") then
							L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BuyBlackLeg")
						end
						if GetBP("Black Leg") and (GetBP("Black Leg"))["Level"]["Value"] >= 400 then
							L_1_["SafeCommF"]("BuyDeathStep")
							L_1_["StopTraining"]("Level", true)
						elseif GetBP("Black Leg") and L_1_["GetToolMastery"]("Black Leg") < 400 then
							L_1_["TrainWithWeapon"]("Black Leg", "Level", "AutoDeathStep")
						end
						if GetBP("Black Leg") and L_1_["GetToolMastery"]("Black Leg") >= 400 then
							if workspace["Map"]["IceCastle"]["Hall"]["LibraryDoor"]["PhoeyuDoor"]["Transparency"] == 0 then
								if GetBP("Library Key") then
									L_1_["GoNear"](CFrame["new"](6371.2001953125, 296.63433837891, -6841.1811523438), "AutoDeathStep", 20, 10)
									if Root and L_1_["NearPos"](Root["Position"], CFrame["new"](6371.2001953125, 296.63433837891, -6841.1811523438)["Position"], 12) then
										L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BuyDeathStep")
									end
								elseif not GetBP("Library Key") then
									local L_991_ = {}
									L_991_[1] = GetConnectionEnemies("Awakened Ice Admiral")
									if L_991_[1] then
										repeat
											wait()
											L_1_[4]["Kill"](L_991_[1], _G["AutoDeathStep"])
										until not L_991_[1]["Parent"] or L_991_[1]["Humanoid"]["Health"] <= 0 or _G["AutoDeathStep"] == false or GetBP("Library Key") or GetBP("Death Step")
									else
										_tp(CFrame["new"](5668.9780273438, 28.519989013672, -6483.3520507813))
									end
								end
							end
						end
					end
				end
			end)
		end
	end
end)
SharkManV2 = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Sharkman Karate",
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_992_arg0)
		local L_993_ = {}
		L_993_[2] = L_992_arg0
		_G["Auto_SharkMan_Karate"] = L_993_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["Auto_SharkMan_Karate"] then
			pcall(function()
				if L_1_[45]:FindFirstChild("WeaponAssetCache") then
					if not GetBP("Sharkman Karate") then
						if not GetBP("Fishman Karate") then
							L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BuyFishmanKarate")
						end
						if GetBP("Fishman Karate") and (GetBP("Fishman Karate"))["Level"]["Value"] >= 400 then
							L_1_["SafeCommF"]("BuySharkmanKarate")
							L_1_["StopTraining"]("Level", true)
						elseif GetBP("Fishman Karate") and L_1_["GetToolMastery"]("Fishman Karate") < 400 then
							L_1_["TrainWithWeapon"]("Fishman Karate", "Level", "Auto_SharkMan_Karate")
						end
						if GetBP("Fishman Karate") and L_1_["GetToolMastery"]("Fishman Karate") >= 400 then
							if GetBP("Water Key") then
								if string["find"](tostring(L_1_["SafeCommF"]("BuySharkmanKarate", true)), "keys", 1, true) then
									if GetBP("Water Key") then
										L_1_["GoNear"](CFrame["new"](-2604.6958, 239.432526, -10315.1982, .0425701365, 0, -0.999093413, 0, 1, 0, .999093413, 0, .0425701365), "Auto_SharkMan_Karate", 20, 10)
										L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BuySharkmanKarate")
									end
								end
							elseif not GetBP("Water Key") then
								local L_994_ = {}
								L_994_[2] = GetConnectionEnemies("Tide Keeper")
								if L_994_[2] then
									repeat
										wait()
										L_1_[4]["Kill"](L_994_[2], _G["Auto_SharkMan_Karate"])
									until not L_994_[2]["Parent"] or L_994_[2]["Humanoid"]["Health"] <= 0 or _G["Auto_SharkMan_Karate"] == false or GetBP("Water Key") or GetBP("Sharkman Karate")
								else
									_tp(CFrame["new"](-3053.9814453125, 237.18954467773, -10145.0390625))
								end
							end
						end
					end
				end
			end)
		end
	end
end)
ElectricClaw = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto ElectricClaw", ["Description"] = "", ["Default"] = false,
	["Callback"] = function(v) _G["Auto_Electric_Claw"] = v if not v then L_1_["StopTraining"]("AutoFarm_Bone", true) end end
})
DragonTalon = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto DragonTalon"; ["Description"] = "", ["Default"] = false,
	["Callback"] = function(v) _G["AutoDragonTalon"] = v if not v then L_1_["StopTraining"]("AutoFarm_Bone", true) end end
})
task["spawn"](function()
	while task["wait"](Sec) do
		if _G["Auto_Electric_Claw"] then
			pcall(function()
				if GetWP("Electric Claw") then
					L_1_["StopTraining"]("AutoFarm_Bone", true)
					return
				end
				if not World3 then L_1_["TravelSea"]("TravelZou") return end
				if not GetBP("Electro") then L_1_["SafeCommF"]("BuyElectro") end
				if L_1_["GetToolMastery"]("Electro") >= 400 then
					L_1_["StopTraining"]("AutoFarm_Bone", true)
					local st = L_1_["SafeCommF"]("BuyElectricClaw", "Start")
					if st == nil then
						local loc = workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Previous Island")
						local cf = loc and loc["CFrame"] or CFrame["new"](-12548, 337, -7481)
						L_1_["GoNear"](cf * CFrame["new"](0, 15, 0), "Auto_Electric_Claw", 25, 15)
					end
					if (plr["Data"]["Fragments"]["Value"] or 0) >= 3000 and (plr["Data"]["Beli"]["Value"] or 0) >= 3000000 then
						L_1_["SafeCommF"]("BuyElectricClaw")
					end
				elseif GetBP("Electro") then
					L_1_["TrainWithWeapon"]("Electro", "AutoFarm_Bone", "Auto_Electric_Claw")
				end
			end)
		end
		if _G["AutoDragonTalon"] then
			pcall(function()
				if GetWP("Dragon Talon") then
					L_1_["StopTraining"]("AutoFarm_Bone", true)
					return
				end
				if not World3 then L_1_["TravelSea"]("TravelZou") return end
				if not GetBP("Dragon Claw") then L_1_["SafeCommF"]("BlackbeardReward", "DragonClaw", "2") end
				if L_1_["GetToolMastery"]("Dragon Claw") >= 400 then
					L_1_["StopTraining"]("AutoFarm_Bone", true)
					if not L_1_["OwnsItem"]("Fire Essence") and GetBoneCount() >= 50 and (os.clock() - (L_1_["_lastBoneRoll"] or 0) >= 3) then
						L_1_["_lastBoneRoll"] = os.clock()
						L_1_["SafeCommF"]("Bones", "Buy", 1, 1)
					end
					if L_1_["OwnsItem"]("Fire Essence") and (plr["Data"]["Fragments"]["Value"] or 0) >= 5000 and (plr["Data"]["Beli"]["Value"] or 0) >= 3000000 then
						L_1_["SafeCommF"]("BuyDragonTalon")
					end
				elseif GetBP("Dragon Claw") then
					L_1_["TrainWithWeapon"]("Dragon Claw", "AutoFarm_Bone", "AutoDragonTalon")
				end
			end)
		end
	end
end)
Godhuman = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto Godhuman", ["Description"] = "Farms missing materials in Sea 2/3 then buys Godhuman (requires 400+ on prerequisites)", ["Default"] = false,
	["Callback"] = function(v)
		_G["Auto_God_Human"] = v
		if not v then
			(getgenv())["AutoMaterial"] = false
			L_1_["StopTraining"]("Level", true)
		end
	end
})
task["spawn"](function()
	while task["wait"](0.5) do
		if _G["Auto_God_Human"] then
			pcall(function()
				if GetWP("Godhuman") then
					(getgenv())["AutoMaterial"] = false
					return
				end
				local need = nil
				if GetM("Dragon Scale") < 10 then need = { mat = "Dragon Scale", sea = 3 }
				elseif GetM("Fish Tail") < 20 then need = { mat = "Fish Tail", sea = 3 }
				elseif GetM("Mystic Droplet") < 10 then need = { mat = "Mystic Droplet", sea = 2 }
				elseif GetM("Magma Ore") < 20 then need = { mat = "Magma Ore", sea = 2 }
				end
				if need then
					if (need.sea == 3 and not World3) then L_1_["TravelSea"]("TravelZou") return end
					if (need.sea == 2 and not World2) then L_1_["TravelSea"]("TravelDressrosa") return end
					if (getgenv())["SelectMaterial"] ~= need.mat then (getgenv())["SelectMaterial"] = need.mat end
					(getgenv())["AutoMaterial"] = true
				else
					(getgenv())["AutoMaterial"] = false
					if not World3 then L_1_["TravelSea"]("TravelZou") return end
					if (plr["Data"]["Fragments"]["Value"] or 0) >= 5000 and (plr["Data"]["Beli"]["Value"] or 0) >= 5000000 then
						L_1_["SafeCommF"]("BuyGodhuman")
					end
				end
			end)
		end
	end
end)
SanguineArt = L_1_[93]["Quests"]:AddToggle({
	["Name"] = "Auto SanguineArt",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1001_arg0)
		local L_1002_ = {}
		L_1002_[1] = L_1001_arg0
		_G["Snaguine"] = L_1002_[1]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["Snaguine"] then
			pcall(function()
				if not GetBP("Sanguine Art") then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Sanguine Art")
				end
				if not GetBP("Sanguine Art") then
					if GetM("Leviathan Heart") >= 1 then
						print("Completed!!")
					else
						if World3 then
							_G["DangerSc"] = "Lv Infinite"
							_G["SailBoats"] = true
						else
							_G["SailBoats"] = false
						end
					end
					if GetM("Vampire Fang") <= 19 then
						if World2 then
							local L_1003_ = {}
							L_1003_[1] = GetConnectionEnemies("Vampire")
							if L_1003_[1] then
								repeat
									task["wait"]()
									L_1_[4]["Kill"](L_1003_[1], _G["Snaguine"])
								until not _G["Snaguine"] or L_1003_[1]["Humanoid"]["Health"] <= 0 or not L_1003_[1]["Parent"]
							else
								_tp(CFrame["new"](-6041.2924804688, 6.4027109146118, -1304.6333007812))
							end
						else
							L_1_["TravelSea"]("")
						end
					end
					if GetM("Vampire Fang") >= 20 and GetM("Demonic Wisp") <= 19 then
						if World3 then
							local L_1004_ = {}
							L_1004_[1] = GetConnectionEnemies("Demonic Soul")
							if L_1004_[1] then
								repeat
									task["wait"]()
									L_1_[4]["Kill"](L_1004_[1], _G["Snaguine"])
								until not _G["Snaguine"] or L_1004_[1]["Humanoid"]["Health"] <= 0 or not L_1004_[1]["Parent"]
							else
								_tp(CFrame["new"](-9495.6806640625, 453.58624267578, 5977.3486328125))
							end
						else
							L_1_["TravelSea"]("")
						end
					end
					if GetM("Vampire Fang") >= 20 and (GetM("Demonic Wisp") >= 20 and GetM("Dark Fragment") <= 1) then
						if World2 then
							local L_1005_ = {}
							L_1005_[2] = GetConnectionEnemies("Darkbeard")
							if L_1005_[2] then
								repeat
									task["wait"]()
								L_1_[4]["Kill"](L_1005_[2], _G["Snaguine"])
							until not _G["Snaguine"] or not L_1005_[2]["Parent"] or L_1005_[2]["Humanoid"]["Health"] <= 0
							else
								_tp(CFrame["new"](3798.4575195313, 13.826690673828, -3399.806640625))
							end
						else
							L_1_["TravelSea"]("")
						end
					end
				else
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BuySanguineArt")
				end
			end)
		end
	end
end)
L_1_[93]["Race"]:AddSection({
	L_1_[2]({
		"Mystic Island / Full";
		" Moon"
	})
})
FullMOOn = L_1_[93]["Race"]:AddParagraph({
	["Title"] = " FullMoon Status ";
	["Content"] = ""
})
Ismirage = L_1_[93]["Race"]:AddParagraph({
	["Title"] = L_1_[2]({
		" Mirage Island Statu",
		"s "
	});
	["Content"] = ""
})
spawn(function()
	while wait(.2) do
		if workspace["Map"]:FindFirstChild("MysticIsland") or workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Mirage Island") then
			Ismirage:SetDesc(L_1_[2]({
				" Mirage Island : Tru",
				"e"
			}))
		else
			Ismirage:SetDesc(L_1_[2]({
				" Mirage Island : Fal";
				"se"
			}))
		end
	end
end)
spawn(function()
	while wait(.2) do
		pcall(function()
			moon8 = L_1_[2]({
				"http://www.roblox.co";
				"m/asset/?id=97091504",
				"01"
			})
			moon7 = L_1_[2]({
				"http://www.roblox.co",
				"m/asset/?id=97091500";
				"86"
			})
			moon6 = L_1_[2]({
				"http://www.roblox.co";
				"m/asset/?id=97091496",
				"80"
			})
			moon5 = L_1_[2]({
				"http://www.roblox.co",
				"m/asset/?id=97091494",
				"31"
			})
			moon4 = L_1_[2]({
				"http://www.roblox.co",
				"m/asset/?id=97091490";
				"52"
			})
			moon3 = L_1_[2]({
				"http://www.roblox.co";
				"m/asset/?id=97091437";
				"33"
			})
			moon2 = L_1_[2]({
				"http://www.roblox.co",
				"m/asset/?id=97091395",
				"97"
			})
			moon1 = L_1_[2]({
				"http://www.roblox.co";
				"m/asset/?id=97091358",
				"95"
			})
			moon = Getmoon()
			if moon == moon1 then
				FullMOOn:SetDesc("Moon : 0 / 8")
			elseif moon == moon2 then
				FullMOOn:SetDesc("Moon : 1 / 8")
			elseif moon == moon3 then
				FullMOOn:SetDesc("Moon : 2 / 8")
			elseif moon == moon4 then
				FullMOOn:SetDesc(L_1_[2]({
					"Moon : 3 / 8 [ Next ",
					"Night ]"
				}))
			elseif moon == moon5 then
				FullMOOn:SetDesc(L_1_[2]({
					"Moon : 4 / 8 [ Full ",
					"Moon ]"
				}))
			elseif moon == moon6 then
				FullMOOn:SetDesc(L_1_[2]({
					"Moon : 5 / 8 [ Last ";
					"Night ]"
				}))
			elseif moon == moon7 then
				FullMOOn:SetDesc("Moon : 6 / 8")
			elseif moon == moon8 then
				FullMOOn:SetDesc("Moon : 7 / 8")
			end
		end)
	end
end)
L_1_[93]["Race"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Find Mirage Isl";
		"and"
	}),
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1006_arg0)
		local L_1007_ = {}
		L_1007_[1] = L_1006_arg0
		_G["FindMirage"] = L_1007_[1]
	end
})
spawn(function()
	while wait() do
		if _G["FindMirage"] then
			pcall(function()
				if not workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Mirage Island", true) then
					local L_1008_ = {}
					L_1008_[1] = CheckBoat()
					if not L_1008_[1] then
						local L_1009_ = {}
						L_1009_[1] = CFrame["new"](-16927.451, 9.086, 433.864)
						TeleportToTarget(L_1009_[1])
						if (L_1009_[1]["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 10 then
							L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BuyBoat", _G["SelectedBoat"])
						end
					else
						if L_1_[45]["Character"]["Humanoid"]["Sit"] == false then
							local L_1010_ = {}
							L_1010_[2] = L_1008_[1]["VehicleSeat"]["CFrame"] * CFrame["new"](0, 1, 0)
							_tp(L_1010_[2])
						else
							repeat
								local L_1011_ = {}
								wait()
								L_1011_[1] = CFrame["new"](-10000000, 31, 37016.25)
								if CheckEnemiesBoat() or CheckTerrorShark() or CheckPirateGrandBrigade() then
									_tp(CFrame["new"](-10000000, 150, 37016.25))
								else
									_tp(CFrame["new"](-10000000, 31, 37016.25))
								end
							until not _G["FindMirage"] or (L_1011_[1]["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 10 or workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Mirage Island") or L_1_[45]["Character"]["Humanoid"]["Sit"] == false
							L_1_[45]["Character"]["Humanoid"]["Sit"] = false
						end
					end
				else
					_tp(workspace["Map"]["MysticIsland"]["Center"]["CFrame"] * CFrame["new"](0, 300, 0))
				end
			end)
		end
	end
end)
UpdateIslandMirageESP = function()
	local locations = workspace:FindFirstChild("_WorldOrigin") and workspace["_WorldOrigin"]:FindFirstChild("Locations")
	local mirage = (locations and locations:FindFirstChild("Mirage Island")) or (workspace:FindFirstChild("Map") and workspace["Map"]:FindFirstChild("MysticIsland"))
	if not mirage then return end
	local existing = mirage:FindFirstChild("NexusMirageESP")
	if not MirageIslandESP then
		if existing then existing:Destroy() end
		return
	end
	if not existing then
		local bb = Instance.new("BillboardGui")
		bb.Name = "NexusMirageESP"
		bb.Adornee = mirage
		bb.AlwaysOnTop = true
		bb.Size = UDim2.new(0, 200, 0, 40)
		bb.ExtentsOffset = Vector3.new(0, 25, 0)
		local lbl = Instance.new("TextLabel", bb)
		lbl.Size = UDim2.new(1, 0, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 14
		lbl.TextColor3 = Color3.fromRGB(120, 200, 255)
		lbl.TextStrokeTransparency = 0.4
		lbl.Name = "Label"
		bb.Parent = mirage
		existing = bb
	end
	local char = plr["Character"]
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local targetPos = mirage:IsA("BasePart") and mirage.Position or (mirage:FindFirstChild("Center") and mirage["Center"].Position)
	local distText = ""
	if hrp and targetPos then
		distText = string.format("\n[%dm]", math.floor((hrp.Position - targetPos).Magnitude + 0.5))
	end
	local lbl = existing:FindFirstChild("Label")
	if lbl then lbl.Text = "Mirage Island" .. distText end
end
L_1_[93]["Race"]:AddToggle({
	["Name"] = "Esp Mirage Island",
	["Description"] = "";
	["Value"] = false,
	["Callback"] = function(L_1012_arg0)
		local L_1013_ = {}
		L_1013_[2] = L_1012_arg0
		MirageIslandESP = L_1013_[2]
		if MirageIslandESP then
			task["spawn"](function()
				while MirageIslandESP do
					UpdateIslandMirageESP()
					task["wait"](1)
				end
			end)
		else
			UpdateIslandMirageESP()
		end
	end
})
L_1_[93]["Race"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Tween To Mirage";
		" Island"
	}),
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1014_arg0)
		local L_1015_ = {}
		L_1015_[1] = L_1014_arg0
		_G["AutoMysticIsland"] = L_1015_[1]
	end
})
spawn(function()
	while task["wait"](.1) do
		pcall(function()
			if _G["AutoMysticIsland"] then
				for L_1016_forvar0, L_1017_forvar1 in pairs((game:GetService("Workspace"))["_WorldOrigin"]["Locations"]:GetChildren()) do
					local L_1018_ = {}
					L_1018_[2], L_1018_[1] = L_1016_forvar0, L_1017_forvar1
					if L_1018_[1]["Name"] == "Mirage Island" then
						topos(L_1018_[1]["CFrame"] * CFrame["new"](0, 333, 0))
					end
				end
			end
		end)
	end
end)
L_1_[93]["Race"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Tween To Highes",
		"t Point"
	});
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1019_arg0)
		local L_1020_ = {}
		L_1020_[2] = L_1019_arg0
		_G["HighestMirage"] = L_1020_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["HighestMirage"] then
			pcall(function()
				if workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Mirage Island", true) then
					_tp(workspace["Map"]["MysticIsland"]["Center"]["CFrame"] * CFrame["new"](0, 400, 0))
				end
			end)
		end
	end
end)
L_1_[93]["Race"]:AddToggle({
	["Name"] = "Auto Collect Gear";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1021_arg0)
		local L_1022_ = {}
		L_1022_[2] = L_1021_arg0
		_G["TPGEAR"] = L_1022_[2]
	end
})
spawn(function()
	pcall(function()
		while wait(.1) do
			if _G["TPGEAR"] then
				for L_1023_forvar0, L_1024_forvar1 in pairs((workspace["Map"]:FindFirstChild("MysticIsland")):GetChildren()) do
					local L_1025_ = {}
					L_1025_[2], L_1025_[1] = L_1023_forvar0, L_1024_forvar1
					if L_1025_[1]["Name"] == "Part" then
						if L_1025_[1]["ClassName"] == "MeshPart" then
							_tp(L_1025_[1]["CFrame"])
						end
					end
				end
			end
		end
	end)
end)
L_1_[93]["Race"]:AddToggle({
	["Name"] = L_1_[2]({
		"Change Transparency ";
		"can see"
	}),
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1026_arg0)
		local L_1027_ = {}
		L_1027_[1] = L_1026_arg0
		_G["can"] = L_1027_[1]
	end
})
spawn(function()
	pcall(function()
		while wait(Sec) do
			if _G["can"] then
				for L_1028_forvar0, L_1029_forvar1 in pairs((workspace["Map"]:FindFirstChild("MysticIsland")):GetChildren()) do
					local L_1030_ = {}
					L_1030_[3], L_1030_[2] = L_1028_forvar0, L_1029_forvar1
					if L_1030_[2]["Name"] == "Part" then
						if L_1030_[2]["ClassName"] == "MeshPart" then
							L_1030_[2]["Transparency"] = 0
						else
							L_1030_[2]["Transparency"] = 1
						end
					end
				end
			end
		end
	end)
end)
L_1_[93]["Race"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Tween Advanced ";
		"Fruit Dealer"
	}),
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1031_arg0)
		local L_1032_ = {}
		L_1032_[1] = L_1031_arg0
		_G["Addealer"] = L_1032_[1]
	end
})
spawn(function()
	while wait() do
		if _G["Addealer"] then
			pcall(function()
				for L_1033_forvar0, L_1034_forvar1 in pairs(L_1_[18]["NPCs"]:GetChildren()) do
					local L_1035_ = {}
					L_1035_[3], L_1035_[1] = L_1033_forvar0, L_1034_forvar1
					if L_1035_[1]["Name"] == L_1_[2]({
						"Advanced Fruit Deale";
						"r"
					}) then
						_tp(L_1035_[1]["HumanoidRootPart"]["CFrame"])
					end
				end
			end)
		end
	end
end)
L_1_[93]["Race"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Collect Mirage ";
		"Chest"
	});
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1036_arg0)
		local L_1037_ = {}
		L_1037_[2] = L_1036_arg0
		_G["FarmChestM"] = L_1037_[2]
	end
})
spawn(function()
	while wait(.2) do
		if _G["FarmChestM"] then
			pcall(function()
				if workspace["Map"]["MysticIsland"]["Chests"]:FindFirstChild("DiamondChest") or workspace["Map"]["MysticIsland"]["Chests"]:FindFirstChild("FragChest") then
					local L_1038_ = {}
					L_1038_[1] = game:GetService("CollectionService")
					L_1038_[4] = game:GetService("Players")
					L_1038_[5] = L_1038_[4]["LocalPlayer"]
					L_1038_[3] = L_1038_[5]["Character"] or L_1038_[5]["CharacterAdded"]:Wait()
					if not L_1038_[3] then
						return
					end
					L_1038_[7] = (L_1038_[3]:GetPivot())["Position"]
					L_1038_[8] = L_1038_[1]:GetTagged("_ChestTagged")
					L_1038_[9], L_1038_[6] = math["huge"], nil
					for L_1039_forvar0 = 1, #L_1038_[8], 1 do
						local L_1040_ = {}
						L_1040_[3] = L_1039_forvar0
						L_1040_[4] = L_1038_[8][L_1040_[3]]
						L_1040_[2] = ((L_1040_[4]:GetPivot())["Position"] - L_1038_[7])["Magnitude"]
						if not SelectedIsland or L_1040_[4]:IsDescendantOf(SelectedIsland) then
							if not L_1040_[4]:GetAttribute("IsDisabled") and L_1040_[2] < L_1038_[9] then
								L_1038_[9] = L_1040_[2]
								L_1038_[6] = L_1040_[4]
							end
						end
					end
					if L_1038_[6] then
						_tp(L_1038_[6]:GetPivot())
					end
				end
			end)
		end
	end
end)
L_1_[93]["Race"]:AddButton({
	["Name"] = "Talk With Stone",
	["Description"] = "";
	["Callback"] = function()
		((L_1_[18]:WaitForChild("Remotes")):WaitForChild("CommF_")):InvokeServer("RaceV4Progress", "Begin");
		((L_1_[18]:WaitForChild("Remotes")):WaitForChild("CommF_")):InvokeServer("RaceV4Progress", "Check");
		((L_1_[18]:WaitForChild("Remotes")):WaitForChild("CommF_")):InvokeServer("RaceV4Progress", "Teleport");
		((L_1_[18]:WaitForChild("Remotes")):WaitForChild("CommF_")):InvokeServer("RaceV4Progress", "Continue")
	end
})
L_1_[93]["Race"]:AddToggle({
	["Name"] = "Auto Look At Moon";
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1041_arg0)
		local L_1042_ = {}
		L_1042_[2] = L_1041_arg0
		LookM = L_1042_[2]
	end
})
function MoveCamtoMoon()
	workspace["CurrentCamera"]["CFrame"] = CFrame["new"](workspace["CurrentCamera"]["CFrame"]["Position"], Lighting:GetMoonDirection() + workspace["CurrentCamera"]["CFrame"]["Position"])
	L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = CFrame["new"](L_1_[45]["Character"]["HumanoidRootPart"]["Position"], Lighting:GetMoonDirection() + L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"]["Position"])
end
task["spawn"](function()
	while task["wait"]() do
		if LookM then
			MoveCamtoMoon()
			wait(.1)
			L_1_[18]["Remotes"]["CommE"]:FireServer("ActivateAbility")
		end
	end
end)
L_1_[93]["Race"]:AddToggle({
	["Name"] = "Look Moon + Auto V3";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1043_arg0)
		local L_1044_ = {}
		L_1044_[1] = L_1043_arg0
		LookMV3 = L_1044_[1]
	end
})
function MoveCamtoMoon()
	local L_1045_ = {}
	L_1045_[2] = Lighting:GetMoonDirection()
	workspace["CurrentCamera"]["CFrame"] = CFrame["new"](workspace["CurrentCamera"]["CFrame"]["Position"], workspace["CurrentCamera"]["CFrame"]["Position"] + L_1045_[2])
	L_1_[45]["Character"]["HumanoidRootPart"]["CFrame"] = CFrame["new"](L_1_[45]["Character"]["HumanoidRootPart"]["Position"], L_1_[45]["Character"]["HumanoidRootPart"]["Position"] + L_1045_[2])
end
task["spawn"](function()
	while task["wait"](.1) do
		if LookMV3 then
			MoveCamtoMoon()
			L_1_[18]["Remotes"]["CommE"]:FireServer("ActivateAbility")
			vim1:SendKeyEvent(true, Enum.KeyCode.T, false, game)
			task.wait(.5)
			vim1:SendKeyEvent(false, Enum.KeyCode.T, false, game)
		end
	end
end)
L_1_[93]["Race"]:AddSection({
	L_1_[2]({
		"Upgrade Races V2 And";
		" V3"
	})
})
RaceMink = L_1_[93]["Race"]:AddToggle({
	["Name"] = "Auto Upgrade Mink Race",
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1046_arg0)
		local L_1047_ = {}
		L_1047_[2] = L_1046_arg0
		_G["Auto_Mink"] = L_1047_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Auto_Mink"] then
				if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "1") ~= 2 then
					if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "1") == 0 then
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "2")
					elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "1") == 1 then
						if not L_1_[45]["Backpack"]:FindFirstChild("Flower 1") and not L_1_[45]["Character"]:FindFirstChild("Flower 1") then
							_tp(workspace["Flower1"]["CFrame"])
						elseif not L_1_[45]["Backpack"]:FindFirstChild("Flower 2") and not L_1_[45]["Character"]:FindFirstChild("Flower 2") then
							_tp(workspace["Flower2"]["CFrame"])
						elseif not L_1_[45]["Backpack"]:FindFirstChild("Flower 3") and not L_1_[45]["Character"]:FindFirstChild("Flower 3") then
							local L_1048_ = {}
							L_1048_[2] = GetConnectionEnemies("Swan Pirate")
							if L_1048_[2] then
								repeat
									wait()
									L_1_[4]["Kill"](L_1048_[2], _G["Auto_Mink"])
								until GetBP("Flower 3") or not L_1048_[2]["Parent"] or L_1048_[2]["Humanoid"]["Health"] <= 0 or _G["Auto_Mink"] == false
							else
								_tp(CFrame["new"](980.09851074219, 121.33129882812, 1287.2093505859))
							end
						end
					elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "1") == 2 then
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "3")
					end
				elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Wenlocktoad", "1") == 0 then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Wenlocktoad", "2")
				elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Wenlocktoad", "1") == 1 then
					_G["AutoFarmChest"] = true
				else
					_G["AutoFarmChest"] = false
				end
			end
		end)
	end
end)
RaceHuman = L_1_[93]["Race"]:AddToggle({
	["Name"] = "Auto Upgrade Human Race",
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1049_arg0)
		local L_1050_ = {}
		L_1050_[1] = L_1049_arg0
		_G["Auto_Human"] = L_1050_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Auto_Human"] then
				if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "1") ~= -2 then
					if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "1") == 0 then
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "2")
					elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "1") == 1 then
						if not L_1_[45]["Backpack"]:FindFirstChild("Flower 1") and not L_1_[45]["Character"]:FindFirstChild("Flower 1") then
							_tp(workspace["Flower1"]["CFrame"])
						elseif not L_1_[45]["Backpack"]:FindFirstChild("Flower 2") and not L_1_[45]["Character"]:FindFirstChild("Flower 2") then
							_tp(workspace["Flower2"]["CFrame"])
						elseif not L_1_[45]["Backpack"]:FindFirstChild("Flower 3") and not L_1_[45]["Character"]:FindFirstChild("Flower 3") then
							local L_1051_ = {}
							L_1051_[1] = GetConnectionEnemies("Swan Pirate")
							if L_1051_[1] then
								repeat
									wait()
									L_1_[4]["Kill"](L_1051_[1], _G["Auto_Human"])
								until L_1_[45]["Backpack"]:FindFirstChild("Flower 3") or not L_1051_[1]["Parent"] or L_1051_[1]["Humanoid"]["Health"] <= 0 or _G["Auto_Human"] == false
							else
								_tp(CFrame["new"](980.09851074219, 121.33129882812, 1287.2093505859))
							end
						end
					elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "1") == 2 then
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "3")
					end
				elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Wenlocktoad", "1") == 0 then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Wenlocktoad", "2")
				elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Wenlocktoad", "1") == 1 then
					local L_1052_ = {}
					L_1052_[1] = GetConnectionEnemies(L_1_[110][1])
					if L_1052_[1] then
						repeat
							wait()
							L_1_[4]["Kill"](L_1052_[1], _G["Auto_Human"])
						until L_1052_[1]["Humanoid"]["Health"] <= 0 or not L_1052_[1]["Parent"] or not _G["Auto_Human"]
					else
						_tp(CFrame["new"](-2172.7399902344, 103.32216644287, -4015.025390625))
					end
					L_1052_[4] = GetConnectionEnemies(L_1_[110][2])
					if L_1052_[4] then
						repeat
							wait()
							L_1_[4]["Kill"](L_1052_[4], _G["Auto_Human"])
						until L_1052_[4]["Humanoid"]["Health"] <= 0 or not L_1052_[4]["Parent"] or not _G["Auto_Human"]
					else
						_tp(CFrame["new"](2006.9261474609, 448.95666503906, 853.98284912109))
					end
					L_1052_[3] = GetConnectionEnemies(L_1_[110][3])
					if L_1052_[3] then
						repeat
							wait()
							L_1_[4]["Kill"](L_1052_[3], _G["Auto_Human"])
						until L_1052_[3]["Humanoid"]["Health"] <= 0 or not L_1052_[3]["Parent"] or not _G["Auto_Human"]
					else
						_tp(CFrame["new"](-1576.7166748047, 198.59265136719, 13.724286079407))
					end
				end
			end
		end)
	end
end)
RaceSky = L_1_[93]["Race"]:AddToggle({
	["Name"] = "Auto Upgrade Angel Race",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1053_arg0)
		local L_1054_ = {}
		L_1054_[2] = L_1053_arg0
		_G["Auto_Skypiea"] = L_1054_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Auto_Skypiea"] then
				if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "1") ~= -2 then
					if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "1") == 0 then
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "2")
					elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "1") == 1 then
						if not L_1_[45]["Backpack"]:FindFirstChild("Flower 1") and not L_1_[45]["Character"]:FindFirstChild("Flower 1") then
							_tp(workspace["Flower1"]["CFrame"])
						elseif not L_1_[45]["Backpack"]:FindFirstChild("Flower 2") and not L_1_[45]["Character"]:FindFirstChild("Flower 2") then
							_tp(workspace["Flower2"]["CFrame"])
						elseif not L_1_[45]["Backpack"]:FindFirstChild("Flower 3") and not L_1_[45]["Character"]:FindFirstChild("Flower 3") then
							local L_1055_ = {}
							L_1055_[1] = GetConnectionEnemies("Swan Pirate")
							if L_1055_[1] then
								repeat
									wait()
									L_1_[4]["Kill"](L_1055_[1], _G["Auto_Skypiea"])
								until L_1_[45]["Backpack"]:FindFirstChild("Flower 3") or not L_1055_[1]["Parent"] or L_1055_[1]["Humanoid"]["Health"] <= 0 or _G["Auto_Skypiea"] == false
							else
								_tp(CFrame["new"](980.09851074219, 121.33129882812, 1287.2093505859))
							end
						end
					elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "1") == 2 then
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "3")
					end
				elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Wenlocktoad", "1") == 0 then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Wenlocktoad", "2")
				elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Wenlocktoad", "1") == 1 then
					for L_1056_forvar0, L_1057_forvar1 in pairs(game["Players"]:GetChildren()) do
						local L_1058_ = {}
						L_1058_[3], L_1058_[1] = L_1056_forvar0, L_1057_forvar1
						if L_1058_[1]["Name"] ~= L_1_[45]["Name"] and tostring(L_1058_[1]["Data"]["Race"]["Value"]) == "Skypiea" then
							repeat
								task["wait"]()
								_tp((L_1058_[1]["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 8, 0)) * CFrame["Angles"](math["rad"](-45), 0, 0))
							until L_1058_[1]["Humanoid"]["Health"] <= 0 or _G["Auto_Skypiea"] == false
						end
					end
				end
			end
		end)
	end
end)
RaceFish = L_1_[93]["Race"]:AddToggle({
	["Name"] = "Auto Upgrade FishMan Race";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1059_arg0)
		local L_1060_ = {}
		L_1060_[2] = L_1059_arg0
		_G["Auto_Fish"] = L_1060_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Auto_Fish"] then
				if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "1") ~= -2 then
					if L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "1") == 0 then
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "2")
					elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "1") == 1 then
						if not L_1_[45]["Backpack"]:FindFirstChild("Flower 1") and not L_1_[45]["Character"]:FindFirstChild("Flower 1") then
							_tp(workspace["Flower1"]["CFrame"])
						elseif not L_1_[45]["Backpack"]:FindFirstChild("Flower 2") and not L_1_[45]["Character"]:FindFirstChild("Flower 2") then
							_tp(workspace["Flower2"]["CFrame"])
						elseif not L_1_[45]["Backpack"]:FindFirstChild("Flower 3") and not L_1_[45]["Character"]:FindFirstChild("Flower 3") then
							local L_1061_ = {}
							L_1061_[1] = GetConnectionEnemies("Swan Pirate")
							if L_1061_[1] then
								repeat
									wait()
									L_1_[4]["Kill"](L_1061_[1], _G["Auto_Fish"])
								until L_1_[45]["Backpack"]:FindFirstChild("Flower 3") or not L_1061_[1]["Parent"] or L_1061_[1]["Humanoid"]["Health"] <= 0 or _G["Auto_Fish"] == false
							else
								_tp(CFrame["new"](980.09851074219, 121.33129882812, 1287.2093505859))
							end
						end
					elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "1") == 2 then
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Alchemist", "3")
					end
				elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Wenlocktoad", "1") == 0 then
					L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Wenlocktoad", "2")
				elseif L_1_[18]["Remotes"]["CommF_"]:InvokeServer("Wenlocktoad", "1") == 1 then
					warn("Sea Beast Soon")
				end
			end
		end)
	end
end)
L_1_[93]["Race"]:AddSection({
	"V4 Trials Quest"
})
CheckTier = L_1_[93]["Race"]:AddParagraph({
	["Title"] = " Tiers V4 Status ";
	["Content"] = ""
})
spawn(function()
	pcall(function()
		while wait(.2) do
			CheckTier:SetDesc(" Tiers - V4  :" .. (" " .. L_1_[45]["Data"]["Race"]["C"]["Value"]))
		end
	end)
end)
PullLv = L_1_[93]["Race"]:AddToggle({
	["Name"] = "Auto Pull Lever",
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1062_arg0)
		local L_1063_ = {}
		L_1063_[2] = L_1062_arg0
		_G["Lver"] = L_1063_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["Lver"] then
			pcall(function()
				for L_1064_forvar0, L_1065_forvar1 in pairs(workspace["Map"]["Temple of Time"]:GetDescendants()) do
					local L_1066_ = {}
					L_1066_[3], L_1066_[2] = L_1064_forvar0, L_1065_forvar1
					if L_1066_[2]["Name"] == "ProximityPrompt" then
						fireproximityprompt(L_1066_[2], math["huge"])
					end
				end
			end)
		end
	end
end)
Train = L_1_[93]["Race"]:AddToggle({
	["Name"] = "Auto Train V4",
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1067_arg0)
		local L_1068_ = {}
		L_1068_[1] = L_1067_arg0
		_G["AcientOne"] = L_1068_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["AcientOne"] then
				local L_1069_ = {}
				L_1069_[2] = {
					"Reborn Skeleton";
					"Living Zombie";
					"Demonic Soul";
					"Possessed Mummy"
				}
				for L_1070_forvar0 = 1, #L_1069_[2], 1 do
					if (L_1_[45]["Character"]:FindFirstChild("RaceEnergy"))["Value"] == 1 then
						vim1:SendKeyEvent(true, Enum.KeyCode.Y, false, game)
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("UpgradeRace", "Buy")
						_tp(CFrame["new"](-8987.041015625, 215.86206054688, 5886.7104492188))
					elseif (L_1_[45]["Character"]:FindFirstChild("RaceTransformed"))["Value"] == false then
						local L_1071_ = {}
						L_1071_[1] = GetConnectionEnemies(L_1069_[2])
						if L_1071_[1] then
							repeat
								wait()
								L_1_[4]["Kill"](L_1071_[1], _G["AcientOne"])
							until _G["AcientOne"] == false or L_1071_[1]["Humanoid"]["Health"] <= 0 or not L_1071_[1]["Parent"]
						else
							_tp(CFrame["new"](-9495.6806640625, 453.58624267578, 5977.3486328125))
						end
					end
				end
			end
		end)
	end
end)
L_1_[93]["Race"]:AddButton({
	["Name"] = L_1_[2]({
		"Teleport to Temple o";
		"f Time"
	});
	["Description"] = "";
	["Callback"] = function()
		local L_1072_ = {}
		L_1072_[1] = (game:GetService("Players"))["LocalPlayer"]
		L_1072_[3] = L_1072_[1]["Character"] and L_1072_[1]["Character"]:FindFirstChild("HumanoidRootPart")
		if L_1072_[3] then
			L_1072_[3]["CFrame"] = CFrame["new"](28286.35546875, 14895.301757812, 102.62469482422)
		end
		if not(game:GetService("Workspace"))["Map"]:FindFirstChild("Temple of Time") and World3 then
			local L_1073_ = {}
			L_1073_[2] = (game:GetService("ReplicatedStorage")):FindFirstChild("MapStash")
			if L_1073_[2] and L_1073_[2]:FindFirstChild("Temple of Time") then
				L_1073_[2]["Temple of Time"]["Parent"] = workspace["Map"]
			end
		end
	end
})
L_1_[93]["Race"]:AddButton({
	["Name"] = L_1_[2]({
		"Teleport to Ancient ";
		"One"
	});
	["Description"] = "";
	["Callback"] = function()
		local L_1074_ = {}
		L_1074_[3] = (game:GetService("Players"))["LocalPlayer"]
		L_1074_[1] = L_1074_[3]["Character"] and L_1074_[3]["Character"]:FindFirstChild("HumanoidRootPart")
		if L_1074_[1] then
			L_1074_[1]["CFrame"] = CFrame["new"](28286.35546875, 14895.301757812, 102.62469482422)
		end
		if not(game:GetService("Workspace"))["Map"]:FindFirstChild("Temple of Time") and World3 then
			local L_1075_ = {}
			L_1075_[1] = (game:GetService("ReplicatedStorage")):FindFirstChild("MapStash")
			if L_1075_[1] and L_1075_[1]:FindFirstChild("Temple of Time") then
				L_1075_[1]["Temple of Time"]["Parent"] = workspace["Map"]
			end
		end
		task["wait"](2)
		tween(CFrame["new"](28981.552734375, 14888.426757812, -120.24584960938))
	end
})
L_1_[93]["Race"]:AddButton({
	["Name"] = L_1_[2]({
		"Teleport to Ancient ",
		"Clock"
	}),
	["Description"] = "";
	["Callback"] = function()
		local L_1076_ = {}
		L_1076_[1] = (game:GetService("Players"))["LocalPlayer"]
		L_1076_[4] = L_1076_[1]["Character"] and L_1076_[1]["Character"]:FindFirstChild("HumanoidRootPart")
		L_1076_[5] = CFrame["new"](28286.35546875, 14895.301757812, 102.62469482422)
		L_1076_[2] = CFrame["new"](29549, 15069, -88)
		if L_1076_[4] then
			L_1076_[4]["CFrame"] = L_1076_[5]
		end
		task["delay"](2, function()
			_tp(L_1076_[2])
		end)
		if not workspace["Map"]:FindFirstChild("Temple of Time") and World3 then
			local L_1077_ = {}
			L_1077_[2] = (game:GetService("ReplicatedStorage")):FindFirstChild("MapStash")
			if L_1077_[2] and L_1077_[2]:FindFirstChild("Temple of Time") then
				L_1077_[2]["Temple of Time"]["Parent"] = workspace["Map"]
			end
		end
	end
})
Doors = L_1_[93]["Race"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Teleport to Rac",
		"e Doors"
	}),
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1078_arg0)
		local L_1079_ = {}
		L_1079_[1] = L_1078_arg0
		_G["TPDoor"] = L_1079_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["TPDoor"] then
				if tostring(L_1_[45]["Data"]["Race"]["Value"]) == "Mink" then
					_tp(CFrame["new"](29020.66015625, 14889.426757812, -379.2682800293))
				elseif tostring(L_1_[45]["Data"]["Race"]["Value"]) == "Fishman" then
					_tp(CFrame["new"](28224.056640625, 14889.426757812, -210.58720397949))
				elseif tostring(L_1_[45]["Data"]["Race"]["Value"]) == "Cyborg" then
					_tp(CFrame["new"](28492.4140625, 14894.426757812, -422.11001586914))
				elseif tostring(L_1_[45]["Data"]["Race"]["Value"]) == "Skypiea" then
					_tp(CFrame["new"](28967.408203125, 14918.075195312, 234.31198120117))
				elseif tostring(L_1_[45]["Data"]["Race"]["Value"]) == "Ghoul" then
					_tp(CFrame["new"](28672.720703125, 14889.127929688, 454.59616088867))
				elseif tostring(L_1_[45]["Data"]["Race"]["Value"]) == "Human" then
					_tp(CFrame["new"](29237.294921875, 14889.426757812, -206.94955444336))
				end
			end
		end)
	end
end)
Trials = L_1_[93]["Race"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Complete Trial ";
		"Race"
	}),
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1080_arg0)
		local L_1081_ = {}
		L_1081_[1] = L_1080_arg0
		_G["Complete_Trials"] = L_1081_[1]
	end
})
GetSeaBeastTrial = function()
	if not workspace["Map"]:FindFirstChild("FishmanTrial") then
		return nil
	end
	if workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Trial of Water") then
		FishmanTrial = workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Trial of Water")
	end
	if FishmanTrial then
		for L_1082_forvar0, L_1083_forvar1 in next, workspace["SeaBeasts"]:GetChildren() do
			local L_1084_ = {}
			L_1084_[3], L_1084_[2] = L_1082_forvar0, L_1083_forvar1
			if L_1084_[2]:FindFirstChild("HumanoidRootPart") and (L_1084_[2]["HumanoidRootPart"]["Position"] - FishmanTrial["Position"])["Magnitude"] <= 1500 then
				if L_1084_[2]["Health"]["Value"] > 0 then
					return L_1084_[2]
				end
			end
		end
	end
end
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Complete_Trials"] then
				if tostring(L_1_[45]["Data"]["Race"]["Value"]) == "Mink" then
					notween(workspace["Map"]["MinkTrial"]["Ceiling"]["CFrame"] * CFrame["new"](0, -20, 0))
				end
			end
		end)
	end
end)
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Complete_Trials"] then
				if tostring(L_1_[45]["Data"]["Race"]["Value"]) == "Fishman" then
					if GetSeaBeastTrial() then
						repeat
							task["wait"]()
							local sbT = GetSeaBeastTrial()
							local sbR = sbT and L_1_["GetEnemyRoot"](sbT)
							if sbR then
								local sbP = sbR["Position"]
								_tp(CFrame["new"](sbP["X"], L_1_["GetSeaSurfaceY"]() + 200, sbP["Z"]), true)
							end
							MousePos = (GetSeaBeastTrial())["HumanoidRootPart"]["Position"]
							Useskills("Melee", "Z")
							Useskills("Melee", "X")
							Useskills("Melee", "C")
							wait(.1)
							Useskills("Sword", "Z")
							Useskills("Sword", "X")
							wait(.1)
							Useskills("Blox Fruit", "Z")
							Useskills("Blox Fruit", "X")
							Useskills("Blox Fruit", "C")
							wait(.1)
							Useskills("Gun", "Z")
							Useskills("Gun", "X")
						until _G["Complete_Trials"] == false or not GetSeaBeastTrial()
					end
				end
			end
		end)
	end
end)
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Complete_Trials"] then
				if tostring(L_1_[45]["Data"]["Race"]["Value"]) == "Cyborg" then
					_tp(workspace["Map"]["CyborgTrial"]["Floor"]["CFrame"] * CFrame["new"](0, 500, 0))
				end
			end
		end)
	end
end)
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Complete_Trials"] then
				if tostring(L_1_[45]["Data"]["Race"]["Value"]) == "Skypiea" then
					notween(workspace["Map"]["SkyTrial"]["Model"]["FinishPart"]["CFrame"])
				end
			end
		end)
	end
end)
spawn(function()
	while wait(.1) do
		pcall(function()
			if _G["Complete_Trials"] then
				if tostring(L_1_[45]["Data"]["Race"]["Value"]) == "Human" or tostring(L_1_[45]["Data"]["Race"]["Value"]) == "Ghoul" then
					local L_1085_ = {}
					L_1085_[2] = {
						"Ancient Vampire";
						"Ancient Zombie"
					}
					L_1085_[3] = GetConnectionEnemies(L_1085_[2])
					if L_1085_[3] then
						repeat
							wait()
							L_1_[4]["Kill"](L_1085_[3], _G["Complete_Trials"])
						until _G["Complete_Trials"] == false or not L_1085_[3]["Parent"] or L_1085_[3]["Humanoid"]["Health"] <= 0
					end
				end
			end
		end)
	end
end)
AutoKill = L_1_[93]["Race"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Kill Player Aft";
		"er Trial"
	});
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1086_arg0)
		local L_1087_ = {}
		L_1087_[1] = L_1086_arg0
		_G["Defeating"] = L_1087_[1]
	end
})
spawn(function()
	while task["wait"](Sec) do
		pcall(function()
			if _G["Defeating"] then
				for L_1088_forvar0, L_1089_forvar1 in pairs(workspace["Characters"]:GetChildren()) do
					local L_1090_ = {}
					L_1090_[2], L_1090_[1] = L_1088_forvar0, L_1089_forvar1
					if L_1090_[1]["Name"] ~= L_1_[45]["Name"] then
						if L_1090_[1]["Humanoid"]["Health"] > 0 and (L_1090_[1]:FindFirstChild("HumanoidRootPart") and (L_1090_[1]["Parent"] and (Root["Position"] - L_1090_[1]["HumanoidRootPart"]["Position"])["Magnitude"] <= 250)) then
							repeat
								task["wait"]()
								EquipWeapon(_G["SelectWeapon"])
								_tp(L_1090_[1]["HumanoidRootPart"]["CFrame"] * CFrame["new"](0, 0, 15))
								sethiddenproperty(L_1_[45], "SimulationRadius", math["huge"])
							until _G["Defeating"] == false or L_1090_[1]["Humanoid"]["Health"] <= 0 or not L_1090_[1]["Parent"] or not L_1090_[1]:FindFirstChild("HumanoidRootPart") or not L_1090_[1]:FindFirstChild("Humanoid")
						end
					end
				end
			end
		end)
	end
end)
L_1_[93]["Prehistoric"]:AddSection({
	"Dojo Quest"
})
L_1_[93]["Prehistoric"]:AddButton({
	["Title"] = L_1_[2]({
		"Teleport To Dragon D";
		"ojo"
	});
	["Callback"] = function()
		(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](5661.5322265625, 1013.0907592773, -334.96499633789))
		topos(CFrame["new"](5814.4272460938, 1208.3267822266, 884.57855224609))
	end
})
DojoQ = L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = "Auto Dojo Trainer";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1091_arg0)
		local L_1092_ = {}
		L_1092_[2] = L_1091_arg0
		_G["Dojoo"] = L_1092_[2]
	end
})
function printBeltName(L_1093_arg0)
	local L_1094_ = {}
	L_1094_[1] = L_1093_arg0
	if type(L_1094_[1]) == "table" and L_1094_[1]["Quest"]["BeltName"] then
		return L_1094_[1]["Quest"]["BeltName"]
	end
end
spawn(function()
	while wait(Sec) do
		if _G["Dojoo"] then
			pcall(function()
				local L_1095_ = {}
				L_1095_[3] = {
					[1] = {
						["NPC"] = "Dojo Trainer";
						["Command"] = "RequestQuest"
					}
				}
				L_1095_[4] = (L_1_[18]["Modules"]["Net"]:FindFirstChild(L_1_[2]({
					"RF/InteractDragonQue",
					"st"
				}))):InvokeServer(unpack(L_1095_[3]))
				L_1095_[1] = printBeltName(L_1095_[4])
				if L_1_["DojoDebug"] == false and (not L_1095_[4] and not L_1095_[1]) then
					_tp(CFrame["new"](5865.0234375, 1208.3154296875, 871.15185546875))
					L_1_["DojoDebug"] = true
				elseif L_1_["DojoDebug"] == true and ((CFrame["new"](5865.0234375, 1208.3154296875, 871.15185546875))["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 50 then
					if L_1095_[1] == "White" then
						local L_1096_ = {}
						L_1096_[1] = GetConnectionEnemies("Skull Slayer")
						if L_1096_[1] then
							repeat
								task["wait"]()
								L_1_[4]["Kill"](L_1096_[1], _G["Dojoo"])
							until not L_1095_[4] or not _G["Dojoo"] or not L_1_[4]["Alive"](L_1096_[1])
						else
							_tp(CFrame["new"](-16759.58984375, 71.283767700195, 1595.3399658203))
						end
					elseif L_1095_[1] == "Yellow" then
						repeat
							task["wait"]()
							_G["SeaBeast1"] = true
							_G["TerrorShark"] = true
							_G["Shark"] = true
							_G["Piranha"] = true
							_G["MobCrew"] = true
							_G["FishBoat"] = true
							_G["SailBoats"] = true
						until not _G["Dojoo"] or not L_1095_[4]
						_G["SeaBeast1"] = false
						_G["TerrorShark"] = false
						_G["Shark"] = false
						_G["Piranha"] = false
						_G["MobCrew"] = false
						_G["FishBoat"] = false
						_G["SailBoats"] = false
					elseif L_1095_[1] == "Green" then
						repeat
							task["wait"]()
							_G["SailBoats"] = true
						until not _G["Dojoo"] or not L_1095_[4]
						_G["SailBoats"] = false
					elseif L_1095_[1] == "Purple" then
						repeat
							task["wait"]()
							_G["FarmEliteHunt"] = true
						until not _G["Dojoo"] or not L_1095_[4]
						_G["FarmEliteHunt"] = false
					elseif L_1095_[1] == "Red" then
						repeat
							task["wait"]()
							_G["SailBoats"] = true
							_G["FishBoat"] = true
						until not _G["Dojoo"] or not L_1095_[4]
						_G["SailBoats"] = false
						_G["FishBoat"] = false
					elseif L_1095_[1] == "Black" then
						repeat
							task["wait"]()
							if workspace["Map"]:FindFirstChild("PrehistoricIsland") or workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Prehistoric Island") then
								_G["Prehis_Find"] = true
								if workspace["Map"]["PrehistoricIsland"]["Core"]["ActivationPrompt"]:FindFirstChild("ProximityPrompt", true) then
									_G["Prehis_Skills"] = false
									_G["Prehis_Find"] = true
								else
									_G["Prehis_Skills"] = true
									_G["Prehis_Find"] = false
								end
							else
								_G["Prehis_Find"] = true
								_G["Prehis_Skills"] = false
							end
						until not _G["Dojoo"] or not L_1095_[4]
						_G["Prehis_Find"] = false
						_G["Prehis_Skills"] = false
					elseif L_1095_[1] == "Orange" or L_1095_[1] == "Blue" then
						return nil
					end
				end
				if not L_1095_[4] then
					local L_1097_ = {}
					L_1_["DojoDebug"] = false
					L_1097_[2] = {
						[1] = {
							["NPC"] = "Dojo Trainer",
							["Command"] = "ClaimQuest"
						}
					};
					(L_1_[18]["Modules"]["Net"]:FindFirstChild(L_1_[2]({
						"RF/InteractDragonQue",
						"st"
					}))):InvokeServer(unpack(L_1097_[2]))
				end
			end)
		end
	end
end)
BlazeEM = L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = "Auto Dragon Hunter",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1098_arg0)
		local L_1099_ = {}
		L_1099_[2] = L_1098_arg0
		_G["FarmBlazeEM"] = L_1099_[2]
	end
})
checkQuesta = function()
	local L_1100_ = {}
	L_1100_[3] = {
		[1] = {
			["Context"] = "Check"
		}
	}
	L_1100_[1] = nil
	local dhRemote = replicated:FindFirstChild("Modules") and replicated["Modules"]:FindFirstChild("Net") and replicated["Modules"]["Net"]:FindFirstChild("RF/DragonHunter")
	if dhRemote then
		local okC, resC = pcall(function() return dhRemote:InvokeServer({ ["Context"] = "Check" }) end)
		if okC then L_1100_[1] = resC end
		if not (L_1100_[1] and L_1100_[1]["Text"] and L_1100_[1]["Text"] ~= "") then
			-- Only request a new quest when none is active, near the Dojo trainer, max once per 3s
			local hrp = plr["Character"] and plr["Character"]:FindFirstChild("HumanoidRootPart")
			if hrp and L_1_["NearPos"](hrp["Position"], Vector3["new"](5814.4, 1208.3, 884.6), 60) and (os.clock() - (L_1_["_lastDojoReq"] or 0) >= 3) then
				L_1_["_lastDojoReq"] = os.clock()
				pcall(function() dhRemote:InvokeServer({ ["Context"] = "RequestQuest" }) end)
				local okC2, resC2 = pcall(function() return dhRemote:InvokeServer({ ["Context"] = "Check" }) end)
				if okC2 then L_1100_[1] = resC2 end
			end
		end
	end
	L_1100_[6] = false
	if L_1100_[1] then
		if L_1100_[1]["Text"] then
			local L_1102_ = {}
			L_1100_[6] = true
			L_1102_[2] = L_1100_[1]["Text"]
			if string["find"](tostring(L_1102_[2]), "Defeat") then
				local L_1103_ = {}
				L_1100_[7] = 1
				L_1100_[2] = string["sub"](tostring(L_1102_[2]), 8, 9)
				L_1100_[2] = tonumber(L_1100_[2])
				L_1103_[1] = {
					"Hydra Enforcer";
					"Venomous Assailant"
				}
				for L_1104_forvar0, L_1105_forvar1 in pairs(L_1103_[1]) do
					local L_1106_ = {}
					L_1106_[3], L_1106_[2] = L_1104_forvar0, L_1105_forvar1
					if string["find"](L_1102_[2], L_1106_[2]) then
						L_1100_[9] = L_1106_[2]
						break
					end
				end
			elseif string["find"](tostring(L_1102_[2]), "Destroy") then
				L_1100_[2] = 10
				L_1100_[7] = 2
				L_1100_[9] = nil
			end
		end
	end
	return L_1100_[6], L_1100_[9], L_1100_[2], L_1100_[7]
end
BackTODoJo = function()
	for L_1107_forvar0, L_1108_forvar1 in pairs((game:GetService("Players"))["LocalPlayer"]["PlayerGui"]["Notifications"]:GetChildren()) do
		local L_1109_ = {}
		L_1109_[2], L_1109_[1] = L_1107_forvar0, L_1108_forvar1
		if L_1109_[1]["Name"] == "NotificationTemplate" then
			if string["find"](L_1109_[1]["Text"], L_1_[2]({
				"Head back to the Doj";
				"o to complete more t";
				"asks"
			})) then
				return true
			end
		end
	end
	return false
end
DragonMobClear = function(L_1110_arg0, L_1111_arg1, L_1112_arg2)
	local L_1113_ = {}
	L_1113_[3], L_1113_[4], L_1113_[1] = L_1110_arg0, L_1111_arg1, L_1112_arg2
	if workspace["Enemies"]:FindFirstChild(L_1113_[4]) then
		for L_1114_forvar0, L_1115_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
			local L_1116_ = {}
			L_1116_[2], L_1116_[3] = L_1114_forvar0, L_1115_forvar1
			if L_1116_[3]["Name"] == L_1113_[4] and L_1_[4]["Alive"](L_1116_[3]) then
				if L_1113_[3] then
					L_1_[4]["Kill"](L_1116_[3], L_1113_[3])
				end
			end
		end
	else
		_tp(L_1113_[1])
	end
end
spawn(function()
	while wait() do
		if _G["FarmBlazeEM"] then
			pcall(function()
				local L_1117_ = {}
				L_1117_[1], L_1117_[5], L_1117_[3], L_1117_[4] = checkQuesta()
				if L_1117_[1] == true and not BackTODoJo() then
					if L_1117_[4] == 1 then
						if L_1117_[5] == "Hydra Enforcer" or L_1117_[5] == "Venomous Assailant" then
							repeat
								wait()
								DragonMobClear(true, L_1117_[5], CFrame["new"](4620.6157226562, 1002.2954711914, 399.08688354492))
							until not _G["FarmBlazeEM"] or not L_1117_[1] or BackTODoJo()
						end
					elseif L_1117_[4] == 2 then
						if workspace["Map"]["Waterfall"]["IslandModel"]:FindFirstChild("Meshes/bambootree", true) then
							repeat
								wait()
								local bamboo = workspace["Map"]["Waterfall"]["IslandModel"]:FindFirstChild("Meshes/bambootree", true)
								if bamboo then _tp(bamboo["CFrame"] * CFrame["new"](4, 0, 0), true) end
								if ((workspace["Map"]["Waterfall"]["IslandModel"]:FindFirstChild("Meshes/bambootree", true))["Position"] - Root["Position"])["Magnitude"] <= 200 then
									MousePos = (workspace["Map"]["Waterfall"]["IslandModel"]:FindFirstChild("Meshes/bambootree", true))["Position"]
									Useskills("Melee", "Z")
									Useskills("Melee", "X")
									Useskills("Melee", "C")
									wait(.5)
									Useskills("Sword", "Z")
									Useskills("Sword", "X")
									wait(.5)
									Useskills("Blox Fruit", "Z")
									Useskills("Blox Fruit", "X")
									Useskills("Blox Fruit", "C")
									wait(.5)
									Useskills("Gun", "Z")
									Useskills("Gun", "X")
								end
							until not _G["FarmBlazeEM"] or not L_1117_[1] or BackTODoJo()
						end
					end
				else
					_tp(CFrame["new"](5813, 1208, 884))
					DragonMobClear(false, nil, nil)
				end
			end)
		end
	end
end)
spawn(function()
	while wait(.1) do
		if _G["FarmBlazeEM"] then
			pcall(function()
				if workspace["EmberTemplate"]:FindFirstChild("Part") then
					game["Players"]["LocalPlayer"]["Character"]["HumanoidRootPart"]["CFrame"] = workspace["EmberTemplate"]["Part"]["CFrame"]
				end
			end)
		end
	end
end)
L_1_[93]["Prehistoric"]:AddSection({
	"Drago Trial"
})
GetQuestDracoLevel = function()
	local L_1118_ = {}
	L_1118_[1] = {
		[1] = {
			["NPC"] = "Dragon Wizard",
			["Command"] = "Upgrade"
		}
	}
	return (L_1_[18]["Modules"]["Net"]:FindFirstChild(L_1_[2]({
		"RF/InteractDragonQue",
		"st"
	}))):InvokeServer(unpack(L_1118_[1]))
end
Toggle = L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = L_1_[2]({
		"Tween To Upgrade Dro",
		"co Trial"
	}),
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1119_arg0)
		local L_1120_ = {}
		L_1120_[1] = L_1119_arg0
		_G["UPGDrago"] = L_1120_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["UPGDrago"] then
				if GetQuestDracoLevel() == false then
					return nil
				elseif GetQuestDracoLevel() == true then
					if ((CFrame["new"](5814.4272460938, 1208.3267822266, 884.57855224609))["Position"] - Root["Position"])["Magnitude"] >= 300 then
						_tp(CFrame["new"](5814.4272460938, 1208.3267822266, 884.57855224609))
					else
						local L_1121_ = {}
						_tp(CFrame["new"](5814.4272460938, 1208.3267822266, 884.57855224609))
						L_1121_[1] = {
							[1] = {
								["NPC"] = "Dragon Wizard";
								["Command"] = "Upgrade"
							}
						};
						(L_1_[18]["Modules"]["Net"]:FindFirstChild(L_1_[2]({
							"RF/InteractDragonQue",
							"st"
						}))):InvokeServer(unpack(L_1121_[1]))
					end
				end
			end
		end)
	end
end)
Toggle = L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = "Auto Drago (V1)";
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1122_arg0)
		local L_1123_ = {}
		L_1123_[1] = L_1122_arg0
		_G["DragoV1"] = L_1123_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["DragoV1"] then
				if GetM("Dragon Egg") <= 0 then
					repeat
						wait()
						_G["Prehis_Find"] = true
						_G["Prehis_Skills"] = true
						_G["Prehis_DE"] = true
					until not _G["DragoV1"] or GetM("Dragon Egg") >= 1
					_G["Prehis_Find"] = false
					_G["Prehis_Skills"] = false
					_G["Prehis_DE"] = false
				end
			end
		end)
	end
end)
fireflower = L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = "Auto Drago (V2)";
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1124_arg0)
		local L_1125_ = {}
		L_1125_[1] = L_1124_arg0
		_G["AutoFireFlowers"] = L_1125_[1]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["AutoFireFlowers"] then
			local L_1126_ = {}
			L_1126_[1] = workspace:FindFirstChild("FireFlowers")
			L_1126_[2] = GetConnectionEnemies("Forest Pirate")
			if L_1126_[2] then
				repeat
					wait()
					L_1_[4]["Kill"](L_1126_[2], _G["AutoFireFlowers"])
				until not _G["AutoFireFlowers"] or not L_1126_[2]["Parent"] or L_1126_[2]["Humanoid"]["Health"] <= 0 or L_1126_[1]
			else
				_tp(CFrame["new"](-13206.452148438, 425.89199829102, -7964.5537109375))
			end
			if L_1126_[1] then
				for L_1127_forvar0, L_1128_forvar1 in pairs(L_1126_[1]:GetChildren()) do
					local L_1129_ = {}
					L_1129_[1], L_1129_[3] = L_1127_forvar0, L_1128_forvar1
					if L_1129_[3]:IsA("Model") and L_1129_[3]["PrimaryPart"] then
						local L_1130_ = {}
						L_1130_[3] = L_1129_[3]["PrimaryPart"]["Position"]
						L_1130_[4] = game["Players"]["LocalPlayer"]["Character"]["HumanoidRootPart"]["Position"]
						L_1130_[2] = (L_1130_[3] - L_1130_[4])["Magnitude"]
						if L_1130_[2] <= 100 then
							vim1:SendKeyEvent(true, Enum.KeyCode.E, false, game)
							wait(1.5)
							vim1:SendKeyEvent(false, Enum.KeyCode.E, false, game)
						else
							_tp(CFrame["new"](L_1130_[3]))
						end
					end
				end
			end
		end
	end
end)
Toggle = L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = "Auto Drago (V3)";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1131_arg0)
		local L_1132_ = {}
		L_1132_[1] = L_1131_arg0
		_G["DragoV3"] = L_1132_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["DragoV3"] then
				repeat
					wait()
					_G["DangerSc"] = "Lv Infinite"
					_G["SailBoats"] = true
					_G["TerrorShark"] = true
				until not _G["DragoV3"]
				_G["DangerSc"] = _G["UserDangerSc"] or "Lv 4"
				if L_1_["SeaUserFlags"]["SailBoats"] == nil then _G["SailBoats"] = false end
				if L_1_["SeaUserFlags"]["TerrorShark"] == nil then _G["TerrorShark"] = false end
			end
		end)
	end
end)
Toggle = L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Relic Drago Tri";
		"al [Beta]"
	});
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1133_arg0)
		local L_1134_ = {}
		L_1134_[1] = L_1133_arg0
		_G["Relic123"] = L_1134_[1]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["Relic123"] then
			pcall(function()
				if workspace["Map"]:FindFirstChild("DracoTrial") then
					L_1_[18]["Remotes"]["DracoTrial"]:InvokeServer()
					wait(.5)
					L_1_["GoNear"](CFrame["new"](-39934.9765625, 10685.359375, 22999.34375), "Relic123", 20, 10)
					L_1_["GoNear"](CFrame["new"](-40511.25390625, 9376.4013671875, 23458.37890625), "Relic123", 20, 10)
					wait(2.5)
					L_1_["GoNear"](CFrame["new"](-39914.65625, 10685.384765625, 23000.177734375), "Relic123", 20, 10)
					L_1_["GoNear"](CFrame["new"](-40045.83203125, 9376.3984375, 22791.287109375), "Relic123", 20, 10)
					wait(2.5)
					L_1_["GoNear"](CFrame["new"](-39908.5, 10685.405273438, 22990.04296875), "Relic123", 20, 10)
					L_1_["GoNear"](CFrame["new"](-39609.5, 9376.400390625, 23472.94335975), "Relic123", 20, 10)
				else
					local L_1135_ = {}
					L_1135_[1] = workspace["Map"]["PrehistoricIsland"]:FindFirstChild("TrialTeleport")
					if L_1135_[1] and L_1135_[1]:IsA("Part") then
						_tp(CFrame["new"](L_1135_[1]["Position"]))
					end
				end
			end)
		end
	end
end)
Toggle = L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = "Auto Train Drago v4";
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1136_arg0)
		local L_1137_ = {}
		L_1137_[1] = L_1136_arg0
		_G["TrainDrago"] = L_1137_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["TrainDrago"] then
				local L_1138_ = {}
				L_1138_[2] = {
					"Venomous Assailant";
					"Hydra Enforcer"
				}
				for L_1139_forvar0 = 1, #L_1138_[2], 1 do
					if (L_1_[45]["Character"]:FindFirstChild("RaceEnergy"))["Value"] == 1 then
						vim1:SendKeyEvent(true, Enum.KeyCode.Y, false, game)
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("UpgradeRace", "Buy", 2)
						_tp(CFrame["new"](4620.6157226562, 1002.2954711914, 399.08688354492))
					elseif (L_1_[45]["Character"]:FindFirstChild("RaceTransformed"))["Value"] == false then
						local L_1140_ = {}
						L_1140_[1] = GetConnectionEnemies(L_1138_[2])
						if L_1140_[1] then
							repeat
								wait()
								L_1_[4]["Kill"](L_1140_[1], _G["TrainDrago"])
							until _G["TrainDrago"] == false or L_1140_[1]["Humanoid"]["Health"] <= 0 or not L_1140_[1]["Parent"]
						else
							_tp(CFrame["new"](4620.6157226562, 1002.2954711914, 399.08688354492))
						end
					end
				end
			end
		end)
	end
end)
dragoTpVolcano = L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = L_1_[2]({
		"Tween to Drago Trial",
		"s"
	}),
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1141_arg0)
		local L_1142_ = {}
		L_1142_[2] = L_1141_arg0
		_G["TpDrago_Prehis"] = L_1142_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["TpDrago_Prehis"] then
			local L_1143_ = {}
			L_1143_[2] = workspace["Map"]["PrehistoricIsland"]:FindFirstChild("TrialTeleport")
			if L_1143_[2] and L_1143_[2]:IsA("Part") then
				_tp(CFrame["new"](L_1143_[2]["Position"]))
			end
		end
	end
end)
bdrago = L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = "Swap Drago Race";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1144_arg0)
		local L_1145_ = {}
		L_1145_[1] = L_1144_arg0
		_G["BuyDrago"] = L_1145_[1]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["BuyDrago"] then
			pcall(function()
				if ((CFrame["new"](5814.4272460938, 1208.3267822266, 884.57855224609))["Position"] - Root["Position"])["Magnitude"] >= 300 then
					_tp(CFrame["new"](5814.4272460938, 1208.3267822266, 884.57855224609))
				else
					local L_1146_ = {}
					_tp(CFrame["new"](5814.4272460938, 1208.3267822266, 884.57855224609))
					L_1146_[1] = {
						[1] = {
							["NPC"] = "Dragon Wizard";
							["Command"] = "DragonRace"
						}
					};
					(L_1_[18]["Modules"]["Net"]:FindFirstChild(L_1_[2]({
						"RF/InteractDragonQue";
						"st"
					}))):InvokeServer(unpack(L_1146_[1]))
				end
			end)
		end
	end
end)
UpTalon = L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = L_1_[2]({
		"Upgrade Dragon Talon";
		" With Uzoth"
	});
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1147_arg0)
		local L_1148_ = {}
		L_1148_[2] = L_1147_arg0
		_G["DT_Uzoth"] = L_1148_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["DT_Uzoth"] then
			local L_1149_ = {}
			L_1149_[2] = CFrame["new"](5661.89014, 1211.31909, 864.836731, .811413169, -1.36805838e-08, -0.584473014, 4.75227395e-08, 1, 4.25682458e-08, .584473014, -6.23161966e-08, .811413169)
			_tp(L_1149_[2])
			if (L_1149_[2]["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 25 then
				local L_1150_ = {}
				L_1150_[2] = {
					["NPC"] = "Uzoth",
					["Command"] = "Upgrade"
				}
				L_1_[18]["Modules"]["Net"][L_1_[2]({
					"RF/InteractDragonQue",
					"st"
				})]:InvokeServer(L_1150_[2])
			end
		end
	end
end)
L_1_[93]["Prehistoric"]:AddSection({
	"Volcanic Crafting"
})
L_1_[93]["Prehistoric"]:AddButton({
	["Name"] = "Craft Dragonheart";
	["Description"] = "";
	["Callback"] = function()
		local L_1151_ = {}
		L_1151_[1] = {
			[1] = "CraftItem",
			[2] = "Craft",
			[3] = "Dragonheart"
		};
		(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_1151_[1]))
	end
})
L_1_[93]["Prehistoric"]:AddButton({
	["Name"] = "Craft Dragonstorm";
	["Description"] = "";
	["Callback"] = function()
		local L_1152_ = {}
		L_1152_[1] = {
			[1] = "CraftItem",
			[2] = "Craft",
			[3] = "Dragonstorm"
		};
		(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_1152_[1]))
	end
})
L_1_[93]["Prehistoric"]:AddButton({
	["Name"] = "Craft Dino Hood",
	["Callback"] = function()
		local L_1153_ = {}
		L_1153_[2] = {
			[1] = "CraftItem",
			[2] = "Craft";
			[3] = "DinoHood"
		};
		(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_1153_[2]))
	end
})
L_1_[93]["Prehistoric"]:AddButton({
	["Name"] = "Craft T-Rex Skull",
	["Callback"] = function()
		local L_1154_ = {}
		L_1154_[2] = {
			[1] = "CraftItem",
			[2] = "Craft";
			[3] = "TRexSkull"
		};
		(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_1154_[2]))
	end
})
L_1_[93]["Prehistoric"]:AddSection({
	"Prehistoric Island"
})
Check_Volcano = L_1_[93]["Prehistoric"]:AddParagraph({
	["Title"] = L_1_[2]({
		" Prehistoric Island ",
		"Status "
	}),
	["Content"] = ""
})
spawn(function()
	while wait(.2) do
		if workspace["Map"]:FindFirstChild("PrehistoricIsland") or workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Prehistoric Island") then
			Check_Volcano:SetDesc(L_1_[2]({
				" Prehistoric Island ",
				": True"
			}))
		else
			Check_Volcano:SetDesc(L_1_[2]({
				" Prehistoric Island ";
				": False"
			}))
		end
	end
end)
L_1_[93]["Prehistoric"]:AddButton({
	["Name"] = L_1_[2]({
		"Craft Volcanic Magne",
		"t"
	});
	["Callback"] = function()
		local L_1155_ = {}
		L_1155_[1] = (game:GetService("ReplicatedStorage"))["Modules"]["Net"]["RF/Craft"]
		L_1155_[1]:InvokeServer("PossibleHardcode", "Volcanic Magnet")
	end
})
L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = L_1_[2]({
		"Craft Volcanic Magne",
		"t"
	});
	["Default"] = false;
	["Callback"] = function(L_1156_arg0)
		local L_1157_ = {}
		L_1157_[1] = L_1156_arg0;
		(getgenv())["AutoCraftVolcanic"] = L_1157_[1]
	end
})
task["spawn"](function()
	local L_1158_ = {}
	L_1158_[2] = (game:GetService("ReplicatedStorage"))["Modules"]["Net"]["RF/Craft"]
	while task["wait"](.3) do
		if (getgenv())["AutoCraftVolcanic"] then
			pcall(function()
				L_1158_[2]:InvokeServer("PossibleHardcode", "Volcanic Magnet")
			end);
			(getgenv())["AutoCraftVolcanic"] = false
		end
	end
end)
L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Find Prehistori",
		"c Island"
	}),
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1159_arg0)
		local L_1160_ = {}
		L_1160_[2] = L_1159_arg0
		_G["Prehis_Find"] = L_1160_[2]
	end
})
L_1_[85] = nil
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Prehis_Find"] then
				local L_1161_ = {}
				L_1161_[6] = L_1_[45]["Character"]
				if not L_1161_[6] then
					return
				end
				L_1161_[4] = L_1161_[6]:FindFirstChild("HumanoidRootPart")
				L_1161_[2] = L_1161_[6]:FindFirstChild("Humanoid")
				if not L_1161_[4] or not L_1161_[2] or L_1161_[2]["Health"] <= 0 then
					return
				end
				L_1161_[5] = workspace["_WorldOrigin"]["Locations"]
				L_1161_[3] = L_1161_[5]:FindFirstChild("Prehistoric Island", true)
				if not L_1161_[3] then
					local L_1162_ = {}
					L_1162_[1] = CheckBoat()
					if not L_1162_[1] then
						local L_1163_ = {}
						L_1163_[2] = CFrame["new"](-16927.451, 9.086, 433.864)
						TeleportToTarget(L_1163_[2])
						if (L_1163_[2]["Position"] - L_1161_[4]["Position"])["Magnitude"] <= 10 then
							L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BuyBoat", _G["SelectedBoat"] or "Guardian")
						end
						return
					end
					if L_1161_[2]["Sit"] == false then
						local L_1164_ = {}
						L_1164_[1] = L_1162_[1]["VehicleSeat"]["CFrame"] * CFrame["new"](0, 1, 0)
						_tp(L_1164_[1])
						return
					end
					L_1162_[2] = CFrame["new"](-10000000, 31, 37016.25)
					L_1_[85] = L_1162_[2]
					if CheckEnemiesBoat() or CheckTerrorShark() or CheckPirateGrandBrigade() then
						_tp(CFrame["new"](-10000000, 150, 37016.25))
					else
						_tp(L_1162_[2])
					end
				else
					local L_1165_ = {}
					L_1165_[2] = L_1161_[3]:FindFirstChild("HeadTeleport", true) or L_1161_[3]:FindFirstChild("Teleport_Head", true) or L_1161_[3]:FindFirstChild("Head", true)
					if L_1165_[2] then
						local L_1166_ = {}
						L_1166_[1] = L_1165_[2]["CFrame"]
						L_1166_[2] = (L_1166_[1]["Position"] - L_1166_[1]["LookVector"] * 40) + Vector3["new"](0, 20, 0)
						if (L_1166_[2] - L_1161_[4]["Position"])["Magnitude"] > 30 then
							_tp(CFrame["new"](L_1166_[2]))
						end
					else
						local L_1167_ = {}
						L_1167_[3] = L_1161_[3]["CFrame"]["Position"]
						L_1167_[2] = (L_1167_[3] - L_1161_[4]["Position"])["Unit"]
						L_1167_[1] = (L_1167_[3] - L_1167_[2] * 250) + Vector3["new"](0, 60, 0)
						_tp(CFrame["new"](L_1167_[1]))
					end
				end
			end
		end)
	end
end)
L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Start Prehistor";
		"ic Event"
	}),
	["Default"] = false;
	["Callback"] = function(L_1168_arg0)
		local L_1169_ = {}
		L_1169_[2] = L_1168_arg0
		_G["AutoStartPrehistoric"] = L_1169_[2]
	end
})
spawn(function()
	while wait() do
		if _G["AutoStartPrehistoric"] then
			pcall(function()
				local L_1170_ = {}
				L_1170_[2] = workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Prehistoric Island", true)
				if L_1170_[2] then
					if workspace["Map"]:FindFirstChild("PrehistoricIsland", true) then
						local L_1171_ = {}
						L_1171_[1] = workspace["Map"]["PrehistoricIsland"]["Core"]:FindFirstChild("ActivationPrompt", true)
						if L_1171_[1] and L_1171_[1]:FindFirstChild("ProximityPrompt") then
							if L_1_[45]:DistanceFromCharacter(L_1171_[1]["CFrame"]["Position"]) <= 150 then
								fireproximityprompt(L_1171_[1]["ProximityPrompt"], math["huge"])
								vim1:SendKeyEvent(true, Enum.KeyCode.E, false, game)
								wait(1.5)
								vim1:SendKeyEvent(false, Enum.KeyCode.E, false, game)
							end
							_tp(L_1171_[1]["CFrame"])
						end
					end
				end
			end)
		end
	end
end)
L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Patch Prehistor",
		"ic Event"
	}),
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1172_arg0)
		local L_1173_ = {}
		L_1173_[2] = L_1172_arg0
		_G["Prehis_Skills"] = L_1173_[2]
	end
})
spawn(function()
	while wait(.3) do
		if _G["Prehis_Skills"] then
			pcall(function()
				local L_1174_ = {}
				L_1174_[1] = workspace["Map"]:FindFirstChild("PrehistoricIsland")
				if not L_1174_[1] then
					return
				end
				for L_1175_forvar0, L_1176_forvar1 in pairs(L_1174_[1]:GetDescendants()) do
					local L_1177_ = {}
					L_1177_[3], L_1177_[1] = L_1175_forvar0, L_1176_forvar1
					if (L_1177_[1]:IsA("BasePart") or L_1177_[1]:IsA("MeshPart")) and (L_1177_[1]["Name"]:lower()):find("lava") then
						L_1177_[1]:Destroy()
					end
				end
				L_1174_[2] = L_1174_[1]:FindFirstChild("Core")
				if L_1174_[2] then
					local L_1178_ = {}
					L_1178_[1] = L_1174_[2]:FindFirstChild("InteriorLava")
					if L_1178_[1] then
						L_1178_[1]:Destroy()
					end
				end
				L_1174_[4] = L_1174_[1]:FindFirstChild("TrialTeleport")
				for L_1179_forvar0, L_1180_forvar1 in pairs(L_1174_[1]:GetDescendants()) do
					local L_1181_ = {}
					L_1181_[3], L_1181_[1] = L_1179_forvar0, L_1180_forvar1
					if L_1181_[1]["Name"] == "TouchInterest" and not(L_1174_[4] and L_1181_[1]:IsDescendantOf(L_1174_[4])) then
						L_1181_[1]["Parent"]:Destroy()
					end
				end
			end)
		end
	end
end)
spawn(function()
	while wait(Sec) do
		if _G["Prehis_Skills"] then
			pcall(function()
				local L_1182_ = {}
				L_1182_[1] = GetConnectionEnemies("Lava Golem")
				if L_1182_[1] and L_1182_[1]:FindFirstChild("Humanoid") then
					repeat
						wait(.1)
						L_1_[4]["Kill"](L_1182_[1], true)
						L_1182_[1]["Humanoid"]:ChangeState(15)
					until not _G["Prehis_Skills"] or not L_1182_[1]["Parent"] or L_1182_[1]["Humanoid"]["Health"] <= 0
				end
			end)
		end
	end
end)
spawn(function()
	while wait(Sec) do
		if _G["Prehis_Skills"] then
			pcall(function()
				local L_1183_ = {}
				L_1183_[3] = workspace["Map"]:FindFirstChild("PrehistoricIsland")
				if not L_1183_[3] then
					return
				end
				L_1183_[2] = L_1183_[3]:FindFirstChild("Core")
				if not L_1183_[2] then
					return
				end
				L_1183_[1] = L_1183_[2]:FindFirstChild("VolcanoRocks")
				if not L_1183_[1] then
					return
				end
				for L_1184_forvar0, L_1185_forvar1 in pairs(L_1183_[1]:GetChildren()) do
					local L_1186_ = {}
					L_1186_[5], L_1186_[3] = L_1184_forvar0, L_1185_forvar1
					L_1186_[2] = L_1186_[3]:FindFirstChild("VFXLayer")
					L_1186_[1] = L_1186_[2] and L_1186_[2]:FindFirstChild("At0")
					L_1186_[4] = L_1186_[1] and L_1186_[1]:FindFirstChild("Glow")
					if L_1186_[4] and L_1186_[4]["Enabled"] then
						repeat
							wait(.1)
							_tp(L_1186_[2]["CFrame"])
							if L_1_[45]:DistanceFromCharacter(L_1186_[2]["CFrame"]["Position"]) <= 150 then
								MousePos = L_1186_[2]["CFrame"]["Position"]
								Useskills("Melee", "Z")
								wait(.4)
								Useskills("Melee", "X")
								wait(.4)
								Useskills("Melee", "C")
								wait(.4)
								Useskills("Blox Fruit", "Z")
								wait(.4)
								Useskills("Blox Fruit", "X")
								wait(.4)
								Useskills("Blox Fruit", "C")
							end
						until not _G["Prehis_Skills"] or not L_1186_[4]["Enabled"]
					end
				end
			end)
		end
	end
end)
Kaura = L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = "Kill Aura";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1187_arg0)
		local L_1188_ = {}
		L_1188_[2] = L_1187_arg0
		_G["KillAuraFull"] = L_1188_[2]
	end
})
L_1_[53] = 500
L_1_[51] = 2
spawn(function()
	while task["wait"](L_1_[51]) do
		if _G["KillAuraFull"] then
			pcall(function()
				local L_1189_ = {}
				L_1189_[3] = game["Players"]["LocalPlayer"]
				L_1189_[2] = L_1189_[3]["Character"]
				L_1189_[1] = L_1189_[2] and L_1189_[2]:FindFirstChild("HumanoidRootPart")
				if not L_1189_[1] then
					return
				end
				sethiddenproperty(L_1189_[3], "SimulationRadius", math["huge"])
				for L_1190_forvar0, L_1191_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
					local L_1192_ = {}
					L_1192_[1], L_1192_[2] = L_1190_forvar0, L_1191_forvar1
					if L_1192_[2]:FindFirstChild("Humanoid") and L_1192_[2]:FindFirstChild("HumanoidRootPart") then
						local L_1193_ = {}
						L_1193_[1] = (L_1192_[2]["HumanoidRootPart"]["Position"] - L_1189_[1]["Position"])["Magnitude"]
						if L_1193_[1] <= L_1_[53] and L_1192_[2]["Humanoid"]["Health"] > 0 then
							L_1192_[2]["Humanoid"]["Health"] = 0
							L_1192_[2]["HumanoidRootPart"]["CanCollide"] = false
							L_1192_[2]:BreakJoints()
						end
					end
				end
			end)
		end
	end
end)
Vocan = L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Collect Dino Bo",
		"nes"
	}),
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1194_arg0)
		local L_1195_ = {}
		L_1195_[1] = L_1194_arg0
		_G["Prehis_DB"] = L_1195_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Prehis_DB"] then
				if workspace:FindFirstChild("DinoBone") then
					for L_1196_forvar0, L_1197_forvar1 in pairs(workspace:GetChildren()) do
						local L_1198_ = {}
						L_1198_[1], L_1198_[2] = L_1196_forvar0, L_1197_forvar1
						if L_1198_[2]["Name"] == "DinoBone" then
							_tp(L_1198_[2]["CFrame"])
						end
					end
				end
			end
		end)
	end
end)
Vocan = L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Collect Dragon ",
		"Eggs"
	}),
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1199_arg0)
		local L_1200_ = {}
		L_1200_[2] = L_1199_arg0
		_G["Prehis_DE"] = L_1200_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Prehis_DE"] then
				if workspace["Map"]["PrehistoricIsland"]["Core"]["SpawnedDragonEggs"]:FindFirstChild("DragonEgg") then
					_tp((workspace["Map"]["PrehistoricIsland"]["Core"]["SpawnedDragonEggs"]:FindFirstChild("DragonEgg"))["Molten"]["CFrame"])
					fireproximityprompt(workspace["Map"]["PrehistoricIsland"]["Core"]["SpawnedDragonEggs"]["DragonEgg"]["Molten"]["ProximityPrompt"], 30)
				end
			end
		end)
	end
end)
Toggle = L_1_[93]["Prehistoric"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Reset When Comp",
		"lete Volcano"
	}),
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1201_arg0)
		local L_1202_ = {}
		L_1202_[2] = L_1201_arg0
		_G["ResetPH"] = L_1202_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["ResetPH"] then
				local L_1203_ = {}
				L_1203_[1] = workspace["Map"]["PrehistoricIsland"]:FindFirstChild("TrialTeleport")
				if L_1203_[1] and L_1203_[1]:FindFirstChild("TouchInterest") then
					L_1_[45]["Character"]["Humanoid"]["Health"] = 0
				else
					if workspace:FindFirstChild("DinoBone") then
						for L_1204_forvar0, L_1205_forvar1 in pairs(workspace:GetChildren()) do
							local L_1206_ = {}
							L_1206_[2], L_1206_[1] = L_1204_forvar0, L_1205_forvar1
							if L_1206_[1]["Name"] == "DinoBone" then
								_tp(L_1206_[1]["CFrame"])
							end
						end
					end
				end
			end
		end)
	end
end)
L_1_[93]["SeaEvent"]:AddSection({
	L_1_[2]({
		"Sea Event / Setting ",
		"Sail"
	})
})
L_1_[130] = {
	"Beast Hunter",
	"BeastHunter",
	"Guardian",
	"Lantern",
	"Sleigh",
	"PirateGrandBrigade";
	"MarineGrandBrigade",
	"PirateBrigade";
	"MarineBrigade",
	"PirateSloop";
	"MarineSloop",
	"Dinghy"
}
L_1_[89] = {
	"Lv 1";
	"Lv 2";
	"Lv 3",
	"Lv 4",
	"Lv 5",
	"Lv 6",
	"Lv Infinite"
}
L_1_[93]["SeaEvent"]:AddButton({
	["Name"] = L_1_[2]({
		"Remove Lighting Effe",
		"ct"
	}),
	["Callback"] = function()
		(game:GetService("Lighting"))["BaseAtmosphere"]:Destroy()
	end
})
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = "Ship Speed Modifier";
	["Default"] = false;
	["Callback"] = function(L_1207_arg0)
		local L_1208_ = {}
		L_1208_[1] = L_1207_arg0;
		(getgenv())["SpeedBoat"] = L_1208_[1]
	end
});
L_1_["ShipSpeedConn"] = RunSer["Heartbeat"]:Connect(function(rawDt)
	if not (getgenv())["SpeedBoat"] or L_1_["Move"].Closed then return end
	local mv = L_1_["Move"]
	if mv.ActiveTarget or mv.AutoBoatHeight or mv.SafeBoat then return end
	local char = plr["Character"]
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or not hum["Sit"] then return end
	local boat, part = mv:FindMyBoat()
	local seat = hum["SeatPart"]
	if not boat or not part or not seat then return end
	local spd = math.max(tonumber(SetSpeedBoat) or 300, 50)
	for _, s in ipairs(boat:GetDescendants()) do
		if s:IsA("VehicleSeat") then pcall(function() s["MaxSpeed"] = spd end) end
	end
	local throttle = seat:IsA("VehicleSeat") and seat["Throttle"] or 0
	if (getgenv())["AutoPressW"] and throttle == 0 then throttle = 1 end
	if throttle ~= 0 then
		local dt = math.min(tonumber(rawDt) or 0.016, 0.1)
		local look = seat["CFrame"]["LookVector"]
		local flat = Vector3.new(look["X"], 0, look["Z"])
		if flat["Magnitude"] > 0.01 then
			part["CFrame"] = part["CFrame"] + (flat["Unit"] * (spd * dt * (throttle > 0 and 1 or -1)))
		end
	end
	part["AssemblyLinearVelocity"] = Vector3["zero"]
	part["AssemblyAngularVelocity"] = Vector3["zero"]
end)
L_1_[93]["SeaEvent"]:AddSlider({
	["Name"] = "Ship Speed",
	["Min"] = 0,
	["Max"] = 1000;
	["Increment"] = 1;
	["Default"] = 300,
	["Callback"] = function(L_1213_arg0)
		local L_1214_ = {}
		L_1214_[1] = L_1213_arg0
		SetSpeedBoat = L_1214_[1]
	end
})
L_1_[93]["SeaEvent"]:AddSection({ "Sea & Boat Fly (Pvp-And-Sea)" })
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = "Auto Fly To Sea", ["Default"] = false,
	["Callback"] = function(v) L_1_["Move"].AutoFlyToSea = v end
})
L_1_[93]["SeaEvent"]:AddSlider({
	["Name"] = "Sea Fly Speed",
	["Min"] = 100, ["Max"] = 800, ["Default"] = 500,
	["Callback"] = function(v) L_1_["Move"].SeaFlySpeed = tonumber(v) or 500 end
})
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = "Fly To My Boat", ["Default"] = false,
	["Callback"] = function(v) L_1_["Move"].FlyToBoat = v end
})
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = "Auto Boat Height", ["Default"] = false,
	["Callback"] = function(v) L_1_["Move"].AutoBoatHeight = v end
})
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = "Safe Boat (Max 90 X/Z)", ["Default"] = false,
	["Callback"] = function(v) L_1_["Move"].SafeBoat = v end
})
L_1_[93]["SeaEvent"]:AddSlider({
	["Name"] = "Boat/Sea Height",
	["Min"] = 50, ["Max"] = 500, ["Default"] = 200,
	["Callback"] = function(v) L_1_["Move"].BoatTargetHeight = tonumber(v) or 200 end
})
L_1_[93]["SeaEvent"]:AddSlider({
	["Name"] = "Sea Walk Level",
	["Min"] = -10, ["Max"] = 50, ["Default"] = -3,
	["Callback"] = function(v) L_1_["Move"].SeaLevel = tonumber(v) or -3 end
})
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = "Auto Press W",
	["Default"] = false;
	["Callback"] = function(L_1215_arg0)
		local L_1216_ = {}
		L_1216_[1] = L_1215_arg0;
		(getgenv())["AutoPressW"] = L_1216_[1]
	end
})
spawn(function()
	while wait() do
		pcall(function()
			if (getgenv())["AutoPressW"] then
				local L_1217_ = {}
				L_1217_[1] = game["Players"]["LocalPlayer"]["Character"]:WaitForChild("Humanoid")
				if L_1217_[1]["Sit"] == true then
					(game:GetService("VirtualInputManager")):SendKeyEvent(true, "W", false, game)
				end
			end
		end)
	end
end)
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = "No Clip Ship",
	["Default"] = false;
	["Callback"] = function(L_1218_arg0)
		local L_1219_ = {}
		L_1219_[1] = L_1218_arg0;
		(getgenv())["NoClipShip"] = L_1219_[1]
	end
})
spawn(function()
	while wait() do
		pcall(function()
			for L_1220_forvar0, L_1221_forvar1 in pairs((game:GetService("Workspace"))["Boats"]:GetChildren()) do
				local L_1222_ = {}
				L_1222_[1], L_1222_[2] = L_1220_forvar0, L_1221_forvar1
				for L_1223_forvar0, L_1224_forvar1 in pairs(L_1222_[2]:GetDescendants()) do
					local L_1225_ = {}
					L_1225_[1], L_1225_[3] = L_1223_forvar0, L_1224_forvar1
					if L_1225_[3]:IsA("BasePart") then
						if (getgenv())["NoClipShip"] or (getgenv())["FindPrehistoric"] then
							L_1225_[3]["CanCollide"] = false
						else
							L_1225_[3]["CanCollide"] = true
						end
					end
				end
			end
		end)
	end
end)
L_1_[93]["SeaEvent"]:AddSection({
	"Crafting Items"
})
L_1_[93]["SeaEvent"]:AddButton({
	["Name"] = "Craft SharkTooth";
	["Description"] = "";
	["Callback"] = function()
		local L_1226_ = {}
		L_1226_[1] = {
			[1] = "CraftItem";
			[2] = "Craft",
			[3] = "SharkTooth"
		};
		(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_1226_[1]))
	end
})
L_1_[93]["SeaEvent"]:AddButton({
	["Name"] = "Craft TerrorJaw";
	["Description"] = "",
	["Callback"] = function()
		local L_1227_ = {}
		L_1227_[2] = {
			[1] = "CraftItem";
			[2] = "Craft",
			[3] = "TerrorJaw"
		};
		(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_1227_[2]))
	end
})
L_1_[93]["SeaEvent"]:AddButton({
	["Name"] = "Craft SharkAnchor";
	["Description"] = "";
	["Callback"] = function()
		local L_1228_ = {}
		L_1228_[2] = {
			[1] = "CraftItem";
			[2] = "Craft";
			[3] = "SharkAnchor"
		};
		(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_1228_[2]))
	end
})
L_1_[93]["SeaEvent"]:AddButton({
	["Name"] = "Craft LeviathanCrown",
	["Description"] = "",
	["Callback"] = function()
		local L_1229_ = {}
		L_1229_[1] = {
			[1] = "CraftItem";
			[2] = "Craft";
			[3] = "LeviathanCrown"
		};
		(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_1229_[1]))
	end
})
L_1_[93]["SeaEvent"]:AddButton({
	["Name"] = L_1_[2]({
		"Craft LeviathanShiel";
		"d"
	}),
	["Description"] = "";
	["Callback"] = function()
		local L_1230_ = {}
		L_1230_[1] = {
			[1] = "CraftItem";
			[2] = "Craft",
			[3] = "LeviathanShield"
		};
		(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_1230_[1]))
	end
})
L_1_[93]["SeaEvent"]:AddButton({
	["Name"] = "Craft LeviathanBoat";
	["Description"] = "";
	["Callback"] = function()
		local L_1231_ = {}
		L_1231_[1] = {
			[1] = "CraftItem";
			[2] = "Craft",
			[3] = "LeviathanBoat"
		};
		(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_1231_[1]))
	end
})
L_1_[93]["SeaEvent"]:AddButton({
	["Name"] = L_1_[2]({
		"Craft LegendaryScrol";
		"l"
	}),
	["Description"] = "",
	["Callback"] = function()
		local L_1232_ = {}
		L_1232_[2] = {
			[1] = "CraftItem",
			[2] = "Craft";
			[3] = "LegendaryScroll"
		};
		(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_1232_[2]))
	end
})
L_1_[93]["SeaEvent"]:AddButton({
	["Name"] = "Craft MythicalScroll";
	["Description"] = "";
	["Callback"] = function()
		local L_1233_ = {}
		L_1233_[1] = {
			[1] = "CraftItem",
			[2] = "Craft",
			[3] = "MythicalScroll"
		};
		(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_1233_[1]))
	end
})
L_1_[93]["SeaEvent"]:AddSection({
	"Choose Sea Event"
})
Q = L_1_[93]["SeaEvent"]:AddDropdown({
	["Name"] = "Select Boats",
	["Options"] = L_1_[130],
	["Default"] = false;
	["Callback"] = function(L_1234_arg0)
		local L_1235_ = {}
		L_1235_[2] = L_1234_arg0
		_G["SelectedBoat"] = L_1235_[2]
	end
})
L_1_[93]["SeaEvent"]:AddButton({
	["Name"] = "Buy Boats";
	["Description"] = "",
	["Callback"] = function()
		L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BuyBoat", _G["SelectedBoat"])
	end
})
Q = L_1_[93]["SeaEvent"]:AddDropdown({
	["Name"] = "Select Sea Level";
	["Options"] = L_1_[89],
	["Default"] = false;
	["Callback"] = function(L_1236_arg0)
		local L_1237_ = {}
		L_1237_[1] = L_1236_arg0
		_G["DangerSc"] = L_1237_[1]
		if not L_1_["_cbIsInit"] then _G["UserDangerSc"] = L_1237_[1] end
	end
})
Q = L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = "Auto Sail Boat",
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1238_arg0)
		local L_1239_ = {}
		L_1239_[2] = L_1238_arg0
		_G["SailBoats"] = L_1239_[2]
		if not L_1_["_cbIsInit"] then L_1_["SeaUserFlags"]["SailBoats"] = (L_1239_[2] == true) end
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			local mv = L_1_["Move"]
			local myBoat = mv:FindMyBoat()
			local sailing = _G["SailBoats"] or _G["Prehis_Find"] or _G["FindMirage"] or _G["SailBoat_Hydra"] or _G["AutofindKitIs"]
			if myBoat then
				if sailing then
					mv._noclipBoat = myBoat
					for _, bp in ipairs(myBoat:GetDescendants()) do
						if bp:IsA("BasePart") then bp["CanCollide"] = false end
					end
				elseif mv._noclipBoat == myBoat then
					mv._noclipBoat = nil
					for _, bp in ipairs(myBoat:GetDescendants()) do
						if bp:IsA("BasePart") then bp["CanCollide"] = true end
					end
				end
			end
		end)
	end
end)
L_1_[93]["SeaEvent"]:AddSection({
	"Entity Sea Event"
})
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = "Auto Shark";
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1249_arg0)
		local L_1250_ = {}
		L_1250_[1] = L_1249_arg0
		_G["Shark"] = L_1250_[1]
		if not L_1_["_cbIsInit"] then L_1_["SeaUserFlags"]["Shark"] = (L_1250_[1] == true) end
	end
})
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = "Auto Piranha",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1251_arg0)
		local L_1252_ = {}
		L_1252_[2] = L_1251_arg0
		_G["Piranha"] = L_1252_[2]
		if not L_1_["_cbIsInit"] then L_1_["SeaUserFlags"]["Piranha"] = (L_1252_[2] == true) end
	end
})
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = "Auto Terror Shark";
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1253_arg0)
		local L_1254_ = {}
		L_1254_[1] = L_1253_arg0
		_G["TerrorShark"] = L_1254_[1]
		if not L_1_["_cbIsInit"] then L_1_["SeaUserFlags"]["TerrorShark"] = (L_1254_[1] == true) end
	end
})
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Fish Crew Membe";
		"r"
	}),
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1255_arg0)
		local L_1256_ = {}
		L_1256_[1] = L_1255_arg0
		_G["MobCrew"] = L_1256_[1]
		if not L_1_["_cbIsInit"] then L_1_["SeaUserFlags"]["MobCrew"] = (L_1256_[1] == true) end
	end
})
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Haunted Crew Me",
		"mber"
	});
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1257_arg0)
		local L_1258_ = {}
		L_1258_[1] = L_1257_arg0
		_G["HCM"] = L_1258_[1]
		if not L_1_["_cbIsInit"] then L_1_["SeaUserFlags"]["HCM"] = (L_1258_[1] == true) end
	end
})
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Attack PirateGr";
		"andBrigade"
	}),
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1259_arg0)
		local L_1260_ = {}
		L_1260_[2] = L_1259_arg0
		_G["PGB"] = L_1260_[2]
		if not L_1_["_cbIsInit"] then L_1_["SeaUserFlags"]["PGB"] = (L_1260_[2] == true) end
	end
})
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Attack Fish Boa",
		"t"
	});
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1261_arg0)
		local L_1262_ = {}
		L_1262_[2] = L_1261_arg0
		_G["FishBoat"] = L_1262_[2]
		if not L_1_["_cbIsInit"] then L_1_["SeaUserFlags"]["FishBoat"] = (L_1262_[2] == true) end
	end
})
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Attack Sea Beas";
		"t"
	});
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1263_arg0)
		local L_1264_ = {}
		L_1264_[1] = L_1263_arg0
		_G["SeaBeast1"] = L_1264_[1]
		if not L_1_["_cbIsInit"] then L_1_["SeaUserFlags"]["SeaBeast1"] = (L_1264_[1] == true) end
	end
})
-- ===================== NEXUS SEA ENGINE (v3.3) =====================
-- Non-blocking boat + sea-event state machine (Redz SeaManager + blox-fast-farm v4623 mechanics):
--   BUY_BOAT -> BOARD (AllowSit + seat:Sit) -> SAIL (PivotTo whole boat) -> FIGHT -> DODGE
-- Combines 4 independent attack signals (dive Y, non-looped windup animation, charge velocity,
-- leap Y/vel.Y) + _WorldOrigin TerrorSkills FX, holds casts while Sea Beast is submerged,
-- grows sea hitbox locally to 60^3 (restored on stop), and lifts own boat out of harm's way.

if _G["AutoSeaSail"] == nil then _G["AutoSeaSail"] = true end
if _G["AutoSeaSkills"] == nil then _G["AutoSeaSkills"] = true end
if _G["DodgeShark"] == nil then _G["DodgeShark"] = true end
if _G["SafeSail"] == nil then _G["SafeSail"] = true end
if _G["LiftBoatInFight"] == nil then _G["LiftBoatInFight"] = true end
if not _G["SelectedBoat"] or _G["SelectedBoat"] == "" or _G["SelectedBoat"] == false then _G["SelectedBoat"] = "Beast Hunter" end
if not _G["DangerSc"] or _G["DangerSc"] == "" or _G["DangerSc"] == false then _G["DangerSc"] = "Lv 4" end
_G["SeaFarmHeight"] = L_1_["Num"](_G["SeaFarmHeight"], 30)
_G["TerrorDodgeSeaY"] = L_1_["Num"](_G["TerrorDodgeSeaY"], 55)
_G["TerrorDodgeOffset"] = L_1_["Num"](_G["TerrorDodgeOffset"], 90)
_G["TerrorDiveY"] = L_1_["Num"](_G["TerrorDiveY"], -3)
_G["BeastHeight"] = L_1_["Num"](_G["BeastHeight"], 70)

L_1_["SeaStatus"] = "Idle"
L_1_["SeaTarget"] = nil
L_1_["SeaDodgeReason"] = nil

local SeaTab = L_1_[93]["SeaEvent"]
SeaTab:AddSection({ "Sea Combat & Dodge Settings (v3.3)" })
SeaStatusPara = SeaTab:AddParagraph({ ["Title"] = "Sea Event Status", ["Content"] = "Idle" })
SeaTab:AddToggle({
	["Name"] = "Auto Buy & Sail Boat (Sea Events)",
	["Description"] = "Automatically buys a boat at nearest dock, boards it and sails to Sea Level when no sea target is alive",
	["Default"] = true,
	["Callback"] = function(v) _G["AutoSeaSail"] = v end,
})
SeaTab:AddToggle({
	["Name"] = "Auto Sea Skills (Z X C V)",
	["Description"] = "Cycles Fruit / Melee / Sword / Gun every 2s and casts mastery-unlocked skills aimed at the target",
	["Default"] = true,
	["Callback"] = function(v) _G["AutoSeaSkills"] = v end,
})
SeaTab:AddToggle({
	["Name"] = "Dodge Terrorshark Skills & Dive",
	["Description"] = "Flies up when Terrorshark dives, winds up an animation, charges, leaps, or spawns SpinSlash FX",
	["Default"] = true,
	["Callback"] = function(v) _G["DodgeShark"] = v end,
})
SeaTab:AddToggle({
	["Name"] = "Orbit Around Sea Target",
	["Description"] = "OFF = hover directly above target X/Z (Y + n); ON = 35-stud circle around it",
	["Default"] = false,
	["Callback"] = function(v) _G["SeaOrbit"] = v end,
})
SeaTab:AddToggle({
	["Name"] = "Lift Own Boat While Fighting",
	["Description"] = "Keeps your boat above the waves during fights so sharks/ship raids cannot sink it",
	["Default"] = true,
	["Callback"] = function(v) _G["LiftBoatInFight"] = v end,
})
SeaTab:AddSlider({
	["Name"] = "Sea Farm Height (Y + n)", ["Min"] = 10, ["Max"] = 80, ["Increment"] = 1, ["Default"] = 30,
	["Callback"] = function(v) _G["SeaFarmHeight"] = L_1_["Num"](v, 30) end,
})
SeaTab:AddSlider({
	["Name"] = "Terror Dodge Height (above sea)", ["Min"] = 30, ["Max"] = 150, ["Increment"] = 5, ["Default"] = 55,
	["Callback"] = function(v) _G["TerrorDodgeSeaY"] = L_1_["Num"](v, 55) end,
})
SeaTab:AddSlider({
	["Name"] = "Min Height Above Diving Shark", ["Min"] = 40, ["Max"] = 200, ["Increment"] = 5, ["Default"] = 90,
	["Callback"] = function(v) _G["TerrorDodgeOffset"] = L_1_["Num"](v, 90) end,
})
SeaTab:AddSlider({
	["Name"] = "Dive Detect Y (below surface)", ["Min"] = -20, ["Max"] = -1, ["Increment"] = 1, ["Default"] = -3,
	["Callback"] = function(v) _G["TerrorDiveY"] = L_1_["Num"](v, -3) end,
})
SeaTab:AddSlider({
	["Name"] = "Sea Beast Hover Height", ["Min"] = 40, ["Max"] = 200, ["Increment"] = 5, ["Default"] = 70,
	["Callback"] = function(v) _G["BeastHeight"] = L_1_["Num"](v, 70) end,
})

task["spawn"](function()
	local mv = L_1_["Move"]
	local TERROR_FX = {
		"FinalSpinAttachment", "GroundExplosionSplashStart", "SpinSlash", "SpinSlash3", "SpinSlash4",
	}
	local SEA_ENTITY_FLAGS = {
		"Shark", "Piranha", "TerrorShark", "MobCrew", "HCM", "PGB", "FishBoat", "SeaBeast1", "Leviathan1",
	}
	local seenTracks = setmetatable({}, { __mode = "k" })
	local st = {
		buyIdx = 1, lastBuyAt = 0, buyList = nil,
		lastSitAt = 0, lastFxScan = 0, fxNear = false,
		dodgeUntil = 0, isDiving = false, lastDodgeWhy = nil,
		orbitAngle = 0, orbitDir = 1, orbitFlipAt = 0,
		patrolIdx = 1, lastBoatLift = 0, lastUiAt = 0,
	}

	-- Authoritative UI flags: background quest cleanups (Dojoo / DragoV3) write _G[...] = false
	-- when they finish; that must NEVER silently turn off a toggle the user enabled in the UI.
	L_1_["SeaUserFlags"] = L_1_["SeaUserFlags"] or {}
	local function seaOn(name)
		local u = L_1_["SeaUserFlags"][name]
		if u ~= nil then return u end
		return _G[name] == true
	end
	L_1_["SeaFlagOn"] = seaOn

	local function anyEntityOn()
		for _, f in ipairs(SEA_ENTITY_FLAGS) do
			if seaOn(f) then return true end
		end
		return false
	end

	local function anySeaWork()
		return seaOn("SailBoats") or (_G["AutoSeaSail"] ~= false and anyEntityOn())
	end

	local function classifyEnemy(m)
		local nm = tostring(m["Name"])
		local low = string["lower"](nm)
		if string["find"](low, "terrorshark", 1, true) then
			return seaOn("TerrorShark") and "shark" or nil, "Terrorshark"
		end
		if nm == "Shark" then return seaOn("Shark") and "fish" or nil, "Shark" end
		if nm == "Piranha" then return seaOn("Piranha") and "fish" or nil, "Piranha" end
		if nm == "Fish Crew Member" then return seaOn("MobCrew") and "crew" or nil, nm end
		if nm == "Haunted Crew Member" then return seaOn("HCM") and "crew" or nil, nm end
		if m:GetAttribute("IsBoat") or m:FindFirstChild("VehicleSeat") or m:FindFirstChild("Engine") then
			if nm == "FishBoat" or nm == "GhostShip" then
				return (seaOn("FishBoat") or seaOn("PGB")) and "boat" or nil, nm
			end
			if nm == "PirateBrigade" or nm == "PirateGrandBrigade" then
				return seaOn("PGB") and "boat" or nil, nm
			end
		end
		return nil, nm
	end

	local function findNearestSeaTarget(refPos)
		local best, bestD = nil, math["huge"]
		local enemies = workspace:FindFirstChild("Enemies")
		if enemies then
			for _, m in ipairs(enemies:GetChildren()) do
				if m:IsA("Model") then
					local cls, label = classifyEnemy(m)
					if cls then
						local root = L_1_["GetEnemyRoot"](m)
						local hp, maxhp = L_1_["GetEnemyHP"](m)
						if root and hp > 0 then
							local d = (root["Position"] - refPos)["Magnitude"]
							if d <= 6000 and d < bestD then
								bestD = d
								best = { model = m, root = root, cls = cls, label = label, hp = hp, maxhp = maxhp, dist = d }
							end
						end
					end
				end
			end
		end
		local sbs = workspace:FindFirstChild("SeaBeasts")
		if sbs then
			for _, m in ipairs(sbs:GetChildren()) do
				if m:IsA("Model") then
					local low = string["lower"](tostring(m["Name"]))
					local isLevi = string["find"](low, "leviathan", 1, true) ~= nil or m:FindFirstChild("Leviathan Segment") ~= nil
					local allowed = (isLevi and seaOn("Leviathan1")) or ((not isLevi) and seaOn("SeaBeast1"))
					if isLevi and m:GetAttribute("HealthEnabled") == false and not m:FindFirstChild("Leviathan Segment") then
						allowed = false
					end
					if allowed then
						local root = m:FindFirstChild("Leviathan Segment") or L_1_["GetEnemyRoot"](m)
						local hp, maxhp = L_1_["GetEnemyHP"](m)
						if root and hp > 0 then
							local d = (root["Position"] - refPos)["Magnitude"]
							if d <= 6000 and d < bestD then
								bestD = d
								best = { model = m, root = root, cls = isLevi and "leviathan" or "beast", label = isLevi and "Leviathan" or "Sea Beast", hp = hp, maxhp = maxhp, dist = d }
							end
						end
					end
				end
			end
		end
		return best
	end

	local function unwantedThreatNear(boatPos)
		local enemies = workspace:FindFirstChild("Enemies")
		if not enemies then return false end
		for _, m in ipairs(enemies:GetChildren()) do
			if m:IsA("Model") then
				local cls = classifyEnemy(m)
				if not cls then
					local nm = tostring(m["Name"])
					local low = string["lower"](nm)
					local threat = string["find"](low, "terrorshark", 1, true)
						or nm == "FishBoat" or nm == "PirateBrigade" or nm == "PirateGrandBrigade" or nm == "GhostShip"
					if threat then
						local root = L_1_["GetEnemyRoot"](m)
						local hp = L_1_["GetEnemyHP"](m)
						if root and hp > 0 and (root["Position"] - boatPos)["Magnitude"] <= 700 then return true end
					end
				end
			end
		end
		return false
	end

	local function nearestDockCF(pos)
		if World2 then return CFrame["new"](94, 10, 2951) end
		local tiki = Vector3["new"](-16928.9, 7.8, 434.6)
		local port = Vector3["new"](-6123, 16, -2247)
		if (pos - tiki)["Magnitude"] <= (pos - port)["Magnitude"] then
			return CFrame["new"](tiki)
		end
		return CFrame["new"](port)
	end

	local function buildBuyList()
		local out, seen = {}, {}
		local sel = tostring(_G["SelectedBoat"] or "Beast Hunter")
		local alt = string["find"](sel, " ", 1, true) and string["gsub"](sel, " ", "") or (sel == "BeastHunter" and "Beast Hunter" or sel)
		for _, n in ipairs({ sel, alt, "Beast Hunter", "BeastHunter", "Guardian", "Lantern", "Sleigh", "PirateGrandBrigade", "MarineGrandBrigade", "PirateBrigade", "MarineBrigade", "PirateSloop", "Dinghy" }) do
			if type(n) == "string" and n ~= "" and not seen[n] then
				seen[n] = true
				table["insert"](out, n)
			end
		end
		return out
	end

	local function zoneCF(boatPos, seaY)
		local lv = tostring(_G["UserDangerSc"] or _G["DangerSc"] or "Lv 4")
		local zones = {
			["Lv 1"] = Vector3["new"](-21998.4, seaY + 3, -682.3),
			["Lv 2"] = Vector3["new"](-26779.5, seaY + 3, -822.9),
			["Lv 3"] = Vector3["new"](-31172.0, seaY + 3, -2256.9),
			["Lv 4"] = Vector3["new"](-34054.7, seaY + 3, -2560.1),
			["Lv 5"] = Vector3["new"](-38887.6, seaY + 3, -2163.0),
			["Lv 6"] = Vector3["new"](-44541.8, seaY + 3, -1244.9),
		}
		local center = zones[lv]
		if center then
			if (boatPos - center)["Magnitude"] <= 220 then
				-- Hold inside the chosen danger zone instead of drifting into deeper danger levels.
				local a = os.clock() * 0.08
				return CFrame["new"](center["X"] + math["cos"](a) * 90, seaY + 3, center["Z"] + math["sin"](a) * 90), true
			end
			return CFrame["new"](center), false
		end
		-- Lv Infinite: patrol a triangle deep in Danger 6 west of Tiki
		local tri = {
			Vector3["new"](-46000, seaY + 3, -1500),
			Vector3["new"](-48000, seaY + 3, 2000),
			Vector3["new"](-44000, seaY + 3, 4000),
		}
		local goal = tri[st.patrolIdx]
		if (boatPos - goal)["Magnitude"] <= 250 then
			st.patrolIdx = (st.patrolIdx % #tri) + 1
			goal = tri[st.patrolIdx]
		end
		return CFrame["new"](goal), false
	end

	local function checkAttackSignals(tgt, myPos, seaY, now)
		local root = tgt.root
		local pos = root["Position"]
		local vel = Vector3["zero"]
		pcall(function() vel = root["AssemblyLinearVelocity"] or Vector3["zero"] end)
		local why = nil
		-- 1. Wind-up animation: a newly playing NON-looped AnimationTrack on the creature
		local anim = tgt.model:FindFirstChildWhichIsA("Animator", true)
		if anim then
			local ok, tracks = pcall(function() return anim:GetPlayingAnimationTracks() end)
			if ok and type(tracks) == "table" then
				local seen = seenTracks[tgt.model]
				if not seen then seen = setmetatable({}, { __mode = "k" }) seenTracks[tgt.model] = seen end
				for _, tr in ipairs(tracks) do
					if not seen[tr] then
						seen[tr] = true
						local looped = true
						pcall(function() looped = tr["Looped"] end)
						if not looped then why = "windup anim" break end
					end
				end
			end
		end
		-- 2. Super Charge: flat speed > 60 studs/s heading toward the player
		local fv = Vector3["new"](vel["X"], 0, vel["Z"])
		if not why and fv["Magnitude"] > 60 then
			local to = Vector3["new"](myPos["X"] - pos["X"], 0, myPos["Z"] - pos["Z"])
			if to["Magnitude"] > 1 and fv["Unit"]:Dot(to["Unit"]) > 0.6 then why = "charge" end
		end
		-- 3. Typhoon Splash leap: above water + 10 and rising fast
		if not why and pos["Y"] > seaY + 10 and vel["Y"] > 20 then why = "leap" end
		-- 4. Redz _WorldOrigin TerrorSkills FX within 100 studs (scanned at 5 Hz)
		if now - st.lastFxScan >= 0.2 then
			st.lastFxScan = now
			st.fxNear = false
			local wo = workspace:FindFirstChild("_WorldOrigin")
			if wo then
				for _, fxName in ipairs(TERROR_FX) do
					local fx = wo:FindFirstChild(fxName)
					if fx then
						local okP, fxPos = pcall(function() return fx["Position"] or fx["WorldPosition"] end)
						if okP and typeof(fxPos) == "Vector3" and (fxPos - pos)["Magnitude"] <= 100 then
							st.fxNear = true
							break
						end
					end
				end
			end
		end
		if not why and st.fxNear then why = "SpinSlash FX" end
		-- 5. Dive hysteresis (NON-overlapping): enter below seaY + DiveY, exit only at >= seaY - 0.5
		if tgt.cls == "shark" then
			if pos["Y"] < seaY + (L_1_["Num"](_G["TerrorDiveY"], -3)) then
				st.isDiving = true
			elseif pos["Y"] >= seaY - 0.5 then
				st.isDiving = false
			end
		else
			st.isDiving = false
		end
		if why then
			st.dodgeUntil = now + 1.2
			st.lastDodgeWhy = why
		end
		if st.isDiving then st.lastDodgeWhy = "diving" end
		return st.isDiving or (now < st.dodgeUntil), st.lastDodgeWhy
	end

	L_1_["_seaDebug"] = {
		state = st,
		checkAttackSignals = checkAttackSignals,
		findNearestSeaTarget = findNearestSeaTarget,
		classifyEnemy = classifyEnemy,
		nearestDockCF = nearestDockCF,
		buildBuyList = buildBuyList,
		zoneCF = zoneCF,
	}

	while task["wait"](0.1) do
		if not anySeaWork() then
			if L_1_["SeaTarget"] or L_1_["SeaStatus"] ~= "Idle" then
				L_1_["SeaTarget"] = nil
				L_1_["SeaStatus"] = "Idle"
				L_1_["SeaDodgeReason"] = nil
				st.isDiving, st.dodgeUntil, st.buyList, st.buyIdx = false, 0, nil, 1
				mv.AllowSit = false
				if mv._seaLift then mv.AutoBoatHeight = false mv._seaLift = nil end
				L_1_["ShrinkHitbox"]()
			end
			continue
		end
		pcall(function()
			local char = plr["Character"]
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not hrp or not hum or hum["Health"] <= 0 then return end
			local myPos = hrp["Position"]
			local seaY = L_1_["GetSeaSurfaceY"]()
			local now = os.clock()
			local boat, boatPart = mv:FindMyBoat()
			local refPos = (boatPart and hum["Sit"]) and boatPart["Position"] or myPos
			local tgt = findNearestSeaTarget(refPos)
			L_1_["SeaTarget"] = tgt and tgt.model or nil

			if tgt then
				mv.AllowSit = false
				if mv._seaLift then mv.AutoBoatHeight = false mv._seaLift = nil end
				-- Leave seat cleanly before flying (StepToCFrame breaks SeatWeld on frame 1)
				if hum["Sit"] or hum["SeatPart"] ~= nil then
					L_1_["SeaStatus"] = "Unseating to engage " .. tostring(tgt.label)
					hum["Sit"] = false
					pcall(function() hum:ChangeState(Enum["HumanoidStateType"]["Jumping"]) end)
					return
				end
				-- Keep our boat parked above the waves nearby so nothing sinks it mid-fight
				if boat and boatPart and _G["LiftBoatInFight"] ~= false and now - st.lastBoatLift >= 0.5 then
					st.lastBoatLift = now
					if boatPart["Position"]["Y"] < seaY + 45 then
						pcall(function()
							local bpCF = boatPart["CFrame"]
							local newRootCF = CFrame["new"](bpCF["X"], seaY + 60, bpCF["Z"]) * bpCF["Rotation"]
							boat:PivotTo(newRootCF * bpCF:Inverse() * boat:GetPivot())
						end)
					end
				end

				local root = tgt.root
				local rpos = root["Position"]
				local h = L_1_["Num"](_G["SeaFarmHeight"], 30)
				local dodging, why = false, nil
				local allowCast = true
				local goalPos

				if tgt.cls == "shark" or tgt.cls == "fish" then
					L_1_["GrowHitbox"](root, 60)
					if _G["DodgeShark"] ~= false then
						dodging, why = checkAttackSignals(tgt, myPos, seaY, now)
					else
						st.isDiving = false
					end
					local baseY = math["max"](seaY + 6, rpos["Y"] + h)
					if dodging and tgt.cls == "shark" then
						baseY = math["max"](seaY + (L_1_["Num"](_G["TerrorDodgeSeaY"], 55)), rpos["Y"] + (L_1_["Num"](_G["TerrorDodgeOffset"], 90)))
					end
					-- Deep underwater (>12 studs): unhittable window -> hold skill casts until it rises
					if rpos["Y"] < seaY - 12 then allowCast = false end
					goalPos = Vector3["new"](rpos["X"], baseY, rpos["Z"])
				elseif tgt.cls == "beast" or tgt.cls == "leviathan" then
					L_1_["GrowHitbox"](root, 60)
					local bh = L_1_["Num"](_G["BeastHeight"], 70)
					local submerged = (tgt.cls == "beast") and (rpos["Y"] < seaY - 8)
					if submerged then
						allowCast = false
						dodging, why = true, "beast submerged (waiting)"
					end
					goalPos = Vector3["new"](rpos["X"], math["max"](seaY + bh, rpos["Y"] + 35), rpos["Z"])
				elseif tgt.cls == "boat" then
					L_1_["GrowHitbox"](root, 60)
					-- FIX: old code hovered at -50 BELOW engine (underwater); hover +30 ABOVE deck
					goalPos = Vector3["new"](rpos["X"], math["max"](seaY + 25, rpos["Y"] + 30), rpos["Z"])
				else -- crew member
					L_1_["ShrinkHitbox"]()
					h = L_1_["Num"](_G["FarmDistanceY"], 20)
					goalPos = rpos + Vector3["new"](0, h, 0)
				end

				if _G["SeaOrbit"] and tgt.cls ~= "crew" then
					if now >= st.orbitFlipAt then
						st.orbitDir = -st.orbitDir
						st.orbitFlipAt = now + 1.5 + math["random"]() * 1.5
					end
					local rOrb = (tgt.cls == "beast" or tgt.cls == "leviathan") and 50 or 30
					st.orbitAngle = (st.orbitAngle or 0) + st.orbitDir * 1.2
					goalPos = Vector3["new"](rpos["X"] + math["cos"](st.orbitAngle) * rOrb, goalPos["Y"], rpos["Z"] + math["sin"](st.orbitAngle) * rOrb)
				end

				L_1_["SeaDodgeReason"] = dodging and why or nil
				local distFlat = (Vector3["new"](myPos["X"], 0, myPos["Z"]) - Vector3["new"](rpos["X"], 0, rpos["Z"]))["Magnitude"]
				local faceCF = (distFlat > 0.5) and CFrame["lookAt"](goalPos, rpos) or (CFrame["new"](goalPos) * CFrame["Angles"](-math["pi"] / 2, 0, 0))
				mv.ArriveDist = 3
				L_1_["SetAimTarget"](rpos, root)
				_tp(faceCF, true)

				if tgt.cls == "crew" then
					EquipWeapon(_G["SelectWeapon"])
					if not char:FindFirstChildOfClass("Tool") then L_1_["EnsureAnyWeapon"]() end
				end
				L_1_["SeaSkillCaster"](rpos, allowCast)
				if not _G["Seriality"] and allowCast and type(AttackNoCoolDown) == "function" then
					pcall(AttackNoCoolDown)
				end

				local modeTxt = dodging and ("DODGE (" .. tostring(why) .. ")") or "ATTACK"
				L_1_["SeaStatus"] = string.format("%s %s [HP %d/%d] | hover Y=%.0f (sea %.1f)", modeTxt, tostring(tgt.label), math["floor"](tgt.hp), math["floor"](tgt.maxhp), goalPos["Y"], seaY)
			else
				-- No alive enabled target: boat lifecycle (buy -> board -> sail)
				st.isDiving, st.dodgeUntil = false, 0
				L_1_["SeaDodgeReason"] = nil
				L_1_["ShrinkHitbox"]()
				if not World3 and not World2 then
					L_1_["SeaStatus"] = "Sea Events require Sea 2 / Sea 3"
					return
				end
				if not boat then
					mv.AllowSit = false
					local dockCF = nearestDockCF(myPos)
					local distDock = (myPos - dockCF["Position"])["Magnitude"]
					if distDock > 9 then
						st.buyList, st.buyIdx = nil, 1
						mv.ArriveDist = 4
						L_1_["SeaStatus"] = string.format("Flying to Boat Dealer (%.0f m)", distDock)
						_tp(dockCF * CFrame["new"](0, 4, 0), true)
					else
						if not st.buyList then st.buyList = buildBuyList() st.buyIdx = 1 end
						if now - st.lastBuyAt >= 1.4 then
							st.lastBuyAt = now
							local name = st.buyList[st.buyIdx]
							if name then
								L_1_["SeaStatus"] = "Buying boat: " .. tostring(name)
								pcall(function()
									replicated["Remotes"]["CommF_"]:InvokeServer("BuyBoat", name)
								end)
								st.buyIdx = (st.buyIdx % #st.buyList) + 1
							end
						else
							L_1_["SeaStatus"] = "Waiting for boat spawn..."
						end
						if mv.ActiveTarget then mv:StopFlight("At boat dealer") end
					end
				else
					st.buyList, st.buyIdx = nil, 1
					local seat = boat:FindFirstChildWhichIsA("VehicleSeat", true)
					if not seat then
						L_1_["SeaStatus"] = "Owned boat has no VehicleSeat (" .. tostring(boat["Name"]) .. ")"
						return
					end
					local seatedHere = hum["Sit"] and hum["SeatPart"] and hum["SeatPart"]:IsDescendantOf(boat)
					if not seatedHere then
						local dSeat = (myPos - seat["Position"])["Magnitude"]
						mv.AllowSit = true
						mv.ArriveDist = 3
						L_1_["SeaStatus"] = string.format("Boarding %s (%.0f m)", tostring(boat["Name"]), dSeat)
						_tp(seat["CFrame"] * CFrame["new"](0, 3, 0), true)
						if dSeat <= 40 and now - st.lastSitAt >= 0.4 then
							st.lastSitAt = now
							pcall(function() seat:Sit(hum) end)
						end
					else
						mv.AllowSit = false
						local bpos = boatPart and boatPart["Position"] or seat["Position"]
						local goal, holding = zoneCF(bpos, seaY)
						if _G["SafeSail"] ~= false and unwantedThreatNear(bpos) then
							mv.AutoBoatHeight = true
							mv._seaLift = true
						elseif mv._seaLift then
							mv.AutoBoatHeight = false
							mv._seaLift = nil
						end
						mv.ArriveDist = 5
						local danger = tonumber(plr:GetAttribute("DangerLevel")) or 0
						L_1_["SeaStatus"] = string.format("Sailing %s -> %s%s | Danger=%d", tostring(boat["Name"]), tostring(_G["UserDangerSc"] or _G["DangerSc"] or "Lv 4"), holding and " (holding zone)" or "", danger)
						_tp(goal, true)
					end
				end
			end

			if now - st.lastUiAt >= 0.4 then
				st.lastUiAt = now
				pcall(function()
					local danger = tonumber(plr:GetAttribute("DangerLevel")) or 0
					local boatTxt = boat and (tostring(boat["Name"]) .. " (" .. math["floor"](L_1_["GetEnemyHP"](boat)) .. " HP)") or "None"
					SeaStatusPara:SetDesc(tostring(L_1_["SeaStatus"]) .. "\nBoat: " .. boatTxt .. " | Danger Level: " .. tostring(danger))
				end)
			end
		end)
	end
end)
-- =================== END NEXUS SEA ENGINE ===================

L_1_[93]["SeaEvent"]:AddSection({
	L_1_[2]({
		"Kitsune Island / Eve";
		"nt"
	})
})
Check_Kitsu = L_1_[93]["SeaEvent"]:AddParagraph({
	["Title"] = L_1_[2]({
		" Kitsune Island Stat",
		"us "
	}),
	["Content"] = ""
})
spawn(function()
	while wait(.2) do
		if workspace["Map"]:FindFirstChild("KitsuneIsland") or workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Kitsune Island") then
			Check_Kitsu:SetDesc(L_1_[2]({
				" Kitsune Island : Tr";
				"ue"
			}))
		else
			Check_Kitsu:SetDesc(L_1_[2]({
				" Kitsune Island : Fa",
				"lse"
			}))
		end
	end
end)
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Find Kitsune Is",
		"land"
	}),
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1297_arg0)
		local L_1298_ = {}
		L_1298_[1] = L_1297_arg0
		_G["AutofindKitIs"] = L_1298_[1]
	end
})
spawn(function()
	while wait() do
		if _G["AutofindKitIs"] then
			pcall(function()
				if not workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Kitsune Island", true) then
					local L_1299_ = {}
					L_1299_[2] = CheckBoat()
					if not L_1299_[2] then
						local L_1300_ = {}
						L_1300_[1] = CFrame["new"](-16927.451, 9.086, 433.864)
						TeleportToTarget(L_1300_[1])
						if (L_1300_[1]["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 10 then
							L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BuyBoat", _G["SelectedBoat"])
						end
					else
						if L_1_[45]["Character"]["Humanoid"]["Sit"] == false then
							local L_1301_ = {}
							L_1301_[1] = L_1299_[2]["VehicleSeat"]["CFrame"] * CFrame["new"](0, 1, 0)
							_tp(L_1301_[1])
						else
							local L_1302_ = {}
							L_1302_[2] = CFrame["new"](-10000000, 31, 37016.25)
							repeat
								wait()
								if CheckEnemiesBoat() or CheckTerrorShark() or CheckPirateGrandBrigade() then
									_tp(CFrame["new"](-10000000, 150, 37016.25))
								else
									_tp(CFrame["new"](-10000000, 31, 37016.25))
								end
							until not _G["AutofindKitIs"] or (L_1302_[2]["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 10 or workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Kitsune Island") or L_1_[45]["Character"]["Humanoid"]["Sit"] == false
							L_1_[45]["Character"]["Humanoid"]["Sit"] = false
						end
					end
				else
					_tp((workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Kitsune Island"))["CFrame"] * CFrame["new"](0, 500, 0))
				end
			end)
		end
	end
end)
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Teleport to Shr",
		"ine Actived"
	}),
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1303_arg0)
		local L_1304_ = {}
		L_1304_[1] = L_1303_arg0
		_G["tweenShrine"] = L_1304_[1]
	end
})
task["spawn"](function()
	while task["wait"](0.15) do
		if _G["tweenShrine"] then
			pcall(function()
				local isl = workspace["Map"]:FindFirstChild("KitsuneIsland")
				local loc = workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Kitsune Island")
				local shrine = isl and (isl:FindFirstChild("ShrineActive", true) or isl:FindFirstChild("KitsuneShrine", true))
				if shrine then
					local hrp = plr["Character"] and plr["Character"]:FindFirstChild("HumanoidRootPart")
					if hrp and not L_1_["NearPos"](hrp["Position"], shrine:GetPivot()["Position"], 200) then
						_tp(shrine:GetPivot() * CFrame["new"](0, 8, 8), true)
					else
						local net = replicated["Modules"]["Net"]:FindFirstChild("RE/TouchKitsuneStatue")
						if net and os.clock() - (L_1_["_lastKitTouch"] or 0) >= 1 then
							L_1_["_lastKitTouch"] = os.clock()
							net:FireServer()
						end
					end
				elseif loc then
					_tp(loc["CFrame"] * CFrame["new"](0, 300, 0), true)
				end
			end)
		end
		if _G["Collect_Ember"] then
			pcall(function()
				-- Was workspace:WaitForChild("EmberTemplate") with NO timeout -> froze thread forever!
				local ember = workspace:FindFirstChild("AttachedAzureEmber") or workspace:FindFirstChild("EmberTemplate")
				local epart = ember and (ember:FindFirstChild("Part") or ember:FindFirstChildWhichIsA("BasePart", true))
				if epart then
					L_1_["Move"].ArriveDist = 1.5
					_tp(epart["CFrame"], true)
				else
					local loc = workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Kitsune Island")
					if loc then _tp(loc["CFrame"] * CFrame["new"](0, 200, 0), true) end
				end
			end)
		end
		if _G["Trade_Ember"] then
			pcall(function()
				if os.clock() - (L_1_["_lastKitPray"] or 0) < 2 then return end
				L_1_["_lastKitPray"] = os.clock()
				local isl = workspace["Map"]:FindFirstChild("KitsuneIsland")
				local shrine = isl and (isl:FindFirstChild("ShrineActive", true) or isl:FindFirstChild("KitsuneShrine", true))
				if shrine then
					local cf = shrine:GetPivot()
					if L_1_["NearPos"](plr["Character"]["HumanoidRootPart"]["Position"], cf["Position"], 30) then
						replicated["Modules"]["Net"]["RF/KitsuneStatuePray"]:InvokeServer()
					else
						_tp(cf * CFrame["new"](0, 5, 6), true)
					end
				end
			end)
		end
	end
end)
L_1_[93]["SeaEvent"]:AddButton({
	["Name"] = "Trade Items Azure";
	["Description"] = "",
	["Callback"] = function()
		(L_1_[18]["Modules"]["Net"]:FindFirstChild("RF/KitsuneStatuePray")):InvokeServer()
	end
})
L_1_[93]["SeaEvent"]:AddButton({
	["Name"] = L_1_[2]({
		"Talk with kitsune st",
		"atue"
	}),
	["Description"] = "";
	["Callback"] = function()
		(L_1_[18]["Modules"]["Net"]:FindFirstChild(L_1_[2]({
			"RE/TouchKitsuneStatu",
			"e"
		}))):FireServer()
	end
})
L_1_[93]["SeaEvent"]:AddSection({
	L_1_[2]({
		"Frozen Dimension Eve";
		"nt"
	})
})
FloD = L_1_[93]["SeaEvent"]:AddParagraph({
	["Title"] = "Frozen Dimension Status";
	["Content"] = ""
})
spawn(function()
	while wait(1) do
		pcall(function()
			if workspace["_WorldOrigin"]["Locations"]:FindFirstChild("Frozen Dimension") then
				FloD:SetDesc("Frozen Dimension : True")
			else
				FloD:SetDesc("Frozen Dimension : False")
			end
		end)
	end
end)
SPYING = L_1_[93]["SeaEvent"]:AddParagraph({
	["Title"] = " Spy Status ";
	["Content"] = ""
})
spawn(function()
	while wait(1) do
		pcall(function()
			local L_1313_ = {}
			L_1313_[1] = string["match"](L_1_[18]["Remotes"]["CommF_"]:InvokeServer("InfoLeviathan", "1"), "%d+")
			if L_1313_[1] then
				SPYING:SetDesc(" Spy Leviathan  : " .. tostring(L_1313_[1]))
				if tostring(L_1313_[1]) == 5 then
					SPYING:SetDesc(L_1_[2]({
						" Spy Leviathan : Alr",
						"eady Done!!"
					}))
				end
			end
		end)
	end
end)
L_1_[93]["SeaEvent"]:AddButton({
	["Name"] = "Buy Spy",
	["Callback"] = function()
		(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("InfoLeviathan", "2")
	end
})
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Teleport Frozen";
		" Dimension"
	}),
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1314_arg0)
		local L_1315_ = {}
		L_1315_[2] = L_1314_arg0
		_G["FrozenTP"] = L_1315_[2]
	end
})
spawn(function()
	while wait(.1) do
		if _G["FrozenTP"] then
			pcall(function()
				if workspace["Map"]:FindFirstChild("LeviathanGate") then
					_tp(workspace["Map"]["LeviathanGate"]["CFrame"]);
					((L_1_[18]:WaitForChild("Remotes")):WaitForChild("CommF_")):InvokeServer("OpenLeviathanGate")
				end
			end)
		end
	end
end)
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Drive To Hydra ",
		"Island"
	}),
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1316_arg0)
		local L_1317_ = {}
		L_1317_[1] = L_1316_arg0
		_G["SailBoat_Hydra"] = L_1317_[1]
	end
})
spawn(function()
	while wait() do
		if _G["SailBoat_Hydra"] then
			pcall(function()
				local L_1318_ = {}
				L_1318_[2] = CheckBoat()
				if not L_1318_[2] then
					local L_1319_ = {}
					L_1319_[2] = CFrame["new"](-16927.451, 9.086, 433.864)
					TeleportToTarget(L_1319_[2])
					if (L_1319_[2]["Position"] - L_1_[45]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"] <= 10 then
						L_1_[18]["Remotes"]["CommF_"]:InvokeServer("BuyBoat", _G["SelectedBoat"])
					end
				elseif L_1318_[2] then
					if L_1_[45]["Character"]["Humanoid"]["Sit"] == false then
						local L_1320_ = {}
						L_1320_[1] = L_1318_[2]["VehicleSeat"]["CFrame"] * CFrame["new"](0, 1, 0)
						_tp(L_1320_[1])
					else
						repeat
							wait()
							if CheckEnemiesBoat() or CheckPirateGrandBrigade() or CheckTerrorShark() then
								_tp(CFrame["new"](5433, 150, 290))
							else
								_tp(CFrame["new"](5433, 35, 290))
							end
						until _G["SailBoat_Hydra"] == false or (L_1_[45]["Character"]:WaitForChild("Humanoid"))["Sit"] == false
						L_1_[45]["Character"]["Humanoid"]["Sit"] = false
					end
				end
			end)
		end
	end
end)
L_1_[93]["SeaEvent"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Attack Leviatha";
		"n"
	}),
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1321_arg0)
		local L_1322_ = {}
		L_1322_[1] = L_1321_arg0
		_G["Leviathan1"] = L_1322_[1]
	end
})
L_1_[93]["Esp"]:AddSection({
	"Esp"
})
function isnil(L_1323_arg0)
	local L_1324_ = {}
	L_1324_[1] = L_1323_arg0
	return L_1324_[1] == nil
end
L_1_[67] = function(L_1325_arg0)
	local L_1326_ = {}
	L_1326_[2] = L_1325_arg0
	return math["floor"](tonumber(L_1326_[2]) + .5)
end
Number = math["random"](1, 1000000)
L_1_[23] = (game:GetService("Players"))["LocalPlayer"]
L_1_[55] = game:GetService("ReplicatedStorage")
L_1_[86] = L_1_[23]["Team"]
EspPly = function()
	for L_1327_forvar0, L_1328_forvar1 in next, game["Players"]:GetChildren() do
		local L_1329_ = {}
		L_1329_[1], L_1329_[2] = L_1327_forvar0, L_1328_forvar1
		pcall(function()
		if L_1329_[2] ~= plr and not isnil(L_1329_[2]["Character"]) then
			if PlayerEsp then
					if not isnil(L_1329_[2]["Character"]["Head"]) and not L_1329_[2]["Character"]["Head"]:FindFirstChild("NameEsp" .. Number) then
						local L_1330_ = {}
						L_1330_[1] = Instance["new"]("BillboardGui", L_1329_[2]["Character"]["Head"])
						L_1330_[1]["Name"] = "NameEsp" .. Number
						L_1330_[1]["ExtentsOffset"] = Vector3["new"](0, 1, 0)
						L_1330_[1]["Size"] = UDim2["new"](1, 200, 1, 30)
						L_1330_[1]["Adornee"] = L_1329_[2]["Character"]["Head"]
						L_1330_[1]["AlwaysOnTop"] = true
						L_1330_[3] = Instance["new"]("TextLabel", L_1330_[1])
						L_1330_[3]["Font"] = Enum["Font"]["Code"]
						L_1330_[3]["TextSize"] = 14
						L_1330_[3]["TextWrapped"] = true
						L_1330_[3]["Text"] = L_1329_[2]["Name"] .. (" \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1329_[2]["Character"]["Head"]["Position"])["Magnitude"]  / 5) .. " M"))
						L_1330_[3]["Size"] = UDim2["new"](1, 0, 1, 0)
						L_1330_[3]["TextYAlignment"] = Enum.TextYAlignment.Top
						L_1330_[3][L_1_[2]({
							"BackgroundTransparen",
							"cy"
						})] = 1
						L_1330_[3][L_1_[2]({
							"TextStrokeTransparen",
							"cy"
						})] = .5
					if L_1329_[2]["Team"] == plr["Team"] then
						L_1330_[3]["TextColor3"] = Color3["fromRGB"](0, 140, 255)
					else
						L_1330_[3]["TextColor3"] = Color3["fromRGB"](255, 60, 60)
					end
					else
						if L_1329_[2]["Character"]["Head"]:FindFirstChild("NameEsp" .. Number) then
							L_1329_[2]["Character"]["Head"]["NameEsp" .. Number]["TextLabel"]["Text"] = L_1329_[2]["Name"] .. (" | " .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1329_[2]["Character"]["Head"]["Position"])["Magnitude"]  / 5) .. (" M\
Health : " .. (L_1_[67]((L_1329_[2]["Character"]["Humanoid"]["Health"] * 100) / L_1329_[2]["Character"]["Humanoid"]["MaxHealth"]) .. "%"))))
						end
					end
				else
					if L_1329_[2]["Character"]["Head"]:FindFirstChild("NameEsp" .. Number) then
						(L_1329_[2]["Character"]["Head"]:FindFirstChild("NameEsp" .. Number)):Destroy()
					end
				end
			end
		end)
	end
end
LocationEsp = function()
	for L_1331_forvar0, L_1332_forvar1 in next, workspace["_WorldOrigin"]["Locations"]:GetChildren() do
		local L_1333_ = {}
		L_1333_[3], L_1333_[2] = L_1331_forvar0, L_1332_forvar1
		pcall(function()
			if IslandESP then
				if L_1333_[2]["Name"] ~= "Sea" then
					if not L_1333_[2]:FindFirstChild("NameEsp") then
						local L_1334_ = {}
						L_1334_[2] = Instance["new"]("BillboardGui", L_1333_[2])
						L_1334_[2]["Name"] = "NameEsp"
						L_1334_[2]["ExtentsOffset"] = Vector3["new"](0, 1, 0)
						L_1334_[2]["Size"] = UDim2["new"](1, 200, 1, 30)
						L_1334_[2]["Adornee"] = L_1333_[2]
						L_1334_[2]["AlwaysOnTop"] = true
						L_1334_[3] = Instance["new"]("TextLabel", L_1334_[2])
						L_1334_[3]["Font"] = Enum["Font"]["Code"]
						L_1334_[3]["TextSize"] = 14
						L_1334_[3]["TextWrapped"] = true
						L_1334_[3]["Size"] = UDim2["new"](1, 0, 1, 0)
						L_1334_[3]["TextYAlignment"] = Enum.TextYAlignment.Top
						L_1334_[3][L_1_[2]({
							"BackgroundTransparen";
							"cy"
						})] = 1
						L_1334_[3][L_1_[2]({
							"TextStrokeTransparen";
							"cy"
						})] = .5
						L_1334_[3]["TextColor3"] = Color3["fromRGB"](98, 252, 252)
						L_1334_[3]["Text"] = L_1333_[2]["Name"] .. ("   \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1333_[2]["Position"])["Magnitude"]  / 5) .. " M"))
					else
						L_1333_[2]["NameEsp"]["TextLabel"]["Text"] = L_1333_[2]["Name"] .. ("   \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1333_[2]["Position"])["Magnitude"]  / 5) .. " M"))
					end
				end
			else
				if L_1333_[2]:FindFirstChild("NameEsp") then
					(L_1333_[2]:FindFirstChild("NameEsp")):Destroy()
				end
			end
		end)
	end
end
DevEsp = function()
	for L_1335_forvar0, L_1336_forvar1 in next, workspace:GetChildren() do
		local L_1337_ = {}
		L_1337_[2], L_1337_[3] = L_1335_forvar0, L_1336_forvar1
		pcall(function()
			if DevilFruitESP then
				if string["find"](L_1337_[3]["Name"], "Fruit") then
					if not L_1337_[3]["Handle"]:FindFirstChild("NameEsp" .. Number) then
						local L_1338_ = {}
						L_1338_[2] = Instance["new"]("BillboardGui", L_1337_[3]["Handle"])
						L_1338_[2]["Name"] = "NameEsp" .. Number
						L_1338_[2]["ExtentsOffset"] = Vector3["new"](0, 1, 0)
						L_1338_[2]["Size"] = UDim2["new"](1, 200, 1, 30)
						L_1338_[2]["Adornee"] = L_1337_[3]["Handle"]
						L_1338_[2]["AlwaysOnTop"] = true
						L_1338_[3] = Instance["new"]("TextLabel", L_1338_[2])
						L_1338_[3]["Font"] = Enum["Font"]["Code"]
						L_1338_[3]["TextSize"] = 14
						L_1338_[3]["TextWrapped"] = true
						L_1338_[3]["Size"] = UDim2["new"](1, 0, 1, 0)
						L_1338_[3]["TextYAlignment"] = Enum.TextYAlignment.Top
						L_1338_[3][L_1_[2]({
							"BackgroundTransparen";
							"cy"
						})] = 1
						L_1338_[3][L_1_[2]({
							"TextStrokeTransparen";
							"cy"
						})] = .5
						L_1338_[3]["TextColor3"] = Color3["fromRGB"](255, 255, 255)
						L_1338_[3]["Text"] = L_1337_[3]["Name"] .. (" \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1337_[3]["Handle"]["Position"])["Magnitude"]  / 5) .. " M"))
					else
						L_1337_[3]["Handle"]["NameEsp" .. Number]["TextLabel"]["Text"] = "[" .. (L_1337_[3]["Name"] .. ("]" .. ("   \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1337_[3]["Handle"]["Position"])["Magnitude"]  / 5) .. " M"))))
					end
				end
			else
				if L_1337_[3]:FindFirstChild("Handle") and L_1337_[3]["Handle"]:FindFirstChild("NameEsp" .. Number) then
					(L_1337_[3]["Handle"]:FindFirstChild("NameEsp" .. Number)):Destroy()
				end
			end
		end)
	end
end
flowerEsp = function()
	for L_1339_forvar0, L_1340_forvar1 in pairs(workspace:GetChildren()) do
		local L_1341_ = {}
		L_1341_[3], L_1341_[1] = L_1339_forvar0, L_1340_forvar1
		pcall(function()
			if L_1341_[1]["Name"] == "Flower2" or L_1341_[1]["Name"] == "Flower1" then
				if FlowerESP then
					if not L_1341_[1]:FindFirstChild("NameEsp" .. Number) then
						local L_1342_ = {}
						L_1342_[2] = Instance["new"]("BillboardGui", L_1341_[1])
						L_1342_[2]["Name"] = "NameEsp" .. Number
						L_1342_[2]["ExtentsOffset"] = Vector3["new"](0, 1, 0)
						L_1342_[2]["Size"] = UDim2["new"](1, 200, 1, 30)
						L_1342_[2]["Adornee"] = L_1341_[1]
						L_1342_[2]["AlwaysOnTop"] = true
						L_1342_[1] = Instance["new"]("TextLabel", L_1342_[2])
						L_1342_[1]["Font"] = Enum["Font"]["Code"]
						L_1342_[1]["TextSize"] = 14
						L_1342_[1]["TextWrapped"] = true
						L_1342_[1]["Size"] = UDim2["new"](1, 0, 1, 0)
						L_1342_[1]["TextYAlignment"] = Enum.TextYAlignment.Top
						L_1342_[1][L_1_[2]({
							"BackgroundTransparen";
							"cy"
						})] = 1
						L_1342_[1][L_1_[2]({
							"TextStrokeTransparen";
							"cy"
						})] = .5
						L_1342_[1]["TextColor3"] = Color3["fromRGB"](88, 214, 252)
						if L_1341_[1]["Name"] == "Flower1" then
							L_1342_[1]["Text"] = "Blue Flower" .. (" \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1341_[1]["Position"])["Magnitude"]  / 5) .. " M"))
						elseif L_1341_[1]["Name"] == "Flower2" then
							L_1342_[1]["Text"] = "Red Flower" .. (" \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1341_[1]["Position"])["Magnitude"]  / 5) .. " M"))
						end
					else
						L_1341_[1]["NameEsp" .. Number]["TextLabel"]["Text"] = L_1341_[1]["Name"] .. ("   \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1341_[1]["Position"])["Magnitude"]  / 5) .. " M"))
					end
				else
					if L_1341_[1]:FindFirstChild("NameEsp" .. Number) then
						(L_1341_[1]:FindFirstChild("NameEsp" .. Number)):Destroy()
					end
				end
			end
		end)
	end
end
EventIslandEsp = function()
	for L_1343_forvar0, L_1344_forvar1 in pairs(workspace["_WorldOrigin"]["Locations"]:GetChildren()) do
		local L_1345_ = {}
		L_1345_[2], L_1345_[1] = L_1343_forvar0, L_1344_forvar1
		pcall(function()
			if EspEventIsland then
				if L_1345_[1]["Name"] == "Mirage Island" or L_1345_[1]["Name"] == "Prehistoric Island" or L_1345_[1]["Name"] == "Kitsune Island" then
					if not L_1345_[1]:FindFirstChild("NameEsp") then
						local L_1346_ = {}
						L_1346_[1] = Instance["new"]("BillboardGui", L_1345_[1])
						L_1346_[1]["Name"] = "NameEsp"
						L_1346_[1]["ExtentsOffset"] = Vector3["new"](0, 1, 0)
						L_1346_[1]["Size"] = UDim2["new"](1, 200, 1, 30)
						L_1346_[1]["Adornee"] = L_1345_[1]
						L_1346_[1]["AlwaysOnTop"] = true
						L_1346_[2] = Instance["new"]("TextLabel", L_1346_[1])
						L_1346_[2]["Font"] = "Code"
						L_1346_[2]["TextSize"] = 14
						L_1346_[2]["TextWrapped"] = true
						L_1346_[2]["Size"] = UDim2["new"](1, 0, 1, 0)
						L_1346_[2]["TextYAlignment"] = Enum.TextYAlignment.Top
						L_1346_[2][L_1_[2]({
							"BackgroundTransparen";
							"cy"
						})] = 1
						L_1346_[2][L_1_[2]({
							"TextStrokeTransparen";
							"cy"
						})] = .5
						L_1346_[2]["TextColor3"] = Color3["fromRGB"](80, 245, 245)
						L_1346_[2]["Text"] = L_1345_[1]["Name"] .. ("   \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1345_[1]["Position"])["Magnitude"]  / 5) .. " M"))
					else
						L_1345_[1]["NameEsp"]["TextLabel"]["Text"] = L_1345_[1]["Name"] .. ("   \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1345_[1]["Position"])["Magnitude"]  / 5) .. " M"))
					end
				end
			else
				if L_1345_[1]:FindFirstChild("NameEsp") then
					(L_1345_[1]:FindFirstChild("NameEsp")):Destroy()
				end
			end
		end)
	end
end
gearEsp = function()
	for L_1347_forvar0, L_1348_forvar1 in pairs(workspace["Map"]["MysticIsland"]:GetDescendants()) do
		local L_1349_ = {}
		L_1349_[3], L_1349_[1] = L_1347_forvar0, L_1348_forvar1
		pcall(function()
			if ESPGear then
				if L_1349_[1]["Name"] == "Part" and L_1349_[1]["Material"] == Enum["Material"]["Neon"] then
					if not L_1349_[1]:FindFirstChild("NameEsp") then
						local L_1350_ = {}
						L_1350_[3] = Instance["new"]("BillboardGui", L_1349_[1])
						L_1350_[3]["Name"] = "NameEsp"
						L_1350_[3]["ExtentsOffset"] = Vector3["new"](0, 1, 0)
						L_1350_[3]["Size"] = UDim2["new"](1, 200, 1, 30)
						L_1350_[3]["Adornee"] = L_1349_[1]
						L_1350_[3]["AlwaysOnTop"] = true
						L_1350_[1] = Instance["new"]("TextLabel", L_1350_[3])
						L_1350_[1]["Font"] = "Code"
						L_1350_[1]["TextSize"] = 14
						L_1350_[1]["TextWrapped"] = true
						L_1350_[1]["Size"] = UDim2["new"](1, 0, 1, 0)
						L_1350_[1]["TextYAlignment"] = Enum.TextYAlignment.Top
						L_1350_[1][L_1_[2]({
							"BackgroundTransparen";
							"cy"
						})] = 1
						L_1350_[1][L_1_[2]({
							"TextStrokeTransparen";
							"cy"
						})] = .5
						L_1350_[1]["TextColor3"] = Color3["fromRGB"](80, 245, 245)
						L_1350_[1]["Text"] = "Gear" .. ("   \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1349_[1]["Position"])["Magnitude"]  / 5) .. " M"))
					else
						L_1349_[1]["NameEsp"]["TextLabel"]["Text"] = "Gear" .. ("   \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1349_[1]["Position"])["Magnitude"]  / 5) .. " M"))
					end
				end
			else
				if L_1349_[1]:FindFirstChild("NameEsp") then
					(L_1349_[1]:FindFirstChild("NameEsp")):Destroy()
				end
			end
		end)
	end
end
AdvanFruitEsp = function()
	if advanEsp then
		for L_1351_forvar0, L_1352_forvar1 in pairs(L_1_[55]["NPCs"]:GetChildren()) do
			local L_1353_ = {}
			L_1353_[3], L_1353_[1] = L_1351_forvar0, L_1352_forvar1
			if L_1353_[1]["Name"] == L_1_[2]({
				"Advanced Fruit Deale",
				"r"
			}) then
				if not workspace:FindFirstChild("Adv") then
					Adv = Instance["new"]("Part")
					Adv["Name"] = "Adv"
					Adv["Transparency"] = 1
					Adv["Size"] = Vector3["new"](1, 1, 1)
					Adv["Anchored"] = true
					Adv["CanCollide"] = false
					Adv["Parent"] = workspace
					Adv["CFrame"] = L_1353_[1]["HumanoidRootPart"]["CFrame"]
				elseif workspace:FindFirstChild("Adv") then
					if not Adv:FindFirstChild("NameEsp") then
						local L_1354_ = {}
						L_1354_[3] = Instance["new"]("BillboardGui", Adv)
						L_1354_[3]["Name"] = "NameEsp"
						L_1354_[3]["ExtentsOffset"] = Vector3["new"](0, 1, 0)
						L_1354_[3]["Size"] = UDim2["new"](1, 200, 1, 30)
						L_1354_[3]["Adornee"] = Adv
						L_1354_[3]["AlwaysOnTop"] = true
						L_1354_[2] = Instance["new"]("TextLabel", L_1354_[3])
						L_1354_[2]["Font"] = "Code"
						L_1354_[2]["TextSize"] = 14
						L_1354_[2]["TextWrapped"] = true
						L_1354_[2]["Size"] = UDim2["new"](1, 0, 1, 0)
						L_1354_[2]["TextYAlignment"] = Enum.TextYAlignment.Top
						L_1354_[2][L_1_[2]({
							"BackgroundTransparen";
							"cy"
						})] = 1
						L_1354_[2][L_1_[2]({
							"TextStrokeTransparen",
							"cy"
						})] = .5
						L_1354_[2]["TextColor3"] = Color3["fromRGB"](80, 245, 245)
						L_1354_[2]["Text"] = L_1353_[1]["Name"] .. ("   \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1353_[1]["HumanoidRootPart"]["Position"])["Magnitude"]  / 5) .. " M"))
					else
						Adv["NameEsp"]["TextLabel"]["Text"] = L_1353_[1]["Name"] .. ("   \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1353_[1]["HumanoidRootPart"]["Position"])["Magnitude"]  / 5) .. " M"))
					end
				end
			end
		end
	else
		if workspace:FindFirstChild("Adv") then
			(workspace:FindFirstChild("Adv")):Destroy()
		end
	end
end
HakiClorEsp = function()
	if ColorEsp then
		for L_1355_forvar0, L_1356_forvar1 in pairs(L_1_[55]["NPCs"]:GetChildren()) do
			local L_1357_ = {}
			L_1357_[3], L_1357_[1] = L_1355_forvar0, L_1356_forvar1
			if L_1357_[1]["Name"] == "Barista Cousin" then
				if not workspace:FindFirstChild("Gay") then
					Gay = Instance["new"]("Part")
					Gay["Name"] = "Gay"
					Gay["Transparency"] = 1
					Gay["Size"] = Vector3["new"](1, 1, 1)
					Gay["Anchored"] = true
					Gay["CanCollide"] = false
					Gay["Parent"] = workspace
					Gay["CFrame"] = L_1357_[1]["HumanoidRootPart"]["CFrame"]
				elseif workspace:FindFirstChild("Gay") then
					if not Gay:FindFirstChild("NameEsp") then
						local L_1358_ = {}
						L_1358_[3] = Instance["new"]("BillboardGui", Gay)
						L_1358_[3]["Name"] = "NameEsp"
						L_1358_[3]["ExtentsOffset"] = Vector3["new"](0, 1, 0)
						L_1358_[3]["Size"] = UDim2["new"](1, 200, 1, 30)
						L_1358_[3]["Adornee"] = Gay
						L_1358_[3]["AlwaysOnTop"] = true
						L_1358_[2] = Instance["new"]("TextLabel", L_1358_[3])
						L_1358_[2]["Font"] = "Code"
						L_1358_[2]["TextSize"] = 14
						L_1358_[2]["TextWrapped"] = true
						L_1358_[2]["Size"] = UDim2["new"](1, 0, 1, 0)
						L_1358_[2]["TextYAlignment"] = Enum.TextYAlignment.Top
						L_1358_[2][L_1_[2]({
							"BackgroundTransparen";
							"cy"
						})] = 1
						L_1358_[2][L_1_[2]({
							"TextStrokeTransparen",
							"cy"
						})] = .5
						L_1358_[2]["TextColor3"] = Color3["fromRGB"](80, 245, 245)
						L_1358_[2]["Text"] = L_1357_[1]["Name"] .. ("   \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1357_[1]["HumanoidRootPart"]["Position"])["Magnitude"]  / 5) .. " M"))
					else
						Gay["NameEsp"]["TextLabel"]["Text"] = L_1357_[1]["Name"] .. ("   \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1357_[1]["HumanoidRootPart"]["Position"])["Magnitude"]  / 5) .. " M"))
					end
				end
			end
		end
	else
		if workspace:FindFirstChild("Gay") then
			(workspace:FindFirstChild("Gay")):Destroy()
		end
	end
end
LegenSword = function()
	if LegenS then
		for L_1359_forvar0, L_1360_forvar1 in pairs(L_1_[55]["NPCs"]:GetChildren()) do
			local L_1361_ = {}
			L_1361_[3], L_1361_[2] = L_1359_forvar0, L_1360_forvar1
			if L_1361_[2]["Name"] == L_1_[2]({
				"Legendary Sword Deal",
				"er"
			}) then
				if not workspace:FindFirstChild("Lgd") then
					Lgd = Instance["new"]("Part")
					Lgd["Name"] = "Lgd"
					Lgd["Transparency"] = 1
					Lgd["Size"] = Vector3["new"](1, 1, 1)
					Lgd["Anchored"] = true
					Lgd["CanCollide"] = false
					Lgd["Parent"] = workspace
					Lgd["CFrame"] = L_1361_[2]["HumanoidRootPart"]["CFrame"]
				elseif workspace:FindFirstChild("Lgd") then
					if not Lgd:FindFirstChild("NameEsp") then
						local L_1362_ = {}
						L_1362_[2] = Instance["new"]("BillboardGui", Lgd)
						L_1362_[2]["Name"] = "NameEsp"
						L_1362_[2]["ExtentsOffset"] = Vector3["new"](0, 1, 0)
						L_1362_[2]["Size"] = UDim2["new"](1, 200, 1, 30)
						L_1362_[2]["Adornee"] = Lgd
						L_1362_[2]["AlwaysOnTop"] = true
						L_1362_[1] = Instance["new"]("TextLabel", L_1362_[2])
						L_1362_[1]["Font"] = "Code"
						L_1362_[1]["TextSize"] = 14
						L_1362_[1]["TextWrapped"] = true
						L_1362_[1]["Size"] = UDim2["new"](1, 0, 1, 0)
						L_1362_[1]["TextYAlignment"] = Enum.TextYAlignment.Top
						L_1362_[1][L_1_[2]({
							"BackgroundTransparen";
							"cy"
						})] = 1
						L_1362_[1][L_1_[2]({
							"TextStrokeTransparen",
							"cy"
						})] = .5
						L_1362_[1]["TextColor3"] = Color3["fromRGB"](80, 245, 245)
						L_1362_[1]["Text"] = L_1361_[2]["Name"] .. ("   \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1361_[2]["HumanoidRootPart"]["Position"])["Magnitude"]  / 5) .. " M"))
					else
						Lgd["NameEsp"]["TextLabel"]["Text"] = L_1361_[2]["Name"] .. ("   \
" .. (L_1_[67]((L_1_[23]["Character"]["Head"]["Position"] - L_1361_[2]["HumanoidRootPart"]["Position"])["Magnitude"]  / 5) .. " M"))
					end
				end
			end
		end
	else
		if workspace:FindFirstChild("Lgd") then
			(workspace:FindFirstChild("Lgd")):Destroy()
		end
	end
end
ChestEsp = function()
	if ChestESP then
		local L_1363_ = {}
		L_1363_[1] = game:GetService("CollectionService")
		L_1363_[3] = L_1363_[1]:GetTagged("_ChestTagged")
		for L_1364_forvar0, L_1365_forvar1 in ipairs(L_1363_[3]) do
			local L_1366_ = {}
			L_1366_[2], L_1366_[1] = L_1364_forvar0, L_1365_forvar1
			pcall(function()
				local L_1367_ = {}
				L_1367_[3] = (L_1366_[1]:GetPivot())["Position"]
				L_1367_[5] = (L_1367_[3] - L_1_[23]["Character"]["Head"]["Position"])["Magnitude"]
				L_1367_[2] = (L_1366_[1]:GetFullName()):gsub("[^%w_]", "_")
				L_1367_[4] = L_1366_[1]:FindFirstChild("ChestEspAttachment")
				if not L_1367_[4] then
					local L_1368_ = {}
					L_1368_[2] = Instance["new"]("Attachment")
					L_1368_[2]["Name"] = "ChestEspAttachment"
					L_1368_[2]["Parent"] = L_1366_[1]
					L_1368_[2]["Position"] = Vector3["new"](0, 3, 0)
					L_1368_[3] = Instance["new"]("BillboardGui")
					L_1368_[3]["Name"] = "NameEsp"
					L_1368_[3]["Size"] = UDim2["new"](0, 200, 0, 30)
					L_1368_[3]["Adornee"] = L_1368_[2]
					L_1368_[3]["ExtentsOffset"] = Vector3["new"](0, 1, 0)
					L_1368_[3]["AlwaysOnTop"] = true
					L_1368_[3]["Parent"] = L_1368_[2]
					L_1368_[1] = Instance["new"]("TextLabel")
					L_1368_[1]["Font"] = Enum["Font"]["Code"]
					L_1368_[1]["TextSize"] = 14
					L_1368_[1]["TextWrapped"] = true
					L_1368_[1]["Size"] = UDim2["new"](1, 0, 1, 0)
					L_1368_[1]["TextYAlignment"] = Enum["TextYAlignment"]["Top"]
					L_1368_[1][L_1_[2]({
						"BackgroundTransparen",
						"cy"
					})] = 1
					L_1368_[1][L_1_[2]({
						"TextStrokeTransparen",
						"cy"
					})] = .5
					L_1368_[1]["TextColor3"] = Color3["fromRGB"](80, 245, 245)
					L_1368_[1]["Parent"] = L_1368_[3]
				end
				L_1367_[6] = L_1367_[4] and L_1367_[4]:FindFirstChild("NameEsp")
				if L_1367_[6] then
					local L_1369_ = {}
					L_1369_[3] = math["floor"](L_1367_[5] / 3)
					L_1369_[2] = L_1366_[1]["Name"]:gsub("Label", "")
					L_1367_[6]["TextLabel"]["Text"] = string["format"]("[%s] %d M", L_1369_[2], L_1369_[3])
				end
			end)
		end
	else
		for L_1370_forvar0, L_1371_forvar1 in ipairs((game:GetService("CollectionService")):GetTagged("_ChestTagged")) do
			local L_1372_ = {}
			L_1372_[2], L_1372_[4] = L_1370_forvar0, L_1371_forvar1
			L_1372_[1] = L_1372_[4]:FindFirstChild("ChestEspAttachment")
			if L_1372_[1] then
				L_1372_[1]:Destroy()
			end
		end
	end
end
berriesEsp = function()
	if BerryEsp then
		local L_1373_ = {}
		L_1373_[3] = game:GetService("CollectionService")
		L_1373_[2] = L_1373_[3]:GetTagged("BerryBush")
		for L_1374_forvar0, L_1375_forvar1 in ipairs(L_1373_[2]) do
			local L_1376_ = {}
			L_1376_[1], L_1376_[2] = L_1374_forvar0, L_1375_forvar1
			pcall(function()
				local L_1377_ = {}
				L_1377_[1] = (L_1376_[2]["Parent"]:GetPivot())["Position"]
				for L_1378_forvar0, L_1379_forvar1 in pairs(L_1376_[2]:GetAttributes()) do
					local L_1380_ = {}
					L_1380_[3], L_1380_[2] = L_1378_forvar0, L_1379_forvar1
					if L_1380_[2] then
						local L_1381_ = {}
						L_1381_[1] = "BerryEspPart_" .. (L_1380_[2] .. ("_" .. tostring(L_1377_[1])))
						L_1381_[5] = workspace:FindFirstChild(L_1381_[1])
						if not L_1381_[5] then
							L_1381_[5] = Instance["new"]("Part")
							L_1381_[5]["Name"] = L_1381_[1]
							L_1381_[5]["Transparency"] = 1
							L_1381_[5]["Size"] = Vector3["new"](1, 1, 1)
							L_1381_[5]["Anchored"] = true
							L_1381_[5]["CanCollide"] = false
							L_1381_[5]["Parent"] = workspace
							L_1381_[5]["CFrame"] = CFrame["new"](L_1377_[1])
						end
						if not L_1381_[5]:FindFirstChild("NameEsp") then
							local L_1382_ = {}
							L_1382_[2] = Instance["new"]("BillboardGui", L_1381_[5])
							L_1382_[2]["Name"] = "NameEsp"
							L_1382_[2]["ExtentsOffset"] = Vector3["new"](0, 1, 0)
							L_1382_[2]["Size"] = UDim2["new"](0, 200, 0, 30)
							L_1382_[2]["Adornee"] = L_1381_[5]
							L_1382_[2]["AlwaysOnTop"] = true
							L_1382_[1] = Instance["new"]("TextLabel", L_1382_[2])
							L_1382_[1]["Font"] = Enum["Font"]["Code"]
							L_1382_[1]["TextSize"] = 14
							L_1382_[1]["TextWrapped"] = true
							L_1382_[1]["Size"] = UDim2["new"](1, 0, 1, 0)
							L_1382_[1]["TextYAlignment"] = Enum["TextYAlignment"]["Top"]
							L_1382_[1][L_1_[2]({
								"BackgroundTransparen",
								"cy"
							})] = 1
							L_1382_[1][L_1_[2]({
								"TextStrokeTransparen";
								"cy"
							})] = .5
							L_1382_[1]["TextColor3"] = Color3["fromRGB"](80, 245, 245)
						end
						L_1381_[3] = L_1381_[5]:FindFirstChild("NameEsp")
						L_1381_[4] = (L_1_[23]["Character"]["Head"]["Position"] - L_1377_[1])["Magnitude"] / 3
						if L_1381_[3] then
							L_1381_[3]["TextLabel"]["Text"] = "[" .. (L_1380_[2] .. ("]" .. (" " .. (math["round"](L_1381_[4]) .. " M"))))
						end
					end
				end
			end)
		end
	else
		for L_1383_forvar0, L_1384_forvar1 in ipairs(workspace:GetChildren()) do
			local L_1385_ = {}
			L_1385_[3], L_1385_[2] = L_1383_forvar0, L_1384_forvar1
			if L_1385_[2]:IsA("Part") and L_1385_[2]["Name"]:match("BerryEspPart_.*") then
				L_1385_[2]:Destroy()
			end
		end
	end
end
L_1_[93]["Esp"]:AddToggle({
	["Name"] = "Esp Berry",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1386_arg0)
		local L_1387_ = {}
		L_1387_[1] = L_1386_arg0
		BerryEsp = L_1387_[1]
		if not L_1387_[1] then
			for L_1388_forvar0, L_1389_forvar1 in ipairs(workspace:GetChildren()) do
				local L_1390_ = {}
				L_1390_[2], L_1390_[3] = L_1388_forvar0, L_1389_forvar1
				if L_1390_[3]:IsA("Part") and L_1390_[3]["Name"]:match("BerryEspPart_.*") then
					L_1390_[3]:Destroy()
				end
			end
		else
			task["spawn"](function()
				while BerryEsp do
					berriesEsp()
					task["wait"]()
				end
			end)
		end
	end
})
L_1_[93]["Esp"]:AddToggle({
	["Name"] = "Esp Player",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1391_arg0)
		local L_1392_ = {}
		L_1392_[1] = L_1391_arg0
		PlayerEsp = L_1392_[1]
		if not L_1392_[1] then
			for L_1393_forvar0, L_1394_forvar1 in next, game["Players"]:GetChildren() do
				local L_1395_ = {}
				L_1395_[1], L_1395_[2] = L_1393_forvar0, L_1394_forvar1
				pcall(function()
					if not isnil(L_1395_[2]["Character"]) and not isnil(L_1395_[2]["Character"]["Head"]) then
						if L_1395_[2]["Character"]["Head"]:FindFirstChild("NameEsp" .. Number) then
							(L_1395_[2]["Character"]["Head"]:FindFirstChild("NameEsp" .. Number)):Destroy()
						end
					end
				end)
			end
		else
			task["spawn"](function()
				while PlayerEsp do
					EspPly()
					task["wait"]()
				end
			end)
		end
	end
})
L_1_[93]["Esp"]:AddToggle({
	["Name"] = "Esp Chest";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1396_arg0)
		local L_1397_ = {}
		L_1397_[1] = L_1396_arg0
		ChestESP = L_1397_[1]
		if not L_1397_[1] then
			for L_1398_forvar0, L_1399_forvar1 in ipairs((game:GetService("CollectionService")):GetTagged("_ChestTagged")) do
				local L_1400_ = {}
				L_1400_[2], L_1400_[3] = L_1398_forvar0, L_1399_forvar1
				L_1400_[1] = L_1400_[3]:FindFirstChild("ChestEspAttachment")
				if L_1400_[1] then
					L_1400_[1]:Destroy()
				end
			end
		else
			task["spawn"](function()
				while ChestESP do
					ChestEsp()
					task["wait"]()
				end
			end)
		end
	end
})
L_1_[93]["Esp"]:AddToggle({
	["Name"] = "Esp Fruit";
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1401_arg0)
		local L_1402_ = {}
		L_1402_[2] = L_1401_arg0
		DevilFruitESP = L_1402_[2]
		if not L_1402_[2] then
			for L_1403_forvar0, L_1404_forvar1 in next, workspace:GetChildren() do
				local L_1405_ = {}
				L_1405_[3], L_1405_[2] = L_1403_forvar0, L_1404_forvar1
				pcall(function()
					if L_1405_[2]:FindFirstChild("Handle") and L_1405_[2]["Handle"]:FindFirstChild("NameEsp" .. Number) then
						(L_1405_[2]["Handle"]:FindFirstChild("NameEsp" .. Number)):Destroy()
					end
				end)
			end
		else
			task["spawn"](function()
				while DevilFruitESP do
					DevEsp()
					task["wait"]()
				end
			end)
		end
	end
})
L_1_[93]["Esp"]:AddToggle({
	["Name"] = "Esp Island",
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1406_arg0)
		local L_1407_ = {}
		L_1407_[2] = L_1406_arg0
		IslandESP = L_1407_[2]
		if not L_1407_[2] then
			for L_1408_forvar0, L_1409_forvar1 in next, workspace["_WorldOrigin"]["Locations"]:GetChildren() do
				local L_1410_ = {}
				L_1410_[3], L_1410_[1] = L_1408_forvar0, L_1409_forvar1
				pcall(function()
					if L_1410_[1]:FindFirstChild("NameEsp") then
						(L_1410_[1]:FindFirstChild("NameEsp")):Destroy()
					end
				end)
			end
		else
			task["spawn"](function()
				while IslandESP do
					LocationEsp()
					task["wait"]()
				end
			end)
		end
	end
})
L_1_[93]["Esp"]:AddToggle({
	["Name"] = "Esp Flower";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1411_arg0)
		local L_1412_ = {}
		L_1412_[1] = L_1411_arg0
		FlowerESP = L_1412_[1]
		if not L_1412_[1] then
			for L_1413_forvar0, L_1414_forvar1 in pairs(workspace:GetChildren()) do
				local L_1415_ = {}
				L_1415_[1], L_1415_[2] = L_1413_forvar0, L_1414_forvar1
				pcall(function()
					if (L_1415_[2]["Name"] == "Flower2" or L_1415_[2]["Name"] == "Flower1") and L_1415_[2]:FindFirstChild("NameEsp" .. Number) then
						(L_1415_[2]:FindFirstChild("NameEsp" .. Number)):Destroy()
					end
				end)
			end
		else
			task["spawn"](function()
				while FlowerESP do
					flowerEsp()
					task["wait"]()
				end
			end)
		end
	end
})
L_1_[93]["Esp"]:AddToggle({
	["Name"] = "Esp Legendary Sword";
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1416_arg0)
		local L_1417_ = {}
		L_1417_[2] = L_1416_arg0
		LegenS = L_1417_[2]
		if not L_1417_[2] then
			if workspace:FindFirstChild("Lgd") then
				(workspace:FindFirstChild("Lgd")):Destroy()
			end
		else
			task["spawn"](function()
				while LegenS do
					LegenSword()
					task["wait"]()
				end
			end)
		end
	end
})
L_1_[93]["Esp"]:AddToggle({
	["Name"] = "Esp Haki Color";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1418_arg0)
		local L_1419_ = {}
		L_1419_[2] = L_1418_arg0
		ColorEsp = L_1419_[2]
		if not L_1419_[2] then
			if workspace:FindFirstChild("Gay") then
				(workspace:FindFirstChild("Gay")):Destroy()
			end
		else
			task["spawn"](function()
				while ColorEsp do
					HakiClorEsp()
					task["wait"]()
				end
			end)
		end
	end
})
L_1_[93]["Esp"]:AddToggle({
	["Name"] = "Esp Gear";
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1420_arg0)
		local L_1421_ = {}
		L_1421_[2] = L_1420_arg0
		ESPGear = L_1421_[2]
		if not L_1421_[2] then
			for L_1422_forvar0, L_1423_forvar1 in pairs(workspace["Map"]["MysticIsland"]:GetDescendants()) do
				local L_1424_ = {}
				L_1424_[2], L_1424_[3] = L_1422_forvar0, L_1423_forvar1
				pcall(function()
					if L_1424_[3]:FindFirstChild("NameEsp") then
						(L_1424_[3]:FindFirstChild("NameEsp")):Destroy()
					end
				end)
			end
		else
			task["spawn"](function()
				while ESPGear do
					gearEsp()
					task["wait"]()
				end
			end)
		end
	end
})
L_1_[93]["Esp"]:AddToggle({
	["Name"] = "Esp SeaEvent Island";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1425_arg0)
		local L_1426_ = {}
		L_1426_[2] = L_1425_arg0
		EspEventIsland = L_1426_[2]
		if not L_1426_[2] then
			for L_1427_forvar0, L_1428_forvar1 in pairs(workspace["_WorldOrigin"]["Locations"]:GetChildren()) do
				local L_1429_ = {}
				L_1429_[1], L_1429_[3] = L_1427_forvar0, L_1428_forvar1
				pcall(function()
					if L_1429_[3]:FindFirstChild("NameEsp") then
						(L_1429_[3]:FindFirstChild("NameEsp")):Destroy()
					end
				end)
			end
		else
			task["spawn"](function()
				while EspEventIsland do
					EventIslandEsp()
					task["wait"]()
				end
			end)
		end
	end
})
L_1_[93]["Esp"]:AddToggle({
	["Name"] = "Esp Advanced Dealer",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1430_arg0)
		local L_1431_ = {}
		L_1431_[1] = L_1430_arg0
		advanEsp = L_1431_[1]
		if not L_1431_[1] then
			if workspace:FindFirstChild("Adv") then
				(workspace:FindFirstChild("Adv")):Destroy()
			end
		else
			task["spawn"](function()
				while advanEsp do
					AdvanFruitEsp()
					task["wait"]()
				end
			end)
		end
	end
})
L_1_[93]["Raids"]:AddSection({
	"Fruits Options"
})
L_1_[88] = function(L_1432_arg0)
	local L_1433_ = {}
	L_1433_[1] = L_1432_arg0
	L_1433_[2] = tostring(L_1433_[1])
	repeat
		local L_1434_ = {}
		L_1434_[1], L_1434_[2] = L_1433_[2]:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		L_1433_[2] = L_1434_[1]
	until L_1434_[2] == 0
	return L_1433_[2]
end
L_1_[105] = function()
	local L_1435_ = {}
	L_1435_[1] = "Advance Fruit Stock\
"
	L_1435_[5], L_1435_[3] = pcall(function()
		return (game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("GetFruits", true)
	end)
	if not L_1435_[5] or not L_1435_[3] then
		L_1435_[1] = L_1435_[1] .. L_1_[2]({
			"- Error while retrie",
			"ving data.\
"
		})
	else
		local L_1436_ = {}
		L_1436_[1] = false
		for L_1437_forvar0, L_1438_forvar1 in pairs(L_1435_[3]) do
			local L_1439_ = {}
			L_1439_[2], L_1439_[3] = L_1437_forvar0, L_1438_forvar1
			if L_1439_[3]["OnSale"] then
				L_1436_[1] = true
				L_1435_[1] = L_1435_[1] .. (L_1439_[3]["Name"] .. (" - $" .. (L_1_[88](L_1439_[3]["Price"]) .. "\
")))
			end
		end
		if not L_1436_[1] then
			L_1435_[1] = L_1435_[1] .. "- No fruit.\
"
		end
	end
	L_1435_[1] = L_1435_[1] .. "\
Normal Fruit Stock\
"
	L_1435_[4], L_1435_[6] = pcall(function()
		return (game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("GetFruits")
	end)
	if L_1435_[4] and L_1435_[6] then
		local L_1440_ = {}
		L_1440_[2] = false
		for L_1441_forvar0, L_1442_forvar1 in pairs(L_1435_[6]) do
			local L_1443_ = {}
			L_1443_[1], L_1443_[2] = L_1441_forvar0, L_1442_forvar1
			if L_1443_[2]["OnSale"] then
				L_1440_[2] = true
				L_1435_[1] = L_1435_[1] .. (L_1443_[2]["Name"] .. (" - $" .. (L_1_[88](L_1443_[2]["Price"]) .. "\
")))
			end
		end
		if not L_1440_[2] then
			L_1435_[1] = L_1435_[1] .. "- No fruit.\
"
		end
	else
		L_1435_[1] = L_1435_[1] .. L_1_[2]({
			"- Error while retrie",
			"ving data.\
"
		})
	end
	return L_1435_[1]
end
stockParagraph = L_1_[93]["Raids"]:AddParagraph({
	["Title"] = "Stock Fruit";
	["Content"] = "Loading..."
})
task["spawn"](function()
	while task["wait"](60) do
		pcall(function()
			stockParagraph:Set(L_1_[105]())
		end)
	end
end)
pcall(function()
	stockParagraph:Set(L_1_[105]())
end)
RandomFF = L_1_[93]["Raids"]:AddToggle({
	["Name"] = "Auto Random Fruit",
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1444_arg0)
		local L_1445_ = {}
		L_1445_[2] = L_1444_arg0
		_G["Random_Auto"] = L_1445_[2]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Random_Auto"] then
				L_1_[55]["Remotes"]["CommF_"]:InvokeServer("Cousin", "Buy")
			end
		end)
	end
end)
DropF = L_1_[93]["Raids"]:AddToggle({
	["Name"] = "Auto Drop Fruit",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1446_arg0)
		local L_1447_ = {}
		L_1447_[2] = L_1446_arg0
		_G["DropFruit"] = L_1447_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["DropFruit"] then
			pcall(function()
				DropFruits()
			end)
		end
	end
end)
StoredF = L_1_[93]["Raids"]:AddToggle({
	["Name"] = "Auto Store Fruit",
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1448_arg0)
		local L_1449_ = {}
		L_1449_[2] = L_1448_arg0
		_G["StoreF"] = L_1449_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["StoreF"] then
			pcall(function()
				UpdStFruit()
			end)
		end
	end
end)
TwF = L_1_[93]["Raids"]:AddToggle({
	["Name"] = "Auto Tween to Fruit";
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1450_arg0)
		local L_1451_ = {}
		L_1451_[2] = L_1450_arg0
		_G["TwFruits"] = L_1451_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["TwFruits"] then
			pcall(function()
				for L_1452_forvar0, L_1453_forvar1 in pairs(workspace:GetChildren()) do
					local L_1454_ = {}
					L_1454_[1], L_1454_[3] = L_1452_forvar0, L_1453_forvar1
					if string["find"](L_1454_[3]["Name"], "Fruit") then
						_tp(L_1454_[3]["Handle"]["CFrame"])
					end
				end
			end)
		end
	end
end)
BringF = L_1_[93]["Raids"]:AddToggle({
	["Name"] = "Auto Collect Fruit",
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1455_arg0)
		local L_1456_ = {}
		L_1456_[2] = L_1455_arg0
		_G["InstanceF"] = L_1456_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["InstanceF"] then
			pcall(function()
				collectFruits(_G["InstanceF"])
			end)
		end
	end
end)
L_1_[93]["Raids"]:AddDropdown({
	["Name"] = "Select Fruit Shop";
	["Options"] = {
		"Rocket-Rocket",
		"Spin-Spin";
		"Blade-Blade",
		"Spring-Spring";
		"Bomb-Bomb",
		"Smoke-Smoke";
		"Spike-Spike",
		"Flame-Flame";
		"Ice-Ice";
		"Sand-Sand";
		"Dark-Dark";
		"Eagle-Eagle",
		"Diamond-Diamond";
		"Light-Light";
		"Rubber-Rubber",
		"Ghost-Ghost";
		"Magma-Magma";
		"Quake-Quake",
		"Buddha-Buddha";
		"Love-Love",
		"Creation-Creation";
		"Spider-Spider";
		"Sound-Sound";
		"Phoenix-Phoenix";
		"Portal-Portal",
		"Lightning-Lightning",
		"Pain-Pain";
		"Blizzard-Blizzard",
		"Gravity-Gravity";
		"T-Rex-T-Rex";
		"Mammoth-Mammoth";
		"Dough-Dough",
		"Shadow-Shadow";
		"Venom-Venom";
		"Gas-Gas";
		"Control-Control";
		"Spirit-Spirit",
		"Leopard-Leopard",
		"Yeti-Yeti";
		"Kitsune-Kitsune";
		"Dragon-Dragon"
	};
	["Callback"] = function(L_1457_arg0)
		local L_1458_ = {}
		L_1458_[1] = L_1457_arg0;
		(getgenv())["SelectFruit"] = L_1458_[1]
	end
})
L_1_[93]["Raids"]:AddToggle({
	["Name"] = "Auto Buy Fruit Shop",
	["Default"] = false;
	["Callback"] = function(L_1459_arg0)
		local L_1460_ = {}
		L_1460_[1] = L_1459_arg0;
		(getgenv())["AutoBuyFruitSniper"] = L_1460_[1]
	end
})
spawn(function()
	pcall(function()
		while wait() do
			if (getgenv())["AutoBuyFruitSniper"] then
				(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("GetFruits");
				(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("PurchaseRawFruit", (getgenv())["SelectFruit"])
			end
		end
	end)
end)
L_1_[93]["Raids"]:AddSection({
	L_1_[2]({
		"Dungeon Event / Raid";
		"ing"
	})
})
RaidS = L_1_[93]["Raids"]:AddParagraph({
	["Title"] = " Raiding Status ",
	["Content"] = ""
})
task["spawn"](function()
	while task["wait"](0.25) do
		pcall(function()
			local active = IsRaidActive()
			local detail = tostring(L_1_["RaidStatus"] or "Idle")
			RaidS:SetDesc("Raiding Status : " .. (active and "True" or "False") .. (_G["Raiding"] and ("\n" .. detail) or ""))
		end)
	end
end)
L_1_[15] = {
	"Flame";
	"Ice";
	"Quake";
	"Light";
	"Dark",
	"String";
	"Rumble",
	"Magma",
	"Human: Buddha",
	"Sand",
	"Bird: Phoenix";
	"Dough"
}
Q = L_1_[93]["Raids"]:AddDropdown({
	["Name"] = "Select Chip";
	["Description"] = "";
	["Options"] = L_1_[15];
	["Default"] = false,
	["Callback"] = function(L_1461_arg0)
		local L_1462_ = {}
		L_1462_[2] = L_1461_arg0
		_G["SelectChip"] = L_1462_[2]
	end
})
Q = L_1_[93]["Raids"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Select Dungeon ",
		"Chip"
	}),
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1463_arg0)
		local L_1464_ = {}
		L_1464_[1] = L_1463_arg0
		_G["AutoSelectDungeon"] = L_1464_[1]
	end
})
L_1_[93]["Raids"]:AddToggle({
	["Name"] = L_1_[2]({
		"Get Fruit In Invento",
		"ry Below 1M"
	});
	["Default"] = false,
	["Callback"] = function(L_1465_arg0)
		local L_1466_ = {}
		L_1466_[2] = L_1465_arg0;
		(getgenv())["AutoGetFruit"] = L_1466_[2]
	end
})
spawn(function()
	while wait() do
		pcall(function()
			if (getgenv())["AutoGetFruit"] then
				local L_1467_ = {}
				L_1467_[1] = {
					"Rocket-Rocket";
					"Spin-Spin",
					"Chop-Chop";
					"Spring-Spring";
					"Bomb-Bomb";
					"Smoke-Smoke";
					"Spike-Spike",
					"Flame-Flame",
					"Falcon-Falcon",
					"Ice-Ice";
					"Sand-Sand";
					"Dark-Dark";
					"Ghost-Ghost",
					"Diamond-Diamond";
					"Light-Light";
					"Rubber-Rubber",
					"Barrier-Barrier"
				}
				for L_1468_forvar0, L_1469_forvar1 in ipairs(L_1467_[1]) do
					local L_1470_ = {}
					L_1470_[3], L_1470_[2] = L_1468_forvar0, L_1469_forvar1
					L_1470_[4] = {
						[1] = "LoadFruit";
						[2] = L_1470_[2]
					};
					(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer(unpack(L_1470_[4]))
				end
			end
		end)
	end
end)
L_1_[93]["Raids"]:AddButton({
	["Name"] = L_1_[2]({
		"Buy Dungeon Chips [B",
		"eli]"
	}),
	["Description"] = "";
	["Callback"] = function()
		if not GetBP("Special Microchip") then
			L_1_[55]["Remotes"]["CommF_"]:InvokeServer("RaidsNpc", "Select", _G["SelectChip"])
		end
	end
})
L_1_[93]["Raids"]:AddButton({
	["Name"] = L_1_[2]({
		"Buy Dungeon Chips [D";
		"evil Fruit]"
	});
	["Description"] = "",
	["Callback"] = function()
		local L_1471_ = {}
		if GetBP("Special Microchip") then
			return
		end
		L_1471_[2] = {}
		L_1471_[1] = {}
		for L_1472_forvar0, L_1473_forvar1 in next, (L_1_[55]:WaitForChild("Remotes"))["CommF_"]:InvokeServer("GetFruits") do
			local L_1474_ = {}
			L_1474_[2], L_1474_[3] = L_1472_forvar0, L_1473_forvar1
			if L_1474_[3]["Price"] <= 490000 then
				table["insert"](L_1471_[2], L_1474_[3]["Name"])
			end
		end
		for L_1475_forvar0, L_1476_forvar1 in pairs(L_1471_[2]) do
			local L_1477_ = {}
			L_1477_[3], L_1477_[2] = L_1475_forvar0, L_1476_forvar1
			for L_1478_forvar0, L_1479_forvar1 in pairs(L_1_[15]) do
				if not GetBP("Special Microchip") then
					L_1_[55]["Remotes"]["CommF_"]:InvokeServer("LoadFruit", tostring(L_1477_[2]))
					L_1_[55]["Remotes"]["CommF_"]:InvokeServer("RaidsNpc", "Select", _G["SelectChip"])
				end
			end
		end
	end
})
AutoChipBeli = L_1_[93]["Raids"]:AddToggle({
	["Name"] = "Auto Buy Chip [Beli]";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1480_arg0)
		local L_1481_ = {}
		L_1481_[2] = L_1480_arg0
		_G["AutoChipBeli"] = L_1481_[2]
	end
})
task["spawn"](function()
	while task["wait"](1) do
		if _G["AutoChipBeli"] then
			pcall(function()
				if not GetBP("Special Microchip") then
					L_1_[55]["Remotes"]["CommF_"]:InvokeServer("RaidsNpc", "Select", _G["SelectChip"])
				end
			end)
		end
	end
end)
AutoChipFruit = L_1_[93]["Raids"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Buy Chip [Devil";
		" Fruit]"
	}),
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1482_arg0)
		local L_1483_ = {}
		L_1483_[2] = L_1482_arg0
		_G["AutoChipFruit"] = L_1483_[2]
	end
})
task["spawn"](function()
	while task["wait"](1) do
		if _G["AutoChipFruit"] then
			pcall(function()
				if not GetBP("Special Microchip") then
					local L_1484_ = {}
					L_1484_[3] = L_1_[55]["Remotes"]["CommF_"]:InvokeServer("GetFruits")
					L_1484_[2] = nil
					for L_1485_forvar0, L_1486_forvar1 in pairs(L_1484_[3]) do
						local L_1487_ = {}
						L_1487_[1], L_1487_[2] = L_1485_forvar0, L_1486_forvar1
						if L_1487_[2]["Price"] <= 490000 then
							L_1484_[2] = L_1487_[2]["Name"]
							break
						end
					end
					if L_1484_[2] then
						L_1_[55]["Remotes"]["CommF_"]:InvokeServer("LoadFruit", tostring(L_1484_[2]))
						L_1_[55]["Remotes"]["CommF_"]:InvokeServer("RaidsNpc", "Select", _G["SelectChip"])
					end
				end
			end)
		end
	end
end)
StartR = L_1_[93]["Raids"]:AddToggle({
	["Name"] = "Auto Start Raid",
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1488_arg0)
		local L_1489_ = {}
		L_1489_[1] = L_1488_arg0
		_G["Auto_StartRaid"] = L_1489_[1]
	end
})
task["spawn"](function()
	while task["wait"](Sec) do
		if not _G["Auto_StartRaid"] then
			continue
		end
		pcall(function()
			local L_1490_ = {}
			L_1490_[2] = game["Players"]["LocalPlayer"]
			L_1490_[1] = L_1490_[2]:FindFirstChild("PlayerGui")
			if IsRaidActive() then
				return
			end
			if not GetBP("Special Microchip") then
				return
			end
			if not L_1_["Move"].ActiveTarget then
				local btn = nil
				if World2 then
					local ci = workspace["Map"]:FindFirstChild("CircleIsland")
					local rs = ci and ci:FindFirstChild("RaidSummon2")
					local bt = rs and rs:FindFirstChild("Button")
					btn = bt and bt:FindFirstChild("Main")
				elseif World3 then
					local bc = workspace["Map"]:FindFirstChild("Boat Castle")
					local rs = bc and bc:FindFirstChild("RaidSummon2")
					local bt = rs and rs:FindFirstChild("Button")
					btn = bt and bt:FindFirstChild("Main")
				end
				if btn then
					local hrp = L_1490_[2]["Character"] and L_1490_[2]["Character"]:FindFirstChild("HumanoidRootPart")
					if hrp and (hrp["Position"] - btn["Position"])["Magnitude"] > 25 then
						_tp(btn["CFrame"] * CFrame["new"](0, 5, 0), true)
						return
					end
					local pp = btn:FindFirstChild("ProximityPrompt")
					local cd = btn:FindFirstChild("ClickDetector")
					if pp and type(fireproximityprompt) == "function" then pcall(fireproximityprompt, pp)
					elseif cd and type(fireclickdetector) == "function" then pcall(fireclickdetector, cd) end
				end
			end
		end)
	end
end)
-- ===================== NEXUS RAID ENGINE (v3.3: nearest-enemy + opened-island + unstick) =====================
L_1_["RaidStatus"] = "Idle"
L_1_["RaidTarget"] = nil
L_1_["_raidIslandIdx"] = nil
L_1_["_raidTravelToIdx"] = nil
L_1_["_raidAnchorSince"] = nil

Raiding = L_1_[93]["Raids"]:AddToggle({
	["Name"] = "Auto Raid + Next Island",
	["Description"] = "Flies to nearest alive raid NPC; follows highest opened Island 1 -> 5 without bouncing back; unsticks if no HP drops for 8s",
	["Default"] = false,
	["Callback"] = function(v)
		_G["Raiding"] = v
		if not v then
			L_1_["RaidTarget"] = nil
			L_1_["_raidIslandIdx"] = nil
			L_1_["_raidTravelToIdx"] = nil
			L_1_["RaidStatus"] = "Off"
		end
	end
})

task["spawn"](function()
	local seaNames = {
		Shark = true, Terrorshark = true, Piranha = true, ["Sea Beast"] = true, Leviathan = true,
		FishBoat = true, PirateBrigade = true, PirateGrandBrigade = true, GhostShip = true,
	}
	local stuck = { lastHp = nil, lastCount = nil, lastAt = 0, relocIdx = 0, relocUntil = 0 }
	local function resetStuck(now)
		stuck.lastHp, stuck.lastCount, stuck.lastAt, stuck.relocIdx, stuck.relocUntil = nil, nil, now or os.clock(), 0, 0
	end
	local function relocSpot(pos, k)
		local i = (math.max(k, 1) - 1) % 4
		if i == 0 then return pos + Vector3["new"](0, 8, 0) end
		local a = math.rad((i - 1) * 120)
		return pos + Vector3["new"](math.cos(a) * 14, 5, math.sin(a) * 14)
	end

	while task["wait"](0.15) do
		if not _G["Raiding"] then
			if L_1_["RaidTarget"] or L_1_["_raidTravelToIdx"] then
				L_1_["RaidTarget"] = nil
				L_1_["_raidIslandIdx"] = nil
				L_1_["_raidTravelToIdx"] = nil
				resetStuck()
			end
			continue
		end
		pcall(function()
			if not IsRaidActive() then
				L_1_["RaidTarget"] = nil
				L_1_["_raidIslandIdx"] = nil
				L_1_["_raidTravelToIdx"] = nil
				resetStuck()
				L_1_["RaidStatus"] = "Waiting for raid start..."
				if L_1_["Move"] then L_1_["Move"].Status = "Raid: waiting for raid start" end
				return
			end

			local char = plr["Character"]
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not hrp or not hum or hum["Health"] <= 0 then return end

			-- Server anchors HRP briefly during inter-island teleport; skip only for up to 3s
			if hrp["Anchored"] then
				L_1_["_raidAnchorSince"] = L_1_["_raidAnchorSince"] or os.clock()
				if os.clock() - L_1_["_raidAnchorSince"] < 3 then
					L_1_["RaidStatus"] = "Server teleporting..."
					return
				end
				pcall(function() hrp["Anchored"] = false end)
			else
				L_1_["_raidAnchorSince"] = nil
			end

			local islands = GetRaidIslands()
			local myPos = hrp["Position"]
			local now = os.clock()

			local function nearestIslandIdx(pos)
				local bi, bd = nil, math["huge"]
				for _, isl in ipairs(islands) do
					if isl.pos then
						local d = (pos - isl.pos)["Magnitude"]
						if d < bd then bd, bi = d, isl.idx end
					end
				end
				return bi, bd
			end

			-- Newest OPENED island (Island 5 -> 1): only opened islands exist in Locations during a raid.
			-- Prefer one within 3000 studs; otherwise highest opened marker anywhere.
			local openedIdx, farIdx = nil, nil
			for i = #islands, 1, -1 do
				local isl = islands[i]
				if isl.pos then
					farIdx = farIdx or isl.idx
					if (isl.pos - myPos)["Magnitude"] <= 3000 then
						openedIdx = isl.idx
						break
					end
				end
			end
			local nearMyIdx = nearestIslandIdx(myPos)
			local progress = L_1_["_raidIslandIdx"] or 1
			local detectedIdx = openedIdx or farIdx -- farIdx only when NO island marker is within 3000 studs
			if detectedIdx and detectedIdx > progress then progress = detectedIdx end
			if nearMyIdx and nearMyIdx > progress then progress = nearMyIdx end
			L_1_["_raidIslandIdx"] = progress

			-- Nearest alive enemy to PLAYER across opened raid islands (same selection rule as Farm Nearest)
			local best, bestD = nil, math["huge"]
			local hpSum, aliveCount = 0, 0
			for _, m in ipairs(workspace["Enemies"]:GetChildren()) do
				if m:IsA("Model") and not m:GetAttribute("IsBoat") and not seaNames[m["Name"]] then
					local r = L_1_["GetEnemyRoot"](m)
					local hp = L_1_["GetEnemyHP"](m)
					if r and hp > 0 and r["Position"]["Y"] > -5 then
						local allowed = true
						if #islands > 0 then
							local islIdx, dIsl = nearestIslandIdx(r["Position"])
							allowed = (dIsl ~= nil and dIsl <= 1000)
						end
						if allowed then
							hpSum += hp
							aliveCount += 1
							local d = (r["Position"] - myPos)["Magnitude"]
							if d < bestD then bestD, best = d, m end
						end
					end
				end
			end

			local function validTarget(m)
				if not m or not m["Parent"] then return false end
				local r = L_1_["GetEnemyRoot"](m)
				return r ~= nil and L_1_["GetEnemyHP"](m) > 0
			end

			local cur = L_1_["RaidTarget"]
			if best then
				L_1_["_raidTravelToIdx"] = nil
				if cur and validTarget(cur) then
					local cr = L_1_["GetEnemyRoot"](cur)
					local curD = (cr["Position"] - myPos)["Magnitude"]
					if best ~= cur and (bestD + 75) < curD then cur = best end
				else
					cur = best
				end
			elseif not validTarget(cur) then
				cur = nil
			end
			L_1_["RaidTarget"] = cur

			if cur then
				local cr = L_1_["GetEnemyRoot"](cur)
				local islIdx = nearestIslandIdx(cr["Position"])
				if islIdx and islIdx > progress then
					progress = islIdx
					L_1_["_raidIslandIdx"] = progress
				end
				-- Stuck watch: if total raid HP & count haven't changed for 8s, relocate close to break geometry lock
				if stuck.lastAt == 0 then stuck.lastAt = now end
				if stuck.lastHp == nil or hpSum < stuck.lastHp or aliveCount ~= stuck.lastCount then
					stuck.lastHp, stuck.lastCount, stuck.lastAt = hpSum, aliveCount, now
					stuck.relocIdx = 0
				elseif now - stuck.lastAt >= 8 then
					stuck.relocIdx += 1
					stuck.relocUntil = now + 3
					stuck.lastAt = now
				end

				local dist = (cr["Position"] - myPos)["Magnitude"]
				PosMonName = cur["Name"]
				L_1_["SetAimTarget"](cr["Position"], cr)
				if now < stuck.relocUntil then
					local spot = relocSpot(cr["Position"], stuck.relocIdx)
					L_1_["Move"].ArriveDist = 2.5
					L_1_["RaidStatus"] = "Unsticking #" .. tostring(stuck.relocIdx) .. " -> " .. tostring(cur["Name"])
					EquipWeapon(_G["SelectWeapon"])
					if not char:FindFirstChildOfClass("Tool") then L_1_["EnsureAnyWeapon"]() end
					_tp(CFrame["lookAt"](spot, cr["Position"]), true)
					L_1_["SeaSkillCaster"](cr["Position"], true)
				else
					L_1_["RaidStatus"] = "Island " .. tostring(islIdx or progress) .. " -> nearest: " .. tostring(cur["Name"]) .. " (" .. tostring(math["floor"](dist)) .. "m)"
					L_1_[4]["Kill"](cur, _G["Raiding"])
				end
				if not _G["Seriality"] and type(AttackNoCoolDown) == "function" then
					pcall(AttackNoCoolDown)
				end
			else
				resetStuck(now)
				-- No alive enemies right now: advance ONCE to next island and keep flying there
				-- continuously until mobs spawn (never recomputes nearest island -> never bounces back).
				local travelIdx = L_1_["_raidTravelToIdx"]
				if not travelIdx then
					travelIdx = math["min"](progress + 1, 5)
					L_1_["_raidTravelToIdx"] = travelIdx
				end
				if travelIdx > progress then L_1_["_raidIslandIdx"] = travelIdx end
				local targetIsl = nil
				for _, isl in ipairs(islands) do
					if isl.idx == travelIdx then targetIsl = isl break end
				end
				if not targetIsl then
					-- Marker for next island not replicated yet: hover at current island while waiting wave
					for _, isl in ipairs(islands) do
						if isl.idx == progress then targetIsl = isl break end
					end
					targetIsl = targetIsl or islands[#islands]
				end
				if targetIsl and targetIsl.inst then
					local cf = targetIsl.inst["CFrame"] * CFrame["new"](0, 45, 100)
					L_1_["RaidStatus"] = "Flying to Island " .. tostring(targetIsl.idx) .. " (waiting mobs)"
					if L_1_["Move"] then
						L_1_["Move"].ArriveDist = 5
						L_1_["Move"].Status = "Raid: flying to Island " .. tostring(targetIsl.idx)
					end
					_tp(cf, true)
				else
					L_1_["RaidStatus"] = "Waiting for raid islands / spawn"
				end
			end
		end)
	end
end)
-- =================== END NEXUS RAID ENGINE ===================

L_1_[93]["Raids"]:AddToggle({
	["Name"] = "Auto Awakening",
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1507_arg0)
		local L_1508_ = {}
		L_1508_[1] = L_1507_arg0
		_G["Auto_Awakener"] = L_1508_[1]
	end
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["Auto_Awakener"] and not IsRaidActive() then
				local map = workspace:FindFirstChild("Map")
				local church = map and (map:FindFirstChild("l'Église de Prophétie") or map:FindFirstChild("l'Ã‰glise de Prophétie", true))
				local inChurch = false
				if church then
					local okD, d = pcall(function() return plr:DistanceFromCharacter(church:GetPivot()["Position"]) end)
					inChurch = okD and d <= 150
				else
					local hrp = plr["Character"] and plr["Character"]:FindFirstChild("HumanoidRootPart")
					inChurch = hrp ~= nil and hrp["Position"]["Y"] > 250 and L_1_["NearPos"](hrp["Position"], Vector3["new"](-5373, 315, -3053), 200)
				end
				if not inChurch then
					if os.clock() - (L_1_["_lastAwkTp"] or 0) >= 2 then
						L_1_["_lastAwkTp"] = os.clock()
						L_1_["SafeCommF"]("Awakener", "Teleport")
					end
				else
					local chk = L_1_["SafeCommF"]("Awakener", "Check")
					if type(chk) ~= "table" then
						if chk ~= 0 and chk ~= nil then L_1_["SafeCommF"]("Awakener", "Teleport") end
					else
						local cost = tonumber(chk["Cost"]) or 0
						local frags = plr["Data"]["Fragments"]["Value"] or 0
						if frags < cost then
							L_1_["SafeCommF"]("Awakener", "Teleport")
						else
							L_1_["SafeCommF"]("Awakener", "Awaken")
							task["wait"](0.4)
							L_1_["SafeCommF"]("Awakener", "Teleport")
						end
					end
				end
			end
		end)
	end
end)
L_1_[93]["Raids"]:AddToggle({
	["Name"] = "Auto Teleport To Lab",
	["Default"] = false,
	["Callback"] = function(L_1509_arg0)
		local L_1510_ = {}
		L_1510_[1] = L_1509_arg0
		_G["TpLab"] = L_1510_[1]
		StopTween(_G["TpLab"])
		task["spawn"](function()
			while _G["TpLab"] and not L_1_["Move"].Closed do
				if World2 then
					_tp(CFrame["new"](-6438.73535, 250.645355, -4501.50684), true)
				elseif World3 then
					_tp(CFrame["new"](-5017.40869, 314.844055, -2823.0127, -0.925743818, 4.48217499e-08, -0.378151238, 4.55503146e-09, 1, 1.07377559e-07, .378151238, 9.7681621e-08, -0.925743818), true)
				end
				task["wait"](0.2)
			end
		end)
	end
})
L_1_[93]["Raids"]:AddSection({
	L_1_[2]({
		"Items Law/Order Swor",
		"d"
	})
})
L_1_[93]["Raids"]:AddButton({
	["Name"] = "Buy Microchip Law",
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BlackbeardReward", "Microchip", "2")
	end
})
L_1_[93]["Raids"]:AddButton({
	["Name"] = "Start Law Raids",
	["Description"] = "",
	["Callback"] = function()
		fireclickdetector(workspace["Map"]["CircleIsland"]["RaidSummon"]["Button"]["Main"]["ClickDetector"])
	end
})
L_1_[93]["Raids"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Buy Microchip L";
		"aw"
	});
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1511_arg0)
		local L_1512_ = {}
		L_1512_[1] = L_1511_arg0;
		(getgenv())["AutoBuyMicrochipLaw"] = L_1512_[1]
	end
})
spawn(function()
	while task["wait"](1) do
		if (getgenv())["AutoBuyMicrochipLaw"] then
			pcall(function()
				(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("BlackbeardReward", "Microchip", "2")
			end)
		end
	end
end)
L_1_[93]["Raids"]:AddToggle({
	["Name"] = "Auto Start Law Raids",
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1513_arg0)
		local L_1514_ = {}
		L_1514_[2] = L_1513_arg0;
		(getgenv())["AutoStartLawRaids"] = L_1514_[2]
	end
})
spawn(function()
	while task["wait"](1) do
		if (getgenv())["AutoStartLawRaids"] then
			pcall(function()
				fireclickdetector(workspace["Map"]["CircleIsland"]["RaidSummon"]["Button"]["Main"]["ClickDetector"])
			end)
		end
	end
end)
L_1_[93]["Raids"]:AddToggle({
	["Name"] = "Auto Kill Law";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1515_arg0)
		local L_1516_ = {}
		L_1516_[1] = L_1515_arg0
		_G["AutoLawKak"] = L_1516_[1]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["AutoLawKak"] then
			pcall(function()
				local L_1517_ = {}
				L_1517_[1] = GetConnectionEnemies("Order")
				if L_1517_[1] then
					repeat
						task["wait"]()
						L_1_[4]["Kill"](L_1517_[1], _G["AutoLawKak"])
					until _G["AutoLawKak"] == false or not L_1517_[1]["Parent"] or L_1517_[1]["Humanoid"]["Health"] <= 0
				else
					_tp(CFrame["new"](-6217.2021484375, 28.047645568848, -5053.1357421875))
				end
			end)
		end
	end
end)
L_1_[93]["Raids"]:AddSection({
	"Raids Dungeons"
})
L_1_[42] = game["Players"]["LocalPlayer"]
L_1_[83] = function()
	local L_1518_ = {}
	L_1518_[1] = L_1_[42]["Character"]
	return L_1518_[1] and L_1518_[1]:FindFirstChild("HumanoidRootPart")
end
L_1_[93]["Raids"]:AddToggle({
	["Name"] = "Auto Farm Dungeon";
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1519_arg0)
		local L_1520_ = {}
		L_1520_[2] = L_1519_arg0
		_G["AutoFarmDungeon"] = L_1520_[2]
	end
})
L_1_[50] = 5000
spawn(function()
	while task["wait"](.15) do
		if not _G["AutoFarmDungeon"] then
			continue
		end
		pcall(function()
			local L_1521_ = {}
			L_1521_[4] = game["Players"]["LocalPlayer"]
			L_1521_[5] = L_1521_[4]["Character"]
			L_1521_[1] = L_1521_[5] and L_1521_[5]:FindFirstChild("HumanoidRootPart")
			L_1521_[3] = L_1521_[5] and L_1521_[5]:FindFirstChildOfClass("Humanoid")
			if not L_1521_[1] or not L_1521_[3] or L_1521_[3]["Health"] <= 0 then
				return
			end
			for L_1522_forvar0, L_1523_forvar1 in pairs(workspace["Enemies"]:GetChildren()) do
				local L_1524_ = {}
				L_1524_[5], L_1524_[3] = L_1522_forvar0, L_1523_forvar1
				if not _G["AutoFarmDungeon"] then
					break
				end
				L_1524_[2] = L_1524_[3]:FindFirstChild("Humanoid")
				L_1524_[1] = L_1524_[3]:FindFirstChild("HumanoidRootPart")
				if L_1524_[2] and (L_1524_[1] and L_1524_[2]["Health"] > 0) then
					local L_1525_ = {}
					L_1525_[1] = (L_1524_[1]["Position"] - L_1521_[1]["Position"])["Magnitude"]
					if L_1525_[1] <= L_1_[50] then
						repeat
							task["wait"]()
							L_1_[4]["Kill"](L_1524_[3], true)
						until not _G["AutoFarmDungeon"] or not L_1524_[3]["Parent"] or L_1524_[2]["Health"] <= 0
					end
				end
			end
		end)
	end
end)
L_1_[93]["Raids"]:AddToggle({
	["Name"] = "TP Exit (1)",
	["Default"] = false,
	["Callback"] = function(L_1526_arg0)
		local L_1527_ = {}
		L_1527_[1] = L_1526_arg0
		_G["TPFloor1"] = L_1527_[1]
	end
})
L_1_[120] = false
L_1_[8] = function()
	local L_1528_ = {}
	L_1528_[2] = L_1_[83]()
	if not L_1528_[2] then
		return
	end
	for L_1529_forvar0, L_1530_forvar1 in pairs(workspace["Map"]["Dungeon"]:GetChildren()) do
		local L_1531_ = {}
		L_1531_[4], L_1531_[3] = L_1529_forvar0, L_1530_forvar1
		L_1531_[2] = L_1531_[3]:FindFirstChild("ExitTeleporter")
		if L_1531_[2] and L_1531_[2]:FindFirstChild("Root") then
			if (L_1528_[2]["Position"] - L_1531_[2]["Root"]["Position"])["Magnitude"] < 200 then
				return L_1531_[2]["Root"]
			end
		end
	end
end
task["spawn"](function()
	while task["wait"](.3) do
		if not _G["TPFloor1"] then
			L_1_[120] = false
			continue
		end
		if not L_1_[120] then
			local L_1532_ = {}
			L_1532_[2] = L_1_[8]()
			if L_1532_[2] then
				L_1532_[2] = L_1532_[2]["CFrame"] * CFrame["new"](0, 3, 0);
				(L_1_[83]())["CFrame"] = L_1532_[2]
				L_1_[120] = true
			end
		end
	end
end)
L_1_[93]["Raids"]:AddToggle({
	["Name"] = "TP Exit (2)",
	["Default"] = false;
	["Callback"] = function(L_1533_arg0)
		local L_1534_ = {}
		L_1534_[2] = L_1533_arg0
		_G["TPFloor2"] = L_1534_[2]
	end
})
L_1_[140] = false
task["spawn"](function()
	while task["wait"](.3) do
		local L_1535_ = {}
		if not _G["TPFloor2"] then
			L_1_[140] = false
			continue
		end
		if L_1_[140] then
			continue
		end
		L_1535_[2] = L_1_[83]()
		if not L_1535_[2] then
			continue
		end
		for L_1536_forvar0, L_1537_forvar1 in pairs(workspace["Map"]["Dungeon"]:GetChildren()) do
			local L_1538_ = {}
			L_1538_[4], L_1538_[5] = L_1536_forvar0, L_1537_forvar1
			L_1538_[2] = L_1538_[5]:FindFirstChild("EntranceTeleporter")
			L_1538_[1] = L_1538_[5]:FindFirstChild("ExitTeleporter")
			if L_1538_[2] and (L_1538_[1] and (L_1538_[2]:FindFirstChild("Root") and L_1538_[1]:FindFirstChild("Root"))) then
				if (L_1535_[2]["Position"] - L_1538_[2]["Root"]["Position"])["Magnitude"] < 100 then
					L_1535_[2]["CFrame"] = L_1538_[1]["Root"]["CFrame"] * CFrame["new"](0, 3, 0)
					L_1_[140] = true
					break
				end
			end
		end
	end
end)
L_1_[93]["Raids"]:AddToggle({
	["Name"] = "TP Exit (3)",
	["Default"] = false;
	["Callback"] = function(L_1539_arg0)
		local L_1540_ = {}
		L_1540_[1] = L_1539_arg0
		_G["TPFloor3"] = L_1540_[1]
	end
})
L_1_[131] = false
L_1_[66] = function()
	local L_1541_ = {}
	for L_1542_forvar0, L_1543_forvar1 in pairs(workspace["Map"]["Dungeon"]:GetChildren()) do
		local L_1544_ = {}
		L_1544_[4], L_1544_[3] = L_1542_forvar0, L_1543_forvar1
		L_1544_[2] = tonumber(L_1544_[3]["Name"])
		if L_1544_[2] and (not L_1541_[1] or L_1544_[2] > tonumber(L_1541_[1]["Name"])) then
			L_1541_[1] = L_1544_[3]
		end
	end
	return L_1541_[1]
end
task["spawn"](function()
	while task["wait"](.3) do
		if not _G["TPFloor3"] then
			L_1_[131] = false
			continue
		end
		if not L_1_[131] then
			local L_1545_ = {}
			L_1545_[1] = L_1_[66]()
			if L_1545_[1] and (L_1545_[1]:FindFirstChild("ExitTeleporter") and L_1545_[1]["ExitTeleporter"]:FindFirstChild("Root")) then
				(L_1_[83]())["CFrame"] = L_1545_[1]["ExitTeleporter"]["Root"]["CFrame"] * CFrame["new"](0, 3, 0)
				L_1_[131] = true
			end
		end
	end
end)
L_1_[93]["Raids"]:AddToggle({
	["Name"] = "TP Exit (4)",
	["Default"] = false,
	["Callback"] = function(L_1546_arg0)
		local L_1547_ = {}
		L_1547_[1] = L_1546_arg0
		_G["TPFloor4"] = L_1547_[1]
	end
})
L_1_[9] = false
L_1_[128] = function()
	local L_1548_ = {}
	L_1548_[3] = L_1_[83]()
	if not L_1548_[3] then
		return
	end
	L_1548_[4], L_1548_[2] = nil, math["huge"]
	for L_1549_forvar0, L_1550_forvar1 in pairs(workspace["Map"]["Dungeon"]:GetChildren()) do
		local L_1551_ = {}
		L_1551_[3], L_1551_[4] = L_1549_forvar0, L_1550_forvar1
		L_1551_[2] = L_1551_[4]:FindFirstChild("ExitTeleporter")
		if L_1551_[2] and L_1551_[2]:FindFirstChild("Root") then
			local L_1552_ = {}
			L_1552_[1] = (L_1548_[3]["Position"] - L_1551_[2]["Root"]["Position"])["Magnitude"]
			if L_1552_[1] < L_1548_[2] then
				L_1548_[2] = L_1552_[1]
				L_1548_[4] = L_1551_[2]["Root"]
			end
		end
	end
	return L_1548_[4]
end
task["spawn"](function()
	while task["wait"](.3) do
		if not _G["TPFloor4"] then
			L_1_[9] = false
			continue
		end
		if not L_1_[9] then
			local L_1553_ = {}
			L_1553_[1] = L_1_[128]()
			if L_1553_[1] then
				(L_1_[83]())["CFrame"] = L_1553_[1]["CFrame"] * CFrame["new"](0, 3, 0)
				L_1_[9] = true
			end
		end
	end
end)
L_1_[93]["Combat"]:AddSection({
	"Combat / AimBot"
})
__indexPlayer = L_1_[93]["Combat"]:AddParagraph({
	["Title"] = L_1_[2]({
		"All Players On Serve";
		"r :"
	});
	["Content"] = ""
})
spawn(function()
	while wait(Sec) do
		pcall(function()
			for L_1554_forvar0, L_1555_forvar1 in pairs((game:GetService("Players")):GetPlayers()) do
				local L_1556_ = {}
				L_1556_[3], L_1556_[2] = L_1554_forvar0, L_1555_forvar1
				if L_1556_[3] == 12 then
					__indexPlayer:SetDesc("All Players :" .. (" " .. (L_1556_[3] .. " / 12 [Max]")))
				elseif L_1556_[3] == 1 then
					__indexPlayer:SetDesc("All Players  :" .. (" " .. (L_1556_[3] .. " / 12")))
				else
					__indexPlayer:SetDesc("All Players  :" .. (" " .. (L_1556_[3] .. " / 12")))
				end
			end
		end)
	end
end)
__AimBotTurn = L_1_[93]["Combat"]:AddParagraph({
	["Title"] = "Aimbot Status :";
	["Content"] = ""
})
Checking_AimStatus = function()
	if _G["AimbotGun"] then
		return "Aimbot Guns"
	elseif _G["AimCam"] then
		return "Aimbot Camera"
	else
		return "OFF"
	end
end
spawn(function()
	while wait(.2) do
		pcall(function()
			if _G["AimMethod"] then
				__AimBotTurn:SetDesc(L_1_[2]({
					"Aimbot - Skills : Tr",
					"ue"
				}))
			elseif (_G["AimCam"] or _G["AimbotGun"]) and _G["AimMethod"] then
				__AimBotTurn:SetDesc("Aimbot - Skills |" .. (Checking_AimStatus() .. " :True"))
			else
				__AimBotTurn:SetDesc(L_1_[2]({
					"Aimbot - Skills : Fa",
					"lse"
				}))
			end
		end)
	end
end)
L_1_[39] = {}
for L_1557_forvar0, L_1558_forvar1 in pairs((game:GetService("Players")):GetChildren()) do
	local L_1559_ = {}
	L_1559_[3], L_1559_[1] = L_1557_forvar0, L_1558_forvar1
	table["insert"](L_1_[39], L_1559_[1]["Name"])
end
L_1_[93]["Combat"]:AddDropdown({
	["Name"] = "Select Players";
	["Description"] = "";
	["Options"] = L_1_[39];
	["Default"] = false,
	["Callback"] = function(L_1560_arg0)
		local L_1561_ = {}
		L_1561_[1] = L_1560_arg0
		_G["PlayersList"] = L_1561_[1]
	end
})
L_1_[93]["Combat"]:AddToggle({
	["Name"] = L_1_[2]({
		"Teleport To Select P";
		"layers"
	}),
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1562_arg0)
		local L_1563_ = {}
		L_1563_[2] = L_1562_arg0
		_G["TpPly"] = L_1563_[2]
		spawn(function()
			pcall(function()
				while _G["TpPly"] do
					wait()
					_tp((game:GetService("Players"))[_G["PlayersList"]]["Character"]["HumanoidRootPart"]["CFrame"])
				end
			end)
		end)
	end
})
L_1_[93]["Combat"]:AddToggle({
	["Name"] = L_1_[2]({
		"Spectate Select Play";
		"ers"
	}),
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1564_arg0)
		local L_1565_ = {}
		L_1565_[1] = L_1564_arg0
		SpectatePlys = L_1565_[1]
		spawn(function()
			repeat
				task["wait"](.1)
				if (game:GetService("Players")):FindFirstChild(_G["PlayersList"]) then
					workspace["Camera"]["CameraSubject"] = ((game:GetService("Players")):FindFirstChild(_G["PlayersList"]))["Character"]["Humanoid"]
				end
			until not SpectatePlys
			workspace["Camera"]["CameraSubject"] = L_1_[42]["Character"]["Humanoid"]
		end)
	end
})
L_1_[93]["Combat"]:AddDropdown({
	["Name"] = "Select Aim Method",
	["Description"] = "";
	["Options"] = {
		"Aim Player",
		"Nearest Aim"
	},
	["Default"] = false,
	["Callback"] = function(L_1566_arg0)
		local L_1567_ = {}
		L_1567_[2] = L_1566_arg0
		ABmethod = L_1567_[2]
	end
})
L_1_[93]["Combat"]:AddToggle({
	["Name"] = "Aimbot Method Skills",
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1568_arg0)
		local L_1569_ = {}
		L_1569_[1] = L_1568_arg0
		_G["AimMethod"] = L_1569_[1]
	end
})
spawn(function()
	while wait() do
		pcall(function()
			if _G["AimMethod"] and ABmethod == "Aim Player" then
				local L_1570_ = {}
				L_1570_[1] = L_1_[59]:FindFirstChild((getgenv())["PlayersList"])
				if L_1570_[1] and (L_1570_[1]["Character"] and L_1570_[1]["Character"]:FindFirstChild("HumanoidRootPart")) then
					if L_1570_[1]["Team"] ~= L_1_[42]["Team"] then
						MousePos = L_1570_[1]["Character"]["HumanoidRootPart"]["Position"]
					end
				end
			end
		end)
	end
end)
spawn(function()
	while wait() do
		pcall(function()
			if _G["AimMethod"] and ABmethod == "Nearest Aim" then
				local L_1571_ = {}
				L_1571_[2] = math["huge"]
				for L_1572_forvar0, L_1573_forvar1 in pairs(L_1_[59]:GetPlayers()) do
					local L_1574_ = {}
					L_1574_[3], L_1574_[1] = L_1572_forvar0, L_1573_forvar1
					if L_1574_[1] ~= L_1_[42] and (L_1574_[1]["Team"] ~= L_1_[42]["Team"] and (L_1574_[1]["Character"] and L_1574_[1]["Character"]:FindFirstChild("HumanoidRootPart"))) then
						local L_1575_ = {}
						L_1575_[2] = (L_1574_[1]["Character"]["HumanoidRootPart"]["Position"] - L_1_[42]["Character"]["HumanoidRootPart"]["Position"])["Magnitude"]
						if L_1575_[2] < L_1571_[2] then
							L_1571_[2] = L_1575_[2]
							MousePos = L_1574_[1]["Character"]["HumanoidRootPart"]["Position"]
						end
					end
				end
			end
		end)
	end
end)
L_1_[93]["Combat"]:AddToggle({
	["Name"] = L_1_[2]({
		"Aimbot Camera Closet";
		" Players"
	});
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1576_arg0)
		local L_1577_ = {}
		L_1577_[1] = L_1576_arg0
		_G["AimCam"] = L_1577_[1]
	end
})
task["spawn"](function()
	while task["wait"](Sec) do
		pcall(function()
			if _G["AimCam"] then
				local L_1578_ = {}
				L_1578_[1] = workspace["CurrentCamera"]
				repeat
					task["wait"]()
					local dist = 2000
					local closestPlr, Mag = nil, math.huge
					local myHead = plr["Character"] and plr["Character"]:FindFirstChild("Head")
					for _, other in ipairs(ply:GetPlayers()) do
						if other ~= plr and other["Character"] then
							local oHead = other["Character"]:FindFirstChild("Head")
							local oHum = other["Character"]:FindFirstChildOfClass("Humanoid")
							local oHrp = other["Character"]:FindFirstChild("HumanoidRootPart")
							if myHead and oHead and oHrp and oHum and oHum["Health"] > 0 then
								local d = (oHead["Position"] - myHead["Position"])["Magnitude"]
								if d < Mag then
									Mag = d
									closestPlr = oHrp["Position"]
								end
							end
						end
					end
					if not closestPlr or Mag > dist then
						break
					end
					L_1578_[1]["CFrame"] = CFrame["new"](L_1578_[1]["CFrame"]["Position"], closestPlr)
				until _G["AimCam"] == false
			end
		end)
	end
end)
L_1_[93]["Combat"]:AddSection({
	"Quests Players"
})
L_1_[93]["Combat"]:AddButton({
	["Name"] = "Get player quests",
	["Description"] = "";
	["Callback"] = function()
		pcall(function()
			(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("PlayerHunter")
		end)
	end
})
L_1_[93]["Combat"]:AddToggle({
	["Name"] = "Auto Get PlayerQuest",
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1584_arg0)
		local L_1585_ = {}
		L_1585_[1] = L_1584_arg0
		_G[L_1_[2]({
			"AutoReceivePlayerQue",
			"st"
		})] = L_1585_[1]
	end
})
spawn(function()
	while task["wait"](1) do
		if _G[L_1_[2]({
			"AutoReceivePlayerQue";
			"st"
		})] then
			pcall(function()
				(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("PlayerHunter")
			end)
		end
	end
end)
L_1_[93]["Combat"]:AddToggle({
	["Name"] = L_1_[2]({
		"Auto Kill Player Que";
		"st"
	});
	["Default"] = false,
	["Callback"] = function(L_1586_arg0)
		local L_1587_ = {}
		L_1587_[2] = L_1586_arg0
		_G["AutoPlayerHunter"] = L_1587_[2]
	end
})
spawn(function()
	while task["wait"]() do
		if _G["AutoPlayerHunter"] then
			if game["Players"]["LocalPlayer"]["PlayerGui"]["Main"]["Quest"]["Visible"] == false then
				task["wait"](.5);
				(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("PlayerHunter")
			else
				for L_1588_forvar0, L_1589_forvar1 in pairs((game:GetService("Workspace"))["Characters"]:GetChildren()) do
					local L_1590_ = {}
					L_1590_[1], L_1590_[3] = L_1588_forvar0, L_1589_forvar1
					if string["find"](game["Players"]["LocalPlayer"]["PlayerGui"]["Main"]["Quest"]["Container"]["QuestTitle"]["Title"]["Text"], L_1590_[3]["Name"]) then
						repeat
							task["wait"]()
						if not plr["Character"]:FindFirstChild("HasBuso") then
							replicated["Remotes"]["CommF_"]:InvokeServer("Buso")
						end
							if EquipWeapon then
								EquipWeapon(_G["SelectWeapon"])
							end
							Useskill = true
							_tp(L_1590_[3]["HumanoidRootPart"]["CFrame"] * CFrame["new"](1, 7, 3))
							L_1590_[3]["HumanoidRootPart"]["Size"] = Vector3["new"](60, 60, 60);
							(game:GetService("VirtualUser")):CaptureController();
							(game:GetService("VirtualUser")):Button1Down(Vector2["new"](1280, 672))
						until _G["AutoPlayerHunter"] == false or L_1590_[3]["Humanoid"]["Health"] <= 0
						Useskill = false;
						(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("AbandonQuest")
					end
				end
			end
		end
	end
end)
L_1_[93]["Combat"]:AddToggle({
	["Name"] = "Auto Enable PvP";
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1591_arg0)
		local L_1592_ = {}
		L_1592_[1] = L_1591_arg0
		_G["AutoPvP"] = L_1592_[1]
	end
})
spawn(function()
	while task["wait"](.5) do
		if _G["AutoPvP"] then
			local L_1593_ = {}
			L_1593_[2] = game["Players"]["LocalPlayer"]["PlayerGui"]
			if L_1593_[2] and (L_1593_[2]["Main"] and L_1593_[2]["Main"]:FindFirstChild("PvpDisabled")) then
				if L_1593_[2]["Main"]["PvpDisabled"]["Visible"] then
					pcall(function()
						(game:GetService("ReplicatedStorage"))["Remotes"]["CommF_"]:InvokeServer("EnablePvp")
					end)
				end
			end
		end
	end
end)
L_1_[93]["Combat"]:AddToggle({
	["Name"] = "Auto Safe Mode";
	["Default"] = false;
	["Callback"] = function(L_1594_arg0)
		local L_1595_ = {}
		L_1595_[2] = L_1594_arg0
		_G["SafeMode"] = L_1595_[2]
	end
})
spawn(function()
	while task["wait"](.1) do
		if _G["SafeMode"] then
			local L_1596_ = {}
			L_1596_[1] = game["Players"]["LocalPlayer"]["Character"]
			L_1596_[2] = L_1596_[1] and L_1596_[1]:FindFirstChild("HumanoidRootPart")
			if L_1596_[2] then
				local L_1597_ = {}
				L_1597_[2] = L_1596_[2]["CFrame"] * CFrame["new"](0, 200, 0)
				_tp(L_1597_[2])
			end
		end
	end
end)
L_1_[93]["Combat"]:AddSection({
	"LocalPlayer Settings"
})
L_1_[30] = game:GetService("Players")
L_1_[10] = game:GetService("UserInputService")
L_1_[119] = game:GetService("RunService")
L_1_[52] = L_1_[30]["LocalPlayer"]
L_1_[69] = false
L_1_[129] = 50
-- ===================== MANUAL FLY (CFrame Heartbeat, mobile-safe) =====================
-- Replaces BodyGyro/BodyVelocity + PlatformStand fly (which broke mobile joystick & flung on disable).
L_1_[115] = {
	["f"] = 0,
	["b"] = 0,
	["l"] = 0,
	["r"] = 0
}
L_1_[75] = function() end -- movement direction is read directly in NexusMove:ManualFlyStep
L_1_[102] = function(state)
	L_1_[69] = not not state
	local mv = L_1_["Move"]
	if mv then
		mv.ManualFly = L_1_[69]
		if not L_1_[69] then
			if not mv:IsFlying() then
				mv:StopFlight("Manual Fly toggled off")
			else
				mv.Status = "Manual Fly off (auto-flight still active)"
			end
		end
	end
end
L_1_[91] = function(speed)
	local s = tonumber(speed)
	if s then
		L_1_[129] = s
		getgenv()["ManualFlySpeed"] = s
	end
end
-- =================== END MANUAL FLY ===================

L_1_[93]["Combat"]:AddToggle({
	["Name"] = "Enable Fly",
	["Default"] = false;
	["Callback"] = function(L_1618_arg0)
		local L_1619_ = {}
		L_1619_[2] = L_1618_arg0
		L_1_[102](L_1619_[2])
	end
})
L_1_[93]["Combat"]:AddSlider({
	["Name"] = "Speed Fly Mode";
	["Min"] = 50;
	["Max"] = 500;
	["Default"] = 150;
	["Callback"] = function(L_1620_arg0)
		local L_1621_ = {}
		L_1621_[2] = L_1620_arg0
		L_1_[91](L_1621_[2])
	end
})
L_1_[93]["Combat"]:AddToggle({
	["Name"] = "Dash No Cooldown",
	["Default"] = false;
	["Callback"] = function(L_1622_arg0)
		local L_1623_ = {}
		L_1623_[1] = L_1622_arg0;
		(getgenv())["DodgeNoCD"] = L_1623_[1]
	end
})
L_1_[48] = function()
	local L_1624_ = {}
	L_1624_[1] = game["Players"]["LocalPlayer"]["Character"]:WaitForChild("Dodge")
	for L_1625_forvar0, L_1626_forvar1 in next, getgc() do
		local L_1627_ = {}
		L_1627_[2], L_1627_[3] = L_1625_forvar0, L_1626_forvar1
		if typeof(L_1627_[3]) == "function" then
			local L_1628_ = {}
			L_1628_[1] = getfenv(L_1627_[3])
			if L_1628_[1]["script"] == L_1624_[1] then
				for L_1629_forvar0, L_1630_forvar1 in next, getupvalues(L_1627_[3]) do
					local L_1631_ = {}
					L_1631_[1], L_1631_[3] = L_1629_forvar0, L_1630_forvar1
					if tostring(L_1631_[3]) == "0.4" then
						setupvalue(L_1627_[3], L_1631_[1], 0)
					end
				end
			end
		end
	end
end
L_1_[93]["Combat"]:AddToggle({
	["Name"] = L_1_[2]({
		"Instance Mink V3 [ I";
		"NF ]"
	}),
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1632_arg0)
		local L_1633_ = {}
		L_1633_[1] = L_1632_arg0
		InfAblities = L_1633_[1]
	end
})
spawn(function()
	while wait(.2) do
		pcall(function()
			if InfAblities then
				if not L_1_[42]["Character"]["HumanoidRootPart"]:FindFirstChild("Agility") then
					local L_1634_ = {}
					L_1634_[1] = L_1_[55]["FX"]["Agility"]:Clone()
					L_1634_[1]["Name"] = "Agility"
					L_1634_[1]["Parent"] = L_1_[42]["Character"]["HumanoidRootPart"]
				end
			else
				L_1_[42]["Character"]["HumanoidRootPart"]["Agility"]:Destroy()
			end
		end)
	end
end)
L_1_[93]["Combat"]:AddToggle({
	["Name"] = L_1_[2]({
		"Instance Energy [ IN";
		"F ]"
	}),
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1635_arg0)
		local L_1636_ = {}
		L_1636_[1] = L_1635_arg0
		infEnergy = L_1636_[1]
		if L_1636_[1] then
			getInfinity_Ability("Energy", infEnergy)
		end
	end
})
L_1_[93]["Combat"]:AddToggle({
	["Name"] = L_1_[2]({
		"Instance Soru [ INF ",
		"]"
	}),
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1637_arg0)
		local L_1638_ = {}
		L_1638_[1] = L_1637_arg0
		_G["InfSoru"] = L_1638_[1]
		if L_1638_[1] then
			getInfinity_Ability("Soru", _G["InfSoru"])
		end
	end
})
L_1_[93]["Combat"]:AddToggle({
	["Name"] = L_1_[2]({
		"Instance Observation",
		" Range [ INF ]"
	});
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1639_arg0)
		local L_1640_ = {}
		L_1640_[1] = L_1639_arg0
		_G["InfiniteObRange"] = L_1640_[1]
		if L_1640_[1] then
			getInfinity_Ability("Observation", _G["InfiniteObRange"])
		end
	end
})
L_1_[93]["Combat"]:AddToggle({
	["Name"] = "Ignore Same Teams";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1641_arg0)
		local L_1642_ = {}
		L_1642_[2] = L_1641_arg0
		_G["NoAimTeam"] = L_1642_[2]
	end
})
L_1_[93]["Combat"]:AddToggle({
	["Name"] = "Accept Allies",
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1643_arg0)
		local L_1644_ = {}
		L_1644_[2] = L_1643_arg0
		_G["AcceptAlly"] = L_1644_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["AcceptAlly"] then
			pcall(function()
				for L_1645_forvar0, L_1646_forvar1 in pairs(ply:GetChildren()) do
					local L_1647_ = {}
					L_1647_[3], L_1647_[2] = L_1645_forvar0, L_1646_forvar1
					if L_1647_[2]["Name"] ~= L_1_[42]["Name"] and (L_1647_[2]:FindFirstChild("Humanoid") and L_1647_[2]:FindFirstChild("HumanoidRootPart")) then
						((L_1_[55]:WaitForChild("Remotes")):WaitForChild("CommF_")):InvokeServer("AcceptAlly", L_1647_[2]["Name"])
					end
				end
			end)
		end
	end
end)
L_1_[93]["Travel"]:AddSection({
	"Travel - Worlds"
})
L_1_[93]["Travel"]:AddButton({
	["Name"] = L_1_[2]({
		"Travel East Blue (Wo",
		"rld 1)"
	}),
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("TravelMain")
	end
})
L_1_[93]["Travel"]:AddButton({
	["Name"] = L_1_[2]({
		"Travel Dressrosa (Wo",
		"rld 2)"
	});
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("TravelDressrosa")
	end
})
L_1_[93]["Travel"]:AddButton({
	["Name"] = "Travel Zou (World 3)",
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("TravelZou")
	end
})
L_1_[93]["Travel"]:AddSection({
	"Travel - Island"
})
Location = {}
for L_1648_forvar0, L_1649_forvar1 in pairs(workspace["_WorldOrigin"]["Locations"]:GetChildren()) do
	local L_1650_ = {}
	L_1650_[3], L_1650_[1] = L_1648_forvar0, L_1649_forvar1
	table["insert"](Location, L_1650_[1]["Name"])
end
Travelllll = L_1_[93]["Travel"]:AddDropdown({
	["Name"] = "Select Travelling",
	["Description"] = "",
	["Options"] = Location,
	["Default"] = false,
	["Callback"] = function(L_1651_arg0)
		local L_1652_ = {}
		L_1652_[2] = L_1651_arg0
		_G["Island"] = L_1652_[2]
	end
})
GoIsland = L_1_[93]["Travel"]:AddToggle({
	["Name"] = "Auto Travel";
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1653_arg0)
		local L_1654_ = {}
		L_1654_[1] = L_1653_arg0
		_G["Teleport"] = L_1654_[1]
		if L_1654_[1] then
			for L_1655_forvar0, L_1656_forvar1 in pairs(workspace["_WorldOrigin"]["Locations"]:GetChildren()) do
				local L_1657_ = {}
				L_1657_[1], L_1657_[3] = L_1655_forvar0, L_1656_forvar1
				if L_1657_[3]["Name"] == _G["Island"] then
					repeat
						wait()
						_tp(L_1657_[3]["CFrame"] * CFrame["new"](0, 30, 0))
					until not _G["Teleport"] or (Root and L_1_["NearPos"](Root["Position"], L_1657_[3]["CFrame"]["Position"], 12))
				end
			end
		end
	end
})
L_1_[93]["Travel"]:AddSection({
	"Travel - Portal"
})
if World1 then
	Location_Portal = {
		"Sky";
		"UnderWater"
	}
elseif World2 then
	Location_Portal = {
		"SwanRoom";
		"Cursed Ship"
	}
elseif World3 then
	Location_Portal = {
		"Castle On The Sea";
		"Mansion Cafe";
		"Hydra Teleport";
		"Canvendish Room",
		"Temple of Time"
	}
end
PortalTP = L_1_[93]["Travel"]:AddDropdown({
	["Name"] = "Select Portal",
	["Options"] = Location_Portal,
	["Default"] = false;
	["Callback"] = function(L_1658_arg0)
		local L_1659_ = {}
		L_1659_[2] = L_1658_arg0
		_G["Island_PT"] = L_1659_[2]
	end
})
L_1_[93]["Travel"]:AddButton({
	["Name"] = "requestEntrance";
	["Description"] = "",
	["Callback"] = function()
		if _G["Island_PT"] == "Sky" then
			L_1_[55]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](-7894, 5547, -380))
		elseif _G["Island_PT"] == "UnderWater" then
			L_1_[55]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](61163, 11, 1819))
		elseif _G["Island_PT"] == "SwanRoom" then
			L_1_[55]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](2285, 15, 905))
		elseif _G["Island_PT"] == "Cursed Ship" then
			L_1_[55]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](923, 126, 32852))
		elseif _G["Island_PT"] == "Castle On The Sea" then
			L_1_[55]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](-5097.93164, 316.447021, -3142.66602, -0.405007899, -4.31682743e-08, .914313197, -1.90943332e-08, 1, 3.8755779e-08, -0.914313197, -1.76180437e-09, -0.405007899))
		elseif _G["Island_PT"] == "Mansion Cafe" then
			L_1_[55]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](-12471.169921875, 374.94024658203, -7551.677734375))
		elseif _G["Island_PT"] == "Hydra Teleport" then
			L_1_[55]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](5643.4526367188, 1013.0858154297, -340.51025390625))
		elseif _G["Island_PT"] == "Canvendish Room" then
			L_1_[55]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](5314.5463867188, 22.562219619751, -127.06755065918))
		elseif _G["Island_PT"] == "Temple of Time" then
			L_1_[55]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](28310.0234, 14895.1123, 109.456741, -0.469690144, -2.85620132e-08, -0.882831335, -3.23509219e-08, 1, -1.51411736e-08, .882831335, 2.14487486e-08, -0.469690144))
		end
	end
})
L_1_[93]["Travel"]:AddSection({
	"Travel - NPCs"
})
for L_1660_forvar0, L_1661_forvar1 in pairs(L_1_[55]["NPCs"]:GetChildren()) do
	local L_1662_ = {}
	L_1662_[2], L_1662_[1] = L_1660_forvar0, L_1661_forvar1
	table["insert"](NPCList, L_1662_[1]["Name"])
end
NPCsPos = L_1_[93]["Travel"]:AddDropdown({
	["Name"] = "Select NPCs",
	["Options"] = NPCList,
	["Default"] = false;
	["Callback"] = function(L_1663_arg0)
		local L_1664_ = {}
		L_1664_[2] = L_1663_arg0
		NPClist = L_1664_[2]
	end
})
GoNPCs = L_1_[93]["Travel"]:AddToggle({
	["Name"] = "Auto Tween to NPC",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1665_arg0)
		local L_1666_ = {}
		L_1666_[2] = L_1665_arg0
		_G["TPNpc"] = L_1666_[2]
	end
})
spawn(function()
	while wait(Sec) do
		if _G["TPNpc"] then
			pcall(function()
				for L_1667_forvar0, L_1668_forvar1 in pairs(L_1_[55]["NPCs"]:GetChildren()) do
					local L_1669_ = {}
					L_1669_[2], L_1669_[3] = L_1667_forvar0, L_1668_forvar1
					if L_1669_[3]["Name"] == NPClist then
						_tp(L_1669_[3]["HumanoidRootPart"]["CFrame"])
					end
				end
			end)
		end
	end
end)
L_1_[93]["Shop"]:AddSection({
	"Shop Options"
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Buso",
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyHaki", "Buso")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Geppo",
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyHaki", "Geppo")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Soru";
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyHaki", "Soru")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Ken",
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("KenTalk", "Buy")
	end
})
L_1_[93]["Shop"]:AddSection({
	"Fighting - Style"
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Black Leg",
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyBlackLeg")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Electro";
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyElectro")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Fishman Karate";
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyFishmanKarate")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy DragonClaw";
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BlackbeardReward", "DragonClaw", "2")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Superhuman";
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuySuperhuman")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Death Step";
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyDeathStep")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Sharkman Karate";
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuySharkmanKarate")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy ElectricClaw";
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyElectricClaw")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy DragonTalon";
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyDragonTalon")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Godhuman",
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyGodhuman")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy SanguineArt",
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuySanguineArt")
	end
})
L_1_[93]["Shop"]:AddSection({
	"Accessory"
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Tomoe Ring",
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Tomoe Ring")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Black Cape";
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Black Cape")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Swordsman Hat";
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Swordsman Hat")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Bizarre Rifle",
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("Ectoplasm", "Buy", 1)
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Ghoul Mask";
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("Ectoplasm", "Buy", 2)
	end
})
L_1_[93]["Shop"]:AddSection({
	"Weapon World1"
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Cutlass",
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Cutlass")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Katana";
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Katana")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Iron Mace",
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Iron Mace")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Duel Katana",
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Duel Katana")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Triple Katana";
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Triple Katana")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Pipe",
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Pipe")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = L_1_[2]({
		"Buy Dual-Headed Blad";
		"e"
	});
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Dual-Headed Blade")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Bisento";
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Bisento")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Soul Cane";
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Soul Cane")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Slingshot";
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Slingshot")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Musket",
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Musket")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Dual Flintlock";
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Dual Flintlock")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Flintlock";
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Flintlock")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = L_1_[2]({
		"Buy Refined Flintloc",
		"k"
	});
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Refined Flintlock")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Cannon";
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BuyItem", "Cannon")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Kabucha",
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BlackbeardReward", "Slingshot", "2")
	end
})
L_1_[93]["Shop"]:AddSection({
	"Fragments shop"
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Refund Stats",
	["Description"] = "";
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BlackbeardReward", "Refund", "2")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Reroll Race",
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("BlackbeardReward", "Reroll", "2")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Ghoul Race";
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("Ectoplasm", " Change", 4)
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = L_1_[2]({
		"Buy Cyborg Race (2.5";
		"k)"
	});
	["Description"] = "",
	["Callback"] = function()
		L_1_[55]["Remotes"]["CommF_"]:InvokeServer("CyborgTrainer", " Buy")
	end
})
L_1_[93]["Shop"]:AddButton({
	["Name"] = "Buy Draco Race",
	["Callback"] = function()
		local L_1670_ = {}
		_tp(CFrame["new"](5814.4272460938, 1208.3267822266, 884.57855224609))
		L_1670_[2] = Vector3["new"](5814.4272460938, 1208.3267822266, 884.57855224609)
		L_1670_[1] = game["Players"]["LocalPlayer"]
		L_1670_[3] = L_1670_[1]["Character"] or L_1670_[1]["CharacterAdded"]:Wait()
		repeat
			wait()
		until (L_1670_[3]["HumanoidRootPart"]["Position"] - L_1670_[2])["Magnitude"] < 1
		L_1670_[4] = {
			[1] = {
				["NPC"] = "Dragon Wizard";
				["Command"] = "DragonRace"
			}
		};
		((game:GetService("ReplicatedStorage"))["Modules"]["Net"]:FindFirstChild(L_1_[2]({
			"RF/InteractDragonQue";
			"st"
		}))):InvokeServer(unpack(L_1670_[4]))
	end
})
L_1_[93]["Misc"]:AddSection({
	"Server - Function"
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = "Redeem All Codes";
	["Description"] = "",
	["Callback"] = function()
		local L_1671_ = {}
		L_1671_[1] = {
			"LIGHTNINGABUSE",
			"1LOSTADMIN";
			"ADMINFIGHT",
			"GIFTING_HOURS";
			"NOMOREHACK",
			"BANEXPLOIT";
			"WildDares";
			"BossBuild",
			"GetPranked";
			"EARN_FRUITS",
			L_1_[2]({
				"SUB2GAMERROBOT_RESET",
				"1"
			});
			"KITT_RESET",
			"Bignews",
			"CHANDLER";
			"Fudd10",
			"fudd10_v2",
			"Sub2UncleKizaru";
			"FIGHT4FRUIT",
			"kittgaming";
			"TRIPLEABUSE";
			"Sub2CaptainMaui",
			"Sub2Fer999",
			"Enyu_is_Pro",
			"Magicbus";
			"JCWK",
			"Starcodeheo",
			"Bluxxy",
			"SUB2GAMERROBOT_EXP1";
			"Sub2NoobMaster123",
			"Sub2Daigrock",
			"Axiore";
			"TantaiGaming",
			"StrawHatMaine",
			"Sub2OfficialNoobie";
			"TheGreatAce";
			"JULYUPDATE_RESET",
			"ADMINHACKED";
			"SEATROLLING";
			"24NOADMIN",
			"ADMIN_TROLL",
			"NEWTROLL";
			"SECRET_ADMIN";
			"staffbattle";
			"NOEXPLOIT",
			"NOOB2ADMIN",
			"CODESLIDE";
			"fruitconcepts",
			"krazydares"
		}
		L_1671_[4] = game:GetService("ReplicatedStorage")
		L_1671_[3] = L_1671_[4]:WaitForChild("Remotes")
		L_1671_[2] = L_1671_[3]:FindFirstChild("Redeem")
		if not L_1671_[2] then
			return
		end
		for L_1672_forvar0, L_1673_forvar1 in ipairs(L_1671_[1]) do
			local L_1674_ = {}
			L_1674_[1], L_1674_[3] = L_1672_forvar0, L_1673_forvar1
			task["wait"](0)
			pcall(function()
				if L_1671_[2]["InvokeServer"] then
					L_1671_[2]:InvokeServer(L_1674_[3])
				else
					L_1671_[2]:FireServer(L_1674_[3])
				end
			end)
		end
	end
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = "Rejoin Server",
	["Description"] = "";
	["Callback"] = function()
		(game:GetService("TeleportService")):Teleport(game["PlaceId"], game["Players"]["LocalPlayer"])
	end
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = "Hop Server";
	["Description"] = "";
	["Callback"] = function()
		task["spawn"](function()
			local L_1675_ = {}
			L_1675_[3] = game:GetService("HttpService")
			L_1675_[5] = game:GetService("TeleportService")
			L_1675_[7] = game["PlaceId"]
			L_1675_[4] = game:GetService("Players")
			L_1675_[1], L_1675_[2] = pcall(function()
				local L_1676_ = {}
				L_1676_[2] = L_1_[2]({
					"https://games.roblox",
					".com/v1/games/"
				}) .. (L_1675_[7] .. L_1_[2]({
					"/servers/Public?sort";
					"Order=Asc&limit=100"
				}))
				L_1676_[3] = game:HttpGet(L_1676_[2])
				return (L_1675_[3]:JSONDecode(L_1676_[3]))["data"]
			end)
			if L_1675_[1] and L_1675_[2] then
				local L_1677_ = {}
				for L_1678_forvar0, L_1679_forvar1 in pairs(L_1675_[2]) do
					local L_1680_ = {}
					L_1680_[3], L_1680_[2] = L_1678_forvar0, L_1679_forvar1
					if L_1680_[2]["playing"] < L_1680_[2]["maxPlayers"] then
						L_1677_[1] = L_1680_[2]["id"]
					end
				end
				if L_1677_[1] then
					pcall(function()
						L_1675_[5]:TeleportToPlaceInstance(L_1675_[7], L_1677_[1], L_1675_[4]["LocalPlayer"])
					end)
				end
			end
		end)
	end
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = L_1_[2]({
		"Hop to Lowest Player",
		"s"
	});
	["Description"] = "",
	["Callback"] = function()
		local L_1681_ = {}
		L_1681_[6] = game:GetService("HttpService")
		L_1681_[7] = game:GetService("TeleportService")
		L_1681_[4] = L_1_[2]({
			"https://games.roblox",
			".com/v1/games/"
		})
		L_1681_[5] = game["PlaceId"]
		L_1681_[2] = L_1681_[4] .. (L_1681_[5] .. L_1_[2]({
			"/servers/Public?sort";
			"Order=Asc&limit=100"
		}))
		function ListServers(L_1682_arg0)
			local L_1683_ = {}
			L_1683_[3] = L_1682_arg0
			L_1683_[1] = game:HttpGet(L_1681_[2] .. (L_1683_[3] and "&cursor=" .. L_1683_[3] or ""))
			return L_1681_[6]:JSONDecode(L_1683_[1])
		end
		repeat
			local L_1684_ = {}
			L_1684_[2] = ListServers(L_1681_[3])
			L_1681_[8] = L_1684_[2]["data"][1]
			L_1681_[3] = L_1684_[2]["nextPageCursor"]
		until L_1681_[8]
		L_1681_[7]:TeleportToPlaceInstance(L_1681_[5], L_1681_[8]["id"], L_1_[42])
	end
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = L_1_[2]({
		"Hop to Lowest Pings ";
		"Server"
	}),
	["Description"] = "";
	["Callback"] = function()
		local L_1685_ = {}
		L_1685_[13] = game:GetService("HttpService")
		L_1685_[12] = game:GetService("TeleportService")
		L_1685_[1] = game:GetService("Stats")
		L_1685_[5] = function(L_1686_arg0, L_1687_arg1)
			local L_1688_ = {}
			L_1688_[1], L_1688_[2] = L_1686_arg0, L_1687_arg1
			L_1688_[6] = string["format"](L_1_[2]({
				"https://games.roblox";
				".com/v1/games/%d/ser";
				"vers/Public?limit=%d"
			}), L_1688_[1], L_1688_[2])
			L_1688_[5], L_1688_[3] = pcall(function()
				return L_1685_[13]:JSONDecode(game:HttpGet(L_1688_[6]))
			end)
			if L_1688_[5] and (L_1688_[3] and L_1688_[3]["data"]) then
				return L_1688_[3]["data"]
			end
			return nil
		end
		L_1685_[10] = game["PlaceId"]
		L_1685_[9] = 100
		L_1685_[14] = L_1685_[5](L_1685_[10], L_1685_[9])
		if not L_1685_[14] then
			return
		end
		L_1685_[3] = L_1685_[14][1]
		for L_1689_forvar0, L_1690_forvar1 in pairs(L_1685_[14]) do
			local L_1691_ = {}
			L_1691_[1], L_1691_[3] = L_1689_forvar0, L_1690_forvar1
			if L_1691_[3]["ping"] < L_1685_[3]["ping"] and L_1691_[3]["maxPlayers"] > L_1691_[3]["playing"] then
				L_1685_[3] = L_1691_[3]
			end
		end
		L_1685_[6] = .5
		task["wait"](L_1685_[6])
		L_1685_[8] = 100
		L_1685_[7] = L_1685_[1]["Network"]["ServerStatsItem"]
		L_1685_[2] = L_1685_[7]["Data Ping"]:GetValueString()
		L_1685_[4] = tonumber(L_1685_[2]:match("(%d+)"))
		if L_1685_[4] >= L_1685_[8] then
			L_1685_[12]:TeleportToPlaceInstance(L_1685_[10], L_1685_[3]["id"])
		else
		end
	end
})
L_1_[103] = game:GetService("ReplicatedStorage")
L_1_[93]["Misc"]:AddTextBox({
	["Name"] = "Input Job Id",
	["Placeholder"] = "Job ID",
	["ClearOnFocus"] = true;
	["Callback"] = function(L_1692_arg0)
		local L_1693_ = {}
		L_1693_[1] = L_1692_arg0;
		(getgenv())["Job"] = L_1693_[1]
	end
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = "Teleport [Job ID]";
	["Callback"] = function()
		if (getgenv())["Job"] and (getgenv())["Job"] ~= "" then
			(game:GetService("TeleportService")):TeleportToPlaceInstance(game["PlaceId"], (getgenv())["Job"], game["Players"]["LocalPlayer"])
		end
	end
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = "Copy JobID";
	["Description"] = "";
	["Callback"] = function()
		setclipboard(tostring(game["JobId"]))
	end
})
L_1_[93]["Misc"]:AddSection({
	"Player Gui / Others"
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = L_1_[2]({
		"Open Awakenings Expe",
		"rt"
	}),
	["Description"] = "",
	["Callback"] = function()
		L_1_[42]["PlayerGui"]["Main"]["AwakeningToggler"]["Visible"] = true
	end
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = "Open Title Selection";
	["Description"] = "",
	["Callback"] = function()
		L_1_[103]["Remotes"]["CommF_"]:InvokeServer("getTitles", true)
		L_1_[42]["PlayerGui"]["Main"]["Titles"]["Visible"] = true
	end
})
DisbleChat = L_1_[93]["Misc"]:AddToggle({
	["Name"] = "Disable Chat GUI",
	["Description"] = "";
	["Default"] = false;
	["Callback"] = function(L_1694_arg0)
		local L_1695_ = {}
		L_1695_[1] = L_1694_arg0
		_G["Rechat"] = L_1695_[1]
		if _G["Rechat"] == true then
			local L_1696_ = {}
			L_1696_[1] = game:GetService("StarterGui")
			L_1696_[1]:SetCoreGuiEnabled(Enum["CoreGuiType"]["Chat"], false)
		elseif _G["chat"] == false then
			local L_1697_ = {}
			L_1697_[2] = game:GetService("StarterGui")
			L_1697_[2]:SetCoreGuiEnabled(Enum["CoreGuiType"]["Chat"], true)
		end
	end
})
DisbleLeaderB = L_1_[93]["Misc"]:AddToggle({
	["Name"] = L_1_[2]({
		"Disable Leader Board",
		" GUI"
	}),
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1698_arg0)
		local L_1699_ = {}
		L_1699_[1] = L_1698_arg0
		ReLeader = L_1699_[1]
		if ReLeader == true then
			local L_1700_ = {}
			L_1700_[1] = game:GetService("StarterGui")
			L_1700_[1]:SetCoreGuiEnabled(Enum["CoreGuiType"]["PlayerList"], false)
		elseif ReLeader == false then
			local L_1701_ = {}
			L_1701_[1] = game:GetService("StarterGui")
			L_1701_[1]:SetCoreGuiEnabled(Enum["CoreGuiType"]["PlayerList"], true)
		end
	end
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = "Set Pirate Team";
	["Description"] = "";
	["Callback"] = function()
		Pirates()
	end
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = "Set Marine Team",
	["Description"] = "",
	["Callback"] = function()
		Marines()
	end
})
UnPortal = L_1_[93]["Misc"]:AddToggle({
	["Name"] = "Unlock All Portals";
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1702_arg0)
		local L_1703_ = {}
		L_1703_[2] = L_1702_arg0
		_G["PortalUnLock"] = L_1703_[2]
	end
})
CstlePos_Miti = CFrame["new"](-5051.73583984375, 314.5412902832, -2993.2839355469)
Man3Pos_Miti = CFrame["new"](-12462.302734375, 374.94024658203, -7546.470703125)
HydraPos_Miti = CFrame["new"](-5102.92578125, 314.5412902832, -2946.5539550781)
HydratoCastle = CFrame["new"](5753.34716796875, 610.44982910156, -282.33071899414)
L_1_["LastPortalUse"] = 0
spawn(function()
	while wait(Sec) do
		pcall(function()
			if _G["PortalUnLock"] and (os.clock() - L_1_["LastPortalUse"]) > 3 then
				if L_1_[4]["Pos"](CstlePos_Miti, 8) then
					L_1_[103]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](-12471.169921875, 374.94024658203, -7551.677734375))
				elseif L_1_[4]["Pos"](Man3Pos_Miti, 8) then
					L_1_[103]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](-5072.08984375, 314.5412902832, -3151.1098632812))
				elseif L_1_[4]["Pos"](HydraPos_Miti, 8) then
					L_1_[103]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](5748.7587890625, 610.44982910156, -267.81704711914))
				elseif L_1_[4]["Pos"](HydratoCastle, 8) then
					L_1_[103]["Remotes"]["CommF_"]:InvokeServer("requestEntrance", Vector3["new"](-5072.08984375, 314.5412902832, -3151.1098632812))
				end
				if L_1_[4]["Pos"](CstlePos_Miti, 8) or L_1_[4]["Pos"](Man3Pos_Miti, 8) or L_1_[4]["Pos"](HydraPos_Miti, 8) or L_1_[4]["Pos"](HydratoCastle, 8) then
					L_1_["LastPortalUse"] = os.clock()
				end
			end
		end)
	end
end)
L_1_[93]["Misc"]:AddSection({
	L_1_[2]({
		"Graphics / Haki Stat",
		"s"
	})
})
HakiSt = {
	"State 0",
	"State 1",
	"State 2";
	"State 3";
	"State 4",
	"State 5"
}
HakiStat = L_1_[93]["Misc"]:AddDropdown({
	["Name"] = "Select Haki States",
	["Options"] = HakiSt;
	["Default"] = false,
	["Callback"] = function(L_1704_arg0)
		local L_1705_ = {}
		L_1705_[1] = L_1704_arg0
		_G["SelectStateHaki"] = L_1705_[1]
	end
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = "ChangeBusoStage";
	["Description"] = "",
	["Callback"] = function()
		if _G["SelectStateHaki"] == "State 0" then
			L_1_[103]["Remotes"]["CommF_"]:InvokeServer("ChangeBusoStage", 0)
		elseif _G["SelectStateHaki"] == "State 1" then
			L_1_[103]["Remotes"]["CommF_"]:InvokeServer("ChangeBusoStage", 1)
		elseif _G["SelectStateHaki"] == "State 2" then
			L_1_[103]["Remotes"]["CommF_"]:InvokeServer("ChangeBusoStage", 2)
		elseif _G["SelectStateHaki"] == "State 3" then
			L_1_[103]["Remotes"]["CommF_"]:InvokeServer("ChangeBusoStage", 3)
		elseif _G["SelectStateHaki"] == "State 4" then
			L_1_[103]["Remotes"]["CommF_"]:InvokeServer("ChangeBusoStage", 4)
		elseif _G["SelectStateHaki"] == "State 5" then
			L_1_[103]["Remotes"]["CommF_"]:InvokeServer("ChangeBusoStage", 5)
		end
	end
})
rtxM = L_1_[93]["Misc"]:AddToggle({
	["Name"] = "Turn on RTX Mode",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1706_arg0)
		local L_1707_ = {}
		L_1707_[5] = L_1706_arg0
		_G["RTXMode"] = L_1707_[5]
		L_1707_[1] = game["Lighting"]
		L_1707_[2] = Instance["new"](L_1_[2]({
			"ColorCorrectionEffec",
			"t"
		}), L_1707_[1])
		L_1707_[3] = Instance["new"](L_1_[2]({
			"ColorCorrectionEffec";
			"t"
		}), L_1707_[1])
		OldAmbient = L_1707_[1]["Ambient"]
		OldBrightness = L_1707_[1]["Brightness"]
		OldColorShift_Top = L_1707_[1]["ColorShift_Top"]
		OldBrightnessc = L_1707_[2]["Brightness"]
		OldContrastc = L_1707_[2]["Contrast"]
		OldTintColorc = L_1707_[2]["TintColor"]
		OldTintColore = L_1707_[3]["TintColor"]
		if not _G["RTXMode"] then
			return
		end
		task["spawn"](function()
		while _G["RTXMode"] and not L_1_["Move"].Closed do
			wait()
			L_1707_[1]["Ambient"] = Color3["fromRGB"](33, 33, 33)
			L_1707_[1]["Brightness"] = .3
			L_1707_[2]["Brightness"] = .176
			L_1707_[2]["Contrast"] = .39
			L_1707_[2]["TintColor"] = Color3["fromRGB"](217, 145, 57)
			game["Lighting"]["FogEnd"] = 999
			if not L_1_[42]["Character"]["HumanoidRootPart"]:FindFirstChild("PointLight") then
				local L_1708_ = {}
				L_1708_[2] = Instance["new"]("PointLight")
				L_1708_[2]["Parent"] = L_1_[42]["Character"]["HumanoidRootPart"]
				L_1708_[2]["Range"] = 15
				L_1708_[2]["Color"] = Color3["fromRGB"](217, 145, 57)
			end
		end
		-- Restore AFTER loop exits (was inside `while _G.RTXMode` -> unreachable dead code; screen stayed dark forever!)
		pcall(function()
			L_1707_[1]["Ambient"] = OldAmbient
			L_1707_[1]["Brightness"] = OldBrightness
			L_1707_[1]["ColorShift_Top"] = OldColorShift_Top
			L_1707_[2]["Contrast"] = OldContrastc
			L_1707_[2]["Brightness"] = OldBrightnessc
			L_1707_[2]["TintColor"] = OldTintColorc
			L_1707_[3]["TintColor"] = OldTintColore
			game["Lighting"]["FogEnd"] = 2500
			local hrpR = L_1_[42]["Character"] and L_1_[42]["Character"]:FindFirstChild("HumanoidRootPart")
			local plR = hrpR and hrpR:FindFirstChild("PointLight")
			if plR then plR:Destroy() end
		end)
		end)
	end
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = "Turn on Fast Mode";
	["Description"] = "",
	["Callback"] = function()
		for L_1709_forvar0, L_1710_forvar1 in next, workspace:GetDescendants() do
			local L_1711_ = {}
			L_1711_[3], L_1711_[2] = L_1709_forvar0, L_1710_forvar1
			if table["find"](L_1_[26], L_1711_[2]["ClassName"]) then
				L_1711_[2]["Material"] = "Plastic"
			end
		end
	end
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = "Turn on Low CPU";
	["Description"] = "";
	["Callback"] = function()
		LowCpu()
	end
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = L_1_[2]({
		"Turn on increase Boa",
		"ts"
	});
	["Description"] = "",
	["Callback"] = function()
		for L_1712_forvar0, L_1713_forvar1 in pairs(workspace["Boats"]:GetDescendants()) do
			local L_1714_ = {}
			L_1714_[3], L_1714_[2] = L_1712_forvar0, L_1713_forvar1
			if table["find"](L_1_[130], L_1714_[2]["Name"]) and tostring(L_1714_[2]["Owner"]["Value"]) == tostring(L_1_[42]["Name"]) then
				L_1714_[2]["VehicleSeat"]["MaxSpeed"] = 350
				L_1714_[2]["VehicleSeat"]["Torque"] = .2
				L_1714_[2]["VehicleSeat"]["TurnSpeed"] = 5
				L_1714_[2]["VehicleSeat"]["HeadsUpDisplay"] = true
			end
		end
	end
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = "Remove Sky Fog";
	["Description"] = "",
	["Callback"] = function()
		if Lighting:FindFirstChild("LightingLayers") then
			Lighting["LightingLayers"]:Destroy()
		end
		if Lighting:FindFirstChild("SeaTerrorCC") then
			Lighting["SeaTerrorCC"]:Destroy()
		end
		if Lighting:FindFirstChild("FantasySky") then
			Lighting["FantasySky"]:Destroy()
		end
	end
})
L_1_[93]["Misc"]:AddSection({
	"Configure - God"
})
L_1_[93]["Misc"]:AddButton({
	["Name"] = "Rain Fruits (Client)",
	["Description"] = "",
	["Callback"] = function()
		for L_1715_forvar0, L_1716_forvar1 in pairs((game:GetObjects(L_1_[2]({
			"rbxassetid://1475936",
			"8201"
		})))[1]:GetChildren()) do
			local L_1717_ = {}
			L_1717_[2], L_1717_[3] = L_1715_forvar0, L_1716_forvar1
			L_1717_[3]["Parent"] = game["Workspace"]["Map"]
			L_1717_[3]:MoveTo(L_1_[42]["Character"]["PrimaryPart"]["Position"] + Vector3["new"](math["random"](-50, 50), 100, math["random"](-50, 50)))
			if L_1717_[3]["Fruit"]:FindFirstChild("AnimationController") then
				((L_1717_[3]["Fruit"]:FindFirstChild("AnimationController")):LoadAnimation(L_1717_[3]["Fruit"]:FindFirstChild("Idle"))):Play()
			end
			L_1717_[3]["Handle"]["Touched"]:Connect(function(L_1718_arg0)
				local L_1719_ = {}
				L_1719_[1] = L_1718_arg0
				if L_1719_[1]["Parent"] == L_1_[42]["Character"] then
					L_1717_[3]["Parent"] = L_1_[42]["Backpack"]
					L_1_[42]["Character"]["Humanoid"]:EquipTool(L_1717_[3])
				end
			end)
		end
	end
})
briggt1 = L_1_[93]["Misc"]:AddToggle({
	["Name"] = "Turn on Full Bright";
	["Description"] = "",
	["Default"] = false;
	["Callback"] = function(L_1720_arg0)
		local L_1721_ = {}
		L_1721_[1] = L_1720_arg0
		bright = L_1721_[1]
		if L_1721_[1] == true then
			Lighting["Ambient"] = Color3["new"](1, 1, 1)
			Lighting["ColorShift_Bottom"] = Color3["new"](1, 1, 1)
			Lighting["ColorShift_Top"] = Color3["new"](1, 1, 1)
		else
			Lighting["Ambient"] = Color3["new"](0, 0, 0)
			Lighting["ColorShift_Bottom"] = Color3["new"](0, 0, 0)
			Lighting["ColorShift_Top"] = Color3["new"](0, 0, 0)
		end
	end
})
DayN = L_1_[93]["Misc"]:AddDropdown({
	["Name"] = "Select Time";
	["Description"] = "";
	["Options"] = {
		"Day",
		"Night"
	};
	["Default"] = false,
	["Callback"] = function(L_1722_arg0)
		local L_1723_ = {}
		L_1723_[2] = L_1722_arg0
		_G["SelectDN"] = L_1723_[2]
	end
})
dayornight = L_1_[93]["Misc"]:AddToggle({
	["Name"] = "Turn on Time";
	["Description"] = "";
	["Default"] = false,
	["Callback"] = function(L_1724_arg0)
		local L_1725_ = {}
		L_1725_[2] = L_1724_arg0
		_G["daylightN"] = L_1725_[2]
	end
})
task["spawn"](function()
	while task["wait"]() do
		if _G["daylightN"] then
			if _G["SelectDN"] == "Day" then
				Lighting["ClockTime"] = 12
			elseif _G["SelectDN"] == "Night" then
				Lighting["ClockTime"] = 0
			end
		end
	end
end)
walkWater = L_1_[93]["Misc"]:AddToggle({
	["Name"] = L_1_[2]({
		"Turn on Walk on Wate";
		"r"
	});
	["Description"] = "",
	["Default"] = true,
	["Callback"] = function(L_1726_arg0)
		local L_1727_ = {}
		L_1727_[1] = L_1726_arg0
		_G["WalkWater_Part"] = L_1727_[1]
		ToggleWalkOnSea(L_1727_[1])
	end
})
iceWalk = L_1_[93]["Misc"]:AddToggle({
	["Name"] = "Turn on Ice Walk",
	["Description"] = "",
	["Default"] = false,
	["Callback"] = function(L_1728_arg0)
		local L_1729_ = {}
		L_1729_[1] = L_1728_arg0
		_G["WalkWater"] = L_1729_[1]
	end
})
spawn(function()
	while task["wait"]() do
		if _G["WalkWater"] then
			pcall(function()
				if L_1_[42]["Character"] and L_1_[42]["Character"]:FindFirstChild("LeftFoot") then
					local L_1730_ = {}
					L_1730_[3] = L_1_[103]["Assets"]["Models"]["IceSpikes4"]:Clone()
					L_1730_[3]["Parent"] = workspace
					L_1730_[3]["Size"] = Vector3["new"](3 + math["random"](10, 12), 1.7, 3 + math["random"](10, 12))
					L_1730_[3]["Color"] = Color3["fromRGB"](128, 187, 219)
					L_1730_[3]["CFrame"] = CFrame["new"](L_1_[42]["Character"]["Head"]["Position"]["X"], -3.8, L_1_[42]["Character"]["Head"]["Position"]["Z"]) * CFrame["Angles"]((math["random"]() - .5) * .06, math["random"]() * 7, (math["random"]() - .5) * .07)
					L_1730_[1] = {}
					L_1730_[1]["Size"] = Vector3["new"](0, .3, 0)
					L_1730_[2] = TW:Create(L_1730_[3], TweenInfo["new"](2, Enum["EasingStyle"]["Quad"], Enum["EasingDirection"]["In"]), L_1730_[1])
					L_1730_[2]["Completed"]:Connect(function()
						L_1730_[3]:Destroy()
					end)
					L_1730_[2]:Play()
				end
			end)
		end
	end
end)
L_1_[43] = game["Players"]["LocalPlayer"]
L_1_[20] = function(m)
	return m ~= nil and L_1_["GetEnemyHP"](m) > 0
end
L_1_[134] = function(L_1733_arg0, L_1734_arg1)
	local L_1735_ = {}
	L_1735_[5], L_1735_[3] = L_1733_arg0, L_1734_arg1
	L_1735_[2] = (game:GetService("Workspace"))["Enemies"]:GetChildren()
	L_1735_[7] = (game:GetService("Players")):GetPlayers()
	L_1735_[4] = {}
	L_1735_[1] = (L_1735_[5]:GetPivot())["Position"]
	for L_1736_forvar0, L_1737_forvar1 in ipairs(L_1735_[2]) do
		local L_1738_ = {}
		L_1738_[4], L_1738_[1] = L_1736_forvar0, L_1737_forvar1
		L_1738_[3] = L_1_["GetEnemyRoot"](L_1738_[1])
		if L_1738_[3] and L_1_[20](L_1738_[1]) then
			local L_1739_ = {}
			L_1739_[2] = (L_1738_[3]["Position"] - L_1735_[1])["Magnitude"]
			if L_1739_[2] <= L_1735_[3] then
				table["insert"](L_1735_[4], L_1738_[1])
			end
		end
	end
	for L_1740_forvar0, L_1741_forvar1 in ipairs(L_1735_[7]) do
		local L_1742_ = {}
		L_1742_[2], L_1742_[1] = L_1740_forvar0, L_1741_forvar1
		if L_1742_[1] ~= L_1_[43] and L_1742_[1]["Character"] then
			local L_1743_ = {}
			L_1743_[2] = L_1742_[1]["Character"]:FindFirstChild("HumanoidRootPart")
			if L_1743_[2] and L_1_[20](L_1742_[1]["Character"]) then
				local L_1744_ = {}
				L_1744_[2] = (L_1743_[2]["Position"] - L_1735_[1])["Magnitude"]
				if L_1744_[2] <= L_1735_[3] then
					table["insert"](L_1735_[4], L_1742_[1]["Character"])
				end
			end
		end
	end
	return L_1735_[4]
end
function AttackNoCoolDown()
	local L_1745_ = {}
	L_1745_[7] = (game:GetService("Players"))["LocalPlayer"]
	L_1745_[10] = L_1745_[7]["Character"]
	if not L_1745_[10] then
		return
	end
	L_1745_[1] = nil
	for L_1746_forvar0, L_1747_forvar1 in ipairs(L_1745_[10]:GetChildren()) do
		local L_1748_ = {}
		L_1748_[3], L_1748_[1] = L_1746_forvar0, L_1747_forvar1
		if L_1748_[1]:IsA("Tool") then
			L_1745_[1] = L_1748_[1]
			break
		end
	end
	if not L_1745_[1] then
		return
	end
	L_1745_[14] = L_1_[134](L_1745_[10], 60)
	if #L_1745_[14] == 0 then
		return
	end
	L_1745_[11] = game:GetService("ReplicatedStorage")
	L_1745_[5] = L_1745_[11]:FindFirstChild("Modules")
	if not L_1745_[5] then
		return
	end
	L_1745_[4] = ((L_1745_[11]:WaitForChild("Modules")):WaitForChild("Net")):WaitForChild("RE/RegisterAttack")
	L_1745_[2] = ((L_1745_[11]:WaitForChild("Modules")):WaitForChild("Net")):WaitForChild("RE/RegisterHit")
	if not L_1745_[4] or not L_1745_[2] then
		return
	end
	L_1745_[6], L_1745_[12] = {}, nil
	for L_1749_forvar0, L_1750_forvar1 in ipairs(L_1745_[14]) do
		local L_1751_ = {}
		L_1751_[1], L_1751_[3] = L_1749_forvar0, L_1750_forvar1
		if not L_1751_[3]:GetAttribute("IsBoat") then
			local L_1752_ = {}
			L_1752_[1] = {
				"RightLowerArm";
				"RightUpperArm",
				"LeftLowerArm";
				"LeftUpperArm";
				"RightHand",
				"LeftHand"
			}
			L_1752_[2] = L_1751_[3]:FindFirstChild(L_1752_[1][math["random"](#L_1752_[1])]) or L_1_["GetEnemyRoot"](L_1751_[3]) or L_1751_[3]:FindFirstChild("Head")
			if L_1752_[2] then
				table["insert"](L_1745_[6], {
					L_1751_[3],
					L_1752_[2]
				})
				L_1745_[12] = L_1752_[2]
			end
		end
	end
	if not L_1745_[12] then
		return
	end
	L_1745_[4]:FireServer(0)
	L_1745_[13] = L_1745_[7]:FindFirstChild("PlayerScripts")
	if not L_1745_[13] then
		return
	end
	L_1745_[8] = L_1745_[13]:FindFirstChildOfClass("LocalScript")
	if L_1745_[8] and getsenv then
		local L_1753_ = {}
		L_1753_[1], L_1753_[3] = pcall(getsenv, L_1745_[8])
		if L_1753_[1] and type(L_1753_[3]) == "table" and L_1753_[3]["_G"] then
			L_1745_[9] = L_1753_[3]["_G"]["SendHitsToServer"]
		end
	end
	if type(L_1745_[9]) == "function" then
		pcall(L_1745_[9], L_1745_[12], L_1745_[6])
	else
		L_1745_[2]:FireServer(L_1745_[12], L_1745_[6])
	end
end
pcall(function()
	CameraShakerR = require(game["ReplicatedStorage"]["Util"]["CameraShaker"])
	if CameraShakerR and CameraShakerR.Stop then CameraShakerR:Stop() end
end)
get_Monster = function()
	local hrp = plr["Character"] and plr["Character"]:FindFirstChild("HumanoidRootPart")
	if not hrp then return false, nil, nil end
	local myPos = hrp["Position"]
	local bestPart, bestD = nil, 65
	local function consider(m)
		if not m or not m["Parent"] or L_1_["GetEnemyHP"](m) <= 0 then return end
		local r = L_1_["GetEnemyRoot"](m)
		if r then
			local d = (r["Position"] - myPos)["Magnitude"]
			if d < bestD then bestD, bestPart = d, r end
		end
	end
	for _, m in ipairs(workspace["Enemies"]:GetChildren()) do consider(m) end
	local sbs = workspace:FindFirstChild("SeaBeasts")
	if sbs then for _, m in ipairs(sbs:GetChildren()) do consider(m) end end
	return bestPart ~= nil, bestPart and bestPart["Position"] or nil, bestPart
end

task["spawn"](function()
	RunSer["Heartbeat"]:Connect(function()
		if not _G["Seriality"] or L_1_["Move"].Closed then return end
		pcall(function()
			AttackNoCoolDown()
			local char = plr["Character"]
			local tool = char and char:FindFirstChildOfClass("Tool")
			if not tool or tool["ToolTip"] ~= "Blox Fruit" then return end
			if tool:FindFirstChild("EatRemote", true) then return end -- NEVER Activate a physical fruit (eats/drops it!)
			if not getgenv()["OnFarm"] and not _G["SerialityAlwaysM1"] then return end
			local hasMob, mPos, mPart = get_Monster()
			if hasMob and mPos then
				L_1_["SetAimTarget"](mPos, mPart)
				local now = os.clock()
				if now - (L_1_["_lastFruitTap"] or 0) < 0.15 then return end
				L_1_["_lastFruitTap"] = now
				-- Modern client v4623 fruit M1: Tool:Activate() -> TAP move reads require(RS.Mouse).Hit (silent-aimed)
				pcall(function() tool:Activate() end)
				task["delay"](0.05, function()
					if tool and tool["Parent"] then pcall(function() tool:Deactivate() end) end
				end)
			end
		end)
	end)
end)

-- [Nexus Stella] Removed 5 stray trailing 'end' tokens from decompiled output
