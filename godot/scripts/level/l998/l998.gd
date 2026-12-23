extends RefCounted
## l998: when the crowd's walk grid is finished after a load (clip231's cells, then crowd488's), people standing in a cell
##       that had just closed were put in the middle of the nearest open one in that same frame: up to 1.9 m, in view.
##       Somebody near Vesk keeps their place now and walks out: a walker's new path starts at the nearest open cell
##       (panic209 lets a step off a closed cell through), and somebody standing cuts the pause short and then sets off
##       as they always do. Far off, where people stand still until Vesk comes nearer, they are still put there.
## Off: --no-l998.

static var ON := not ("--no-l998" in OS.get_cmdline_user_args())
const SOON := Vector2(0.2, 1.6)      # s until somebody standing in a closed cell sets off: not all at once

## true: leave this person of crowd.people where they are, they walk out by themselves
static func walks_out(crowd: Node, p: Dictionary) -> bool:
	if not ON or not p.active: return false
	if p.state == "walk": return true
	if p.state != "react" and p.state != "cower": return false
	p.t = minf(p.t, crowd.rng.randf_range(SOON.x, SOON.y))
	return true
