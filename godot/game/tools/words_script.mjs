// Writes docs/plain-words.md, the read-through of content/words.json: what
// each description says now, with what it used to say under it.
//   node tools/words_script.mjs
import { readFileSync, writeFileSync } from 'node:fs'
const at = (p) => new URL(p, import.meta.url)
const book = JSON.parse(readFileSync(at('../content/words.json'), 'utf8'))
const NAMES = {
  rods: 'Rods', baits: 'Bait', lines: 'Line', reels: 'Reels', hooks: 'Hooks', specialInfo: 'Specials', raidItems: 'Raid items',
  battle: 'Repair kits and enemy specials', shipAugments: 'The great guns', shipClasses: 'Ship classes', crew: 'Crew orders and the Crew Hall',
  crewQuips: 'Crew sayings', crewSkins: 'Crew skins', gauntlet: 'The Gauntlets: powers, curses, the Locker, Davy and the Don', tides: 'Tides',
  raidAffixes: 'Elites', raids: 'Bosses', chartRoom: 'The World Chart', marketMoods: 'Market moods', isles: 'Notes on the isles', digSites: 'Dig sites',
  shinyMessages: 'Golden fish', '@voyages': 'Voyages', '@journey': "Captain's Log", '@bounties': 'Bounty ranks', '@homestead': 'The Homestead',
}
const one = (s) => s.replace(/\n+/g, ' / ')
let out = "# Plain words\n\nEvery description rewritten on 2026-12-29 so it doesn't sound AI-written. The line is what the game says now; the one under it is what it said before.\n\nTo change one, edit the RIGHT side in `godot/game/content/words.json`, then run `node tools/words_script.mjs` in `godot/game`.\n"
for (const [part, lines] of Object.entries(book)) {
  if (part.startsWith('_')) continue
  out += `\n## ${NAMES[part] ?? part}\n\n`
  for (const [old, now] of Object.entries(lines)) out += `- **${one(now)}**\n  - was: ${one(old)}\n`
}
writeFileSync(at('../../../docs/plain-words.md'), out)
console.log('docs/plain-words.md written')
