extends RefCounted
## f1162 (`--no-f1162`, PC only): f1160's fault, for the swing itself. A wrench press turns Vesk to the best target within 3.4 m (4 m for the
## finisher) and lunges at it, and so did cranks, the side job's cameras, clamps and barricades too far off or too high for the swing to hit:
## he spun round, up to backwards, and hit nothing (manager/f1162). Such a still thing now draws him only when he points at it already (the lunge
## brings him closer for the next swing) and nothing better is there, or when he is in the middle of a combo on it. Bots and bosses as before.
const REACH := 3.0         # m: the farthest a swing hits after its lunge (2.8 m measured, the finisher too), plus the wrench's parts
const RANGE := 3.4         # m: how far player.gd looks, and
const RANGE_FIN := 4.0     # the finisher, both plus the wrench's parts
const HIGH := 1.8          # m over or under his middle, melee330's
const LATE := 0.22         # s until the wrench has gone round
const AHEAD := 0.7         # cosine of 45 degrees
const LAST := 4.0          # added to its score: after anything the swing can hit
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f1162") and preload("res://scripts/device.gd").tier() == "pc"

## combat24.gd melee_pick: how much later `t` comes in the choice; INF = not at all. `d` = the way to its middle, `dot` = 1 where he points
static func late(p: Node3D, t: Node3D, d: Vector3, range_: float, dot: float, last: Node3D) -> float:
	if not ON or t == last or t.is_in_group("bots") or t.is_in_group("boss") or t.is_in_group("boss_parts") or "kit" in t: return 0.0
	var v: Vector3 = Vector3.ZERO if p.grounded else p.velocity * LATE      # on the ground the lunge takes the place of his run
	var parts := range_ - (RANGE_FIN if p.combo == 3 else RANGE)
	var way := Vector2(v.x, v.z); var to := Vector2(d.x, d.z)
	var near := (to - way * clampf(to.dot(way) / maxf(way.length_squared(), 0.0001), 0.0, 1.0)).length()
	var up := minf(absf(d.y - 0.8), absf(d.y - maxf(v.y, 0.0) - 0.8))
	if near < REACH + parts and up < HIGH: return 0.0
	return LAST if dot > AHEAD else INF
