# Phase 14–25 report (addendum)

Date: 2026-12-06. Studio place 97089126802484 was saved as **version 43**. The game was **not published**.

Backups:
- `backups/final_2026-12-06/src` (after this work)
- `backups/icons_v4_2026-12-06/MonetizationConfig.lua` (before the icon change)
- the earlier phase backups in `backups/`
- the place version history (v41 and earlier)

Test status words used below:
- **Tested**: I did it in a Studio playtest (one player, PC) and checked the result.
- **Untested**: written and synced, but not exercised in a playtest.

## 1. UI redesign completed
- Windows got a new look:
  - a soap-blue header band with diagonal stripes, foam bubbles, a bold outline and a white outlined title
  - a "WET FLOOR" sticker and an inset content "well"
- Buttons got outlines, hover tilt and grow, a press squash and a back-ease release. Hover is skipped on touch-only devices.
- Nav tiles and panels got the same outline language.
- Bug found and fixed in the playtest: the stripe gradient used 21 keypoints, but Roblox allows 20, so the first window build crashed the client UI. It now uses 4 stripes (17 keypoints).
- Bug found and fixed: the shop's cash pill sat under the WET FLOOR sticker. It is now on the right side of the header.
- **Tested** visually: the lobby, the shop window, the shift HUD, and the chips.

## 2. New UI theme and visual identity
- Theme roles in `UI.lua`: `C.outline` 23417A, `C.soap` 3A9BF0, `C.sticker` FFD43B.
- Large titles automatically get a white face with an outline stroke.
- New helpers: `UI.Bubbles` (with tint) and `UI.Sticker`.
- New sounds (verified public ProSoundEffects IDs):

  | Name | ID |
  |---|---|
  | MenuOpen | 9125409840 |
  | Pop | 9117848646 |
  | Purchase | 9113728049 |
  | Reward | 9125485659 |

- The look is inspired by big Roblox games, but no UI, icons or assets were copied.

## 3. 3D Shop previews
- Cosmetic cards now show a circular "stage" with a 3D janitor wearing the item. It is the same viewport and framing as the Style Room, via `CosmeticsUI.Thumbnail`.
- **Untested** in a playtest: I opened the shop, but I did not open the Cosmetics tab to look at the previews.

## 4. Shift Complete reward sequence
- On the results screen:
  1. the panel pops in
  2. the medal badge spins in with the Reward sound
  3. the rows count up Cash and XP with an ease-out
  4. the banner and buttons appear
- Clicking skips the sequence. The connection leak is fixed: there is one module-level handler.
- **Tested** partly: the `ShiftResult` remote and the 20 s results window ran 4 times in playtests. I did not get a screenshot mid-sequence, because Studio tool calls were slower than the 20 s window.

## 5. PLAY AGAIN functionality
- How it works:
  - A green PLAY AGAIN button fires `Remotes.PlayAgain`.
  - The server waits until every janitor has chosen, or until the 20 s window ends.
  - It then starts a fresh shift of the same map and difficulty through `ShiftService.Start`, which checks every unlock again, so there is no progression skip.
  - LOBBY sends only that player home.
- **Tested**:
  - After a finished shift, PLAY AGAIN was fired twice (a double press). Exactly **one** new shift started, 0.05 s later.
  - There was no trip to the lobby, and there was one `ActiveShift` on the server.
  - The result and reward were sent once, so there were no duplicate rewards.
  - With no choice, the player went home after 20 s (tested 3 times).
- **Untested**:
  - 2+ player voting, where everyone sees a "(n/total)" notice.
  - Clicking the button itself: I fired the same remote the button fires.

## 6. Compact contextual tool instructions
- Small key chips above the toolbar, for example `E Grab · LMB Throw · Q Dive`. `R Rotate` appears only while you drag furniture.
- **Tested**: the chips show in the shift, and the Rotate chip appears while dragging.

## 7. Big Bag capacity bug fix
- The server decides capacity from the player's bag upgrade tier. The client only displays it, so exploiters can't claim a bigger bag. It is not hard-coded to 5.
- **Tested** partly: the BAG slot showed **0/10** for this profile's tier.
- **Untested**: the other tiers (6 and 12) and filling the bag to its limit.

## 8. Furniture rotation and snap improvements
- Furniture stays upright: an AlignOrientation keeps it level, and the server stands up tipped pieces.
- R (or the ROTATE button, or gamepad Y) turns the piece you drag by 90°. Otherwise R is still the ragdoll key, so no key binding was lost.
- Snapping happens within reach of the green ghost spot, at the exact spot orientation.
- **Tested** in the Trashed Diner:
  - Dragging the SquareTable showed an outline.
  - R turned it from yaw −0.2° to 89.8°, and it stayed upright (UpVector.Y = 1.000).
  - The player was not ragdolled.
  - Nudged next to its spot while rotated 90°, it snapped to distance 0.00 and yaw 0.0, anchored. The ghost was removed, and the HUD went to "Put furniture back 1/5".

## 9. Style Room SAVE functionality
- SAVE shows a stamp or confirmation once the server confirms the save.
- **Untested** this session.

## 10. Lobby posters
- `tools/build_posters.luau` hangs 8 humorous cleaning posters on the empty navy wall frames. It found 15 frames, all 15 visible, and placed 8 posters.
- **Tested** visually in Edit: the text and emoji render.
- Minor issue: the 🪣 emoji on "MOP 'TIL YOU DROP" did not render (Roblox font coverage). The poster text is fine.

## 11. Trashed Diner completion status
- `tools/build_diner.luau` builds `ServerStorage.Maps.TrashedDiner`, with 229 instances:
  - checkered dining room, counter with stools and the "GREASY SPOON DINER" sign
  - kitchen, booths, jukebox, dumpster and spawns
  - 6 objective furniture pieces
- It also builds `Props.FoodTrash`: burger, fries, soda cup, pizza slice and takeout box. The diner uses diner stain colours (grease, ketchup, mustard, cola).
- **Tested** with a real shift started through the party remote:
  - The player spawned in the diner. Stains were 18, in all 4 diner colours.
  - Trash was 32 pieces, 23 of them food, with none under the floor.
  - All 6 furniture pieces were upright, and the 6:42 Easy timer ran down to a normal fail result.
  - No script errors.
- Progression is unchanged: the Diner still needs the Messy Bedroom cleared first (90% clean, all objectives, within time).
- **Untested**: a full 90% clear of the Diner.

## 12. Cosmetic quality-control results
- All 21 cosmetics went through `Cosmetics.Apply` and `TintMop` on the server with no errors. Every rarity is valid and every item adds parts.
- CosmeticsService re-dresses the character on respawn.
- **Untested** this session: wearing items after a respawn, checked visually.

## 13. New gamepass and developer product icons
- I studied 44 pass icons from 7 top games (`docs/ICON_RESEARCH.md`). The new icons follow what they share:
  - a circle with one colour per pass and a sunburst
  - one big hero object with a thick dark outline
  - text only for amounts or multipliers
  - our own navy soap-foam rim
- The icons are 2D vector art made in code (`tools/icons_svg/make_icons.js`), with no Blender. Dean approved them.
- I uploaded them as decals (all approved by moderation). Their image IDs are in `MonetizationConfig`. The overview is `assets/icons_v4_overview.png`.
- **All pass and product Ids are still 0.** Zero-ID items stay hidden from sale, so the icons can't be seen in the shop until real passes exist. Purchase flows are **untested** for that reason.

## 14. Tests performed
Studio Play, 1 player, PC, after syncing all scripts:
- Lobby and HUD load with no game errors (the only errors come from the third-party "UI Tools" plugin).
- The shop window opens.
- Trashed Diner shift: spawn, food trash, stain colours, hint chips, bag display.
- Furniture: drag, rotate, upright and snap.
- Results screen and auto return to the lobby, 3 runs.
- PLAY AGAIN with a double press: one restart, no duplicate rewards.
- Posters render in Edit.

**Untested**:
- Mobile, tablet and gamepad (no device available)
- multiplayer and PLAY AGAIN voting
- the bag 6 and 12 tiers
- the Style Room SAVE stamp
- shop 3D previews
- cosmetics after a respawn
- a successful Diner clear
- real Robux purchases (the Ids are 0)

## 15. Remaining issues
- Create the real game passes and developer products on the Creator Dashboard, then fill in the Ids. Use the matching PNGs from `assets/icons/v4` as their icons.
- The 🪣 poster emoji doesn't render.
- The 20 s results window is short for players who read slowly. Raise `RESULTS_SECONDS` in ShiftService if wanted.
- The Diner time is untuned. It uses the generic scale from `MapConfig.Time`.

## 16. Updated quality scores
These scores are my estimate, based only on what was tested above:

| Area | Score | Why |
|---|---|---|
| UI / visual identity | 8/10 | consistent theme, tested on PC; mobile untested |
| Core loop and replay | 8/10 | PLAY AGAIN tested and safe; multiplayer voting untested |
| Furniture feel | 8/10 | rotate and snap tested; no tipping |
| Map content | 7/10 | Bedroom and Diner playable; 3 maps still to build |
| Monetization readiness | 5/10 | icons done, but no real pass or product Ids yet |
