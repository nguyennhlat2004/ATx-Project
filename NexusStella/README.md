# Nexus Stella ⭐

Rebranded, bug-fixed edition of the uploaded decompiled Blox Fruits hub source, migrated to **Redz UI V5** with a **Pvp-And-Sea Heartbeat movement engine**.

- **Window Title:** `Nexus Stella ⭐`
- **SubTitle:** `By nhat0258`
- **Config Folder:** `RedzConfig/` (`RedzConfig/NexusStella.json` for Redz flags with a `Flag`, `RedzConfig/NexusUI.json` for logo/UI state)
- **Toggle UI:** click/touch-drag the `NexusLogoGui` logo (custom `ATx.png` asset cached at `RedzConfig/NexusLogo_ATx.png`, fallback `rbxassetid://13347535978`) or press `RightControl`.

## Loadstring

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/NexusStella.lua"))()
```

## v3 — Pvp-And-Sea Movement, Farm & Sea Fixes

- **Unified CFrame Heartbeat movement (`getgenv().NexusMove` / `NexusStella.Move`):**
  - Replaced the legacy `Rip_Indra` TweenService part, `BodyClip` velocity noclip, and `BodyGyro`/`BodyVelocity`/`PlatformStand` fly with a single `RunService.Heartbeat(dt)` CFrame stepper + `Stepped` noclip (ported from `Pvp-And-Sea`).
  - **No red/orange `Highlight` on users/players:** all `Instance.new("Highlight")` code was removed, and leftover `highlight` / `BodyClip` / `Rip_Indra` objects from earlier runs are cleaned up automatically.
  - **Manual Fly (Combat tab):** mobile-joystick friendly (no `PlatformStand`), camera pitch controls ascent/descent on touch; `Space`/`E` up, `LeftCtrl`/`Q` down on PC; speed slider `50..500` (default `150`).
  - **Farm Fly Speed** slider (`100..600`, default `320`), **CFrame Walk** + speed slider, and **Infinite Jump** added under `Settings → Movement (Pvp-And-Sea)`.
- **Farm Level / NPC farming fixes:**
  - `FlyToAndWait(cf, stopDist, maxTime)` flies all the way to quest NPCs (and the Lv 2600+ Submarine NPC, previously capped at 2s / ~640 studs) before firing `StartQuest` / `SubmarineWorkerSpeak` — no more `_tp + wait(2)` desync.
  - Farm Level picks the alive quest mob **nearest to `PosM`** instead of whichever copy appears first in `workspace.Enemies`, and no longer fights itself with a duplicate 10-stud `_tp` next to `Kill`.
  - All 6 `SetAttribute("Locked", HumanoidRootPart.CFrame)` blocks replaced with a weak-keyed `LockedMobs` table + nil-safe `HumanoidRootPart`/`Humanoid` checks (`PosMonName` propagated for mob magnet).
  - Weapon scanner checks both equipped `Character` tools and `Backpack`; `_G.ChooseWP`/`SelectWeapon`/`Fast_Delay` defaults initialized on boot.
  - `BringEnemy` rewritten: filtered same-name CFrame magnet (`BringRange=350`, `MobM=6`) pinned every Heartbeat without tween spam or nil `R_`/`D_`/`MobM` crashes.
- **Sea & Boat (`SeaEvent → Sea & Boat Fly (Pvp-And-Sea)`):**
  - Added **Auto Fly To Sea**, **Sea Fly Speed** (default `500`), **Fly To My Boat**, **Auto Boat Height**, **Safe Boat (Max 90 X/Z)**, **Boat/Sea Height** (default `200`), and **Sea Walk Level** (default `-3`).
  - Seated `_tp` drives **only your own boat** via its `AssemblyRootPart` at `SetSpeedBoat` (default `300`); Ship Speed Modifier and boat noclip no longer touch other players' boats.
  - `KillSea` uses Pvp-And-Sea Terrorshark dive-dodge (`enemyY < -1` → hover `enemyY + 90` until `Y > -3`, otherwise `+40`, clamped above water); Shark/Piranha farming stays above sea level; SeaBeast hover at `Y=200` without per-tick `spawn()`.
  - `SailBoats` Lv Infinite sails straight out along `-X` from the boat instead of bogus `Z=37016.25`, and unwanted-enemy hover precedence (`not _G[...] and Check...`) fixed.
  - **Walk on Water** uses a local solid `NexusSeaWalkPart` platform instead of resizing global `WaterBase-Plane` (and no longer noclips the player through their own platform).
- **Fast Attack & misc:**
  - `"KuKi Attack"` renamed to **`"Ragebait Attack"`** (delay `0.1s`; legacy saved `"KuKi Attack"` configs auto-map).
  - `VirtualInputManager:SendKeyEvent` coerces string letters (`"Z"` → `Enum.KeyCode.Z`, 30 static sites + dynamic helper).
  - FastAttack hit-part fallback adds `HumanoidRootPart`/`Head` when arm parts and `PrimaryPart` are missing.
  - Fixed `Check_Eye()` decompiler typo (`R_[3]` → `L_530_[3]`, crashed `EyeStatus` loop every second) and nil-safe `GetWP` / `CakePrinceSpawner`.
  - `RedzLib.OnClose` → `ShutdownMovement()` disconnects `MoveHeartbeat`, `MoveStepped`, `InfJumpConn`, `ShipSpeedConn`, `NexusCFrameWalk`, and destroys `NexusSeaWalkPart`.

## Files

- `../NexusStella.lua` — main hub (58 prior verified source patches + v3 movement/sea/farm patches).
- `RedzUI.lua` — vendored Redz UI V5 based on `nhat0258/Redz-UI-Library` with runtime fixes:
  - `SetProps` coerces string enums (`"Left"`, `"Y"`, `"LayoutOrder"`, ...) into real `Enum` items and maps legacy `FontSize` -> `TextSize`.
  - `SaveFolder = "RedzConfig"` treated as a directory (`RedzConfig/NexusStella.json`).
  - `Window:SetVisible(bool)` / `Window:IsVisible()` / `redzlib.OnClose` cleanup callback; `DisplayOrder = 9990` so `NexusLogoGui` (`10000`) stays clickable above the window.
  - `MakeDrag` supports live mouse and **mobile touch** dragging on both Frames and GuiButtons, with drag threshold and connection cleanup.
  - Fixed `Dropdown:Select` (previously referenced out-of-scope `Options` and non-existent `Val.Active()`), `Dropdown:Add` / `Dropdown:Remove`, `AddMinimizeButton` stroke props, `AddSlider` default scale drift + touch support + `Increment` alias, `AddTextBox` `Placeholder` / `ClearOnFocus` aliases.
  - Falls back to official `nhat0258/Redz-UI-Library/main/Main.lua` with a compatibility shim if the vendored file cannot be fetched.

## Validation

- `luau-compile --null`: clean on both `NexusStella.lua` and `NexusStella/RedzUI.lua`.
- `luau-analyze`: zero analyzer diagnostics referencing any v3 movement/farm/sea symbols.
- Headless Roblox/executor mock runtime (virtual-clock scheduler where `task.wait()` resumes with elapsed `dt` so all background `while task.wait(...)` loops actually execute, plus synced `BasePart.Position`/`CFrame` and pure-rotation `CFrame.Rotation`):
  - **86/86** assertions passed on vendored Redz (`EXIT=0`).
  - **77/77** assertions passed on official Redz fallback (`EXIT=0`).
  - Covers mobile `Touch` drag (logo + window), Heartbeat flight distance/snap, farm-flag start/stop, zero player `Highlight`, `FlyToAndWait`, Manual Fly, Walk on Sea, `EquipWeapon` → `Kill` → 30-stud hover, `LockedMobs`, `BringEnemy`/`PinMagnetMobs`, Terrorshark dive-dodge, `Enum.KeyCode` coercion, own-boat isolation/seated drive/`AutoBoatHeight`, and full `OnClose` disconnection for clean re-execution.
