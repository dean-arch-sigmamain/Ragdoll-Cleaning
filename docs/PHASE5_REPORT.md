# Ragdoll Janitor: Phase 5 report

**Date:** 2026-12-05.
**Studio save:** version 30, saved to Roblox. The game is **not published**.
**Backups:**
- `backups/v5_2026-12-05/` holds the edited modules from before Phase 5.
- `backups/v5_2026-12-05/pre_ui/` holds every client script from before the UI theme.
- `backups/v5_2026-12-05/final/` holds the full `src` after Phase 5.

## 1. Camera sensitivity bug (critical)

### Root cause
`SettingsController` wrote the slider to `UserInputService.MouseDeltaSensitivity`. The current PlayerModule camera never reads that property. It rotates through the **Input Action System**: `PlayerModule.InputContexts.CameraContext.CameraRotationAction`. Each `InputBinding.Scale` on that action is set from `UserGameSettings.MouseSensitivity` and `GamepadCameraSensitivity`. Because nothing ever read the old property, the slider did nothing in first or third person.

### Fix (`SettingsController.lua`, `applySensitivity`)
The slider multiplier is `2^((s-0.5)*3)`: 0.35× at Low, 1× at Medium, about 2.8× at High.

- **Mouse, trackpad and touch bindings:** `Scale = UserGameSettings.MouseSensitivity × multiplier`.
- **Gamepad bindings:** `Scale = GamepadCameraSensitivity × multiplier`.
- **Keyboard (arrow keys):** `Scale = base × multiplier`.

The fix re-applies when:
- the PlayerModule rewrites a Scale;
- the player changes the Roblox menu sensitivity;
- the character respawns;
- the PlayerModule finishes loading (a retry loop).

If the action is missing, it falls back to the old property.

### Test results (Studio play)

**Binding scale per setting**

| Setting | Mouse/pad scale | Keyboard scale |
|---|---|---|
| Low | 0.354 | 0.707 |
| Medium | 1.000 | 2.000 |
| High | 2.549 | 5.098 |

**Third person, measured yaw from a 500 ms Left-arrow press**

| Setting | Yaw |
|---|---|
| Low | 20.3° |
| Medium | 57.4° |
| High | 141.3° |

Low to Medium is 2.83×, which matches the expected ratio. High was 141°, close to the expected 146°.

**First person (LockFirstPerson), 250 ms press**

| Setting | Yaw |
|---|---|
| High | 73° |
| Low | 10.7° |

**Updates and persistence**
- **Immediate update:** the value changes the moment the slider moves. A Scale that was forced back to 1 was corrected straight away.
- **Persistence:**
  - respawn (Health 0): kept;
  - entering a shift: kept;
  - returning to the lobby: kept;
  - stop and rejoin: kept (Low 0.354 still applied).

**Not tested:** real mouse-delta input. Studio's synthetic mouse movement does not inject a mouse delta. Mouse and keyboard go through the same action, so mouse should follow, but it is not directly measured.

## 2. First-person wobble / camera shake
- **Setting:** "First-Person Wobble / Camera Shake" with Off / Low / Medium / High. The default is Medium.
- **Old saves:** the old setting was a true/false switch. It migrates on load: true becomes Medium and false becomes Off (`SettingsConfig.Sanitize`, with an assert self-check). No saved data is removed.
- **Source:** the offset is driven by the Wobble system: head and torso pitch and roll spring states, a walk bob scaled by speed, and a noise tumble while ragdolled.
- **Strength:** Off 0, Low 0.45, Medium 1, High 1.7. The tilt is capped at 0.08 rad.
- **No accumulation:**
  - "FPShakeRemove" runs before the camera and removes last frame's offset. It only does this if the camera CFrame is unchanged.
  - "FPShakeApply" runs after the camera and applies the new offset.
  - This only runs in first person, and it works with Auto camera recovery.

**Measurements**

| Setting | Situation | Result |
|---|---|---|
| High | Idle 3 s | Yaw drift 0.0000°, roll at most 0.41° |
| High | Walking | Roll up to 1.21°, pitch up to 0.76° |
| High | Ragdoll | Roll 0.88°, then recovered normally |
| Low | Walking | Roll 0.11–0.42° |
| Off | Walking | 0.0000° |

## 3. UI redesign: white / light-blue theme
**Palette (`UI.lua`)**

| Role | Colour |
|---|---|
| Panels | #FFFFFF |
| Panels, second level | #F1F7FF |
| Light blue | #DDEEFF |
| Primary | #4DB0FF |
| Primary, dark | #2A8BE0 |
| Titles | #1C6FD1 |
| Navy text | #1B2B4B |
| Secondary text | #5E6E8C |
| Borders | #BFD0E6 |
| Disabled | #C9D1DC |
| Danger | #EF5157 |

**Glossy button**
- One shared component (`UI.Button` + `gloss()`).
- Two diagonal white reflections on the right: the left one is thicker, the right one thinner. They are clipped to the rounded shape, with no horizontal shine.
- A darker bottom lip.
- TweenService animations for hover, press and select. Gamepad selection counts as hover.

**Restyled screens**
- lobby nav rail (smaller tiles, plus a new EMOTES tile);
- settings, with wider rows so labels no longer overlap;
- shop: lighter card gradients, and COMING SOON states;
- cosmetics: outfit slot bar;
- rewards;
- matchmaking / maps;
- in-game menu and Extra Time;
- results;
- toolbar.

The PLAY SHIFT animation is unchanged.

**New: EmotesUI window.** Wave is free. Locked emotes open the shop.

**Figma:** new page **"Phase 5 – Light Theme"** in file `j0DwdFC5bjmWcv3QN3GO5f`. It contains:
- the palette;
- a "Glossy Button" component set (Primary / Secondary / Danger with Default, Hover and Pressed states, plus Disabled);
- Lobby, Settings and Shop sample screens.

## 4. Gamepass icons
**Specs:** the Creator Hub recommends square images of at least 512×512 ([experience icons](https://create.roblox.com/docs/production/publishing/experience-icons)). The circular crop of pass icons is community-reported ([DevForum](https://devforum.roblox.com/t/gamepass-icons-being-resized-incorrectly-not-square/2402237/3)), so all content sits inside a centred disc.

The icons are original 512×512 flat 2D renders made by `tools/blender_icons2d.py`, each with the janitor noob.

| Pass | File | Decal asset | Image ID used in game |
|---|---|---|---|
| VIP (gold noob, crown, gold mop) | `assets/icons/Pass5_VIP.png` | 105649271183620 | 70963635954423 |
| Cosmetic Slots (noob with cap, sunglasses, bow tie, ×4) | `assets/icons/Pass5_CosmeticSlots.png` | 135918642622171 | 73562364090586 |
| Exclusive Pack (tuxedo, top hat, Royal Mop) | `assets/icons/Pass5_ExclusivePack.png` | 105701086520697 | 119277378445303 |
| Extra Emotes (dancing pose, mop, music notes) | `assets/icons/Pass5_ExtraEmotes.png` | 110304534842252 | 95640118154629 |

- All four uploaded through Open Cloud, and moderation **Approved** them.
- The image IDs were read from the decals, not guessed. They are verified loading in the in-game shop.
- The old Phase 4 icon IDs and PNGs are kept, and `MonetizationConfig.pre_icons.lua` is backed up.

## 5. Monetization
**Pass benefits (all server-side, cosmetic only)**
- **VIP:** gold "⭐ VIP" tag over the head, and a gold [VIP] chat tag.
- **Cosmetic Slots:** 4 saved outfits instead of 1, with one-tap WEAR / SAVE.
- **Exclusive Pack:** Tuxedo Janitor outfit, Top Hat and Royal Mop.
- **Extra Emotes:** Mop Twirl, Noodle Dance and Victory Flex.

**Rules that hold**
- Nothing skips progression. Maps still need 90% clean, all objectives, and to finish within the time limit.
- `ProcessReceipt` stays idempotent: receipts are stored per PurchaseId, data is saved before PurchaseGranted, and it returns NotProcessedYet on failure. `PromptProductPurchaseFinished` is not used for granting.
- Every pass and product with **Id = 0** shows **COMING SOON** with a gray button. The server also refuses to prompt them. No IDs were invented, and no existing gamepass IDs were overwritten.
- New saved data (`Outfits`) is added through reconcile. Nothing is removed.

**Purchase tests (Studio)**

| Test | Result |
|---|---|
| Free Wave emote | Plays, and other players can see it |
| Pass emote without the pass | Refused with a message |
| Outfit save, unequip, wear (slot 1) | Restored the outfit |
| Save to slot 3 without the pass | Refused |
| VIP attribute | Toggles the tag |
| Id-0 prompt | Refused ("coming soon") |

**Untested:** the success paths with a real owned pass and a real Robux receipt. All IDs are still 0.

## 6. Responsive UI
**Scaling**
- `UIScale = clamp(min(W/1280, H/720), 0.45, 3)`.
- `ScreenInsets = CoreUISafeInsets` (notches and the top bar).
- Every window fits within the 1280×720 design canvas:

| Window | Size |
|---|---|
| Matchmaking | 1048×690 |
| Shop | 1000×600 |
| Maps | 1148×442 |
| Settings | 740×627 |

**Device fit**

| Device | Approx. scale | Result |
|---|---|---|
| Ultrawide 3440×1440 | 2.0 (height-bound) | Fits, centred |
| Desktop 1920×1080 | 1.5 | Fits |
| Laptop 1366×768 | 1.07 | Fits |
| Tablet 1024×768 | 0.8 | Fits |
| Large phone 844×390 | 0.54 | Fits, small text |
| Small phone 667×375 | 0.47–0.52 | **Known issue:** 11–13 px text renders at about 5–6 pt and is hard to read |

**Controller**
- ButtonSelect enters UI navigation, and selection shows the hover state.
- D-pad and A could not be injected in Studio. **Untested.**

**Untested on real hardware:** phones, tablets, consoles, touch gestures and controller navigation. These were only checked analytically and in the Studio emulator.

## 7. Known issues
- Small phones: text is too small (see above). A fix would be a minimum font scale on phones.
- Pass success flows can't be tested until real pass IDs exist.
- The "UI Tools" errors in the output come from a third-party Studio plugin, not from the game.

## 8. Owner actions
1. Create the 4 game passes and 6 developer products on the Creator Dashboard. Use the PNGs in `assets/icons/` (`Pass5_*` for passes). Then put the real IDs into the `Id = 0` fields in `MonetizationConfig.lua`.
2. Test a real purchase of each pass (VIP tag, outfit slots, exclusive items, emotes) in a private server.
3. Test on a phone, a tablet and a controller, and report the small-phone text.
4. Publish when you're happy. I have **not** published.
