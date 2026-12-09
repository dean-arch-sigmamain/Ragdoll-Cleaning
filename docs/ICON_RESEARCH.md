# Gamepass / developer product icon research

I looked at 44 gamepass icons from 7 top Roblox games (Pet Simulator 99, Adopt Me, Blox Fruits, Jailbreak, Brookhaven, Doors, and others) through the public game-passes API. I also read the DevForum advice threads on gamepass icons and the Creator Hub docs on experience icons. These games were used as inspiration only: no art, icons, layouts or branding were copied.

## What the big games do
- **Circle crop.** Roblox shows pass icons as a circle, so the art is built for a circle with nothing important near the edge.
- **One colour per pass.** Each pass gets a full-bleed saturated background: a light centre, darker edges, and sunburst rays.
- **One hero object** fills about 70–85% of the circle. It has a thick dark outline and glossy cartoon shading.
- **Little text.** They show only a multiplier or amount (x2, +1, 500), in a bold outlined font, and never the pass name.
- **A signature rim** ties a game's set together, for example a gold rim or barbed wire.
- **Sparkles** add a premium feel.
- **Readable small.** DevForum advice is to work at 512×512, check the icon at about 64 px, keep strong contrast, and use one central object.

## How Ragdoll Janitor applies it (v4 set)
- The icons are 2D vector (SVG) art rendered with headless Chrome. No Blender is used. Generator: `tools/icons_svg/make_icons.js`, output: `assets/icons/v4/`.
- Every icon has a colour per pass, a sunburst, a centre glow and a vignette.
- Our signature rim is a navy ring with soap-foam bubbles.
- Each icon has one hero object with a #1B2B4B outline.
- The only text is amounts and multipliers, in Fredoka with an ink stroke.

| Key | Colour | Hero | Text |
|---|---|---|---|
| Pass_VIP | gold | crown | VIP band |
| Pass_CosmeticSlots | teal | 3 shirts on a rail | x4 |
| Pass_ExclusivePack | purple | top hat, bow tie, royal mop | – |
| Pass_ExtraEmotes | pink | cheering janitor | – |
| Product_CashSmall | green | bills and coins | 500 |
| Product_CashLarge | green | money bag | 1500 |
| Product_XPBoost | blue | XP star with an up arrow | x2 |
| Product_StyleBundle | aqua | bucket and golden mop | – |
| Product_ExtraTime | orange | stopwatch | +60s |
| Product_ClearCrate | violet | glass mystery crate | ? |

Status: **waiting for Dean's approval.** Nothing has been uploaded, and MonetizationConfig is unchanged (all Ids are still 0).
