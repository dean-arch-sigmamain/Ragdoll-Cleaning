# Emberwing (working title) — Phase 1 report, 2026-12-07

Original dragon destruction game for Roblox. Place file: `dragon/Emberwing.rbxlx` (local, not published).

## Tools check
- Roblox Studio MCP: works. Studio was closed; I opened it on the new place file.
- Blender MCP: the Blender app is open, but its MCP add-on server isn't connected (port 9876). Headless `blender -b ... --python` works as a fallback. Needed from Phase 2.
- Figma MCP: available (for UI in Phase 10).
- Can't do from a plugin: `Lighting.Technology` (set to Future by hand).

## Implemented
- Folders: ReplicatedStorage.Remotes/Modules/SharedAssets/Effects; Workspace.Map/NPCs/DestructibleBuildings.
- Terrain 1280x1280 studs (builder `tools/build_terrain.luau`): flat village plateau at (0,0), flat-topped castle hill at (260,-200), river near x=-200, ring of snowy mountains as the map edge.
- Lighting: warm afternoon, atmosphere haze, bloom, colour grading, sun rays. StreamingEnabled on.
- Spawning: StarterPlayer.StarterCharacter is a temporary dragon (primitive parts welded to an invisible HumanoidRootPart, R15 humanoid, HipHeight 4). Four invisible spawns at z 140-180 facing the village.
- Camera: third person only, zoom 30-90 studs, offset 5 studs up.
- Scripts: `ReplicatedStorage.Modules.DragonConfig` (base stats), `ServerScriptService.DragonService` (stats as character attributes, "Dragons" collision group so dragons pass through each other).

## Tested (Studio playtest, 1 player)
- Game launches, player spawns as the dragon with 500 HP and all stat attributes: pass.
- Walking (W) and jumping: pass. Camera follows from behind at 30 studs: pass.
- Death and respawn: respawns at a spawn point with stats re-applied: pass.
- Output: no game errors. Only errors come from the third-party "UI Tools" plugin.
- Fixed during testing: R6 Animate waited forever for "Torso" (now R15); spawns faced away from the village.

## Not tested / still needs work
- Multiplayer (2+ players) not run yet: Phase 9, but collision group is already in.
- The dragon is a placeholder until the Blender model in Phase 2.

## Known bugs
- None in the game. The "UI Tools" plugin spams the Output.

## Next phase
Phase 2 (Blender dragon) can begin once the Blender MCP add-on is connected, or headless.
