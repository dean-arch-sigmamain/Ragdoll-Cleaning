# Master quality overhaul report

Date: 2026-12-06. The Studio place was saved as **version 49**. The game was **not published**.

Words used for test status:
- **Tested**: I did it myself in a Studio playtest (one player, PC) or in Edit, and checked the result.
- **Untested**: built and synced, but not exercised.

## 1. Backups
- Place version history: v43 is the last save before the overhaul.
- `backups/pre_overhaul_2026-12-06/` (src, tools, `RagdollJanitor.blend`)
- `backups/pre_sync_p9c_2026-12-06/` (src before the Studio sync)
- `backups/overhaul_final_2026-12-06/` (src and tools after the overhaul)
- In the place, `ServerStorage.Backups.PreOverhaul` holds the old:
  - lobby Decor and counter
  - CosmeticModels
  - Shopkeeper
  - Diner furniture

## 2. Cosmetics (phase 1)
- 14 cosmetics were remodelled in Blender (`tools/blender_cosmetics.py`, about 45k triangles in total). Among them:
  - **Safety Goggles**: lenses, frame and strap
  - **Hazmat visor**: curved and transparent
  - **Neon Bucket**: handle and rim
- They are stored in `ReplicatedStorage.CosmeticModels`. `CosmeticsConfig.Apply` uses them first, and falls back to the old parts for the 7 other items.
- Names, IDs, rarities, unlocks and ownership data are unchanged.
- **Tested** in Edit:
  - All 14 apply with no errors, and every part lands on its body part.
  - On the lobby shopkeeper they are worn the right way round.
- **Untested**:
  - the Style Room
  - first-person and third-person views
  - after a respawn
  - after a rejoin

## 3. Furniture (phase 2)
- **Root cause of "the last piece never snaps"**: the snap check refused a spot that another piece blocked, and pieces in the authored layout block each other. That check is removed.
- **Root cause of "oversized round tables" and the camera blocking**: furniture with a round root part (the Diner round table and stool) was pivoted flat, so it **lay on its side**. Every round-rooted piece now has an upright, invisible, clickable shell as its root. This is fixed in Studio and in the builder scripts.
- The ghost is a green holographic copy of the piece, with an outline that shows through walls and a name label.
- Snapping:
  - The snap radius is the larger of 2.5 studs and 0.6 × the piece's footprint.
  - The piece glides upright into place in 0.22 s.
  - There is no orientation limit. The glide fixes the rotation, which is more forgiving than the 35° asked for.
- Furniture still can't be pushed by walking into it.
- **Tested**:
  - All 6 Diner pieces snapped and anchored: each was nudged 1.6 studs from its spot and rotated 30° off.
  - The ghosts were removed, and every piece stayed upright.
  - Dragging the round table with the mouse works: it was dragged 3.4 studs.
  - The ghost no longer shows the invisible shell.
- **Untested**: snapping with 2 or more players.

## 4. Lobby hero structures (phase 3)
- Made in Blender with `tools/blender_lobby_heroes.py`.
- **Dispatch terminal**:
  - a bevelled cabinet with a hazard band and a control desk
  - a monitor tilted back 12°, with a recessed screen and a thick bezel
  - a blinking beacon, an antenna and bollards
  - 3 floor chevrons that light up one after another
  - a hazard-striped pad
- **Supplies kiosk**:
  - a wooden counter with a badge, and a register
  - an awning with real thickness and scallops, plus warm bulbs
  - stocked shelves, 3 hanging mops, stacked buckets and a sign frame
- The shopkeeper idle animation (`ShopkeeperFX`) already existed and is kept.
- The old primitive terminal and kiosk were removed. Invisible colliders were added.
- **Tested** visually in Edit and in Play. **Untested**: the light animation (it runs on the client only).

## 5. Art direction and lighting (phase 4)
- Added a light warm Atmosphere haze, with a night version, and a slightly warmer colour grade.
- Bloom is created if it is missing.
- There are no extra shadow-casting lights, to keep phones fast.
- **Tested**: no errors. **Untested**: mobile performance.

## 6. First-person camera (phase 5.2)
- While dragging furniture, you can't look down further than 38°.
- A piece within 2.5 studs of your eyes turns 60% see-through.
- **Tested**: the drag works. During the drag test the camera pitch stayed at -11°. **Untested**: the fade.

## 7. Ragdoll gameplay (phase 6)
- New `StyleService`. Its bonuses are all awarded on the server, from what the server saw:

  | Bonus | When | Cash |
  |---|---|---|
  | SOAP SLIDE | a belly-slide finishes a stain | +12 |
  | TRICK SHOT | trash lands in the bin from 16+ studs | +15 |
  | LONG SHOT | trash lands in the bin from 30+ studs | +30 |
  | COMBO xN | cleans that follow each other within 4 s | +5 to +20 |
  | TEAMWORK | 2+ janitors carry a piece home together | +20 |

- Style cash is capped at $150 per shift. It is added on top of the reward from `Rules`, and the results screen shows "(style +$N)".
- Cleanliness, objectives and unlocks are untouched.
- Belly slides got stronger: rate 110 → 260, radius 1.6 → 2.2.
- **Tested**: SOAP SLIDE arrived from the server (+12), with the old slide values. `StyleService.SelfTest()` covers the combo, the shots and the cap.
- **Untested**:
  - the stronger slide values
  - the trick shot, combo and teamwork bonuses in play
- Controls: Q = Ragdoll/Dive and R = Rotate furniture. The HUD shows `E Grab · LMB Throw · Q Ragdoll/Dive · R Rotate furniture`. **Tested** on PC.

## 8. Shift flow (phase 7)
- Opening Settings pauses solo shifts only. The server checks it, and there is a budget of 180 s per shift.
- **Tested**: the timer froze at 409 for 3 s, and the janitor was anchored.
- The results screen with PLAY AGAIN and LOBBY was tested before this overhaul. This time it got a blur behind it, which is **untested**.

## 9. UI (phase 8)
- The sidebar has MAPS, SHOP, STYLE and REWARDS tiles, each with a lip, outline and bubbles, plus hover and click animations.
- Round EMOTES and SETTINGS buttons are at the top right.
- **Tested** visually on PC. **Untested**: phones and tablets (no device available).

## 10. New maps (phase 9)
- They follow the existing unlock order (Diner → Mansion → Garage). Progression code is unchanged.
- **Haunted Mansion (library hall)**:
  - bookshelves full of books, a fireplace and a portrait
  - a chandelier and moonlit windows
  - friendly ghosts and a cauldron bin
  - 6 furniture pieces, including a Heavy coffin that is easier with a friend
  - spooky trash and its own stain colours
- **Muddy Garage**:
  - a car on a lift, a workbench and pegboard, tyres and drums
  - a roller door
  - 6 pieces, including a Heavy tool chest
  - garage trash, and mud and oil stains
- **Tested** with a server-side load:
  - 60 out of 60 mess spawn points were found on each floor.
  - All 6 pieces in each map were scattered and upright.
  - I checked both maps visually.
- **Untested**: a real shift on either map, because the test profile has not unlocked them yet.
- Chaotic Waterpark (map 5) is still not built. The server refuses it with "still under construction".

## 11. Co-op (phase 10)
- TEAMWORK bonus, plus the existing extra strength for Heavy pieces when helpers are nearby. **Untested**: there was no second player.

## 12. Honest scores (1–10)

| Category | Score | Notes |
|---|---|---|
| Visual Identity | 8 | consistent navy, cream and yellow language from the lobby to the UI |
| Art Direction | 7 | lobby heroes are strong; the garage is still plain white |
| 3D Models | 7 | heroes and cosmetics are bevelled Blender models; map furniture is still primitive parts |
| Environment | 7 | the lobby and mansion are good; the garage needs dressing |
| Character | 6 | cosmetics are better; the base janitor is unchanged |
| Gameplay Loop | 8 | the snap fix and the round-furniture fix remove the two worst blockers |
| Satisfaction | 7 | glide snap and style popups; sounds unchanged |
| Variety | 7 | 4 playable maps; the waterpark is missing |
| Progression | 8 | unchanged and safe; 2 new maps to unlock |
| UI Design | 8 | tested on PC |
| UI Usability | 7 | the key legend is clear; mobile is untested |
| First Impression | 8 | the lobby terminal and kiosk read well |
| Replayability | 7 | style bonuses and PLAY AGAIN |
| Social Appeal | 6 | TEAMWORK and Heavy pieces exist, but nothing is tested with 2 players |
| Front-Page Competitiveness | 6 | needs real gamepasses, map 5, and multiplayer polish |

**Not finished (below 8):**
- Art Direction, 3D Models and Environment: map furniture is still made of parts, and the garage needs dressing.
- Character: the base janitor model is unchanged.
- Social Appeal: nothing is tested with 2 players.
- Front-Page Competitiveness: there are no real gamepass or product Ids, map 5 is missing, and mobile is untested.

## 13. Remaining work
1. Play a real shift on maps 3 and 4: unlock them by clearing the Diner, or with a test profile.
2. Run a 2-player test: TEAMWORK, Heavy pieces, PLAY AGAIN voting.
3. Run phone and tablet tests.
4. Check the cosmetics in the Style Room, after a respawn and after a rejoin.
5. Model the map furniture in Blender, and dress the garage.
6. Create the real gamepasses and products. The Ids are still 0, so they stay hidden.
7. Build Chaotic Waterpark.
