// Phase 24 pass/product icons, hand-built SVG (no Blender), rendered to PNG with headless Chrome.
// Style taken from the gamepass icons of big Roblox games (Pet Simulator 99, Adopt Me, Blox Fruits,
// Jailbreak, Brookhaven, Doors; see docs/ICON_RESEARCH.md):
//   * round icon (Roblox crops passes to a circle), full-bleed saturated background, one colour per item
//   * sunburst rays + bright centre glow + darker edge so the middle object pops
//   * ONE big hero object filling most of the circle, thick dark outline, simple light/shade
//   * sparkles, and only short bold text: multipliers / amounts (x2, +60, 500), never the pass name
//   * a game-specific rim (Jailbreak has barbed wire, Blox Fruits a gold compass): ours is a soap-foam ring
// Run: node tools/icons_svg/make_icons.js  -> assets/icons/v4/<Key>.png (1024x1024) + an overview sheet
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

const ROOT = path.resolve(__dirname, "..", "..");
const OUT = path.join(ROOT, "assets", "icons", "v4");
const TMP = path.join(__dirname, "build");
fs.mkdirSync(OUT, { recursive: true });
fs.mkdirSync(TMP, { recursive: true });
const CHROME = "C:/Program Files/Google/Chrome/Application/chrome.exe";

const INK = "#1B2B4B";
const SW = 11; // outline width
const ol = (w = SW) => `stroke="${INK}" stroke-width="${w}" stroke-linejoin="round" stroke-linecap="round"`;

// ---------- shared pieces ----------
let gid = 0;
function grad(stops, x1 = 0, y1 = 0, x2 = 0, y2 = 1) {
	const id = "g" + gid++;
	defs.push(`<linearGradient id="${id}" x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}">${stops.map((s, i) => `<stop offset="${i / (stops.length - 1)}" stop-color="${s}"/>`).join("")}</linearGradient>`);
	return `url(#${id})`;
}
let defs = [];

function background(c) { // c = { light, mid, dark }
	const rays = [];
	for (let i = 0; i < 18; i++) {
		const a0 = (i / 18) * Math.PI * 2, a1 = a0 + Math.PI / 18;
		rays.push(`<path d="M256 256 L${256 + 400 * Math.cos(a0)} ${256 + 400 * Math.sin(a0)} L${256 + 400 * Math.cos(a1)} ${256 + 400 * Math.sin(a1)} Z"/>`);
	}
	defs.push(`<radialGradient id="bg" cx="0.5" cy="0.45" r="0.6"><stop offset="0" stop-color="${c.light}"/><stop offset="0.55" stop-color="${c.mid}"/><stop offset="1" stop-color="${c.dark}"/></radialGradient>
	<radialGradient id="glow" cx="0.5" cy="0.47" r="0.5"><stop offset="0" stop-color="#fff" stop-opacity="0.75"/><stop offset="0.45" stop-color="#fff" stop-opacity="0.18"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>
	<radialGradient id="vig" cx="0.5" cy="0.5" r="0.5"><stop offset="0.7" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="0.28"/></radialGradient>
	<clipPath id="disc"><circle cx="256" cy="256" r="238"/></clipPath>`);
	return `<g clip-path="url(#disc)"><circle cx="256" cy="256" r="240" fill="url(#bg)"/>
	<g fill="#fff" opacity="0.13">${rays.join("")}</g>
	<circle cx="256" cy="245" r="230" fill="url(#glow)"/><circle cx="256" cy="256" r="240" fill="url(#vig)"/></g>`;
}

// soap-foam rim: navy outer line, foam ring, a few bubbles sitting on it (the Ragdoll Janitor signature)
function rim(accent) {
	const bubbles = [[-128, 22], [-112, 14], [-98, 9], [38, 18], [52, 12], [62, 8]].map(([deg, r]) => {
		const a = (deg * Math.PI) / 180, x = 256 + 238 * Math.cos(a), y = 256 + 238 * Math.sin(a);
		return `<circle cx="${x}" cy="${y}" r="${r}" fill="#EAF6FF" ${ol(6)}/><circle cx="${x - r * 0.35}" cy="${y - r * 0.35}" r="${r * 0.28}" fill="#fff"/>`;
	});
	return `<circle cx="256" cy="256" r="238" fill="none" stroke="${INK}" stroke-width="26"/>
	<circle cx="256" cy="256" r="238" fill="none" stroke="#EAF6FF" stroke-width="12"/>
	<circle cx="256" cy="256" r="232" fill="none" stroke="${accent}" stroke-opacity="0.35" stroke-width="3"/>
	${bubbles.join("")}`;
}

function sparkle(x, y, s, fill = "#fff") {
	const p = `M${x} ${y - s} Q${x + s * 0.18} ${y - s * 0.18} ${x + s} ${y} Q${x + s * 0.18} ${y + s * 0.18} ${x} ${y + s} Q${x - s * 0.18} ${y + s * 0.18} ${x - s} ${y} Q${x - s * 0.18} ${y - s * 0.18} ${x} ${y - s} Z`;
	return `<path d="${p}" fill="${fill}" ${ol(6)}/>`;
}

function label(text, x, y, size, fill = "#fff", rot = 0) {
	return `<text x="${x}" y="${y}" transform="rotate(${rot} ${x} ${y})" font-family="Fredoka" font-weight="700" font-size="${size}" text-anchor="middle" dominant-baseline="central"
	fill="${fill}" stroke="${INK}" stroke-width="${size * 0.16}" paint-order="stroke" stroke-linejoin="round">${text}</text>`;
}

const shine = (d, o = 0.55) => `<path d="${d}" fill="#fff" opacity="${o}"/>`;

// ---------- hero objects ----------
const coin = (x, y, r) => `<circle cx="${x}" cy="${y}" r="${r}" fill="${grad(["#FFE27A", "#F5A800"])}" ${ol(8)}/>
	<circle cx="${x}" cy="${y}" r="${r * 0.68}" fill="none" stroke="#C98200" stroke-width="${r * 0.12}"/>
	<text x="${x}" y="${y + 2}" font-family="Fredoka" font-weight="700" font-size="${r * 1.05}" fill="#C98200" text-anchor="middle" dominant-baseline="central">$</text>`;

function bill(x, y, w, h, rot) {
	return `<g transform="rotate(${rot} ${x} ${y})"><rect x="${x - w / 2}" y="${y - h / 2}" width="${w}" height="${h}" rx="12" fill="${grad(["#7BE07F", "#2FA04E"])}" ${ol()}/>
	<rect x="${x - w / 2 + 16}" y="${y - h / 2 + 14}" width="${w - 32}" height="${h - 28}" rx="8" fill="none" stroke="#1E7A3A" stroke-width="5"/>
	<circle cx="${x}" cy="${y}" r="${h * 0.27}" fill="#3FBF5E" stroke="#1E7A3A" stroke-width="5"/>
	<text x="${x}" y="${y + 2}" font-family="Fredoka" font-weight="700" font-size="${h * 0.38}" fill="#fff" text-anchor="middle" dominant-baseline="central">$</text></g>`;
}

const ICONS = {
	// VIP: golden crown with gems, VIP on the band
	Pass_VIP: { c: { light: "#FFF2A8", mid: "#FFB21E", dark: "#D9630B" }, accent: "#FFB21E", draw: () => `
	<path d="M120 330 L100 170 L178 235 L256 130 L334 235 L412 170 L392 330 Z" fill="${grad(["#FFE680", "#FFB21E", "#E88A00"])}" ${ol()}/>
	${shine("M132 300 L118 196 L160 232 L150 300 Z", 0.5)}
	<circle cx="100" cy="162" r="22" fill="#FFD84D" ${ol(9)}/><circle cx="256" cy="120" r="24" fill="#FFD84D" ${ol(9)}/><circle cx="412" cy="162" r="22" fill="#FFD84D" ${ol(9)}/>
	<rect x="108" y="318" width="296" height="70" rx="22" fill="${grad(["#FFD84D", "#F0A000"])}" ${ol()}/>
	${label("VIP", 256, 355, 62, "#fff")}
	<circle cx="196" cy="262" r="17" fill="#EF5157" ${ol(7)}/><circle cx="256" cy="245" r="19" fill="#3E9BE5" ${ol(7)}/><circle cx="316" cy="262" r="17" fill="#3DBE6A" ${ol(7)}/>
	${sparkle(96, 96, 26)}${sparkle(424, 104, 20, "#FFF4B0")}${sparkle(430, 300, 15)}` },

	// Extra Cosmetic Slots: four outfits on hangers, x4
	Pass_CosmeticSlots: { c: { light: "#B8FFF2", mid: "#22C7B8", dark: "#0B6E7A" }, accent: "#22C7B8", draw: () => {
		const shirt = (x, y, col, s = 1) => `<g transform="translate(${x} ${y}) scale(${s})">
		<path d="M-6 -78 Q0 -96 14 -90" fill="none" ${ol(7)}/><path d="M-58 -50 L0 -76 L58 -50" fill="none" stroke="#C9D1DC" stroke-width="7" stroke-linecap="round"/>
		<path d="M-34 -62 L-70 -44 L-88 -6 L-58 6 L-50 -10 L-50 72 L50 72 L50 -10 L58 6 L88 -6 L70 -44 L34 -62 Q0 -40 -34 -62 Z" fill="${grad(col)}" ${ol(9)}/>
		<path d="M-40 -46 L-40 56" stroke="#fff" stroke-opacity="0.45" stroke-width="10" stroke-linecap="round"/></g>`;
		return `<rect x="70" y="150" width="372" height="12" rx="6" fill="#8B97AC" ${ol(7)}/>
		${shirt(150, 270, ["#FF8A8F", "#E5484D"], 0.95)}${shirt(256, 268, ["#7CC4FF", "#2A8BE0"])}${shirt(362, 270, ["#FFE07A", "#F0B400"], 0.95)}
		${label("x4", 366, 370, 88)}${sparkle(92, 110, 22)}${sparkle(430, 120, 16, "#FFF4B0")}`;
	} },

	// Exclusive Janitor Pack: top hat + bow tie with the royal (purple/gold) mop behind it
	Pass_ExclusivePack: { c: { light: "#E6D4FF", mid: "#8B5CF6", dark: "#3E1E8C" }, accent: "#8B5CF6", draw: () => `
	<g transform="rotate(28 256 256)"><rect x="244" y="60" width="24" height="330" rx="12" fill="${grad(["#FFE680", "#E0A000"], 0, 0, 1, 0)}" ${ol(9)}/>
	<rect x="200" y="380" width="112" height="44" rx="14" fill="#9B6BFF" ${ol(9)}/>
	${[0, 1, 2, 3, 4, 5].map(i => `<rect x="${206 + i * 17}" y="416" width="14" height="44" rx="7" fill="#C9B3FF" ${ol(6)}/>`).join("")}
	<circle cx="256" cy="58" r="20" fill="#FFD84D" ${ol(8)}/></g>
	<ellipse cx="236" cy="300" rx="150" ry="34" fill="#2B2D42" ${ol()}/>
	<path d="M146 298 L160 120 Q236 100 312 120 L326 298 Q236 322 146 298 Z" fill="${grad(["#4A4E69", "#1E2033"])}" ${ol()}/>
	<path d="M152 246 Q236 268 320 246 L324 286 Q236 308 148 286 Z" fill="#9B6BFF" ${ol(8)}/>
	${shine("M178 128 L170 236 L192 238 L198 124 Z", 0.3)}
	<path d="M236 372 L170 340 L170 404 Z" fill="#EF5157" ${ol(9)}/><path d="M236 372 L302 340 L302 404 Z" fill="#EF5157" ${ol(9)}/>
	<circle cx="236" cy="372" r="18" fill="#FF7A80" ${ol(8)}/>
	${sparkle(92, 150, 24, "#FFF4B0")}${sparkle(412, 96, 20)}${sparkle(110, 360, 14)}` },

	// Extra Emotes: cheering blocky janitor with music notes
	Pass_ExtraEmotes: { c: { light: "#FFD1F0", mid: "#F0529C", dark: "#8C1659" }, accent: "#F0529C", draw: () => `
	<g transform="rotate(-28 170 250)"><rect x="140" y="160" width="58" height="140" rx="16" fill="#FFD23F" ${ol()}/></g>
	<g transform="rotate(28 342 250)"><rect x="314" y="160" width="58" height="140" rx="16" fill="#FFD23F" ${ol()}/></g>
	<rect x="196" y="352" width="58" height="96" rx="14" fill="#3DBE6A" ${ol()}/><rect x="258" y="352" width="58" height="96" rx="14" fill="#3DBE6A" ${ol()}/>
	<rect x="184" y="234" width="144" height="130" rx="18" fill="${grad(["#5FB0F0", "#2A6FB8"])}" ${ol()}/>
	<rect x="204" y="118" width="104" height="104" rx="22" fill="${grad(["#FFE27A", "#F5B800"])}" ${ol()}/>
	<circle cx="236" cy="160" r="9" fill="${INK}"/><circle cx="276" cy="160" r="9" fill="${INK}"/>
	<path d="M228 186 Q256 210 284 186" fill="none" ${ol(8)}/>
	<rect x="196" y="98" width="120" height="34" rx="14" fill="#4DB0FF" ${ol(9)}/>
	<g transform="translate(92 130) rotate(-12)"><rect x="22" y="-70" width="12" height="76" rx="6" fill="#fff" ${ol(7)}/><ellipse cx="14" cy="8" rx="24" ry="18" fill="#fff" ${ol(8)}/></g>
	<g transform="translate(398 210) rotate(10)"><rect x="18" y="-62" width="11" height="68" rx="5" fill="#fff" ${ol(7)}/><ellipse cx="10" cy="8" rx="21" ry="16" fill="#fff" ${ol(8)}/></g>
	${sparkle(116, 330, 18, "#FFF4B0")}${sparkle(410, 96, 22)}` },

	// Pile of Cash: three bills + coins, 500
	Product_CashSmall: { c: { light: "#D4FFB8", mid: "#3DBE6A", dark: "#0E6B39" }, accent: "#3DBE6A", draw: () => `
	${bill(250, 300, 290, 136, -8)}${bill(262, 248, 290, 136, 5)}${bill(248, 196, 290, 136, -3)}
	${coin(130, 380, 44)}${coin(196, 410, 36)}${coin(372, 392, 48)}
	${label("500", 256, 106, 92, "#FFE27A")}${sparkle(410, 150, 20)}${sparkle(96, 220, 16, "#FFF4B0")}` },

	// Bag of Cash: money bag, 1500
	Product_CashLarge: { c: { light: "#C8FFD8", mid: "#1FA35A", dark: "#08502C" }, accent: "#1FA35A", draw: () => `
	<path d="M206 158 L178 110 Q256 86 334 110 L306 158 Z" fill="${grad(["#6FD88A", "#2E9E55"])}" ${ol()}/>
	<path d="M206 158 Q90 220 104 330 Q118 430 256 432 Q394 430 408 330 Q422 220 306 158 Z" fill="${grad(["#6FD88A", "#2E9E55", "#1C7A3E"])}" ${ol()}/>
	${shine("M150 250 Q170 200 214 186 Q182 232 170 280 Z", 0.45)}
	<rect x="192" y="146" width="128" height="30" rx="12" fill="#FFD84D" ${ol(9)}/>
	${label("$", 256, 318, 150, "#fff")}
	${coin(110, 404, 40)}${coin(406, 396, 46)}${coin(354, 440, 32)}
	${label("1500", 256, 84, 70, "#FFE27A")}${sparkle(96, 170, 20)}${sparkle(420, 200, 18, "#FFF4B0")}` },

	// XP Boost: star with XP, x2
	Product_XPBoost: { c: { light: "#C9E6FF", mid: "#3D7BF0", dark: "#1A2E8C" }, accent: "#3D7BF0", draw: () => {
		const pts = [];
		for (let i = 0; i < 10; i++) { const r = i % 2 ? 78 : 170, a = -Math.PI / 2 + (i * Math.PI) / 5; pts.push(`${236 + r * Math.cos(a)},${246 + r * Math.sin(a)}`); }
		return `<polygon points="${pts.join(" ")}" fill="${grad(["#FFE680", "#FFB21E", "#F08C00"])}" ${ol()}/>
		${shine("M236 100 L210 178 L150 182 L206 196 Z", 0.5)}
		${label("XP", 236, 262, 84, "#fff")}
		<path d="M380 440 L380 370 L346 370 L404 300 L462 370 L428 370 L428 440 Z" fill="${grad(["#7BE07F", "#2FA04E"])}" ${ol()}/>
		${label("x2", 150, 388, 84)}${sparkle(420, 120, 22)}${sparkle(96, 150, 16, "#FFF4B0")}`;
	} },

	// Style Bundle: Neon Bucket + Golden Mop + Bubble Trail
	Product_StyleBundle: { c: { light: "#D2FBFF", mid: "#18B5D6", dark: "#0B5C8C" }, accent: "#18B5D6", draw: () => `
	<g transform="rotate(24 330 250)"><rect x="318" y="66" width="24" height="300" rx="12" fill="${grad(["#FFE680", "#E0A000"], 0, 0, 1, 0)}" ${ol(9)}/>
	<rect x="282" y="356" width="96" height="40" rx="14" fill="#FFC72C" ${ol(9)}/>
	${[0, 1, 2, 3, 4].map(i => `<rect x="${288 + i * 17}" y="388" width="14" height="46" rx="7" fill="#FFE27A" ${ol(6)}/>`).join("")}</g>
	<path d="M98 258 L124 418 Q200 440 276 418 L302 258 Z" fill="${grad(["#7AF6FF", "#19C7E6", "#0E8FB8"])}" ${ol()}/>
	<ellipse cx="200" cy="258" rx="104" ry="28" fill="#B8FBFF" ${ol()}/>
	${shine("M124 282 L140 404 L160 408 L146 284 Z", 0.5)}
	${[[150, 190, 34], [226, 150, 24], [118, 120, 18], [280, 200, 16]].map(([x, y, r]) => `<circle cx="${x}" cy="${y}" r="${r}" fill="#E6FBFF" fill-opacity="0.75" ${ol(7)}/><circle cx="${x - r * 0.35}" cy="${y - r * 0.35}" r="${r * 0.3}" fill="#fff"/>`).join("")}
	${sparkle(420, 110, 22)}${sparkle(386, 400, 16, "#FFF4B0")}` },

	// Extra Time: stopwatch, +60s
	Product_ExtraTime: { c: { light: "#FFD8B8", mid: "#F2683C", dark: "#8C2414" }, accent: "#F2683C", draw: () => `
	<rect x="232" y="84" width="48" height="44" rx="8" fill="#5E6E8C" ${ol(9)}/><rect x="206" y="64" width="100" height="36" rx="14" fill="#EF5157" ${ol(9)}/>
	<g transform="rotate(40 256 266)"><rect x="244" y="96" width="24" height="34" rx="6" fill="#5E6E8C" ${ol(8)}/></g>
	<circle cx="256" cy="272" r="150" fill="${grad(["#4A4E69", "#1E2033"])}" ${ol()}/>
	<circle cx="256" cy="272" r="122" fill="#fff" stroke="#C9D1DC" stroke-width="6"/>
	${Array.from({ length: 12 }, (_, i) => { const a = (i * Math.PI) / 6, r1 = i % 3 ? 104 : 94; return `<line x1="${256 + r1 * Math.sin(a)}" y1="${272 - r1 * Math.cos(a)}" x2="${256 + 114 * Math.sin(a)}" y2="${272 - 114 * Math.cos(a)}" stroke="${INK}" stroke-width="${i % 3 ? 5 : 9}" stroke-linecap="round"/>`; }).join("")}
	<path d="M256 272 L256 182" stroke="#EF5157" stroke-width="10" stroke-linecap="round"/><path d="M256 272 L318 302" stroke="${INK}" stroke-width="10" stroke-linecap="round"/>
	<circle cx="256" cy="272" r="13" fill="${INK}"/>
	${label("+60s", 352, 392, 70, "#fff")}${sparkle(96, 140, 20)}${sparkle(420, 150, 18, "#FFF4B0")}` },

	// Clear Crate: see-through mystery crate with ?
	Product_ClearCrate: { c: { light: "#E0D8FF", mid: "#6C63FF", dark: "#2A1E8C" }, accent: "#6C63FF", draw: () => `
	<path d="M150 170 L256 120 L362 170 L256 220 Z" fill="#CFF4FF" fill-opacity="0.85" ${ol()}/>
	<path d="M150 170 L256 220 L256 420 L150 370 Z" fill="#9FE3F7" fill-opacity="0.85" ${ol()}/>
	<path d="M362 170 L256 220 L256 420 L362 370 Z" fill="#7CCDEB" fill-opacity="0.85" ${ol()}/>
	<g fill="#C98A4B" ${ol(8)}>
	<path d="M144 166 L256 114 L368 166 L368 184 L256 236 L144 184 Z" fill="none"/>
	<rect x="140" y="164" width="22" height="214" rx="8"/><rect x="350" y="164" width="22" height="214" rx="8"/><rect x="245" y="214" width="22" height="212" rx="8"/></g>
	${shine("M166 196 L166 250 L210 272 L210 218 Z", 0.5)}
	${label("?", 300, 300, 150, "#FFE27A", 8)}
	${sparkle(100, 130, 24)}${sparkle(420, 110, 18, "#FFF4B0")}${sparkle(410, 380, 14)}` },
};

const keys = Object.keys(ICONS);
const only = process.argv.slice(2);
for (const key of keys) {
	if (only.length && !only.includes(key)) continue;
	gid = 0;
	defs = [];
	const ic = ICONS[key];
	const body = background(ic.c) + ic.draw() + rim(ic.accent);
	const html = `<html><head><link href="https://fonts.googleapis.com/css2?family=Fredoka:wght@700&display=block" rel="stylesheet">
	<style>html,body{margin:0;background:transparent;overflow:hidden}</style></head><body>
	<svg width="512" height="512" viewBox="0 0 512 512" xmlns="http://www.w3.org/2000/svg"><defs>${defs.join("")}</defs>${body}</svg></body></html>`;
	const file = path.join(TMP, key + ".html");
	fs.writeFileSync(file, html);
	fs.writeFileSync(path.join(TMP, key + ".svg"), `<svg width="512" height="512" viewBox="0 0 512 512" xmlns="http://www.w3.org/2000/svg"><defs>${defs.join("")}</defs>${body}</svg>`);
	execFileSync(CHROME, ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--default-background-color=00000000",
		"--force-device-scale-factor=2", "--window-size=512,512", "--virtual-time-budget=6000",
		"--screenshot=" + path.join(OUT, key + ".png"), "file:///" + file.replace(/\\/g, "/")], { stdio: "ignore" });
	console.log("ICON", key);
}
// overview sheet (5 x 2) for review
const tiles = keys.map((k, i) => `<img src="file:///${path.join(OUT, k + ".png").replace(/\\/g, "/")}" style="position:absolute;left:${(i % 5) * 260 + 6}px;top:${Math.floor(i / 5) * 260 + 6}px;width:248px;height:248px">`).join("");
const sheet = path.join(TMP, "sheet.html");
fs.writeFileSync(sheet, `<html><body style="margin:0;background:#EEF3FA;position:relative">${tiles}</body></html>`);
execFileSync(CHROME, ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--allow-file-access-from-files", "--window-size=1306,526",
	"--screenshot=" + path.join(ROOT, "assets", "icons_v4_overview.png"), "file:///" + sheet.replace(/\\/g, "/")], { stdio: "ignore" });
console.log("sheet done");
