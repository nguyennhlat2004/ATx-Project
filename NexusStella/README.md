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

## v4.0 — Clean Modular Rebuild (branch `v4-rebuild`, not yet promoted to `main`)

`main/NexusStella.lua` is intentionally left untouched (live v3.3; v3.4 checkpoint lives on `backup/baimia-v3.4` / tag `baimia-v3.4-checkpoint`). The v4 rewrite is generated from `NexusStella/src/*.lua` into **`NexusStella.v4.lua`**:

```bash
python3 NexusStella/bundle_v4.py                 # sorted src/*.lua (skips _*), 13_boot_tail.lua stays last
luau-compile --null NexusStella.v4.lua           # syntax / register-limit check
python3 /home/user/tools/nexus/run_v4_test.py && luau /tmp/nexus_v4_test.luau
python3 /home/user/tools/nexus/run_v4_test.py --official && luau /tmp/nexus_v4_official_test.luau
```

- **Phase 1 (checkpoint `baimia-v4.0-p1-checkpoint`):**
  - Clean `ff_fast_farm.lua` core (`2026-12-03.1`) split into `00`–`13` engine modules + `11_redz_ui.lua` (all 14 Redz V5 tabs, patched vendored Redz first, official Redz V5 + `MinimizeBtn` shim fallback).
  - Zero key gates: all 12 primary modes / hunts (`circuit`, `raid`, `seaevents`, `levi`, `prehistoric`, `pvp`, `fruit`, `berry`, `recipe`, `flower`, `ember`, `halloween`) report `packState == "open"`.
  - Per-mode **Fight With** single-weapon lock & **Mastery Goal** (`CFG.FightWith[mode]`, `CFG.FightGoal[mode]`, `CFG.MasteryStop`) at the top of `Tabs.Combat`, plus `RS.Mouse` silent aim hooked only while casting.
- **Phase 2 (`src/10b_nexus_extras.lua`, exported as `P.extras` / `_G.NexusExtras`):**
  - **Abortable job registry:** every job owns an abort token checked at most every `0.1s` in `NX.wait`; crashed jobs clear their flag/toggle and release the BFF engine instead of leaving stuck flags.
  - **Single farm driver:** chains borrow BFF through `NX.claimFarm` / `NX.parkFarm` / `NX.releaseFarm`, snapshot & restore the user's original `MasteryWeapon` / `MasteryStop`, claim `U.activePrimary` + `NX.uiOwner` so stale async Redz `SetToggle(false)` callbacks cannot wipe fresh flags, and yield (even while parked between steps) when the user switches primary mode or closes the UI.
  - **Fighting-style & Soul Guitar chains:** Superhuman, Death Step (Library Key), Sharkman Karate (Water Key), Electric Claw, Dragon Talon (Fire Essence via Bones), Godhuman (all V2 ≥ 400 + Dragon Scale / Fish Tail / Mystic Droplet / Magma Ore), Sanguine Art (Leviathan Heart / Vampire Fang / Demonic Wisp / Dark Fragment) and Soul Guitar materials + Full-Moon puzzle remotes — driving BFF Farm Level quest with a single mastery weapon when a prerequisite needs levels.
  - **Auto Material:** Sea 1/2/3 material → mob / sea / `requestEntrance` table (`getInventory` count with `Bone` ↔ `Bones` alias).
  - **Fishing:** `FishReplicated.FishingRequest` state machine (`StartCasting` → `CastLineAtLocation` on water height, `Catching` with Reel-Bar GUI reading when present → `Catch`), bait craft & Angler / FinishQuest / SellFish helpers; sets `P.toolHold` so BFF `equip()` never tugs the rod back into `Backpack`, with mandatory loop back-off so an early-exiting controller can never spin without yielding.
  - **Shop / Craft / Stats / Raid / Codes:** exact `CommF_` v4623 commands for abilities, styles, weapons, accessories, Fragment/Race/Bones/Gravestone/Candy shops, `CraftItem` sea & volcano crafts (plus `Modules.Net RF/Craft` Volcanic Magnet & bait), bulk even-split `AddPoint` stats, `Awakener` Check → Awaken (only when `Fragments >= Cost`) → Teleport, Law chip + summon & Order farm, `ChangeBusoStage`, and 56 deduplicated `Remotes.Redeem` gift codes.
  - **ESP & World / Prehistoric / Travel:** skip-self team-colored `BillboardGui` ESP (`studs / 5` meters: Player, Fruit, Chest, Island, Flower, Berry, Mirage) destroyed completely when off / on `OnClose`; Travel Sea 1/2/3 + SetSpawn + island/NPC/player TP & spectate; Dojo / Uzoth / Draco / Race V2–V4 / Mirage / Spy / Kitsune / boat shortcuts.
  - **Movement & Visuals:** Manual Fly (`BodyVelocity`, yields completely while BFF farm runs), NoClip restoring original `CanCollide`, Infinite Jump, WalkSpeed / JumpPower when idle, No VFX / No Fog / Full Bright with restore, Low CPU that **never touches `WaterBase-Plane`**, and a one-click **PANIC** stop button.
  - **UI hygiene:** weapon dropdown refresh is debounced (`0.25s`), signature-gated and per-dropdown deduplicated across `Backpack` + `Character` add/remove so rapid equip/unequip never accumulates duplicate Redz options or Tween storms.
- **Verification:** 15 modules (~1.286 MB), `luau-compile --null` clean; **98/98** headless mock assertions (V1–V23, including multi-return `tonumber((task.wait()))`, early-exit back-off, rod tug-of-war, parked/active handoff, ESP leak, NoClip restore, Fly yield and `WaterBase-Plane` safety) pass on both vendored and `--official` Redz V5.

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

## v3.3 — Full Mechanics Audit: Sea/Terrorshark Engine, True Silent Aim, Hitbox Grow & Raid Unstick

Cross-referenced against **Redz Hub's latest update** (`rz_Functions` / `SeaManager` / `RaidManager`), the open-source **`JodLHarDxD/blox-fast-farm`** research codebase (decompiled client `v4623` + in-game `sea_probe` logs from 2026-10), **`Pvp-And-Sea`**, and the **Blox Fruits Wiki** (Terrorshark / Dangerous Sea mechanics):

- **New non-blocking Sea Engine (`SeaEvent` tab, 0.1s state machine):**
  - **Auto Terror Shark (and any sea entity toggle) now handles the whole boat lifecycle by itself** when **Auto Buy & Sail Boat (Sea Events)** is ON (default ON). Previously `Auto Terror Shark` did nothing unless `Auto Sail Boat` was also enabled, both dropdowns defaulted to `nil`, and `CheckBoat()` crashed on boats missing `Owner`.
  - **Buy Boat:** flies to the nearest dealer (Sea 3: Tiki back dealer `(-16928.9, 7.8, 434.6)` vs Port Town `(-6123, 16, -2247)`; Sea 2: `(94, 10, 2951)`), then tries `SelectedBoat` → space-stripped/spaced variant (`"Beast Hunter"` ↔ `"BeastHunter"`, both spellings verified in probes) → `Guardian` → `Lantern` → `Sleigh` → Brigades → `Dinghy` at 1.4s intervals, **stopping immediately once an owned alive boat appears in `workspace.Boats`** (dead `Health <= 0` boats are rejected so a sunk boat triggers re-purchase).
  - **Board Boat:** new `NexusMove.AllowSit` keeps `HumanoidStateType.Seated` enabled while approaching `VehicleSeat.CFrame + (0,3,0)` and calls `seat:Sit(humanoid)` within 40 studs (old `_tp(seat)` disabled `Seated` every frame, causing an infinite sit/unsit loop at the dock).
  - **Sail Boat:** drives the **entire boat model via `boat:PivotTo(...)`** with smooth yaw steering (not just one root part), defaults **Select Sea Level** to **`Lv 4`** when unset, **holds a 90-stud patrol inside the selected danger zone** instead of overshooting into Danger 6, and temporarily lifts the boat to `BoatTargetHeight` when sailing past unwanted Terrorsharks / ship raids (**Safe Sail**).
  - **Authoritative UI intent (`L_1_.SeaUserFlags` + `_G.UserDangerSc`):** background quest cleanups (`Dojoo` Yellow belt, `Auto Drago V3`, `AutoPoleV2`) used to write `_G.TerrorShark = false` / `_G.DangerSc = "Lv 1"` when ending, silently killing your UI toggle while it still showed ON. Explicit user clicks now win over background `_G` writes; per-toggle `pendingInit` distinguishes official Redz's deferred `task.spawn(SetToggle, Default)` from real clicks.
- **Terrorshark / Shark combat & dodge (exact `X/Z` + `Y` behavior):**
  - **5 attack signals combined:** (1) **Dive Y** with non-overlapping hysteresis (enter `< seaTop + DiveY` default `-3`, exit only `>= seaTop - 0.5` — fixes old overlapping `Y < -1` / `Y > -3` bug that flickered at `-2`); (2) **new non-looped `AnimationTrack`** on the creature's `Animator` (skill wind-up); (3) **Super Charge** (flat velocity `> 60` studs/s toward player, `dot > 0.6`); (4) **Typhoon Splash leap** (`Y > seaTop + 10` & `vel.Y > 20`); (5) **`_WorldOrigin` FX** (`FinalSpinAttachment`, `GroundExplosionSplashStart`, `SpinSlash`, `SpinSlash3`, `SpinSlash4`) within 100 studs (Redz `DodgeShark`).
  - **Normal:** hover directly above shark `X/Z` at `max(seaTop + 6, sharkY + SeaFarmHeight)` (`Sea Farm Height (Y + n)` slider, default **30**), facing the shark.
  - **Dodging:** hover above shark `X/Z` at `max(seaTop + TerrorDodgeSeaY [default 55], sharkY + TerrorDodgeOffset [default 90])` for `1.2s` after attack cues (and continuously while diving), **never dragged underwater**. Once it resurfaces and cues clear, drops back to `sharkY + n` and resumes attacking. Optional **Orbit Around Sea Target** toggle (30–50 stud circle).
  - **True sea surface:** `WaterBase-Plane` is a 112-stud slab — surface is `Position.Y + Size.Y/2` (`+56`), not `Position.Y`.
  - **Boat protection:** your own boat is lifted `+60` above sea nearby during fights so sharks/ship raids cannot sink it.
- **Enemy boats, Sea Beasts & Leviathan fixes:**
  - **Enemy boats (`FishBoat`, `PirateBrigade`, `PirateGrandBrigade`, `GhostShip`):** fixed hovering at **`-50` underwater** → now **`+30` above engine deck**, removed per-frame `spawn(function() _tp(...) end)` coroutine leaks.
  - **Sea Beast:** reads `Health` NumberValue (no `Humanoid` needed); while **submerged (`Y < seaTop - 8`) it is invulnerable** — engine hovers above its `X/Z` and **holds skill casts** until it surfaces; configurable `Sea Beast Hover Height` (default **70**).
  - **Leviathan:** respects `HealthEnabled == false` non-targetable parts and `Leviathan Segment` aim.
  - **Auto Sea Skills (Z X C V):** non-blocking caster rotating `Blox Fruit → Melee → Sword → Gun` every 2s (Redz `RandomTool`), skipping mastery-locked keys (`PlayerGui.Main.Skills[tool][key].Level`) and `V` on transformation fruits (Kitsune/Dragon/Yeti/Gas/T-Rex/Buddha/Venom/Mammoth/Leopard/Phoenix).
- **How hits actually land (client `v4623` mechanics, applied across ALL farm modes):**
  - **Unified `GetEnemyRoot` (`HRP → PrimaryPart → Engine → first BasePart`) & `GetEnemyHP` (`Humanoid.Health` or `Health.Value` or attribute):** used in `Kill` / `Kill2` / `KillSea` / Fast Attack (`L_1_[134]`, `L_1_[20]`) / Sea Engine / Raid Engine — PrimaryPart-only Terrorsharks and Humanoid-less Sea Beasts are no longer invisible to targeting or Fast Attack.
  - **Pure-Lua Silent Aim on `require(ReplicatedStorage.Mouse)`:** skills and fruit TAP M1 read `Mouse.Hit.Position` / `Mouse.Target` from this plain table (not `PlayerMouse`). Shadowed via its metatable **only while farming** and restored after `0.6s` idle / on close — intercepts **zero** game `WaitForChild` / `InvokeServer` calls (avoiding the session-wide `newcclosure` yield bugs that kill NPC loaders & sea lighting).
  - **Hardened `__namecall` RemoteEvent hook:** unwraps any previous Nexus hook on re-execute (`_NexusOrigNamecall`, no stacked dead closures), **preserves `Vector3` vs `CFrame.lookAt` payload types** (new-style moves send `CFrame`, old hubs broke them by substituting `Vector3`), preserves Gun `"TAP"` tags (rewrites `arg3` only), keeps PvP aim overrides, and covers **all** farm modes (old hook omitted `_G.TerrorShark`, `_G.Shark`, `_G.Piranha`, `_G.Raiding`, `_G.Level`, ...).
  - **Local hitbox grow (`60×60×60`, `CanCollide=false`):** camera-raycast skills hit sharks/sea beasts/boats; exact original `Size`/`CanCollide`/`Transparency` restored on target switch, toggle-off, or `OnClose`.
  - **Look Down While Farming (default ON):** `Kill`/`Kill2` face the mob below (`CFrame.lookAt` / `-90°` pitch) instead of legacy horizontal Y-axis spins (`Angles(0, rad(90/180), 0)`) that aimed skills at the horizon. Configurable **Farm Hover Height (`Y + n`)** slider in Settings (default **20**, replaces hardcoded 30/10).
  - **`BringEnemy` magnet** no longer pulls or strips `Animator` from sea creatures, boats, bosses, or during raids.
  - **`L_1_.Num` NaN guard:** official Redz `AddSlider` computes `(pos * Max) / Max` → `0/0 = NaN` when `Max = 0`; dive slider range is `-20..-1` and all slider inputs reject `NaN`/`±inf`.
- **Auto Raid v3.3 upgrades:**
  - **Detection:** `LocalPlayer:GetAttribute("IslandRaiding") == true` OR **any** of `TopHUDList.RaidTimer` / `Main.RaidTimer` / `Main.Timer` visible (explicit checks — fixes Lua `ipairs({nil, nil, timer})` stopping at the first nil hole).
  - **No stale-island false positives:** raid island markers **remain** in `_WorldOrigin.Locations` after a raid ends; when timer is hidden or `IslandRaiding == false`, standing near old markers no longer fakes an active raid. Proximity fallback (only when both HUD & attribute are absent) also requires live mobs near the island.
  - **Highest opened island:** follows the highest `Island 1..5` marker within 3000 studs (fallback to highest marker only if none within 3000), monotonic — never bounces back, never skips ahead while waiting for waves.
  - **8-second stuck watch:** if total raid mob HP & count don't change for `8s` while enemies are alive, relocates close (`+8` over target, then 14-stud 120° ring steps) + casts skills to unstick last-island geometry locks.
  - **Auto Start Raid:** flies within 25 studs of `RaidSummon2.Button.Main` before firing `ProximityPrompt` / `ClickDetector` (`FindFirstChild`-safe).
- **Coroutine-leak fixes:** replaced per-frame `spawn(function() _tp(...) end)` in Fishman V3 Sea Beast trial (also uses true sea surface) and Prehistoric Volcano bamboo tree with direct stream `_tp(..., true)`.

## v3.4 — All-Function Audit (72 global functions + 14 tabs, patches #83–#125)

- **Weapon selection & training (critical overwrites fixed):**
  - Removed Bã Mía's 0.5s `ChooseWP` polling loop (defaulted to `"Melee"` at boot) that overwrote `_G.SelectWeapon` every 0.5s — wiping Sword/Gun/Fruit picks and fighting style training. Dropdown changes now pick the highest-mastery tool of the chosen type once, event-driven.
  - `EnsureAnyWeapon` no longer overwrites `_G.SelectWeapon` when the user's chosen weapon is already equipped in `Character` (not in `Backpack`).
  - `EquipWeapon` / `weaponSc`: single best-mastery tool per type, honors user's explicit `_G.SelectWeapon` first, no-op when already holding it, 0.15s equip debounce (never equips all swords in one tick).
  - `TrainWithWeapon` / `StopTraining`: Superhuman / Death Step / Sharkman / Electric Claw / Dragon Talon / Godhuman / Pole V2 equip the style actually being trained and restore the user's weapon when done, when parent toggle turns OFF, or on `OnClose`. Fixed `or`→`and` mastery gates and `299/399` off-by-one thresholds.
- **Skills, Mastery & Combat:**
  - `Useskills(nil/"nil", "Y")` works for Race V4, supports `F` key, real key-down/key-up hold via `PressKey`, 0.14s per-skill debounce.
  - Fruit/Gun mastery: configurable `MasteryHealthPct` (default 70%) — Melee/Sword above threshold, Blox Fruit/Gun finisher below; `FireGunM1` uses validator + `tool:Activate()` with silent aim (never clicks pixel `0,0`).
  - `GetConnectionEnemies` returns the **nearest alive** matching mob; `get_Monster` Fast Attack tail requires `HP > 0` and `<= 65m` (no map-wide Sea Beast M1 trigger).
- **Quests, Bosses, Materials & Travel:**
  - `QuestCheck` reads live `plr.Team` (not boot-cached `TeamSelf`), Farm Level auto-selects Pirates, non-sticky Lv2600 Submerged latch, whole-word `QuestHasMob`.
  - `QuestB` / `QuestCheck` / `MaterialMon` clear stale globals on target switch; `FarmBoss` first-tick `not bMon` deadlock fixed; `AutoMaterial` flies to nearest single spawn (no multi-spawn ping-pong).
  - All 16 exact `Root.Position/CFrame ==` travel deadlocks replaced with bounded `NearPos`/`GoNear`; `TravelDressrosa`/`TravelZou` 6s debounce; 9x `"Posessed Mummy"` → `"Possessed Mummy"`; 7x `"Rumble Fruit"` → `"Rumble-Rumble"`.
  - **AutoZou / Trevor (Don Swan access):** removed 7 bogus `"F_"` remote prefixes (`InvokeServer("F_", ...)` was ignored by server), matched stored `"Quake-Quake"` to physical `"Quake Fruit"` / `OriginalName` (was infinite `LoadFruit` loop), 2s `LoadFruit` / 4s `TalkTrevor` throttles; removed unbreakable `until Check == 1` loop.
- **Chests, Fruits, Server Hop:**
  - `AutoFarmChest` flies into actual `TouchInterest` contact (`ArriveDist = 0.8`) and blacklists uncollected chests after 1.2s contact / 15s travel for 12s; `AutoChestBP` single worker; `Stop Items` syncs UI toggles.
  - `StoreFruit` fallback `RealFruitName` (`"Kitsune Fruit"` → `"Kitsune-Kitsune"`) when `OriginalName` is missing; `GetWP` accepts Guns as well as Swords.
  - **`Hop()`:** skips own `game.JobId`, 0-player and full (12/12) servers, stops after first teleport, and uses the game's own **`__ServerBrowser:InvokeServer("teleport", JobId)`** (Sea 3 rejects client `TeleportToPlaceInstance` with `Secure within universe`).
  - Boot & movement never shrink or reposition `Map["WaterBase-Plane"]` (true sea top = `Y + Size.Y/2`).
- **Haki, Soul Guitar, Race, Dojo, Awakener, Kitsune, Fishing, ESP & UI:**
  - `VaildColor` returns explicit `false` (fixes `AutoUnHaki` `nil == false` never-branch); `HakiCalculate` maps `Really red` → `Pure Red`; Observation 1.2s throttle.
  - Soul Guitar Lv2300+/Full Moon gating + `AutoMatSoul` 250 Bones / 500 Ectoplasm + real `soulGuitarBuy`; Race V3 cancelable & V4 skips when transformed.
  - Awakener full church sequence: outside `l'Église de Prophétie` (>150m) → `Awakener.Teleport` in → `Check` → fragments gate → `Awaken` → `Teleport` out (never fired from Raid Lab before).
  - Kitsune `Collect_Ember` `WaitForChild` permanent freeze fixed (bounded marker flight + direct stream when `EmberTemplate` spawns); Fishing state-driven reel polling with timeout.
  - `EspPly` skips LocalPlayer's own head, uses live `plr.Team` + `Color3.fromRGB`, distance in meters (`/5`); Auto Teleport To Lab & RTXMode moved off UI callback thread; `OnClose` restores training weapon and cleans all ESP/hitbox leftovers.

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
- `luau-analyze`: zero analyzer diagnostics referencing any v3–v3.4 movement/farm/sea/raid/combat symbols (decompiled 19K-line monolith exceeds whole-file type-inference budget).
- Headless Roblox/executor mock runtime (virtual-clock scheduler where `task.wait()` resumes with elapsed `dt` so all background `while task.wait(...)` loops actually execute, synced `BasePart.Position`/`CFrame`, translation-consistent `CFrame:Inverse()`, `VehicleSeat:Sit()`, `Animator:GetPlayingAnimationTracks()`, and `BuyBoat` allowlist simulation):
  - **183/183** assertions passed on vendored Redz (`EXIT=0`).
  - **174/174** assertions passed on official Redz fallback (`EXIT=0`).
  - Covers mobile `Touch` drag (logo + window), Heartbeat flight distance/snap, farm-flag start/stop, zero player `Highlight`, `FlyToAndWait`, Manual Fly, Walk on Sea, `EquipWeapon` → `Kill` → configurable hover height, `LockedMobs`, `BringEnemy`/`PinMagnetMobs`, `Enum.KeyCode` coercion, own-boat isolation/seated drive/`AutoBoatHeight`, sticky-flag stream timeout, instant UI toggle-off stop, one-shot continuation + cancel, `FlyToAndWait` predicate abort, weaponless `Kill` flight, seated frame-1 unsit, true-nearest NPC selection over far bosses/sharks, `CFrameWalk` movement, Bone count (string Count, missing Type, empty inventory, remote-error fallback), Auto Raid (nearest mob, cross-island pursuit, monotonic waiting-spawn travel, `IslandRaiding` attribute + OR all timers, stale-marker rejection, 8s stuck-watch relocate), v3.3 PrimaryPart/Health-Value enemies, true sea surface, Submerged Island Y safety, hitbox grow/restore, all 5 Terrorshark dodge signals + dive hysteresis, auto boat buy fallback → `AllowSit` boarding → whole-boat `PivotTo` sail → fight → boat lift → toggle-off cleanup, user-intent protection against background flag resets, enemy boat above-deck hover, full `OnClose` disconnection for clean re-execution, and v3.4 all-function regression suite F1–F22 (single-tool `weaponSc`/`SelectWeapon`, `ChooseWP` non-overwrite, `Useskills` Y/F debounce, nearest `GetConnectionEnemies`, live-team `QuestCheck` + NaN clear, `QuestBeta` stale-quest clear, first-tick `FarmBoss`, nearest `AutoMaterial`, `VaildColor`/`HakiCalculate`, 70% mastery switch + `FireGunM1` `Activate()`, Superhuman/`TrainWithWeapon` restore, Godhuman material gate, Awakener church sequence, Kitsune no-freeze, zero `"F_"`/exact-`==`/`Posessed Mummy` in source, `get_Monster` 65m alive filter, chest 0.8m contact + 1.2s skip, `WaterBase-Plane` preservation, `RealFruitName`/`GetWP` Gun, `EspPly` skip-self, `Hop()` `__ServerBrowser.teleport`).
