# Emberwing — Phase 2 report (dragon model), 2026-12-07

Place: Roblox place 121240875881685 ("Dragon"), Studio save version 3.

## Implemented
- **Blender dragon** (`dragon/tools/blender_dragon.py`, headless; output `dragon/assets/Dragon.blend`):
  skin-modifier body with a long neck, a big chest and belly, four clawed legs, a long tail with a spade, a separate jaw, two curved horns, cheek spikes, teeth, eyes, back spikes and two webbed wings (finger bones + membrane).
  16.3k triangles (Roblox limit 20k). One mesh, one baked 1024 colour map (crimson voronoi scales, darker back, golden banded belly, ivory horns, ember membrane) and a matching scale normal map.
- **Rig**: 30 bones: Root, Pelvis, Tail1-4, Chest, Neck1-3, Head, Jaw, 3 per leg, 3 per wing. Weights computed by distance to bone, limited per part (horns/teeth/eyes follow Head only, the jaw follows Jaw only, the wings never pull the body).
- **Import**: Model asset 122815810033292, ColorMap image 139621248425722, NormalMap image 74990022874515 (all approved). Imported at the right scale; yaw corrected from bone positions; package link removed (local copy).
- **Character**: `StarterPlayer.StarterCharacter` = invisible HumanoidRootPart (8x6x14) + skinned `DragonMesh` welded to it + Humanoid (HipHeight 3.5, BreakJointsOnDeath off so the body stays whole for the death animation). The primitive placeholder is gone.
- **Animations** (procedural, run on every client, no network cost):
  `ReplicatedStorage.Modules.DragonPoses` (all poses, with `SelfTest()`), `StarterPlayerScripts.DragonAnimator` (applies them to the bones, blends smoothly, skips dragons more than 600 studs away).
  Idle, Walk, Run, Fly (flap + glide), turning while flying (neck/tail lean), Takeoff, Land, Fire breathing, Roar, Hurt (on any health drop), Death.
  Inputs for later phases: character attributes `Flying`, `Breathing`, `Action` + `ActionAt` (set by the server so every player sees them).

## Why procedural instead of Roblox Animation assets
Keyframed Animation assets need a separate upload per clip and an animation editor round-trip. Bone-driven code gives the same 11 animations, blends between them, reacts to speed/turning, and can be tuned in one file.

## Tested (Studio playtest, 1 player)
- DragonPoses.SelfTest: 1393 pose values checked, pass.
- Spawn as the new dragon, textured, right size and facing: pass.
- Idle (wings folded), Walk (W key), Fly flap cycle, Roar, Fire breathing, Hurt, Death collapse, respawn, Takeoff: pass (checked on screenshots).
- Output: no game errors (only the third-party "UI Tools" plugin).

## Not tested / needs work
- Run, Land, Glide and flight turning are coded but only reachable once Phase 3 movement exists.
- Collision box is a single 8x6x14 box; the neck, tail and wings pass through walls. Fine for now; revisit with destruction (Phase 5).
- The Studio MCP screen capture shows a black frame on this machine; I used desktop screenshots instead.

## Known bugs
- None in the game.

## Next phase
Phase 3 (movement, flight, takeoff/landing, camera, mobile/gamepad) can begin.
