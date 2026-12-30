// SET UP THE GODOT PROJECT (Godot port, stage 0, 2026-09-30).
//
//   node tools/setup.mjs          copy the content in, fetch GodotSteam
//   node tools/setup.mjs --check  fail if the content here differs from web/
//
// 1. CONTENT. The game's data lives in web/content (the web is still the
//    source of truth while the port runs). Godot cannot read outside its
//    project, so the files it needs are copied into content/ and committed,
//    and --check fails when a copy has drifted from web/.
// 2. ART. The pictures live in web/public (the web is still their home), and
//    they are big (the fish alone are 22 MB), so they are COPIED into art/ and
//    not committed a second time. ART names what the port draws so far; add a
//    path as a screen needs it. Art the port has that the web never had lives
//    in port_art/ (committed; Godot skips it) and is copied in the same way.
//    The fonts come from the desktop shell's
//    @fontsource packages.
// 3. GODOTSTEAM. The GDExtension build (Godot 4.4+), pinned by version and
//    checksum and unpacked into addons/godotsteam. Its binaries are not
//    committed (godot/.gitignore); this fetches them on a new machine.

import fs from 'fs'
import path from 'path'
import crypto from 'crypto'
import os from 'os'
import { execFileSync } from 'child_process'
import { fileURLToPath } from 'url'
import { createRequire } from 'module'

const HERE = path.dirname(path.dirname(fileURLToPath(import.meta.url)))
const WEB = path.join(HERE, '..', '..', 'web')

/** The web content the port reads so far. Add a file here as a system is ported. */
const CONTENT = ['fish_species.json', 'profile_defaults.json', 'cards.json']

/** Files or folders under web/public, copied to art/ at the same path. A name
 *  with a * matches any run of characters within its folder. */
const ART = [
  'fishing_rest.png', 'fishing_cast.png', 'fishing_wait.png', 'fishing_*.png', 'fish', 'sea/port-mainland.webp',
  // The look on the boat: every hat, boat, rod, reel and hook sprite, and the loadout's backdrop.
  'hat*_rest.png', 'hat*_cast.png', 'boat_*_cast.png', 'rod_*.png', 'reel_*.png', 'hook_*.png', 'autocaster.png', 'voyage_*.jpg', 'bounty/ranks', 'sea/home-*', 'sea/room-*', 'sea/hearth-*', 'sea/floor-*', 'sea/mount-*', 'sea/corner*', 'tideturner.png', 'phantomhook.png', 'perfectedsigil.png', 'primevileye.png', 'welcome-harbour-open.webp',
  // The Almanac.
  'almanac-paper.jpg', 'ancient.jpg',
  // The Ancient Deep's scenes.
  'scenes/last-fathom.jpg', 'finn_portrait.png',
  // The crate moment, the golden choice, loot and level-up art.
  '*crateclosed.png', '*crateopen.png', 'smallpile.png', 'hat_*_rest.png', 'boat_*_rest.png',
  'worms.png', 'minnow.png', 'nightcrawler.png', 'chum.png', 'anglersformula.png', 'luminouslure.png', 'goldenlure.png',
  'parrot_*.png', 'monkey_*.png', 'seal_*.png', 'lizard_*.png', 'raccoon_*.png', 'crab_*.png', 'plesiosaur_baby.png',
  // Docking: the Mainland's town, the doors ashore, the Tackle Shop's backdrop and the lines.
  'sea/port-*.webp', 'sea/tally-house-v2.webp', 'crew/hall_1.png', 'crew/drill_1.png', 'crew/stores_1.png', 'sea/posting-house-v3.webp',
  'forge/forge.png', 'sea/gunwharf-v3.webp', 'sea/charterhouse-v2.webp', 'sea/trawl-harbor-v3.webp', 'sea/shipyard-v3.webp', 'sea/smack.png',
  'sea/mainland-town.png', 'sea/isle-*.webp', 'sea/isle-chest.png', 'sea/isle-chest-deep.png', 'sea/isle-chest-open.png',
  'sea/isle-note.png', 'sea/dig-box.png', 'sea/sea-bottle.png', 'sea-clouds.webp', 'basicrepair.png', 'repair_*.png', 'sea/kelp-deep.webp', 'sea/kelp-canopy.webp', 'sea/tavern.png', 'sea/market.png', 'sea/tackle.png', 'sea/parlor.png', 'sea/den.png', 'sea/charting.png',
  // The crew: every species' card art, and the Crew Hall's backdrop.
  'card-arts', 'crew-bg.jpg', 'crew', 'enemy-arts',
  // North of the reef: the rock of the reef and the anchorage, and the ships.
  // The ships as the chart draws them (lib/ships.ts seaImageUrl) and the ship
  // skins' hulls (lib/shipSkins.ts imageByTier).
  'sea/rock-*.png', 'sea/north-*.png', 'den/*.png', 'items/voucher-*.png', 'match/*.png', 'chartingmap.webp', 'ship-hero/*_v3.png', 'enemychapter*.png', 'enemy_finnship.png', '*hull.png',
  // The campaign's water: the bays' island plates, the bosses' portraits, the
  // nodes' pictures and the story scenes' backdrops.
  'sea/bay-*.webp', 'scenes', 'Captainkrust.png', 'quartermasterghost.png', 'raid4_tollmasterspet.png', 'raid5_*.png', 'raid6_*.png', 'raid7_*.png', 'raid8_*.png',
  'finn_final.png', 'raidlog.png', 'bilge_eel.png', 'krust_*.png', 'raid4_*.png',
  // The gauntlets: the boons', curses' and synergies' icons, the two hosts, the
  // chests, the shrine and the Fence, the Slipway's places, the descents' water.
  'gauntlet/boons', 'gauntlet/curses', 'gauntlet/synergies', 'davyjones.png', 'davyjonesbanner.png', 'donsgauntlet.png', 'davychest*.png', 'donschest*.png',
  'gauntlet-shrine.webp', 'gauntlet-merchant.webp', 'sea/deb-*.webp', 'slip-*.webp', '*-gauntlet-*.jpg', 'dons-apex-battle.jpg',
  // Achievements: every badge's art (256 px).
  'badges',
  'tackle-shop-page-bg.jpg', 'monofilament.png', 'braidedline.png', 'copolymer.png', 'fluorocarbon.png', 'titaniumwire.png', 'deepsealine.png',
  // Sound: the cast, the line hitting the water, the perfect, the dial's tick, and the day, dusk and night music.
  'fishingcast.mp3', 'fishingcast2.mp3', 'fishingperfect.mp3', 'fishingdial.ogg',
  'fishingsoundtrack.ogg', 'fishingsoundtrackopen.ogg', 'fishingsoundtrackdeep.ogg',
]
/** Fonts: [package, file] under desktop/node_modules/@fontsource, to art/fonts. */
const FONTS = [
  ...[600, 700, 800, 900].map(w => ['cinzel', `cinzel-latin-${w}-normal.woff2`]),
  ...[300, 400, 500, 600, 700, 800].map(w => ['karla', `karla-latin-${w}-normal.woff2`]),
]

const GODOTSTEAM = {
  version: '4.22.1',
  url: 'https://codeberg.org/godotsteam/godotsteam/archive/baa0b1c2c16b822c9641f94f7d38558b21a3daf2.zip',
  sha256: 'aa31d7208c651f80ef1fccf1be96a4e476c1abf0fb018dd72d9db7bc2929971d',
}

const check = process.argv.includes('--check')
let bad = 0

fs.mkdirSync(path.join(HERE, 'content'), { recursive: true })
for (const name of CONTENT) {
  const from = path.join(WEB, 'content', name)
  const to = path.join(HERE, 'content', name)
  const src = fs.readFileSync(from)
  if (check) {
    if (!fs.existsSync(to) || !src.equals(fs.readFileSync(to))) { console.log(`  DRIFT content/${name} differs from web/content (run node tools/setup.mjs)`); bad++ }
  } else if (!fs.existsSync(to) || !src.equals(fs.readFileSync(to))) {
    fs.writeFileSync(to, src)
    console.log(`  content/${name} copied`)
  }
}
if (check) {
  console.log(bad ? `  ${bad} content file(s) drifted` : `  content: ${CONTENT.length} files match web/`)
  process.exit(bad ? 1 : 0)
}

let copied = 0
// THE CAPTAIN SHEETS lose their painted ripple. Each fishing_<color>_<pose>
// sheet has a pale smear of water painted under its plain hull, and the sheet
// is drawn under every boat, so a static ripple sat on every hull; the port
// draws its own water (the wake's rings, the reflection, the sea up the hull).
// Translucent, non-brown pixels in the bottom 30%, inside the hull's width
// (the fishing line hangs outside it and is kept). Remembered by the source's
// hash so it only runs when the web's art changes.
// v2 (2026-10-01): the ripple painted where the line meets the water goes too
// (it was drawn flatter than the sea's perspective); the sea's own rings make
// it now. Outside the hull, low down: pale, see-through or blue-leaning
// pixels go, the grey line stays.
const SHEET = /^fishing_(.+_)?(rest|wait|cast)\.png$/
const DERIPPLED = path.join(HERE, 'art', '.derippled.json')
const derippled = fs.existsSync(DERIPPLED) ? JSON.parse(fs.readFileSync(DERIPPLED, 'utf8')) : {}
const sheets = []
// Hooks and rods are thin, and the see-through part of their pictures is black
// underneath, which darkens them as they shrink (the smaller copies average it
// in). Their own colour is spread under the see-through part, below.
const THIN = /^(hook|rod)_.+\.png$/
const BLED = path.join(HERE, 'art', '.bled.json')
const bled = fs.existsSync(BLED) ? JSON.parse(fs.readFileSync(BLED, 'utf8')) : {}
const thin = []
const copyIfChanged = (from, to) => {
  // A picture redrawn for the port (port_art/) wins over the web's old one.
  const redrawn = path.join(HERE, 'port_art', path.relative(path.join(HERE, 'art'), to))
  if (from !== redrawn && fs.existsSync(redrawn)) return
  const src = fs.readFileSync(from)
  if (SHEET.test(path.basename(to))) {
    const sha = crypto.createHash('sha256').update(src).digest('hex')
    if (derippled[path.basename(to)] === sha + ':v4' && fs.existsSync(to)) return
    sheets.push({ to, src, sha })
    return
  }
  if (THIN.test(path.basename(to))) {
    const sha = crypto.createHash('sha256').update(src).digest('hex')
    if (bled[path.basename(to)] === sha + ':v1' && fs.existsSync(to)) return
    thin.push({ to, src, sha })
    return
  }
  if (fs.existsSync(to) && src.equals(fs.readFileSync(to))) return
  fs.mkdirSync(path.dirname(to), { recursive: true })
  fs.writeFileSync(to, src)
  copied++
}
// Every raid item's picture (the caches, the crate, the loadout), by the rules.
{
  const rules = JSON.parse(fs.readFileSync(path.join(HERE, 'content', 'rules.json'), 'utf8'))
  for (const it of rules.raidItems ?? []) if (it.image && !ART.includes(it.image.slice(1))) ART.push(it.image.slice(1))
}
for (const rel of ART) {
  if (rel.includes('*')) {
    const dir = path.dirname(rel)
    const re = new RegExp('^' + path.basename(rel).split('*').map(p => p.replace(/[.+?^${}()|[\]\\]/g, '\\$&')).join('.*') + '$')
    const src = path.join(WEB, 'public', dir)
    for (const f of fs.readdirSync(src)) if (re.test(f) && fs.statSync(path.join(src, f)).isFile()) copyIfChanged(path.join(src, f), path.join(HERE, 'art', dir, f))
    continue
  }
  const from = path.join(WEB, 'public', rel)
  if (fs.statSync(from).isDirectory()) {
    for (const f of fs.readdirSync(from)) if (fs.statSync(path.join(from, f)).isFile()) copyIfChanged(path.join(from, f), path.join(HERE, 'art', rel, f))
  } else copyIfChanged(from, path.join(HERE, 'art', rel))
}
// The port's own art (the web is frozen; pictures it never had live in
// port_art/, committed, at the art path they are drawn from).
{
  const walk = (dir) => {
    for (const f of fs.readdirSync(dir)) {
      const p = path.join(dir, f)
      if (f.startsWith('.')) continue
      if (fs.statSync(p).isDirectory()) walk(p)
      else copyIfChanged(p, path.join(HERE, 'art', path.relative(path.join(HERE, 'port_art'), p)))
    }
  }
  if (fs.existsSync(path.join(HERE, 'port_art'))) walk(path.join(HERE, 'port_art'))
}
// The thin art: every see-through pixel within 48 px of the drawing takes the
// colour of the nearest one that shows. What can be seen does not change.
if (thin.length) {
  const sharp = createRequire(path.join(WEB, 'package.json'))('sharp')
  for (const { to, src, sha } of thin) {
    const { data, info } = await sharp(src).ensureAlpha().raw().toBuffer({ resolveWithObject: true })
    const W = info.width, H = info.height
    const seen = new Uint8Array(W * H)
    let edge = []
    for (let i = 0; i < W * H; i++) if (data[i * 4 + 3] > 8) { seen[i] = 1; edge.push(i) }
    for (let step = 0; step < 48 && edge.length; step++) {
      const next = []
      for (const i of edge) {
        const x = i % W, y = (i - x) / W
        for (const j of [x > 0 ? i - 1 : -1, x < W - 1 ? i + 1 : -1, y > 0 ? i - W : -1, y < H - 1 ? i + W : -1]) {
          if (j < 0 || seen[j]) continue
          seen[j] = 1
          data[j * 4] = data[i * 4]; data[j * 4 + 1] = data[i * 4 + 1]; data[j * 4 + 2] = data[i * 4 + 2]
          next.push(j)
        }
      }
      edge = next
    }
    fs.mkdirSync(path.dirname(to), { recursive: true })
    await sharp(data, { raw: { width: W, height: H, channels: 4 } }).png().toFile(to)
    bled[path.basename(to)] = sha + ':v1'
    copied++
  }
  fs.writeFileSync(BLED, JSON.stringify(bled, null, 1))
  console.log(`  thin art: ${thin.length} hook and rod picture(s) filled under`)
}
const FONTSRC = path.join(HERE, '..', '..', 'desktop', 'node_modules', '@fontsource')
for (const [pkg, file] of FONTS) {
  const from = path.join(FONTSRC, pkg, 'files', file)
  if (fs.existsSync(from)) copyIfChanged(from, path.join(HERE, 'art', 'fonts', file))
  else console.log(`  font missing: ${pkg}/${file} (run npm install in desktop/)`)
}
if (sheets.length) {
  const sharp = createRequire(path.join(WEB, 'package.json'))('sharp')
  for (const { to, src, sha } of sheets) {
    const { data, info } = await sharp(src).ensureAlpha().raw().toBuffer({ resolveWithObject: true })
    const W = info.width, H = info.height, y0 = Math.floor(H * 0.7)
    const brown = i => data[i] > data[i + 1] && data[i + 1] >= data[i + 2] && data[i] - data[i + 2] > 40
    let lo = W, hi = -1
    for (let y = y0; y < H; y++) for (let x = 0; x < W; x++) {
      const i = (y * W + x) * 4
      if (data[i + 3] >= 200 && brown(i)) { if (x < lo) lo = x; if (x > hi) hi = x }
    }
    if (hi >= 0) {
      for (let y = y0; y < H; y++) for (let x = Math.max(0, lo - 50); x <= Math.min(W - 1, hi + 50); x++) {
        const i = (y * W + x) * 4
        if (data[i + 3] > 0 && data[i + 3] < 200 && !brown(i)) data[i + 3] = 0
      }
      for (let y = Math.floor(H * 0.75); y < H; y++) for (let x = 0; x < W; x++) {
        if (x >= lo - 50 && x <= hi + 50) continue
        const i = (y * W + x) * 4
        if (!data[i + 3]) continue
        const r = data[i], g = data[i + 1], b = data[i + 2]
        const pale = (r + g + b) / 3 > 140
        if (pale && (data[i + 3] < 230 || b > r + 12)) data[i + 3] = 0
      }
    }
    // v3 (2026-10-01): the painted fishing line (and the hook on it) goes
    // too. The game draws a live line from the rod's tip now (Skipper's
    // FishingLine: it goes taut, follows the fish, snaps). On every sheet the
    // captain and the hull are one connected shape and the line is another, so
    // keep the largest shape and clear the rest.
    {
      const lab = new Int32Array(W * H)
      let best = 0, bestN = 0, id = 0
      const stack = []
      for (let i0 = 0; i0 < W * H; i0++) {
        if (lab[i0] || data[i0 * 4 + 3] <= 8) continue
        id++
        let n = 0
        stack.push(i0); lab[i0] = id
        while (stack.length) {
          const i = stack.pop(); n++
          const x = i % W, y = (i / W) | 0
          for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
            const nx = x + dx, ny = y + dy
            if (nx < 0 || ny < 0 || nx >= W || ny >= H) continue
            const j = ny * W + nx
            if (!lab[j] && data[j * 4 + 3] > 8) { lab[j] = id; stack.push(j) }
          }
        }
        if (n > bestN) { bestN = n; best = id }
      }
      for (let i = 0; i < W * H; i++) if ((lab[i] && lab[i] !== best) || data[i * 4 + 3] <= 8) data[i * 4 + 3] = 0
    }
    fs.mkdirSync(path.dirname(to), { recursive: true })
    await sharp(data, { raw: info }).png().toFile(to)
    derippled[path.basename(to)] = sha + ':v4'
    copied++
  }
  fs.writeFileSync(DERIPPLED, JSON.stringify(derippled, null, 1))
}
// NORMAL MAPS for the land (Godot over the web baseline): each island plate
// and building gets a <name>.n.png beside it, so the 2D lights (the sun as it
// crosses the sky, the lanterns at night) shade the painting from the right
// side. Built from the painting: its blurred brightness as fine relief, and its
// blurred alpha as a rounded rim, through a Sobel. Remembered by hash.
const LANDS = [
  'sea/harbor-ground.webp', 'sea/stronghold-land.webp', ...['den', 'parlor', 'tavern', 'tackle', 'market', 'charting'].map(n => `sea/${n}.png`), 'sea/port-home.webp', ...[1, 2, 3, 4, 5, 6].map(n => `sea/home-house-${n}.webp`), 'sea/port-tally-house.webp', 'sea/tally-house-v2.webp',
  'sea/port-crew-hall.webp', ...[1, 2, 3, 4, 5, 6].flatMap(n => [`crew/hall_${n}.png`, `crew/hall-drill-${n}.png`, `crew/hall-stores-${n}.png`]),
  'sea/port-posting-house.webp',
  'sea/posting-house-v3.webp', 'sea/port-forge.webp', 'sea/forge-1.png', 'sea/forge-2.png', 'sea/forge-3.png', 'sea/port-gunwharf.webp', 'sea/gunwharf-v3.webp',
  'sea/port-charterhouse.webp', 'sea/charterhouse-v2.webp', 'sea/port-trawl-harbor.webp', 'sea/trawl-harbor-v3.webp',
  'sea/port-shipyard.webp', 'sea/shipyard-v3.webp', 'sea/isle-plate-1.webp', 'sea/isle-shallows.webp', 'sea/isle-open.webp',
  'sea/isle-deep.webp', 'sea/isle-abyss.webp', 'sea/isle-ancient.webp', ...['shallows', 'open', 'deep', 'abyss', 'ancient'].map(b => `sea/isle-${b}-big.webp`),
  ...['thread-big', 'thread-ring', 'hand-big', 'hand-spine', 'coffers-big', 'coffers-ring', 'fathom-big', 'fathom-split', 'ride-big', 'ride-wrecks'].map(b => `sea/bay-${b}.webp`),
  ...['thread', 'hand', 'coffers', 'fathom', 'ride'].flatMap(b => ['', '-2', '-3', '-4'].map(n => `sea/bay-${b}${n}.webp`)),
]
const NORMALS = path.join(HERE, 'art', '.normals.json')
const normals = fs.existsSync(NORMALS) ? JSON.parse(fs.readFileSync(NORMALS, 'utf8')) : {}
let made = 0
for (const rel of LANDS) {
  // The picture the game draws (a redrawn one wins over the web's), never the web's old one.
  const from = path.join(HERE, 'art', rel)
  if (!fs.existsSync(from)) continue
  const src = fs.readFileSync(from)
  const sha = crypto.createHash('sha256').update(src).digest('hex')
  const to = path.join(HERE, 'art', rel.replace(/\.[a-z]+$/, '.n.png'))
  if (normals[rel] === sha && fs.existsSync(to)) continue
  const sharp = createRequire(path.join(WEB, 'package.json'))('sharp')
  const { data, info } = await sharp(src).ensureAlpha().raw().toBuffer({ resolveWithObject: true })
  const W = info.width, H = info.height
  const lum = new Float32Array(W * H), alp = new Float32Array(W * H)
  for (let i = 0; i < W * H; i++) {
    const a = data[i * 4 + 3] / 255
    alp[i] = a
    lum[i] = (0.299 * data[i * 4] + 0.587 * data[i * 4 + 1] + 0.114 * data[i * 4 + 2]) / 255 * a
  }
  const blur = (f, r) => {
    const t = new Float32Array(W * H), o = new Float32Array(W * H)
    for (let y = 0; y < H; y++) { let acc = 0; for (let x = -r; x <= r; x++) acc += f[y * W + Math.min(W - 1, Math.max(0, x))]
      for (let x = 0; x < W; x++) { t[y * W + x] = acc / (2 * r + 1); acc += f[y * W + Math.min(W - 1, x + r + 1)] - f[y * W + Math.max(0, x - r)] } }
    for (let x = 0; x < W; x++) { let acc = 0; for (let y = -r; y <= r; y++) acc += t[Math.min(H - 1, Math.max(0, y)) * W + x]
      for (let y = 0; y < H; y++) { o[y * W + x] = acc / (2 * r + 1); acc += t[Math.min(H - 1, y + r + 1) * W + x] - t[Math.max(0, y - r) * W + x] } }
    return o
  }
  const k = Math.max(1, Math.round(W / 500))
  const fine = blur(lum, k), rim = blur(alp, k * 6)
  const h = new Float32Array(W * H)
  for (let i = 0; i < W * H; i++) h[i] = fine[i] * 0.9 + rim[i] * 0.7
  const out = Buffer.alloc(W * H * 4)
  const S = 1.7 / k
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const at = (xx, yy) => h[Math.min(H - 1, Math.max(0, yy)) * W + Math.min(W - 1, Math.max(0, xx))]
    const dx = (at(x + 1, y - 1) + 2 * at(x + 1, y) + at(x + 1, y + 1)) - (at(x - 1, y - 1) + 2 * at(x - 1, y) + at(x - 1, y + 1))
    const dy = (at(x - 1, y + 1) + 2 * at(x, y + 1) + at(x + 1, y + 1)) - (at(x - 1, y - 1) + 2 * at(x, y - 1) + at(x + 1, y - 1))
    let nx = -dx * S, ny = -dy * S, nz = 1
    const l = Math.hypot(nx, ny, nz); nx /= l; ny /= l; nz /= l
    const i = (y * W + x) * 4
    out[i] = Math.round((nx * 0.5 + 0.5) * 255); out[i + 1] = Math.round((ny * 0.5 + 0.5) * 255); out[i + 2] = Math.round((nz * 0.5 + 0.5) * 255); out[i + 3] = 255
  }
  fs.mkdirSync(path.dirname(to), { recursive: true })
  await sharp(out, { raw: { width: W, height: H, channels: 4 } }).png().toFile(to)
  normals[rel] = sha
  made++
}
if (made) fs.writeFileSync(NORMALS, JSON.stringify(normals, null, 1))
if (made) console.log(`  normals: ${made} made`)
console.log(copied ? `  art: ${copied} file(s) copied from web/public` : '  art: up to date')

// FISH THUMBNAILS (2026-10-02): the paintings are 1024 px and the Almanac's
// shelf shows ~150 of them at ~150 px; loading them all froze the game for
// most of a second on every open. art/fish_thumbs holds each at 192 px (kept in
// memory by Skipper.thumb); the full painting loads only for one fish's page.
{
  const sharp = createRequire(path.join(WEB, 'package.json'))('sharp')
  const from = path.join(HERE, 'art', 'fish')
  const to = path.join(HERE, 'art', 'fish_thumbs')
  fs.mkdirSync(to, { recursive: true })
  let thumbs = 0
  for (const f of fs.readdirSync(from).filter(n => n.endsWith('.png'))) {
    const src = path.join(from, f)
    const dst = path.join(to, f)
    if (fs.existsSync(dst) && fs.statSync(dst).mtimeMs >= fs.statSync(src).mtimeMs) continue
    await sharp(src).resize(192, 192, { fit: 'inside' }).png().toFile(dst)
    thumbs++
  }
  if (thumbs) console.log(`  fish thumbnails: ${thumbs} made`)
}

// CREW CARD THUMBNAILS (2026-10-02): the card art is 1152 px and a roster shows
// dozens at ~170 px. art/card_thumbs holds each at 320 px for the Crew Hall's
// cards; the full painting only for one hand's sheet.
{
  const sharp = createRequire(path.join(WEB, 'package.json'))('sharp')
  const from = path.join(HERE, 'art', 'card-arts')
  const to = path.join(HERE, 'art', 'card_thumbs')
  fs.mkdirSync(to, { recursive: true })
  let made = 0
  for (const f of fs.readdirSync(from).filter(n => n.endsWith('.webp'))) {
    const src = path.join(from, f)
    const dst = path.join(to, f.replace(/\.webp$/, '.png'))
    // A wide redrawn portrait brings its own closer crop (port_art/card_thumbs).
    if (fs.existsSync(path.join(HERE, 'port_art', 'card_thumbs', path.basename(dst)))) continue
    if (fs.existsSync(dst) && fs.statSync(dst).mtimeMs >= fs.statSync(src).mtimeMs) continue
    await sharp(src).resize(320, 320, { fit: 'inside' }).png().toFile(dst)
    made++
  }
  if (made) console.log(`  crew card thumbnails: ${made} made`)
}

// SMOOTH SHRINKING (2026-12-27): project.godot has new pictures imported with
// mipmaps, so they are not jagged when small. One imported before that keeps
// its old setting in its .import, so it is turned on here; Godot imports it
// again the next time it opens (or with --headless --import).
{
  let turned = 0
  const walk = (dir) => {
    for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
      const p = path.join(dir, e.name)
      if (e.isDirectory()) walk(p)
      else if (e.name.endsWith('.import')) {
        const was = fs.readFileSync(p, 'utf8')
        if (!was.includes('mipmaps/generate=false')) continue
        fs.writeFileSync(p, was.replace('mipmaps/generate=false', 'mipmaps/generate=true'))
        turned++
      }
    }
  }
  walk(path.join(HERE, 'art'))
  if (turned) console.log(`  mipmaps: turned on for ${turned} picture(s); Godot will import them again`)
}

const addon = path.join(HERE, 'addons', 'godotsteam')
const stamp = path.join(addon, '.version')
if (fs.existsSync(stamp) && fs.readFileSync(stamp, 'utf8').trim() === GODOTSTEAM.version) {
  console.log(`  GodotSteam ${GODOTSTEAM.version} already in addons/`)
} else {
  const res = await fetch(GODOTSTEAM.url)
  if (!res.ok) throw new Error(`GodotSteam download failed: ${res.status}`)
  const zip = Buffer.from(await res.arrayBuffer())
  const sum = crypto.createHash('sha256').update(zip).digest('hex')
  if (sum !== GODOTSTEAM.sha256) throw new Error(`GodotSteam checksum mismatch: ${sum}`)
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'godotsteam-'))
  const file = path.join(tmp, 'gs.zip')
  fs.writeFileSync(file, zip)
  // bsdtar reads zips: Windows 10+ ships it in System32 (named in full, since
  // Git Bash's GNU tar may come first on PATH and cannot), macOS has it as tar.
  const tar = process.platform === 'win32' ? path.join(process.env.SystemRoot ?? 'C:\\Windows', 'System32', 'tar.exe') : 'tar'
  execFileSync(tar, ['-xf', 'gs.zip'], { cwd: tmp })
  fs.rmSync(addon, { recursive: true, force: true })
  fs.mkdirSync(path.dirname(addon), { recursive: true })
  fs.cpSync(path.join(tmp, 'godotsteam', 'addons', 'godotsteam'), addon, { recursive: true })
  fs.writeFileSync(stamp, GODOTSTEAM.version + '\n')
  fs.rmSync(tmp, { recursive: true, force: true })
  console.log(`  GodotSteam ${GODOTSTEAM.version} unpacked into addons/godotsteam`)
}
