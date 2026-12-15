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
   go with (the same rule as swing380's chain carry). If no arc within the cap lands on the landing, the swing is
   left exactly as it was (see "Lens snaps" below).
5. **No jump at the start.** The arc starts at the phase that passes through his position. player.gd's carry ease
   (vis_off) is undone.
6. **Cost.** 1-3.5 ms per tuned swing start (measured headless on the shared box). It only runs on those 3 hooks, and
   only when the flight would land short.

## Paired probe (swing380 probe, 108 attempts each way, on and off run side by side; 2 batches, final code)
- Landings are deterministic: both on runs match each other, and both off runs match the earlier baseline, attempt
  for attempt.
- Raw logs: `p2_on1/2.log` and `p2_off1/2.log`. They are in the session scratchpad and are not committed.

| Chain | Success off -> on | Excl. "single" | Landing spread of successes (m) off -> on | Overshoot past far edge |
|---|---|---|---|---|
| grove | 20 -> 20 /27 | 19 -> 19 /24 | 8.5 -> 8.5 (identical spots) | 0 -> 0 |
| mast | 16 -> **19** /27 | 16 -> 19 /24 | 3.0 -> 5.2 | 0 -> 0 |
| gardens | 26 -> 26 /27 | 23 -> 23 /24 | 6.8 -> 6.8 (identical) | 0 -> 0 |
| docks | 23 -> **26** /27 | 21 -> **24/24** | 6.0 -> 6.0 | 0 -> 0 |
| **Total** | **85 -> 91 /108** | 79 -> 85 /96 | | 0 |

Only 9 attempts changed; every other landing spot is identical.

| Hook / way in | off | on |
|---|---|---|
| mast late x3 | fell to y 10-13, 2-4 m short | land on the deck at x 19.1-21.8 (rect 16-24, mid-deck) |
| docks late x3 | fell in the water (y -19) | land on the barge at x 59.4 (rect 54-62) |
| docks foot x3 | OK at x 59.7-60.9 | OK at x 59.3-59.9 (up to 1.5 m deeper, well inside) |
| mast foot x3 | fell to y 10.4, short | unchanged (no arc within the cap lands; see Not fixed) |

- Unchanged: target flips 0/0, bad prompts 0/0, release speed change mean 4.17 / max 4.40 both.

## Lens snaps (> 1.5 m)
- **First version (d59fe89): 31 -> 37.** The 3 snaps that were really caused by swing463 were all mast "foot". Its
  fallback raised the arc even though no arc within the cap landed on the deck, so he came down on the spire collar.
  hook81's ledge pop there threw the lens 3.7-4.0 m. No other changed swing had a snap.
- **Fix: if no arc within the cap lands on the landing, the swing is left as it was.** Mast foot is now byte-identical
  to off.
- The other differences are probe noise, not snaps on the fixed swings:
  - The 9 swings swing463 changes (and the 3 mast foot it now leaves alone) have 0 snaps in every on run.
  - Every remaining difference is on first-hook swings (k 0.04-0.09 or 0.36-0.38), which swing463 never touches. The
    lens is not deterministic between runs: the camera follows on render frames, which vary with load on the shared
    box, so lens moves near the 1.5 m threshold can land either side of it.
  - Two same-arm runs disagree: docks run rep1 has 0 and 1 snaps in the two on runs, and mast chain rep0 has 1 and 0 in
    the two off runs.
  - Docks cam70 rep0 reads +1 on only because the attempt before it (docks late rep2) now ends on the barge instead of
    in the water. Run alone (`--swing380-variant=cam70`), on and off give identical snaps (2 and 2).

| Run (final code) | lens_snap on | lens_snap off |
|---|---|---|
| batch 1 | 31 | 30 |
| batch 2 | 33 | 29 |
| earlier off-only runs | - | 30, 31 |

- A probe-side camera reset between attempts made both arms noisier (41 on / 38 off), so I dropped it.

## Single hooks / "starts too low" elsewhere
- All 8 hooks are in the 4 chains, so the first hook of each chain is the "single hook" case.
- First swings come from a stand or a run on the launch deck. They reach the next hook in every way in except mast
  "single", which stops after one hook by design.
- The pendulum dipping into the launch deck is handled by swing380's ride. Body-in-solid frames are unchanged (641 -> 640).
- No attach below the hook line shows up in the probe: trav153's 1.2 m minimum rise, with the first press on the deck.

## Not fixed
- **Mast "foot".** From a standstill on the launch, he brings about 12 m/s to the second hook. The arc that lands on the
  deck needs about 58 deg, and his speed caps it at about 53 deg. Going past the cap would fling him faster than he came
  in, so this way in is left short on purpose (unchanged from before swing463).
  - Numbers only, not committed: with the cap at 1.15x incoming speed, mast foot lands on the deck 3/3, at x 19.1-19.9
    (deck 16-24), with 0 lens jumps.
  - The arc picked was 55 deg (the 1.15x cap allowed 60-62). Its release speed is 12.5 m/s against the 12.0-12.2 m/s he
    brought, so walk-ins need only about 1.03-1.05x his speed.
  - Speed off the swing, including the fixed release pop: 16.6 m/s, against 11.5 m/s with swing463 off.
  - Allowing it needs one constant (the cap factor).
- **Mast jump rep1 / camlag rep2.** Off the side of the deck, and onto the gantry top. These are route edges, unchanged.
- **Gardens late rep1.** A press with no attach (the press comes too close to the hook). Unchanged.
- **The "single" variant.** Stops after one hook by design.

## Tests (fix on)
- Traversal (`--no-bots --no-capture --traverse=all`): 122/122, 0 SCRIPT ERROR.
- Story-auto (`--no-title --story-auto --no-cutscenes`): reached the boss arena ("teleporting into the boss arena,
  auto off"), 0 SCRIPT ERROR.
- react-test: ALL PASS (0 failed).
