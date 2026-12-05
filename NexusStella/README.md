# Nexus Stella ⭐

Rebranded, bug-fixed edition of the uploaded decompiled Blox Fruits hub source, migrated to **Redz UI V5**.

- **Window Title:** `Nexus Stella ⭐`
- **SubTitle:** `By nhat0258`
- **Config Folder:** `RedzConfig/` (`RedzConfig/NexusStella.json` for Redz flags with a `Flag`, `RedzConfig/NexusUI.json` for logo/UI state)
- **Toggle UI:** click the draggable `NexusLogoGui` logo (custom `ATx.png` asset cached at `RedzConfig/NexusLogo_ATx.png`, fallback `rbxassetid://13347535978`) or press `RightControl`.

## Loadstring

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/nguyennhlat2004/ATx-Project/main/NexusStella.lua"))()
```

## Files

- `../NexusStella.lua` — main hub (58 verified source patches over the original upload).
- `RedzUI.lua` — vendored Redz UI V5 based on `nhat0258/Redz-UI-Library` with runtime fixes:
  - `SetProps` coerces string enums (`"Left"`, `"Y"`, `"LayoutOrder"`, ...) into real `Enum` items and maps legacy `FontSize` -> `TextSize` (upstream silently dropped these assignments inside `table.foreach`).
  - `SaveFolder = "RedzConfig"` is treated as a directory (`RedzConfig/NexusStella.json`) instead of writing a file named `RedzConfig`.
  - `Window:SetVisible(bool)` / `Window:IsVisible()` / `redzlib.OnClose` cleanup callback; `DisplayOrder = 9990` so `NexusLogoGui` (`10000`) stays clickable above the window.
  - Rewrote `MakeDrag` to use live `InputChanged` for both mouse and **mobile touch** (upstream accessed `Frame.MouseButton1Down` + `IsMouseButtonPressed`, which broke window dragging on Frames and phones/tablets), with a drag threshold and connection cleanup on destroy.
  - Fixed `Dropdown:Add` / `Dropdown:Remove`, `AddMinimizeButton` stroke props, `AddSlider` default scale drift + touch support + `Increment` alias, `AddTextBox` `Placeholder` / `ClearOnFocus` aliases.
  - If the vendored file cannot be fetched, `NexusStella.lua` falls back to official `nhat0258/Redz-UI-Library/main/Main.lua` with a compatibility shim (`SaveFolder` redirected to `RedzConfig/NexusStella.json`, `SetVisible`/`IsVisible` wrapper).

## Validation

- `luau-compile --null`: clean on both `NexusStella.lua` and `NexusStella/RedzUI.lua`.
- `luau-analyze`: zero structural lint warnings; no undefined hub globals remaining.
- Headless Roblox/executor mock runtime: **52/52** assertions passed on vendored Redz, **45/45** on official Redz fallback (including mobile `Touch` drag for both `NexusLogoGui` and Redz `MainFrame`), plus re-execution cleanup test (old `NexusLogoGui`, Redz `ScreenGui`, and `Rip_Indra` tween part destroyed on re-run).
