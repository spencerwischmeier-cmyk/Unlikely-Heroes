extends RefCounted
## g995 (2026-12-23, `--no-g995` = off, PC only): every small prop keeps its own dice.
## React44, React71 and React73 (tufts, shrubs, posts, pots, awnings, bells) drew all their places from one run of random numbers. One
## crate more or less on one lawn used up another number, and every prop dealt after it landed somewhere else, areas away: of
## tonight's 550 places some 80 had moved. Now each prop starts from the number it had on main 419a98f8 (dice.gd), so a change
## in the level moves only the props that it touches. A prop the list doesn't know (new, or moved to another cluster) deals from its own name.
## New list, only when the present places are the ones to keep: run with `--g995-bake` and feed the log to bake.py.
const Dice := preload("res://scripts/level/g995/dice.gd")
static var BAKE := OS.get_cmdline_user_args().has("--g995-bake")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g995") and preload("res://scripts/device.gd").tier() == "pc"
var _seen := {}      # the same prop asked for twice in one place: first, second..

## before the i-th prop of a kind is dealt round c
func deal(who: String, rng: RandomNumberGenerator, c: Vector3, kind: String, sub: String, i: int) -> void:
	if not ON: return
	var k := "%s %s %s %d %.0f %.0f %.0f" % [who, kind, sub, i, c.x, c.y, c.z]
	var n: int = _seen.get(k, 0); _seen[k] = n + 1
	var h := (k + " %d" % n).hash()
	if BAKE: print("[g995] ", h, " ", rng.state); return
	if Dice.AT.has(h): rng.state = Dice.AT[h]
	else: rng.seed = h
