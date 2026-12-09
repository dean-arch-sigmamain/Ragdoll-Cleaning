# Ragdoll Janitor: Phase 6 report

**Date:** 2026-12-05.
**Studio save:** version 32, saved to Roblox (Team Create). The game is **not published**.
**Backups:**
- `backups/v6_2026-12-05/` holds `src`, the Blender scripts, `RagdollJanitor.blend` and `BedroomDecor.fbx` from before Phase 6.
- `backups/v6_2026-12-05/final/` holds the full `src`, the trash and decor scripts, and both FBX files after Phase 6.
- **In Studio:** the parts I replaced are kept, not deleted:
  - `ServerStorage.Backups.Backup_TrashTemplates_v5` (the old Bottle, Can, Paper, PizzaBox, Shirt and Sock);
  - `ServerStorage.Backups.Backup_BedroomFloorClothes_v6` (the old bedroom floor clothes and papers).

Nothing was rebuilt from scratch. Progression rules (90% clean, all objectives, the time limit), saved data and every gamepass and product ID are unchanged.

---

## 1. Camera sensitivity (lower)
**Script:** `SettingsConfig.lua`, where `MouseMultiplier(s) = 0.65 × 2.6^((s−0.5)·2)`.

The slider still drives the same `CameraRotationAction` binding from Phase 5. There is no second camera controller, and the PlayerModule cannot overwrite the value because the existing re-apply guard puts it back.

| Setting | Multiplier | Phase 5 | Measured yaw, 0.5 s Left key | Phase 5 yaw |
|---|---|---|---|---|
| Low | 0.25× | 0.35× | 14.8° | 20.3° |
| Medium (default) | 0.65× | 1.0× | 37.2° | 57.4° |
| High | 1.69× | 2.8× | 96.9° | 141.3° |

All three values sit inside the ranges you suggested. Gamepad and keyboard use the same multiplier (keyboard = 2 × multiplier).

**Tests (passed)**
- The slider applies immediately.
- The value persists after stop and rejoin.
- It works in first and third person.

The Phase 5 guard also re-applies it on respawn and in shifts. That code is unchanged.

## 2. Stronger wobble
**Script:** `Wobble.client.lua`.

**Third-person body wobble**
- **Overall strength:** a global `WOBBLE = 1.8` gain, and bump kicks are scaled by it.
- **Movement:** a running bounce at speed; idle sway is stronger.
- **Furniture:** standing on furniture (any Model with a `Category` attribute) makes the body sway more, checked by a downward ray every 0.25 s.
- **Ragdoll recovery:** when you get back up, a spring kick fires (roll, pitch, head and arms) followed by a 1.6 s "dizzy" sway.
- **Mopping:** a visible sweeping motion. The server sets a `Mopping` attribute on the mop tool, and the client animates from it. The old server-side grip swing was removed.
- **Limits:** pitch is capped at ±0.45 rad and roll at ±0.5 rad, so it never folds over.

**First-person camera wobble**
- The maximum tilt went from 0.08 to 0.13 rad, with stronger gains.
- A CFrame low-pass (`Lerp(target, dt·14)`) keeps it smooth.
- The Phase 5 remove/apply pair is unchanged, so there is no drift and it never touches sensitivity.

**Settings:** Off 0, Low 0.7, Medium 1.3, High 2. Medium is still the default, and old saves migrate as in Phase 5.

**FP measurements at Medium (Studio)**

| Situation | Max roll |
|---|---|
| Idle | about 1.1° |
| Walking / turning | 3.2° |
| Ragdoll recovery | up to 6.4° |
| Off | 0.0000° (yaw drift 0.0001°) |

**Not measured:** third-person wobble and furniture sway were checked by eye only, with no numbers recorded.

## 3. Lighting: fixed Day and Night
**Script:** `SettingsController.lua`, the DAY/NIGHT block.

**Day/night cycle:** I searched every script in the place for `ClockTime` writes and found no real cycle script. The only writers are `SettingsController` and an old backup copy. To make sure nothing else can drift the time, a guard now re-applies the chosen preset if anything else changes ClockTime, Brightness, Ambient or OutdoorAmbient. In testing it snapped a forced ClockTime of 9 straight back to 0.

**Two fixed presets**
- **Day:** ClockTime 14, Brightness 2.2, light ambient, Bloom 0.35 (low, no glare), sun rays on, map lamps off.
- **Night:** ClockTime 0, Brightness 1, blue ambient (84,90,124) so rooms stay readable, a cool tint, sun rays off, and lamps on.

**Lamps**
- The 8 existing lobby lights tagged `NightLight` switch on at Night.
- New warm `NightLamp` PointLights were added to the bedroom ceiling lamp (range 30) and the nightstand lamp (range 12). They are off by day.
- Lights in maps loaded later follow the current mode (DescendantAdded).
- The Graphics Quality toggle no longer fights the preset.

**Tests (passed)**
- The toggle applies immediately.
- The choice persists after rejoin.
- Lamps: Night turned on 8 lobby and 2 map lamps; Day turned them all off.
- The lobby and the Messy Bedroom shift look consistent.

Your saved choice is back on Day.

## 4. Smoother puddle cleaning
**Scripts:** `CleaningService.lua`, `ShiftService.lua`, `SlipService.lua`, plus the new `PuddleFX.client.lua`.

**Server (authoritative)**
- The server owns a `Dirt` attribute (100 → 0) on each stain.
- When it reaches 0:
  - the stain is removed from the shift's list first, so it can only count once;
  - then `stainsDone` goes up and the stain gets a `Cleaned` attribute;
  - after 0.7 s the stain is destroyed.
- The server no longer resizes the stain itself.
- The slip radius shrinks as the puddle gets cleaner.

**Client (visual only)**
- Every client eases the size and transparency toward the server's value, so all players see the same thing.
- Light sparkle bubbles appear while a puddle is being mopped.
- On completion there is a small puff and a 0.5 s fade that starts from the current size, with no jump.
- Nothing on the client can change progress.

**Tests (passed, single player)**
- One puddle went from 100 to 0 in about 1 s of mopping.
- The shrink and fade were smooth.
- The stain counted exactly once (1/10).
- The Mopping flag cleared on release.

## 5. Floor clothing removed
**Trash pool:** Shirt and Sock are no longer trash templates (moved to the backup folder).

**Messy Bedroom decor**
- **Removed:** the floor socks and papers (`Static_Decor5/6/7/8`).
- **Replaced:** the two floor-cloth meshes (`Static_Decor2` and `Static_Decor4`) with versions that have no floor mess. They are aligned to 0.000 studs.

The Blender script has a `FLOOR_MESS = False` switch, and the bed and chair cloth keep their exact shapes.

**Kept:** worn clothing on characters and cloth on the bed and chair. Nothing confusing was put in its place.

## 6. New floor-trash models (Blender)
**Script:** `tools/blender_trash.py`, which exports `assets/TrashV6.fbx`.

- **Model:** 11 low-poly items in 30 parts and 1,308 triangles total, uploaded as asset 108857677338845.
- **Items:**
  - crumpled paper and a flat paper sheet;
  - a cardboard box and a pizza box;
  - a soda can and a see-through plastic bottle;
  - a candy wrapper and a snack bag;
  - a banana peel and an apple core;
  - a broken mug.
- **In Studio:** each item is a `Trash_<Item>` Model in `ServerStorage.Props.Trash`:
  - the Body is the PrimaryPart, with the other parts welded and massless;
  - Box collision, the `Trash` collision group and a `TrashKind` attribute;
  - bright colours so they stand out from the decor.

**Tests (passed)**
- 22 new trash items spawned in a shift.
- I grabbed the broken mug and threw it 10 studs with its parts intact.
- Putting trash in the bag dropped the count from 22 to 21 and moved the objective to 1/20.
- Replication works because the server spawns them.

## 7. Cosmetics preview (real 3D janitor)
**Scripts:** `CosmeticsUI.lua`, plus `Main.server.lua` (which builds a `PreviewMop` model in ReplicatedStorage).

**Big preview:** a ViewportFrame with a real janitor clone (anchored, no scripts, no physics) wearing your outfit plus the selected item. Category handling:
- **Mop:** the mop is held in the right hand with its tint.
- **FX:** shown with glass bubbles or neon sparkle stand-ins, because ViewportFrames can't render particles.

**Cards:** each card shows a small 3D thumbnail instead of an emoji:
- framing is set per slot (hat close-up, full body for outfits, and so on);
- thumbnails are cached and reused;
- locked items are dimmed;
- tabs are text labels (OUTFIT, HAT, HEAD, FACE, BACK, FX, MOP).

**Controls:** drag with mouse or touch to rotate, the right stick on a gamepad, and an auto-spin after 2 s idle, plus an idle bob and sway.

**Tests (passed)**
- All seven category tabs show the right previews; I checked Mop, FX and Hat closely, with screenshots.
- Switching items updates the preview immediately.
- Owned and locked items show correctly.
- Drag-rotate turns the model.
- No leaks: after three close/reopen cycles there were exactly 3 viewports and 3 models.
- Nothing was put on the real character.

## 8. Small-phone readability
**Script:** `Client.client.lua`, in `fitText` / `rescale`.

The minimum text size only applies on phones (touch, no keyboard, short side under 500 px):
- every label keeps at least about 9 px on screen;
- growth is capped at 1.5× its normal size, so layouts don't overflow;
- TextScaled labels are skipped.

Desktop and tablet text is unchanged. For QA, setting the LocalPlayer attribute `ForcePhoneUI = true` turns phone mode on.

**Test:** with phone mode forced, 28 of 297 labels grew to the minimum. Turning it off restored all 297.

**Limit:** Studio can't shrink the window to phone size here, so the real small-phone look (about 0.47 scale) is **untested**.

## 9. Gamepass purchases
All pass and product IDs are still **0**. They show COMING SOON and the server refuses to prompt them. That is unchanged from Phase 5, and no IDs were invented or overwritten. A successful purchase **cannot be tested** until real IDs exist. Receipts still go through `ProcessReceipt`, not `PromptProductPurchaseFinished`.

## 10. "UI Tools" errors: plugin, not game
**Plugin errors:** every error left in the Output comes from `cloud_12257104009.UI Tools` (lines 569–576). That is a third-party Studio plugin, not game code, so I did not change anything for it.

**Game errors:** none were seen in this session's play tests.

---

## Scripts changed
- **ReplicatedStorage.Shared:** `SettingsConfig`.
- **ServerScriptService.Server:**
  - `CleaningService`, `ShiftService` and `SlipService`;
  - `Main.server`.
- **StarterPlayerScripts:**
  - `SettingsController` and `Wobble.client`;
  - `CosmeticsUI` and `Client.client`;
  - new: `PuddleFX.client`.
- **tools:**
  - `blender_bedroom_decor.py`;
  - new: `blender_trash.py`.

## Assets created and removed
**Created**
- Trash FBX model 108857677338845.
- BedroomDecorV6 78301876951054.
- Two script-sync models (132495073823559 and 137457515773599). They are only a transport route and are not used in game.
- Two NightLamp lights.
- 11 `Trash_*` models.

**Moved to backups (not deleted)**
- 6 old trash templates.
- 6 bedroom floor-decor parts.

## Tests not run, or untested
- **Real hardware:** phones, tablets, consoles and a real controller (D-pad and A can't be injected in Studio). Touch drag is the same code path as mouse drag but untested on a device.
- **Multiplayer:** two players on a shared puddle has not been tested. The design is server-authoritative, so it should be consistent, but that is not verified.
- **Shift completion end to end:** not re-run. The completion code is unchanged and the stain count was verified to count once. I didn't force a finish, because that pays rewards into your real saved data.
- **Third-person wobble:** no numbers recorded (checked by eye only), and that includes the furniture sway.
- **Real mouse-delta input:** sensitivity was measured with the keyboard, which uses the same binding.

## Known issues
- **Snack bag shape:** the snack bag was too flat out of Blender. I fixed it in Studio by resizing the body, but the bug is still in `blender_trash.py`. Re-running that script would bring it back.
- **Mop in the preview:** it is held upright, which looks fine. I didn't compare it pixel by pixel with the in-game hold.

## Owner actions
1. Create the passes and products, and put the real IDs in `MonetizationConfig.lua`, then test the purchases.
2. Test on a phone, a tablet and a controller, and with two players mopping the same puddle.
3. Play one full shift to completion.
4. Publish when you're happy. I have **not** published.
