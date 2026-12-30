# Art style: one artist made this

The rule for every new or redrawn picture in the Godot game. The crew cards are the standard
(`art/card-arts`: the Flounder, the Eel, the Anglerfish, the Tiger Shark, the Whale Shark).
Put a new picture beside those five. If it looks like another game, it is not done.

## The seven rules

1. **Big shapes first.** A character is five or six simple shapes. It must read as a black
   silhouette, and at 60 px.
2. **One clear color per shape.** Neighbors differ plainly (green skin, cream shirt, red sash).
   Never one muddy tone all over.
3. **Two tones, hard edges.** Each shape has its color and one flat shadow, in broad brush strokes.
   No airbrush, no watercolor bloom, no glow.
4. **A dark, uneven brush line.** Thick here, gone there. Never a clean, even vector outline.
5. **Leave it plain.** Detail goes in one place, the face or the one prop. Most of a coat is just
   coat.
6. **One joke or odd choice each**, and it comes from who they are: Old Scar has a sword through his
   hat and has not noticed. If you cannot say it in a sentence, there is no idea yet.
7. **Everyone is a sea creature.** No humans, no human hands, no human silhouettes.

## What makes a picture look like AI made it

Coral, barnacles, rivets, pouches, compasses, chains and jewelry scattered evenly over everything.
Every surface textured the same amount. Realistic muscles under a fish head. Purple storms and
green lightning. A centered, blank, heroic pose. Take these out first.

## How much detail, by where it is seen

| Where | How much |
|---|---|
| On the sea (boats, animals, finds) | Plainest: big smooth shapes, no outline, no grain |
| Icons and gear | Same as a prop in a crew card: one object, line and two tones, slightly thick |
| Portraits (crew, enemies, bosses) | The seven rules above |
| Bosses against ordinary enemies | Bigger and bolder, not busier |
| Backdrops | Broad brush, two or three colors, quiet where words sit |

## Two moods, one artist

Finn's side is warm and soft; the expedition side is darker and heavier. Change the color and the
light between them, never the way it is drawn.

## How funny, by how late

Kong, 2026-12-27: the later the enemy, the more serious, and the final bosses most of all.
Chapters I and II can carry a real gag (Snapjaw bit his own cleaver). From the end of Chapter III on,
the enemy is **dangerous first**, with one quiet odd detail instead of a gag: the Quartermaster's ghost
holds out a hook you still owe him for, and the price tag on his hat is the only joke left. Weight,
half the figure in shadow, small narrow eyes, a shut mouth. No round white eyes, no big grins, no
slapstick props.

## The water

Kong, 2026-12-28: the old sea looked "like it's from a different game" beside the new islands, and a
first flat version was "a little too cartoony". `game/water.gdshader` paints it: three tones of that
water's own color (`Chart.sea_at`) in washes, long swells and a few thin strokes, with frayed brush
edges and broken foam lines. No blur, smoke or glitter; light on the water is strokes catching it.
Night is dark blue, never black. Anything new on the water is drawn the same way.

The cloud over unsailed water (`fx/fog_bank.gdshader`) is round puffs heaped in rows with lit tops, and
the portals (`fx/well.gdshader`) and every hull's wake (`fx/wake_paint.gdshader`) are painted in the same flat, hard-edged strokes, and the maelstroms (`fx/whirl.gdshader`) are the sea's own strokes wound into a funnel seen from the chart's own angle
(far wall open to view, near lip hiding the bottom; never a tilted plate): three flat tones,
drawn edges, no smoke and no glowing layers.

## Menus and lettering

Kong, 2026-12-28: the lettering, and then "the paper UI look", did not match the art. Titles, names,
buttons and numbers are Sansita; everything read is Alegreya Sans (both open licensed, in
`port_art/fonts`; roles in `game/kit.gd`). Buttons, tabs and tags are in ordinary upper and lower
case; only the small line above a title is in capitals. A panel is flat, light on the
fishing side and dark on the expedition side, in a brushed ink outline: no grain, stains or torn
edges. The sea's bottom buttons sit on one board.

**The panels take their color from the water** (Kong, 2026-12-28: "the solid brown ui feels so
stale", and the fishing side's cream with it). The sea tells `Paper.set_sea` its color each frame.
Dark panels become a deep, muted shade of it (teal at home, green in the Don's, purple and crimson
in the deep); light panels stay warm with only a hint of it. Broad strokes slide slowly across both.
Never see-through: the words must stay easy to read. The recipe is in two places that must match:
`game/fx/menu_sea.gdshaderinc` for `Paper.sheet` and `Pane`, and `Paper.tone(c)` for anything drawn
as a flat box. A new panel uses one of those, never a bare brown. Gold, red and rarity fills keep
their own color.

**No panels** (Kong, 2026-12-28: the water-colored panels "still look a bit like ai slop"). The
Market and the Crew Hall are built this way first (`game/side.gd`); the other menus follow when he
asks. What reads as slop: rounded boxes, outlines, boxes in boxes, small capitals over titles, and
**rows of plain text or whole sentences where a picture or a number would do**.

- A flat field down the left, edge to edge, its cut slanted and uneven. Light on the fishing side,
  dark on the expedition side. A big title, words for tabs, rows; the picked row is one solid bar.
- The picked thing stands very large on the open sea, which is softened and dimmed behind it, with
  its name, its numbers large in a row (`Side.numbers`) and one flat button.
- A handful of things worth seeing together are pictures side by side (`Side.tile`: the bunks).
- Quick moments (a notice posted, a skin opened, a catch, a level, a find, a buyer hailed, going ashore) have no panel at all. A talk has the field for its words and choices, and whoever speaks stands large in their boat.
- Words to read are 24 or larger on the sea, with a soft shade and no hard outline, in short lines; anything longer stands on the field. One answer first: never several numbers of the same weight side by side when one of them is the point. Chances are one bar in parts. Progress, needs and comparisons are bars, marks and pictures, never a sentence with numbers in it.
- How rare something is shows as soft light behind its picture (`Side.shine`), brighter the rarer.
  Never an edge. Standing large, a Legendary or a chase skin also gets shafts of light and rising
  embers (`Side.Splendor`), and a chase skin its own effect in its own color (`ChaseFx`). No disc,
  ring or wheel of rays behind it.
- **A kind of thing is known by its color** (Kong, 2026-12-28: "red vs blue or something to visually
  immediately able to tell", then "across all ui elements"). When a screen groups things of different
  kinds, each kind has one flat, quiet color, the same everywhere: what helps is blue (`Side.HELPS`),
  what hurts or costs red (`Side.HURTS`), what two things make together gold (`Side.TOGETHER`);
  Fathoms teal, doubloons gold, a hull green. Things sit on a slip of it (`Rewards.Carried`, `Strip`,
  `Side.backed`); large numbers on the dark use the `_LIT` ones. Not for crew classes, edges or
  decoration, and never forced (Kong, 2026-12-28): a screen whose things are all of one kind stays plain.

## Leave alone

The pets, fish, buildings, isles and the paper menus already hold together, and so do most of the
crew. See Crew and skins for the ones that do not.

## Crew and skins

Kong, 2026-12-27: legendaries must still look cool, and players love the skins. Plainer never means
less cool: the drama comes from the pose, the low viewpoint, the silhouette and hard light.

- The six legendaries are Kat (`Catfish`), Dole, Doby Mick, Mira, Mako and Laz (`Coelacanth`).
  Jellyfish and Giant Squid are epics.
- Done, with their skins: Laz, Mako, Dole, Doby Mick, Kat, Mira
  (all six legendaries), Jellyfish, Giant Squid, Angelfish, Whale Shark,
  Orca, Blue Whale, Blue Marlin, Sailfish,
  Goblin Shark, Humpback Whale, Great White, Swordfish, Tiger Shark, Hammerhead, Anglerfish, Manta Ray, Lionfish, Nurse Shark, Beluga Whale, Oarfish, Blobfish (his original repainted, not redrawn: Kong wanted that exact face). Done, no skins: Bass, Krill, Piranha,
  Red Snapper, Clownfish, Goldfish, Koi, Eel, Flounder, Minnow, Pufferfish,
  Sardine, Tuna, Salmon (one plain joke each, taken from their crew lines). That is every crew member and skin.
- Common crew stay plain deckhands: simple clothes, simple pose, one small joke. Never epic.
- Kat keeps her original angle: the fish tipped up, her head and paws out over the rim, its eye
  behind the rim, belly fins below. The mark on her eye patch (an X-eyed fish head over crossed
  blades) is the game's own emblem: ask for a plain black patch and paste the mark in from the
  web's `Catfish.webp`, never let the art tool draw it.
- Angelfish must look pretty and slightly mature (Kong): small head, slim oval face, almost no neck,
  eyes closed, gold lips (never red). The joke is the fake halo on a bent wire and the hidden dagger.
- A crew member and all their skins change together. Repaint each skin from the new base picture.
- A skin keeps its one big idea and its effects, painted as big flat shapes in three tones.
- Kong sees each one beside the old one before it goes in.
- A wide portrait also needs `port_art/card_thumbs/<name>.png` (a closer crop), a row in
  `VoyageBoard.CLOSE` (its face, for tiny tiles) and, if it speaks, `FACING`. A chase skin's live
  effect (`chase_fx.gd`) has to suit the new picture.

## Prompts

Say the joke first, then the shapes and their colors one by one, then the style, then a plain "do not
include" list (the AI list above). Ask for flat magenta `#FF00FF` and key it out. Enemies face LEFT
(`FACING` in `story_scene.gd`). Rough sketches by Kong beat any prompt: use them when they exist.

## Putting a portrait in the game

1. Key out the magenta and trim it, with the bottom edge flat. Save it in `godot/game/port_art/` under
   the old picture's name (it wins over the web's copy), then `node tools/setup.mjs` and `--import`.
2. Add it to `FACING` (`story_scene.gd`): the redraws all look left, -1.
3. Add its face to `FACE_AT` (`battle_look.gd`), or the round fight badge crops the wrong part.

Redrawn so far: every campaign enemy, Chapters I to IV, the Quartermaster's ghost, and Finn at full power (`finn_final.png`; Kong wanted the grin kept: on him it reads as power). Finn's friendly pictures stay as they are.

## Buildings and islands

Kong, 2026-12-28: the old ones do not fit the style. Redone port by port, building and island together.

- Buildings: a crew card's paint. Big plain sagging roof, plain walls, rough dark line, and one thing
  that says what the place is (a mug sign, three huge rods, a bay window). No shingles, no bricks, no
  clutter. Front wall facing down-left, gable down-right, light from the upper left.
- Islands: flatter and quieter, with NO outline. An uneven hand-cut shore, a band of big cliff slabs,
  and a big open flat top wherever a building stands. Always judge an island with its building on it.
- The Mainland's town is ONE picture (`sea/mainland-town.png`) put together from the same six building
  pictures the ashore menu shows, so change both or neither. Buildings left of the square are mirrored.
- **One scale everywhere (Kong, 2026-12-28).** A door is the same size at every port as in town (about 40 to
  55 on the sea, where the Mainland is 1000 wide), and a building is only bigger if the place really is:
  the Tally House is Parlor-sized; the Shipyard, Gunwharf and Charterhouse are larger. The islands keep
  their size (docking depends on it), so paint less bare ground around a small building.
- **A concept picture is for the layout only (Kong, 2026-12-30).** Its finish is the picture maker's own (tiles, bricks, thin even lines), not the game's. Paint the real thing from the game's own pictures, and look at it beside the Gunwharf, the Homestead and a crew card before showing it. If a building looks wrong on its land, suspect the land first: too fine a land makes every building look pasted on.
- The Mainland's town picture is now `sea/harbor-town.webp`, written by `tools/harbor.py`.
- New land goes in `port_art/sea`; `tools/setup.mjs` copies it over and makes its light map.
- Done: the six crew bunks (straight on from the foot, one per hall in that hall's own colors; the crew never lie in them, their portrait is laid over the bed), the Homestead's eight rooms and 20 furnishings (one straight-on 1280 by 720 camera, floor line two thirds down; every piece saved at its true size for it, so a new one is drawn front on, flat-footed, and only needs saving at the right size; spots in port_rules.json homeRooms), the 19 campaign bays (`sea/bay-*.webp`, one family per chapter: nets on mossy slate, giant bones, golden ruins, cold blue rock, burnt rock), the six fishing isles (one look per water, `sea/isle-*.webp`) with their chests, note post and dug-up box, the Mainland and its six places, the Tally House, the Shipyard, the Trawl Harbor, the reef, the great arch and the Anchorage wall, the Posting House, the Homestead (five homes, each picture with its own path), the Gunwharf, the Charterhouse, the Forge (three stages, port_rules.json seaForge),
  the Crew Hall
  (its island shows the hall, yard and stores the captain owns: port_rules.json seaHall).
- **Doors face where you come ashore (Kong, 2026-12-28)**, and small outbuildings stand close to the main
  one, well in from the edge of the island. A port building is resized or moved in
  `port_rules.json` textEdits.ports (by port index), never in rules.json. Rods, hooks and reels stay as they are (Kong).

## The expedition ships (2026-12-28)

- Kong: they "don't match the new art style and I feel like their angles don't work well with the sailing"; "the style of the ship should still look similar to how they are currently"; "make sure the sizes scale well too". So each of the five keeps her own design, repainted, and is drawn THREE times at one scale: side on, coming toward us, going away. Flipped, that is six headings, and `HullRig.aim()` picks one by the way she sails.
- The flag symbol (the X-eyed fish over crossed bones) is the game's own and is NEVER redrawn. Sheets are painted with BLANK sails and the original is laid on them; it shows from every side, going away too.
- One source: `tools/hull_sheets/<ship>.png` (blank sails). `python tools/hulls.py` cuts, dyes the chapter fleets and every ship skin (all are the Man-o-War; patterns such as flames and stars are painted by the script), adds the emblem, and writes `game/hull_views.gd` (sizes, and the foot the water follows). Change a sheet or a color there and run it again; do not edit the pictures.
- Sizes are the ship's own, about a fifth longer in the hull with each tier (175 to 330 of the sea's units). `box = 340` means her own size. Anything hung over a ship goes by `HullRig.tall()`.
- Voyage cards are scenes put together from the game's own water, rocks, isles and Sloop. A generated scene was rejected ("They look kinda too AI").
- Kong on the first painting of them: "overall the boats look slightly too cartoony". What did it: one bright orange for everything, thick poles, no ropes, smooth wood. So `tools/hulls.py` (`worn`, `plain`, `rigged`) gives every ship, fleet and skin brown grained planks, slimmer gray-brown poles (`POLES`), worn canvas, a wet foot and thin rigging (`ROPES`). Keep that on any new hull.
- Her side view sits AS THE FISHING BOAT DOES (Kong: dead side on "too flat/2d"; turned further "too angled, so sailing straight left or right feels weird"): level, both ends swept up, looked down into a little. The sheets are ruler straight; `SWEEP` and `sweep` in `tools/hulls.py` bend them.
- Kong: "the man-o-war doesn't look like the endgame boat it was". A simpler repaint had cost her the third mast, the stacked sails and the guns. The last ship keeps every feature that made the original grand: three masts, three sails stacked on each big one, three jibs to a long bowsprit, two full gun decks with the cannons out, big curved bow rails, a high stern with lit windows (`LIT` in `tools/hulls.py` keeps the glow through every skin). Compare any redraw with its original side by side before showing it.
- HOW THEY SIT IN THE WATER (Kong: "I want it to feel natural"). The sea stays level and the ship moves through it: `HullRig` tells `waterline.gdshader` how she rides and leans (`heave`, `lean`), and the collar of water round her sits on the sea, not on her. She sits deep enough that her round bottom never shows (`DRAFT` in `tools/hulls.py`; side on, the waterline is nearly straight). White water comes with speed (`way`): a little at rest, heaped at the bow and washing out behind under way, in long smooth strokes, never scratches. A reflection is strongest against the hull and fades away from it, on every boat.

## The world chart (2026-12-28)

- Flat cream paper, each water one flat tone with a brushed edge, thin waves, an inked rim. No grain, stains, hatching over the sea or vignette (`game/fx/chart_paper.gdshader`).
- Unsailed water lies under the sea's own heaped cloud, in bigger puffs the further out the chart is drawn (`game/fx/chart_fog.gdshader`).
- Home is one circle cut by the reef: the Anchorage its top half, the Mainland's water its bottom half. The real rock wall matches. The bottom half is a drawing only: the Shallows still begin and end where they did.
- The corner card says where you are, the weather and how much is charted. Everything else waits behind Show details.

## The gauntlets (2026-12-28)

Kong: "The whole gauntlet ui and everything needs to be matched to our new art refresh", Davy Jones and the Don with it.

- Every power, curse, synergy and bond is ONE plain object in house paint, no hands, no people, no scene (`port_art/gauntlet/`). The Fence's wares, the reprieves, the job sizes and the Marks have pictures too (`gauntlet/extras/`).
- The objects are often dark and the menu is dark, so each one sits on a dab: one flat, slightly uneven patch of warm gray paint (`BattleLook.on_dab`). Gold for a legendary. Never a torn or dry-brush edge, a disc, a ring or a box.
- A card is its picture, then its words centered under it. No rarity colors in the words, no frame. The sheet is the shared night paper (`Paper.sheet`).
- Paintings stand whole (`ArtStand`): the shrine and the Fence's boat are never cropped to a strip.
- What drifts over the water is small, clean flecks. Wide soft blurs read as smudges on painted water, and flecks with tails looked like tadpoles.

## The Tackle Shop (2026-12-28)

- Built with no panels, like the Market and the Crew Hall (`game/tackle_room.gd` on `Side`): the shelves are tabs, every item is a picture with its price or lock under it, and the one picked stands large on the softened sea with what it does as large numbers. An amber dot on a shelf means something there is new to you and within your means. It opens on the shelf you last stood at.
- Kong: "the auto catcher and those special items and the bait images are still not in the same art style". The seven baits, the Tide Turner, Phantom Hook, Auto Caster and Perfected Sigil are redrawn as one plain object each (`port_art/`). Rods, hooks, reels and lines stay as they were drawn; `*_big.png` are sharp enlargements of the hooks and reels, not new drawings.

## The raid, forge and gauntlet items (2026-12-28)

All 65 raid items and the Primeval Eye are one plain object each, at their old file names (`port_art/`).

- Families: Corsair is black iron or gold with an orange-red band; Davy's guns are sea green, the Blood Cannon blood red; Krust's gear is a crab shell (gray, then orange-red with a gold rim); primers are powder horns; the Gunner's Sight is pale blue steel; Carrion has a dark red lens.
- An upgrade is the same object in richer colors. A forged piece visibly wears both parents (compass in a powder horn, half fire and half ice). A new item follows its parents.
- On the dark menus they stand on the gauntlets' flat dab (`BattleLook.ground`), gold for a legendary or ancient, never on the scratchy blot: the darkest pieces vanished on it.

## The Forge and the Gunwharf (Godot, 2026-12-28)

Both are menus with no panel on the night side, built on `game/side_menu.gd` (`SideMenu`: the field, tabs, purses, the one button, an item's effects as large numbers). A new expedition menu starts from it.

- **Forge:** press two items at the left and they stand on the sea as a sum; what comes out is large under them. The book shows recipes as pictures, a hint as the two that fuse. A last copy is asked about before it is broken down.
- **Gunwharf:** seats, mounts, hulls, guns, kits, refits and paint are all pictures. Pressing a seat and then a crewmate seats them. Mounting on a full ship says what comes off.
- **An item's effects** are a number and two or three words (`Forge.figure`), never a sentence unless there is no number.
- **Drawn for it:** five repair kits, the three ultimates, the schematics, two refits, four classes and the Refit (`port_art/`, `ult_*`, `refit_*`, `class_*`, `schematics`, `repair_*`).
- `tests/yard_menus_check.gd` presses through both.

## The Homestead and the Tavern (Godot, 2026-12-28)

The same menu on the day side: `SideMenu` with `night = false` and its own `wide`.

- **Homestead:** the painted room stands large on the sea. A furnishing picked at the left is tried in the room before it is bought. Pets and giants not yet had are dark shapes. Build shows the five houses as pictures.
- **Tavern:** captains are shown head and shoulders with no circle (`Avatar.bust`), sat at a plain drawn table with lamplight behind. Two at a table face each other.
- `tests/home_menus_check.gd` presses through both.

## The Den and the Parlor

(2026-12-28.) The same cream field at the left as the rest of the fishing side,
the three games in it as pictures (`game_slots.png` and its five fellows), and
under them what you hold: chips large with the real pile, or Parlor points and
rank. What is played has no box round it.

- **The Den** is one flat green felt to the screen's edges. The slot machine
  has no rims; its pays are pictures with the number large. The inside bets of
  roulette are four numbers, not a paragraph.
- **The Parlor** stands on the softened sea. Question, answers, hand cards,
  tiles and letters are flat slips cut a touch out of true (`Draw.slip`), and
  a card shows its topic as a picture, not as a colored band.
- **A giant not landed shows a question mark, never its shape**, in the
  Homestead's trophies and in the Almanac. Kong: the silhouettes are too
  recognizable. Any new place that lists the six does the same.

## The Shipyard and the Chart Room (2026-12-28)

Both are no-panel rooms on the fishing side's cream field.

- **The Shipyard** (`shipyard_room.gd`, a SideMenu): five refits as pictures with what each gives now; your own boat large on the sea, "now" and "next" as large numbers, and the whole ladder as rising steps (cream fitted, gold next, faint later) with the price and level under each. The button asks once in place, never in a box. Your rig tries things on the boat as you point.
- **The Chart Room** (`chart_study.gd` and its five boards): the puzzles and the World Chart are pictures in the field over your charting points. A board lies straight on the sea with its score as large numbers beside it (`ChartStudy.beside`, `figure`). Squares on the sea are a faint pale tint (`ChartStudy.CELL`); only what is read like print is cream: the Minefield's sounded tiles and the Hold.
- The World Chart shows the next voucher large and all thirteen as a small shelf, never a list of thirteen lines.
- Pictures: `port_art/refit_*.png` and `port_art/puzzle_*.png`.

## The Locker and the Almanac (2026-12-28)

Two no-panel menus on the fishing side's cream field (`SideMenu`, `night = false`).

- **The Locker** (`locker.gd` and `locker_loadout.gd`, `locker_hold.gd`, `locker_crates.gd`): the Loadout and Boat pages keep the live sea, with your own boat large on it, and try each thing on her as you point. What the rig does stands under her: the dial's catch zone as a small dial, the numbers beside it large. The Hold, Crates and Orders stand on the softened sea.
- **A crate** comes up beside the boat and its prize rises out of it as a picture and large words, with no tag behind it. A rare find stands large in a legendary's light (`Side.shine`), with no card and no wheel of rays. The five chests (`*crateclosed.png`, `*crateopen.png` in `port_art/`) are redrawn as siblings of the gauntlets' two, each its own shape and stuff (roped planks, blue iron, gold with red straps, cut ice, stone with a shell); a pair shares one size and stands on one line. Kong: the old ones did not match. Anything put on the water while `sea.stage` is set needs the meta "fight", or it fades out with the rest of the sea.
- **The Almanac** (`almanac.gd`): the shelf at the left in nine orders, the fish picked large at the right with caught, best, worth and goldens as large numbers and its best on a line from smallest to largest. A fish not landed is a flat gray shape (`Side.shape`); one of the six giants is a question mark. Prestige and giving a giant back ask in place, never in a box.
- `tests/locker_and_almanac_check.gd` presses through both.

## The campaign's stops and the raid's ready screen

`game/node_sheet.gd` and `game/ready_screen.gd` (both on `game/side_menu.gd`, night side; 2026-12-28).

- **A stop** says its chapter and its words on the field and shows what it is about large on the sea, with the one button. A boss stands there himself; the ones who come before him and what his crate may hold are pictures on the field, each rarity as light.
- **Figures are large numbers**: fights, times beaten, your best, the odds of a throw, what it pays won or missed, what breaks the gate. What cannot be taken back (a cache, a call, a class, a spoil) asks once, in place.
- **Stops with no face of their own** have a prop, `port_art/stop_*.png`: a beacon, a wax cipher, a mirror, a powder crate, a barred lock, Kat's slate, the die, the Deep Reel, the harbor gate. The die that tumbles is the same painted die, its number written on the blank face.
- **The ready screen** keeps the boss where the stop had him. Alone: your ship, hull, Navigation and hands. In a Charter: each captain's bust over their ship, Ready thumping on under them; a crewmate who can be asked stands beside the line. No seats, no boxes, no stamp.
- The Bilge Eel (`bilge_eel.png`) was the last campaign face in the old smooth paint; redrawn with the later enemies' seriousness.

## The gauntlet's entry screen

`game/gauntlet_entry.gd` with its pages `game/dive_locker.gd`, `game/gauntlet_codex.gd` and `game/gauntlet_records.gd` (all on `game/side_menu.gd`, night side; 2026-12-28).

- **The Dive** is the raid's ready screen for a gauntlet: Solo, Co-op or a held dive on the field, the same chest drawn larger the deeper it is banked, the rarest finds as pictures; the host large on the sea over your ship, or over the line of captains (`ReadyScreen.line_up`, shared by both screens).
- **In a Charter, who is ready stays along the foot** of the other three pages, with Dive or Ready beside it.
- **The Locker**: every perk is a picture, sixteen of them drawn for it (`port_art/perk_*.png`), the rest the thing the perk is about. What is not yours stands back. A perk in steps (I, II, III) is one picture with its next step under it.
- **The Codex**: a synergy found is its picture, large with its two halves; one not found is a question mark and no name. The same page opens by itself from inside a dive.
- **The Records**: three depths as large numbers; the one picked is told back with the powers it carried as pictures.
- Props cut from a violet sheet keep violet in their brush line. Turn that line brown-black before saving, or it shows as a purple edge at full size.

## The stat cards in a fight

`game/dossier.gd` with `game/enemy_card.gd` and `game/captain_card.gd` (on `game/side_menu.gd`, night side; 2026-12-28).

- **The fighter stands large on the sea** with the hull and the numbers large under them; a captain's own avatar and name over their ship.
- **Everything on them is a picture with its words beside it** (`Dossier.PIC`): statuses first, since they change what to do this turn, then what an enemy does. The pictures are the gauntlet's own, so a burning hull looks the same everywhere. A new status, affix, part or special needs a line there; `tests/stat_cards_check.gd` fails without one.
- **A plain ship has no field.** With nothing on it and nothing up its sleeve it stands in the middle with its name.
- A captain's crew and gear are shelves of pictures; the one picked says what it does under its shelf. An order already given stands back.
- Never the turn-by-turn pattern: one fuzzy line about how it fights.

## The campaign's puzzle boards

`game/puzzle_board.gd` and its five boards in `game/puzzles/` (on `game/side_menu.gd`, night side; 2026-12-28).

- **The field** says the name, how it is played and the counters as large numbers (`tally`), a number running out in red; then the buttons. Solved, it tells the reveal there, with the solved board still lit beside it.
- **The board lies straight on the sea**, as large as the sea's room allows, on faint pale squares (`square`), with no frame behind it.
- **Every piece is painted** (`port_art/pz_*.png`): braziers lit and cold, wax dials and their hand, the lantern, mirrors, lenses and prism, crates that wear brass once they are home, the iron bars and the gold bolt. A bar is one picture with only its plain middle stretched (`tumbler.gd _bar`).
- **You are the one in the hold**: the cargo's sailor is your own avatar, not a token.
- `tests/puzzle_check.gd` holds the rules; `tests/puzzle_boards_check.gd` plays every board to its end.

## The bounty board and the trawl harbor

`game/bounty_board.gd` and `game/trawl_harbor.gd` (on `game/side_menu.gd`, night side; 2026-12-28).

- **An order is a picture**: who is hunted (`BountyBoard.art_of`: the boss's own portrait), or the kind of work (`port_art/bty_*.png`: blades, a cannonball, a chart, boats lashed together for the crew's order). On the sea it is large, with its pay and points as numbers and one button.
- **The five rank medals are one family** (`port_art/bounty/ranks/`): a plain disc on a cloth ribbon with one raised shape, no scrollwork, no skulls. The ones still ahead stand dim beside yours.
- **A water is its isle** (`sea/isle-*.webp`), dim until it opens. Whoever is out stands large on the sea in their own light (their skin's, when they wear one), with how far along the run is.
- **A haul** is the hand, the tale, two numbers and the fish from the nets as pictures. A giant is never shown there.
- `tests/port_boards_check.gd` presses through both.
- ### The voyage board (2026-12-28)

`game/voyage_board.gd`, a `SideMenu`. The field: the voyage seats by their faces (an empty one is a
stool, `voy_seat.png`), Power / Navigation / Fortune as three numbers with what each is for, and the
five routes, each by its landmark (`voy_<route>.png`, in `port_art/`). On the sea: the route's own
painting (`voyage_<route>.jpg`) runs off the top of the screen and fades into the water, no frame,
the boat always clear of the fade (`Painting.keel`), over the pay, sea days and odds in large
numbers. Red only when a hand may be lost, or was. Away, home, the haul and past voyages use the
same painting. A press on a seat lists the hands, the one looked at large and set beside whoever has
the seat. Pressed through by `tests/port_boards_check.gd`; photographs: `voyages`, `VOY=`.

### The title screen (2026-12-28)

`game/title.gd`, a cream `SideMenu` with two tabs: Sail alone (captains) and Sail with friends
(Charters). Whoever is picked floats large on a daylight sea (`Title.DAY`, the game's own water), the
Mainland's own pictures softened in the distance; the old harbour painting is off this screen. A
Charter's crew are their boats in a row, an open berth an empty boat. New captain, Start a Charter and
Join a friend are filled in on the sea. Retire, Release and Forget ask once in their own words. Pressed
through by `tests/title_check.gd`; photographs: `title` with `TITLE_PICK` (new, found, join, ch, re),
`TITLE_HARD`, `TITLE_ASK`.

### A small boat at the water (2026-12-28)

Kong: "the water line looks weird on the fishing boat". It was a straight cut with even little teeth.
The water now meets her along a curve that rises toward bow and stern (`Skipper.ARC`, `arc` in
`fx/waterline.gdshader` and `fx/water_collar.gdshader`), laps in two long slow swells whatever size she
is drawn, and her planks darken and go under it instead of a gray band. Ships, rocks and finds keep
their own. Look at a waterline up close, at the size it is really drawn, before calling it done.

### The harbor and a Charter's other screens (2026-12-28)

No field: `charter_cards.gd page()` is the title's daylight sea edge to edge (`Title.daylight`) with one
centred column. The harbor is four boats side by side, an open berth an empty one; Ready, Sails and
Closed are cut slips that land on the boats (`charter_start.gd draw_stamp`). A new crewmate's look uses
the title's own name box and colors. Hailing is the painted lantern swinging, its light in soft rings
flat on the water; the founder gone shows your captain safe in their boat; a lost Charter shows each
captain with their biggest catch, then every life. Pressed through by `tests/charter_screens_check.gd`;
photographs: `harbor` with `HARB` (host, crew, cast, look, hail, rejoin, closed, lost, handed, ending,
endsea,
ask, vote, asking, menu).

A yes or no over the sea is one card, `charter_cards.gd Asking`: whoever asks in their boat, the words,
a quiet no and the one button. Somebody asking to join and the crew vote both use it.

At sea, two `SideMenu`s over the softened live water (`out_word` "Close"). The crew chest
(`crew_chest.gd`): one side at a time, the chest or yours, each with its count, a sort word that steps
through three, and raid items narrowed by what they do or by what the other side lacks (a full chest is
sixty kinds); the one pressed stands large with how
many are on each side and Take or Put in; a second press moves one, a shift-press all; what cannot move
says why. The crew sheet (`crew_sheet.gd`): every captain in their boat and what they are at, an open
berth an empty boat that tells how a friend joins, Hand over asked twice; the derby (the clock large,
the standings, or one to start, and the crew's records); the purse, each captain's earned and spent
side by side. Photographs: `purse` and `crewchest` with `PURSE_TAB`, `PURSE_PICK`, `PURSE_DERBY`,
`PURSE_HARD`, `PURSE_CREW`, `CHEST_FULL`,
`CHEST_SIDE`, `CHEST_SHOW`, `CHEST_SORT`.

### Settings and the Esc menu (2026-12-28)

`game/pause_menu.gd` and `game/settings_sheet.gd`, both `SideMenu`s. The Esc menu's field is four
large words; beside it the game itself goes on, softened (`SideMenu.live`), with your own captain,
their name, levels and purse. Leaving a Charter asks in words under the press. Settings opens on the
same side (cream or night) as the menu it came from, cream from the title. Every setting has a
picture (`set_*.png`, in `port_art/`), and the one you are at stands large on the sea with how it is
set. What changes them is drawn flat: `Slide`, `Switch`, and plain words for a choice; keys are flat
`Cap`s. A new setting needs a line in `SettingsSheet.WHAT` and `TABS`. Pressed through by
`tests/settings_menus_check.gd`, on a prefs file of its own (`Prefs.path`); photographs: `PAUSE=1`
with `PAUSE_NORTH`, `PAUSE_ASK`, `SETTINGS_TAB`, `SETTINGS_KEY`.

## The Homestead being raised (Godot, 2026-12-28)

- `sea/home-raise-<house>-<1|2>.png`: the frame, then the walls, in the finished house's own colors
  and angle (gable end to the lower left). Before a quarter it is only the pile of timber.
- `goods_timber.png`, `goods_iron.png`, `home_garden.png`, `home_wanted.png`, `home_coin.png`,
  `home_larder.png`, `home_hand.png`, `home_buoy.png`: plain props, like the
  shop's. The four keepsake bandanas are the plain one dyed green, red, blue and gold.
- What a house needs is pictures with a bar at the foot, never a list of words; each captain sits in
  their own boat with what they brought under them.
- `boost_*.png`: the eight boosts from home, one plain thing each, readable at 40 pixels in the timer row.

## The six buildings round the Homestead (Godot, 2026-12-29)

- HOMESTEAD ART IS PAINTED FROM THE SHIPYARD, never from the house before it (Kong, 2026-12-29: "compared to the shipyard above, the art style seems a bit different"). Each house had been drawn from the last, and by the Castle they had drifted to even black outlines, ruler-straight roofs, bright blue and drawn stone blocks. The great hall, the Estate, the Castle, the six yard buildings and every half-built stage were repainted with `sea/shipyard-v3.webp` as the first reference and the old picture for its layout only: few big shapes, plain walls and roofs, dry brush, wobbly broken outline. The slate blue is muted to the cottage's. New home art does the same.
- `sea/yard-<id>-<1|2|3>.png`, two sheets: the same raised three-quarter view, slate blue roofs, cream walls, grey stone. Only the bunkhouse has a red roof, to be told apart. Small and plain at level 1, stone and timber at 3.
