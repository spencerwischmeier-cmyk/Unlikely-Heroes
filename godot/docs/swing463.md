# swing463: swings start too low to reach the platform (H263)

Code: `godot/scripts/level/swing463/swing463.gd`, plus 2 lines in `player.gd` (the preload and one call at the end of
`_start_swing`). Flag `--no-swing463` turns it off. `--swing463-trace` prints each tuned start.

## Cause
- player.gd's swing is a pendulum. Its amplitude A is the angle from the hook to where Vesk is when he presses
  (`atan2(flat, up)`). It always lets go at k 0.8, with a speed of 0.588 * A * pi / T * L.
- The run-in carry only picks the start phase k0 on that arc, capped at 0.16. It never makes the arc bigger, so his
  speed when he presses has no effect on how far the swing throws him.
- A second press made close in under the next hook gives a short, low arc of 25-35 deg whatever speed he brings.
  That happens with a late press, after stopping on the deck between the hooks, or when walking into the chain.
  The release is then 7-8 m/s and he lands 2-12 m short.
- Traced (swing380 probe), every rep: mast foot, mast late, docks late.
- The grove chain is the same shape, but its landing (the Hive Grove) is long and low. The small arc is the intended
  one there: giving every press its full speed overshot the grove (swing380's full-carry test, 20 -> 18/27).
- Mast extra: the mast landing deck is 5 m below the mast spire's collar. hook81's landing magnet pulls any lowish
  flight past the collar onto it, because it sees the deck as "a drop over 2.5 m".

## Fix (per swing spot, judged by the gap to that route's landing)
1. **Which hooks.** The routes' own landing areas come from the area scripts' `traversal_cases`: grove, mast and docks.
   That is the same data the traversal test and the probe judge a landing by, including the spread shift. Each landing
   is matched to the hook nearest it, which is the route's last hook. The table is keyed by instance id.
   - The gardens pair is left out: it reaches from every way in already.
2. **Leave it alone if it reaches.** On a swing start at one of those hooks, the release flight is predicted with
   player.gd's arc, its release pop (+4 up, +2 flat) and its air gravity. If the flight reaches 2.5 m (or 35% of the
   depth) into the landing area, nothing changes. The grove is never touched.
3. **Otherwise, raise A.**
   - First to the least A that reaches that aim point.
   - Then in 1.5 deg steps until the flight, checked against the level, comes down on the landing. The check uses a
     body-wide ball for walls and lips, rays for the floor, and an exact replay of hook81's three landing-magnet plans.
4. **Cap: never faster than he came in.** A is never above the amplitude whose release speed equals the speed he
   brings. That is his speed at the press or, within 0.5 s of letting go of the route's previous hook, the speed he let
   go with (the same rule as swing380's chain carry). If nothing within the cap lands, it uses the least A that reaches.
5. **No jump at the start.** The arc starts at the phase that passes through his position. player.gd's carry ease
   (vis_off) is undone.
6. **Cost.** 1-3.5 ms per tuned swing start (measured headless on the shared box). It only runs on those 3 hooks, and
   only when the flight would land short.

## Paired probe (swing380 probe, 108 attempts each way, on and off run side by side in one batch)
- The probe is deterministic: the off run matches an earlier separate baseline run attempt for attempt (85/108).
- Raw logs: `pair_on.log` and `pair_off.log`. They are in the session scratchpad and are not committed.

| Chain | Success off -> on | Excl. "single" | Landing spread of successes (m) off -> on | Overshoot past far edge |
|---|---|---|---|---|
| grove | 20 -> 20 /27 | 19 -> 19 /24 | 8.5 -> 8.5 (identical spots) | 0 -> 0 |
| mast | 16 -> **19** /27 | 16 -> 19 /24 | 3.0 -> 5.2 | 0 -> 0 |
| gardens | 26 -> 26 /27 | 23 -> 23 /24 | 6.8 -> 6.8 (identical) | 0 -> 0 |
| docks | 23 -> **26** /27 | 21 -> **24/24** | 6.0 -> 6.0 | 0 -> 0 |
| **Total** | **85 -> 91 /108** | 79 -> 85 /96 | | 0 |

Only 13 attempts changed; every other landing spot is identical.

| Hook / way in | off | on |
|---|---|---|
| mast late x3 | fell to y 10-13, 2-4 m short | land on the deck at x 19.1-21.8 (rect 16-24, mid-deck) |
| docks late x3 | fell in the water (y -19) | land on the barge at x 59.4 (rect 54-62) |
| docks foot x3 | OK at x 59.7-60.9 | OK at x 59.3-59.9 (up to 1.5 m deeper, well inside) |
| mast foot x3 | fell to y 10.4, short | still a fail: comes down on the spire collar (y 25, about 2.5 m beside and 5 m above the deck) instead of falling 10 m |
| mast camlag rep2 | gantry top (fail) | gantry top (fail), 1.3 m higher |

- Unchanged: target flips 0/0, bad prompts 0/0, release speed change mean 4.17 / max 4.40 both.
- Lens snaps: 31 -> 37 total. The 6 extra come from the 6 newly successful flights, which are higher and longer and
  pass the gantry and lip. The lens jumps per swing frame are unchanged.

## Single hooks / "starts too low" elsewhere
- All 8 hooks are in the 4 chains, so the first hook of each chain is the "single hook" case.
- First swings come from a stand or a run on the launch deck. They reach the next hook in every way in except mast
  "single", which stops after one hook by design.
- The pendulum dipping into the launch deck is handled by swing380's ride. Body-in-solid frames are unchanged (641 -> 640).
- No attach below the hook line shows up in the probe: trav153's 1.2 m minimum rise, with the first press on the deck.

## Not fixed
- **Mast "foot".** From a standstill on the launch, he brings about 12 m/s to the second hook. The arc that lands on the
  deck needs about 58 deg, and his speed caps it at about 53 deg. Going past the cap would fling him faster than he came
  in, so this way in is left short on purpose. It now ends on the spire collar beside the deck instead of the floor 10 m
  below.
- **Mast jump rep1 / camlag rep2.** Off the side of the deck, and onto the gantry top. These are route edges, unchanged.
- **Gardens late rep1.** A press with no attach (the press comes too close to the hook). Unchanged.
- **The "single" variant.** Stops after one hook by design.

## Tests (fix on)
- Traversal (`--no-bots --no-capture --traverse=all`): 122/122, 0 SCRIPT ERROR.
- Story-auto (`--no-title --story-auto --no-cutscenes`): reached the boss arena ("teleporting into the boss arena,
  auto off"), 0 SCRIPT ERROR.
- react-test: ALL PASS (0 failed).
