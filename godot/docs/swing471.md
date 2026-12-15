# swing471: swing camera at the low part of the first arc, plus the mast walk-in (H271)

Code: `godot/scripts/level/swing471/swing471.gd`, with 3 one-line hooks in `camera_rig.gd` and the cap factor in
`swing463.gd`. Flag `--no-swing471` turns off all of it, including the cap factor (back to 1.0).

## Cause (traced frame by frame)
On the first hook of the mast, docks and gardens chains, the arc dips Vesk 3-4 m below the edge of the deck he swung off.
- **Sideways pivot cut (the k~0.36 snaps).**
  - The pivot trails him by about 1.6 m (the follow lag plus the shoulder offset) and sits over the deck.
  - The frame his head goes under the deck edge, feel18's `_safe_pivot` casts from his head to that pivot and hits the
    lip, so the pivot is cut to his head's x/z in ONE frame: a 2 m sideways jump.
  - The boom cast from there meets the lip: boom 1.2 -> 0.05-0.11 m, a 1.5-2 m lens jump.
- **Lip "fills the view".**
  - The air follow is tuned for jumps: it holds the view until he is well below it, and rises at rate 3. Through the
    arc this left the pivot 2.5-3 m above him on the way down (him below the frame) and 3 m below him on the way up.
  - On the docks, `_safe_pivot` leaves the pivot pressed against the cargo lift's underside (y 5.4). The boom cast
    starts inside it (0.05 m). swing380's ease_boom then keeps the drawn pivot up over the lift, so the lens sits over
    the deck while he is under it.
  - Once past the lip/pier face, the boom came back out only after a 0.25 s clear beat and at no more than 4 m/s
    (cam110's rule for walking past walls). So the lens sat in his back for most of the rest of the arc (boom
    0.05-0.5 m until k~0.75).

## Fix (only while he swings, and for 0.3 s after)
1. **pivot():** the pivot's offset from him changes at most 12 m/s, so the cut becomes a ~0.15 s slide. If the eased
   spot is inside a solid, the old answer is used.
2. **_under():** a pivot with a ceiling within 0.6 m above it is put 0.6 m under that ceiling (never under his chest),
   so the boom runs under the lip. swing380's pivot hold may come down at 24 m/s there.
3. **follow():** the height follow tracks his body both ways at rate 12.
4. **boom_out():** a clear boom comes back out at 10 m/s, up to its pre-swing length and never past its own cast.

The level, its colliders, the cam187 hide units, yaw, pitch and aim are all untouched.

## Mast walk-in (owner's call)
- swing463's cap is now 1.05x the speed he brings (`--no-swing471`: 1.0).
- The rule stays: a swing with no landing arc inside the cap is left untouched.
- Mast "foot" now lands on the deck 3/3, at x 19.2-19.9 (deck 16-24), with a 55 deg arc.
- No other landing moved, except docks foot rep2: 0.5 m deeper, still well inside.

## Paired probe (2 batches; each 108 attempts per arm, on and off side by side; landings identical in both batches)
New probe field: `unseen` counts the swing frames where his chest is out of the picture or behind something.

| Chain | ok off -> on | snaps > 1.5 m at the low arc (k .30-.45) | all snaps | unseen swing frames |
|---|---|---|---|---|
| grove | 20 -> 20 | 0 -> 0 | 6 -> 6 | 37 -> 37 |
| mast | 19 -> **22** | 3, 4 -> **0, 0** | 10, 11 -> 7, 7 | 1324 -> 356 |
| gardens | 26 -> 26 | 2, 1 -> **0, 0** | 5, 4 -> 6, 6 | 645 -> 272 |
| docks | 26 -> 26 | 2, 2 -> **0, 0** | 10, 11 -> 7, 7 | 1410 -> 318 |
| **Total** | **91 -> 94 /108** | **7, 7 -> 0, 0** | **31, 32 -> 26, 26** | **3418 -> 983 (22% -> 6% of swing frames)** |

- Lens jumps > 0.45 m: 135, 140 -> 92, 98.
- Unchanged: flips 0, bad prompts 0, release speed change max 4.40, body-in-solid 640.
- Landing spread is unchanged per chain: grove 8.5, mast 5.2, gardens 6.8, docks 6.0 m. No overshoot.
- **The snaps that remain (26 per run)** are snaps neither the lip nor this fix causes:
  - 24 are a probe artifact. At the attach, the cam70 / camlag variants set the camera yaw 60-70 deg in ONE frame
    (`Game.cam.yaw = yaw`), which a player can't do. A boom that is now longer at that moment makes some of them read
    bigger (gardens 3 -> 6).
  - 2 are "other" (mast camlag k .52, docks camlag k .52), in both arms.

## Not fixed
- Docks k .31-.43: a few frames where the Pier C deck edge itself is between the lens and him. Behind him there is
  only the deck or the inside of the pier. Hiding the 16 x 16 m slab would drop the pier (swing380).
- The probe's one-frame yaw set on cam70 / camlag. If wanted, a probe fix is to turn the yaw over a few frames.

## Tests (final code)
- Traversal (`--traverse=all`): 122/122, 0 SCRIPT ERROR.
- Story-auto: reached the boss arena, 0 SCRIPT ERROR.
- react-test: ALL PASS.
