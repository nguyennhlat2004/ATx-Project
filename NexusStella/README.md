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


## v3.1 — Deterministic Stop, True-Nearest Farm & Farm Level Reliability

- **Turning toggles OFF always stops flight:**
  - Global `Tab:AddToggle` OFF hook: when no farm flag remains active, calls `NexusMove:StopFlight()` **immediately** (0s); otherwise converts any target to stream mode so it must be refreshed within **0.35s**.
  - Stream targets (`_tp(cf, true)`) expire purely on `_tp` refresh cadence — **never gated by `shouldTween`**, so leaked `_G` flags from combo loops (`SailBoats`, `Raiding`, `Prehis_Find`, ...) can no longer keep the character flying/hovering forever.
  - One-shot TP (`topos` / single `_tp` from idle) still flies all the way to its destination, and `StopMovement()` / **Settings → Stop All Fly / Tween NOW** cancels it instantly.
  - `FlyToAndWait(cf, stopDist, maxTime, shouldContinue)` takes the owning toggle's predicate (`_G.Level`, `_G.FarmBoss`, ...) and aborts within **≤0.05s** when toggled off (previously blocked up to 35–45s).
  - `EnterFlightPhysics` / `ExitFlightPhysics` save & restore exact per-part `CanCollide`, `Humanoid.AutoRotate`, and disabled `HumanoidStateType`s (`Swimming`, `FallingDown`, `Ragdoll`, `Climbing`, `Seated`), returning control to gravity cleanly on stop.
- **Auto Farm Nearest rewritten:** sorts `workspace.Enemies` by **real 3D distance to your HRP** (old code used unsorted `pairs()` order and crashed on boat models lacking `Humanoid`), skips sea events/boats, adds **Nearest: Ignore Bosses** (default ON, uses `BossList` + Elite bosses) and **Nearest Max Range** (default `1500` studs), and re-evaluates every `0.15s` with `75`-stud hysteresis instead of locking onto the first model until death.
- **Farm Level fly fixes:**
  - `Kill` / `Kill2` / `KillSea` now set the hover `_tp` target **before** checking for an equipped `Tool` (previously returned early and never flew when no weapon was equipped), with `EnsureAnyWeapon()` fallback (Melee → Sword → Blox Fruit → Gun).
  - Seated characters break `SeatWeld` on frame 1 **without** moving CFrame (matching `Pvp-And-Sea`), preventing seat snap-back that blocked takeoff; flight begins on frame 2.
  - Long inter-island travel (>2000m) boosts to **Long-Range Fly Speed** (default `600`, toggleable) and `FlyToAndWait` auto-sizes its timeout from distance (up to `120s`, no hard 35s cutoff).
  - `QuestCheck` Lv `>= 2725` has no upper 2800 cap.
  - Fixed `CFrameWalk` render-step self-blocking (`IsFlying()` included `CFrameWalk`, so it returned immediately every frame).
  - Live **Settings → Movement Status** paragraph shows `FLYING`/`IDLE`, current action, target CFrame + remaining meters, `[stream]`/`[one-shot]`, and last stop reason.

## v3.2 — Auto Raid Nearest-Enemy + Monotonic Island Travel & Bone Count Fixes

- **Auto Raid + Next Island rewritten (`Raids` tab):**
  - **Nearest-enemy targeting like Farm Nearest:** scans alive raid NPCs across `Island 1..5` (`workspace._WorldOrigin.Locations`, within 800 studs of any raid island), picks the enemy **closest to your HRP** (75-stud hysteresis so it doesn't flip-flop between two equal-distance mobs), skips boats & sea events, then runs `Kill` (equips `_G.SelectWeapon` or `EnsureAnyWeapon()` fallback, flies to 30-stud melee/sword hover or 10-stud fruit hover) + `AttackNoCoolDown()` fallback even when the Fast Attack toggle is off.
  - **Monotonic Island 1 → 5 progression (no bounce-back):** old code recomputed *nearest island to HRP* every 0.3s, so flying halfway toward Island 2 snapped the target back to Island 1. Progress now only moves forward (`max(progress, currentIsland)`); when an island is cleared with no mobs yet, it advances **once** to `progress + 1` and keeps streaming `_tp` toward that island while waiting for the wave to spawn (old code fired a single `_tp` then `wait(1)`, breaking stream cadence).
  - **Removed `Sit` / `PlatformStand` / permanent `Anchored` skip** that froze movement mid-flight; HRP is unanchored if the server leaves it anchored for >3s after inter-island teleport.
  - **Crash-proof raid detection (`IsRaidActive()`):** `pcall`-wrapped lookup of `Main.TopHUDList.RaidTimer` → `Main.RaidTimer` → `Main.Timer`, with proximity-to-raid-island (≤1500 studs) fallback if the HUD path is missing (old unprotected `TopHUDList.RaidTimer` indexing killed the raid coroutine silently).
  - Live `Raiding Status` paragraph shows active state plus current island, nearest target + distance, inter-island travel, or waiting state. `Auto Start Raid` no longer hard-aborts when `TopHUDList` is missing.
- **Bone count check / display fixed everywhere:**
  - Added `GetBoneCount()` (exported as `NexusStella.GetBoneCount()`): reads `Bones` / `Bone` from `getInventory` with `pcall` + numeric coercion (`"275"` → `275`), tolerates missing `Type` field, caches last known count if the remote temporarily fails, and never confuses Death King's `("Bones","Check")` remaining-roll count (`1`/`0`) with Bones in inventory.
  - `GetM()` is now `pcall`-wrapped, nil-safe on `getInventory` returning `nil`, and soft-filters `Type` (accepts `"Bone"`/`"Bones"` alias).
  - Info tab `StatusBone` no longer dies outside Sea 3 / on Death King remote errors (previously unprotected `InvokeServer("Bones","Check")` killed the loop permanently). Main tab `CheckingBone` uses `GetBoneCount()` at 0.5s cadence.
  - CDK `Bones < 50` check uses numeric `GetBoneCount()` (previously compared raw remote return, erroring on `nil`/string).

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
- `luau-analyze`: zero analyzer diagnostics referencing any v3/v3.1/v3.2 movement/farm/raid/bone symbols.
- Headless Roblox/executor mock runtime (virtual-clock scheduler where `task.wait()` resumes with elapsed `dt` so all background `while task.wait(...)` loops actually execute, plus synced `BasePart.Position`/`CFrame` and pure-rotation `CFrame.Rotation`):
  - **116/116** assertions passed on vendored Redz (`EXIT=0`).
  - **107/107** assertions passed on official Redz fallback (`EXIT=0`).
  - Covers mobile `Touch` drag (logo + window), Heartbeat flight distance/snap, farm-flag start/stop, zero player `Highlight`, `FlyToAndWait`, Manual Fly, Walk on Sea, `EquipWeapon` → `Kill` → 30-stud hover, `LockedMobs`, `BringEnemy`/`PinMagnetMobs`, Terrorshark dive-dodge, `Enum.KeyCode` coercion, own-boat isolation/seated drive/`AutoBoatHeight`, sticky-flag stream timeout, instant UI toggle-off stop, one-shot continuation + cancel, `FlyToAndWait` predicate abort, weaponless `Kill` flight, seated frame-1 unsit, true-nearest NPC selection over far bosses/sharks, `CFrameWalk` movement, v3.2 Bone count (string Count, missing Type, empty inventory, remote-error fallback), v3.2 Auto Raid (nearest mob over first-in-list, cross-island pursuit without bounce-back, single-step monotonic next-island stream while waiting spawn, missing-HUD proximity fallback, clean toggle-off stop), and full `OnClose` disconnection for clean re-execution.
