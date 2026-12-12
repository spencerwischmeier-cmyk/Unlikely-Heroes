extends RefCounted
## nodes296: node count in a long session + the 2-frame Dodger rating overlap. `--no-nodes296` turns every fix off.
##   rating pop: Dodger's "7/10" pops in at 1.6x around its centre, so for its first few frames its box hangs over the tag
##   line under it ("AIR SHOT · LONG SHOT"); the tag line now fades in as the number settles, so the two never cross.
static var ON := not OS.get_cmdline_user_args().has("--no-nodes296")

## Alpha for Dodger's tag line under the rating number: 0 while the number is still popped past ~1.1x.
static func sub_alpha(pa: float, s: float) -> float:
	if not ON: return pa
	return pa * clampf((1.1 - s) / 0.1, 0.0, 1.0)

## True once the level's one-off build is over: the static batcher is done (it waits for cam254's sliced pass) and
## pop222 has finished its sweep (it starts 5 s in and adds ~3,200 shadow-only copies). The beta monkey took its
## "nodes at start" 5 s in, mid-build, so a long session looked like it grew by ~3,500 nodes. Off: the old 5 s rule.
static func built(t: float) -> bool:
	if not ON: return t > 5.0
	if t > 60.0: return true
	if t < 5.0 or not is_instance_valid(Game.level) or not is_instance_valid(Game.main): return false
	var bt: Node = Game.main.get_node_or_null("ZzzBatcher")
	if bt and not bool(bt.get("done")): return false
	var pp: Node = Game.level.get_node_or_null("Pop222")
	if pp and pp.is_processing(): return false
	return true
