# Overnight playthrough, 31 December 2026

A test captain played both campaigns from the first cast, at three skill levels, for up to
160 hours of game time each. A second pass opened the story's stops on the real screens and
played them, and a third pressed random buttons. Nothing is pushed. Balance, story, art and
the trailer were left alone.

## Fixed (each its own commit, so any one is easy to undo)

| What was wrong | Now | Commit |
|---|---|---|
| A crash in the instant of saving could make a captain vanish from the title | The save is found again next time the game opens. Charters too | `15a37957e` |
| Esc did nothing at sea, and couldn't shut the menu after a trip to the title | Works every time | `b4a3f8680` |
| Every save froze a long-played captain for 62 ms | About 7 ms, and saves stop growing | `69772d398` |
| Play to the open sea took 2.7 seconds | 1.1 seconds | `bf78f5185` |
| Going back into the Den or Charterhouse froze the water for a tenth of a second | 15 and 25 ms | `b24c6c78e` |
| Ship screen error if it shut with the pointer over an item | Gone | `8970a8bf0` |
| Error when a distant ship broke up | Gone, looks the same | `d0bd3d9e3` |
| Locker error when opened straight on Looks (no button does this yet) | Gone | `19b273d36` |

Killing one player's game mid-raid was fine in all five cases tried. The other player hears
within about 9 seconds.

The full checks ran once at the end. One docking test failed, because the trader it picked had
drifted too close to an isle. That was the test's fault, not the game's. It's corrected and has
passed six times in a row since. Everything else was clean.

## How long it takes

Hours of play until each one is beaten. "Average" is two runs.

| | Low skill | Average | High skill |
|---|---|---|---|
| Corsair | 1.6 | 0.5 | 0.4 |
| Krust | 15.7 | 9 | 7.5 |
| Cartographer | 20 | 13 to 20 | 10 |
| Tollmaster (Chapter 2 ends) | 38 | 20 to 21 | 18 |
| Harbor Fleet | not in 160 | 76 to 81 | 52 |
| Quartermaster (Chapter 3 ends) | | 82 | 53 |
| The Muster | | 120 to 122 | 91 |
| Blockade | | not in 160 | not in 160 |

Read the late numbers as "at most". The test captain never used gauntlets, the forge, voyages
or trawls, and a real player gets gear and coin from all four.

## Your call

1. **The Man-o-War wall.** Chapter 3 stalls for 34 to 60 hours at the Harbor Fleet, mostly
   saving up for one ship. This is the biggest drag in the game.
2. **The Muster is pure waiting.** It needs the whole crew at level 60, which took 37 to 39
   hours with nothing else to do.
3. **Three fights jump in difficulty.** A captain with the gear you'd expect at that point wins
   Krust 15% of the time, the Harbor Fleet 30% and the Throne 27%. The other six bosses are
   87% or higher.
4. **Finn goes quiet.** Players reach fishing 75 at about 20 to 37 hours, but his next water
   opens only after the Quartermaster. That can be 30 to 60 hours without a Finn job.
5. **Raids pay far less than fishing.** Late on, average and high-skill captains make 3,500 to 5,600 ⟡ an
   hour raiding against 81,000 to 88,000 fishing. Anyone who needs coin has to stop raiding.
6. **Coin piles up at the end.** Average and high-skill captains finished with 310,000 to
   506,000 ⟡ unspent.

## Suggested improvements

In the order I'd do them:

1. Let raids pay more from Chapter 3 on, so fighting also saves for the Man-o-War. It helps 1
   and 5 together.
2. Give a few more crew XP for raids in Chapter 4, or lower the Muster to level 50.
3. Add two or three Finn jobs between the Abyss and the Ancient Deep. You'd write the lines.
4. Ease Krust a little. He's the first real wall, and early enough that people may quit there.
   The Harbor Fleet and the Throne can stay hard.
5. Add something big to buy late with doubloons.
6. Speed up first openings. The Captain's Log, Den and ship screen still pause for about a tenth
   of a second the first time. Fixing it means loading their pictures ahead, as I did for the sea.

## What this can't tell you

- Whether any of it is fun, or feels good. The test captain only knows the rules.
- How the gauntlets fit the story's timing. They were opened and dived in without errors, but not
  timed.
- How the final raid's Challenge plays. My made-up save for it didn't open it, so it wasn't
  played.
- How it runs on a slower computer. All speeds are from this one, with other tests running.
