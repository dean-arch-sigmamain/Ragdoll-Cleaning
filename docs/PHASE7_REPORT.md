# Ragdoll Janitor: Phase 7 report (major quality overhaul)

Date: 6 December 2026. The place is saved to Roblox as version 38. It was **not published**.

Backups:
- Before the work: `backups/v7_2026-12-06/src` and `backups/v7_2026-12-06/RagdollJanitor.blend`.
- In Studio: `ServerStorage.Backups.Backup_v7_preOverhaul`, which holds copies of MessyBedroom, Lobby and Lighting.
- After the work: `backups/v7_2026-12-06/final/src`.
- The older backups from v3 to v6 are untouched.

This phase was large. Some of the master prompt is done and tested. Some is done but not tested. Some, mainly the two new maps and the new Blender furniture, is not done. Each section says which.

---

## Phase 0: audit of the review claims

The Gemini review itself was never attached. The claims below come from how the master prompt describes it, and I checked each one in the game.

| Claim | Verdict | Evidence / action |
|---|---|---|
| Only one playable map, so weak retention | **Confirmed** | MapConfig lists 5 maps, but only Messy Bedroom has a built template. Not fixed in this phase (see section 6). Unbuilt maps are now hidden in the map picker, so they are no longer teased. |
| Bedroom is oversized (shrink 25–30%) | **Confirmed, not changed** | Measured the floor at 40 × 32 studs, with walls 12.8 high. An R6 janitor is about 5 studs tall, so the room is roughly 8 × 6 body lengths, about 3 times a real bedroom. I did not shrink it: ragdolls, dives, throwing and 2–4 players need floor space. Shrinking would also mean moving every furniture spot, trash and stain spawn. Recommended next step: about 15–20% smaller, then playtest with friends. |
| "COMING SOON" items in the shop and UI | **Confirmed, fixed** | Every pass, product and cosmetic whose pass or product Id is 0 is now hidden everywhere: in the shop tabs, the Featured page, the Style Room, outfit slots and emotes. |
| NEXT SHIFT card advertises unavailable content | **Confirmed, fixed** | The card is removed. The map picker only shows built maps. |
| Very high cash compared to cosmetic prices | **Partially confirmed** | A Medium shift pays about $375, and cosmetics cost $150–$6000, so prices were fine. The real issue was that cash had nothing useful to buy. Fixed by adding functional tool upgrades (section 7) as a $3,850 cash sink. The very high balance in the recording was most likely the owner's Studio test account. |
| First-person view has no hands or tool | **Confirmed, fixed** | A new viewmodel shows arms, gloves and the held tool (section 5). |
| Ragdoll is only a gimmick | **Partially confirmed, improved** | The new dive and belly slide make ragdoll useful for cleaning (section 4). |
| Cleaning has little feedback | **Confirmed, improved** | Combo pops, sounds and furniture snap effects added (section 4). |
| Shopkeeper is static and over-sparkled | **Confirmed, fixed** | Sparkles are off. He now breathes, looks at you and waves (section 3). |
| Flat, plastic look | **Confirmed, improved** | Real materials and a softer Day lighting preset (section 2). |
| Pause menu timer unclear | **Confirmed, fixed** | The menu shows "⏱ m:ss left · the timer keeps running while this menu is open". Tested. |
| Camera clips through walls | **Unable to verify** | I saw no clipping in first person during my tests. Third person only happens while ragdolled. Not tested against every wall. |

---

## 1. Overall changes

- Shop cleanup: nothing unavailable is shown anywhere.
- New **Upgrades** tab with three functional upgrades. They are bought with cash, need a minimum player level, and are checked on the server.
- First-person **viewmodel**: arms, gloves, mop, bag and hands, with bob, sway, scrubbing, throwing and equip motion.
- **Dive** move (Q / B / touch button). A sliding ragdoll also wipes puddles.
- **Combo** system with pop-up text and sounds, plus a **furniture snap** effect (bounce, dust and a green ring).
- Materials and lighting pass on the bedroom and lobby, and a better puddle look.
- Animated shopkeeper.
- Shift spawn now faces into the room.
- The ragdoll camera switches to third person and back.
- HUD: the bag counter moved onto the Bag tool slot (it turns red when full), and each tool shows a one-line hint.
- Pause menu: a clearer timer, and the Robux extra-time button only appears when the product exists.

## 2. Visual identity

Materials:
- Bedroom template:
  - Floor: WoodPlanks. Rug: Carpet.
  - Walls and Ceiling: Plaster.
  - Door and baseboard: Wood. Door knob: Metal. Window glass: Glass. Posters: Cardboard.
  - Bed: fabric and wood. Desk and nightstand: wood. Laptop: metal.
  - Chair: Plastic with Metal legs. Wardrobe: Wood. Dumpster: Metal.
  - Trash: cans Metal, boxes Cardboard, mug Plastic.
- Lobby:
  - Floor: CeramicTiles (E9E4DA).
  - Walls: Plaster, muted to 5A84AE because the old blue was too saturated.
  - Shop counter: Wood with a WoodPlanks top.
  - Pipes, doors and cart: Metal. Map board: Cardboard.

Lighting:
- The Day preset is warmer and softer: Brightness 2.3, a warm ColorShift_Top and a light colour grade named "Grade".
- Night got slightly more contrast.
- The Day/Night toggle is kept, and there is still no cycle.

Puddles:
- Each stain gets local-only layers: a darker rim, three irregular lobes and two glossy highlights. They scale down as the puddle is mopped.

Verified in screenshots: wood grain and fabric textures render, puddles look like spills instead of discs, and the lobby is calmer.

Not done: a full palette redesign, and shrinking the bedroom.

## 3. Blender models

**Mostly not done in this phase.** No new furniture, uniform, cosmetic or trash meshes were made. The .blend file is unchanged.

The shopkeeper was improved in-engine instead:
- Sparkles are disabled.
- ShopkeeperFX.client.lua animates him locally: breathing, idle look-around, head-tracking the player, and a wave when you come within 16 studs. Verified in Studio.

The existing trash set is still the one from Phase 6. The prompt asked for 8–10 models, and that is not reached.

## 4. Gameplay systems

**Dive:**
- Q on PC, B on gamepad, and a button on touch during shifts.
- You launch forward into a ragdoll (cooldown 2.5 s, forward 30, up 11, 1.3 s ragdoll). It only works from the ground.
- The server handles it through the Ragdoll remote with reason "dive". Verified.

**Belly slide:**
- A ragdolled janitor moving at 7 or more studs/s wipes puddles within 1.6 studs, at rate 110.
- **Tested:** one dive across a fresh puddle took it from 100 to 76 dirt. A puddle still counts only once.

**Combos:**
- Each cleaned item pops "+1 TRASH / PUDDLE / FURNITURE".
- Chains within 3.5 s show "COMBO xN!", with a rising pitch.
- A finished objective shows "✓ X DONE!".
- **Tested:** bagging 3 trash quickly showed "COMBO x3!".

**Furniture snap feedback:**
- A drop-and-bounce, a dust puff and an expanding green ring.
- **Tested:** on the client, the bounce rose 0.62 studs and the SnapFX ring was created. I did not catch it in a screenshot because it only lasts about 0.5 s.

**Throw / grab:**
- The server sets a "Carrying" attribute, which the viewmodel uses.
- Throw speed is capped by Power Glove power.

## 5. Camera and viewmodel

**Viewmodel.client.lua (new):**
- Blocky arms (yellow, blue cuffs at the shoulder, square blue rubber-glove sleeves over the hand end, chosen by Dean to stay true to the arm shape) drawn in front of the camera, only in first person during a shift.
- The real tool is hidden locally so it isn't drawn twice.
- **Mop:** the stick runs from the bottom-right corner to the floor ahead, with both hands on it. It scrubs in loops while mopping.
  - Took three tuning passes. The first had giant arms. In the second the mop pointed straight away from the camera, so it read as a yellow blob.
  - **Verified in the final screenshot.**
- **Bag:** hangs from the left hand, left of the toolbar. The right hand dips when trash goes in. **Verified in a screenshot.**
- **Grab:** one open glove, with both hands reaching while carrying and a punch on throw. Idle pose **verified**. The carry and throw motions are **not tested**.
- Motion: walk bob, idle breathing, look sway, equip rise and a bag dip. Seen working, not measured.

**Ragdoll camera:**
- Ragdolling during a shift switches to third person (zoom 11), then returns to first person 0.3 s after recovery. **Verified.**

**Spawn:**
- The server sends the spawn's look direction, and the client turns the camera into the room. **Verified.** Before, you faced the wall.

## 6. Maps

**Still one playable map (Messy Bedroom).** Trashed Diner and Haunted Mansion are **not built**. The prompt asked for at least 3 complete maps, so this is the biggest unmet goal.

Map skipping is still impossible:
- the next map unlocks only after the previous one is completed (90% clean, all objectives, within time);
- unbuilt maps are hidden from the picker;
- the selected map falls back to the highest built and unlocked map.

## 7. Progression

**UpgradeConfig.lua (new):**

| Upgrade | Effect by tier (0 → 3) |
|---|---|
| Turbo Mop | Cleaning speed 100 → 120 → 140 → 165%, plus a slightly larger mop radius |
| Big Bag | Bag capacity 6 → 8 → 10 → 12 |
| Power Glove | Throw power and grab reach 100 → 110 → 120 → 130% |

- Costs are $350, $1000 and $2500, and each tier also needs player level 2, 4 or 7.
- Because of the level gate, cash bought with Robux can't skip the curve, so it is not pay-to-win. Also, no Robux products are live right now.
- The server refuses purchases during a shift, checks level and cash, then deducts the cash and saves.
- Saved under `Upgrades = { Mop, Bag, Grab }`. Old saves get it added by the reconcile step, so no data is lost.
- `U.SelfTest()` and `Rules.SelfTest()` pass.

Tested:
- Buying Turbo Mop gave UpMop = 1 and took $350.
- **Your own save now has Turbo Mop tier 1 from this test.**

Not tested: Big Bag and Power Glove purchases in play. The code path is the same.

Shift variety (modifiers, events) was **not added**.

## 8. UI/UX

- Shop:
  - tabs are Featured / Upgrades / Cosmetics / Passes / Packs;
  - Passes and Packs only appear when something in them is on sale;
  - Featured shows the hero item plus an Upgrades banner;
  - Bundle and Crate only appear when on sale.
- Style Room and emotes hide anything locked behind a pass that isn't on sale.
- The lobby NEXT SHIFT card is removed.
- HUD:
  - the separate bag panel is gone;
  - the bag counter sits on the Bag slot and turns red at full, with the hint changing to "Bag full!";
  - short per-tool hints, with different text for PC, touch and gamepad.
- Pause menu: a clear live timer that turns red at 30 s or less. The Robux Extra Time button is hidden while its Id is 0, and the cash version ($150) still shows.
- Mobile minimum font: **not re-checked this phase.** The Phase 6 small-phone fixes are still in place.

## 9. Scripts

New:
- `ReplicatedStorage/Shared/UpgradeConfig.lua`
- `StarterPlayerScripts/Viewmodel.client.lua`
- `StarterPlayerScripts/FurnitureFX.client.lua`
- `StarterPlayerScripts/ShopkeeperFX.client.lua`

Changed:
- `MonetizationConfig` (OnSale, Obtainable)
- `DataService` (Upgrades default and reconcile)
- `Main.server` (Upgrade remote, applyUpgrades, dive)
- `CleaningService` (shared scrub, upgrades, belly slide)
- `TrashService` (grab range, throw power, Carrying)
- `RagdollService` (Dive)
- `ShiftService` (spawn look)
- `InteractionService` (Placed attribute)
- `SoundConfig` (Dive, Combo, ObjectiveDone)
- `ShopUI`, `CosmeticsUI`, `EmotesUI`, `GameMenu`, `MatchmakingUI`, `UI`, `ToolbarController`, `TrashController`, `SettingsController`, `PuddleFX`
- `Client.client.lua` (hints, dive input, camera, combos, map picker)

## 10. Bugs fixed

- The shift spawn camera faced the wall.
- "Coming soon" items could be seen and tapped in several menus.
- NEXT SHIFT advertised maps that don't exist.
- The map picker could show or select unbuilt maps.
- The pause menu didn't make clear that the timer keeps running.
- The Robux extra-time button showed with Id 0.

## 11. Performance

- The viewmodel uses about 9 anchored, non-colliding, non-queryable parts. It is updated once per frame and only exists in first person.
- Puddle layers are local parts, 6 per stain, so about 60 in the bedroom.
- Snap FX parts are removed after 2 s.
- No new server loops. The belly-slide check runs inside the existing cleaning step.
- No frame-time profiling was done, and nothing was measured on a phone.

## 12. Tests performed (Studio, one player, PC)

- Shop: Featured, Upgrades and Cosmetics tabs with no "coming soon" items. Bought Turbo Mop.
- Shift start: spawn faces into the room.
- Viewmodel: Mop, Bag and Grab idle poses checked in screenshots.
- Dive with the camera switch and return. Belly slide: 100 → 76 dirt.
- Bagging 3 trash: "COMBO x3!", bag badge 3/6, objective 3/20.
- Furniture snap FX: bounce and ring confirmed on the client.
- Pause menu timer text.
- Shopkeeper wave. Puddle layers. Materials.
- Rules.SelfTest and Upgrades.SelfTest.
- Console: the only errors are from the third-party "UI Tools" plugin (cloud_12257104009), not the game.

## 13. Untested

- **Mobile and gamepad**: the dive button, touch hints and font sizes, on a real device or the emulator.
- **Multiplayer** (2–4 players): two people sliding on the same puddle, viewmodels, and combos per player.
- Grab-mode carry and throw viewmodel motion. Mop scrub loops while actually mopping.
- Big Bag and Power Glove purchases. The level-gate refusal message in the UI.
- The Night preset after the lighting change.
- Every wall for camera clipping.
- Real purchases: none are live (all Ids are 0).

## 14. Remaining weaknesses

1. Only one map. This is the biggest retention problem.
2. Furniture, uniform and trash models are still mostly primitive blocks (for example the nightstand lamp is a plain yellow box).
3. The bedroom is still about 3× real scale.
4. No shift variety (modifiers, random events).
5. The viewmodel arms have no elbows (the square glove sleeves are final, approved by Dean).
6. The dive only gives about a 0.2 s pause before the push. It feels responsive but could use an anticipation pose.
7. No real co-op interactions yet beyond sharing puddles and a shared timer (for example no tossing a teammate, or one person holding the bag while another throws).

## 15. Quality scores (evidence-based)

These are my honest judgments from what I tested. None is a 9 or 10, because the main gaps (maps, models, co-op) are still open.

| Area | Score | Evidence |
|---|---|---|
| Visual identity | 6/10 | Materials and lighting are clearly better in screenshots, but the furniture and props are still primitive. |
| Models | 4/10 | No new Blender models this phase. |
| Core cleaning feel | 7/10 | Combos, sounds, snap FX and slide cleaning are all tested. Audio is still basic. |
| Ragdoll as a hook | 6/10 | Dive and belly slide work and are useful. No co-op physics play yet. |
| Camera and viewmodel | 7/10 | Viewmodel verified for all three tools, and the ragdoll camera switch works. The arms are simple. |
| Progression and economy | 6/10 | Upgrades give cash a purpose and are gated by level. Only one map to progress through. |
| UI/UX | 7/10 | No fake or "coming soon" content, a cleaner HUD, a clear pause timer. Mobile is not re-checked. |
| Content / maps | 2/10 | 1 of the 3 required maps. |
| Discover readiness | 4/10 | Content is too thin for retention. The first impression is better. |

## 16. Most important remaining tasks

1. **Build Trashed Diner, then Haunted Mansion**, each with its own furniture spots, trash and stain spawns, and objectives. This is a multi-session job.
2. **Blender pass on furniture and props** (bed with blanket, desk, wardrobe, chair, lamp, 8–10 trash models), keeping the drag-and-snap pivots and sizes.
3. Measure-and-test shrink of the bedroom by about 15–20%.
4. Test on mobile (emulator) and with 2+ players.
5. Shift modifiers and co-op interactions.
6. When you're ready: create the real passes and products in the Creator Dashboard and paste their Ids into MonetizationConfig. Until then they stay hidden.
