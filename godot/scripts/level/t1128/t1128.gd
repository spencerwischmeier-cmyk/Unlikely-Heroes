extends RefCounted
## t1128 (2026-12-25, `--no-t1128` = off, PC only): faults of townsfolk in the plaza's fight, same people, places and clips.
##   MABBET  at her stall (systems/side_jobs.gd) knew nothing of a fight. While everybody else ran or ducked she stood there
##           calmly, bots 4 m away, and waved whenever Vesk came by. She ducks with a bot within 14 m of her now and watches one
##           within 28 m. Four looks a second.
##   STEP    l1127 lets who stops on a step at the end of a walk finish it, but forgot them after a nudge, and never knew those
##           who stopped for another reason or were pushed over one. Everybody who stands now eases to the floor under them
##   GRID    the crowd's floor map is made in the first 30 s of a level, from what stands about just then. Continue a save at
##           the plaza's fight and the Work Crew's barricades and thrown scrap went into it for good: with three across the way
##           out nobody ever reached the shuttle, long after they were gone. `passing` keeps them out (clip231, life496,
##           crowd488). And the map is made again slice by slice from a copy (spike447.gd): a cell somebody else closed in the
##           meantime (use371: the drinks machines) stayed open in the new path map. `closed_since` closes it again
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-t1128") and Device.tier() == "pc"
const DUCK := 14.0
const WATCH := 28.0
const MORE := 4.0      # m further before she stops again
const HIGH := 8.0      # m up or down: another floor

## what she does about the nearest bot (`now` = the clip she plays), "" = nothing. She turns to one she watches
static func mabbet(npc: Node3D, now: String) -> String:
	if not ON: return ""
	var at := npc.global_position
	var best := INF; var to := Vector3.ZERO
	for g in [&"bots", &"boss"]:
		for b in npc.get_tree().get_nodes_in_group(g):
			if not b is Node3D or not b.is_inside_tree() or b.get("dead") == true or b.is_in_group("dead"): continue
			var v: Vector3 = (b as Node3D).global_position - at
			var d := Vector2(v.x, v.z).length()
			if absf(v.y) < HIGH and d < best: best = d; to = v
	if best < DUCK + (MORE if now == "cower" else 0.0): return "cower"
	if best < WATCH + (MORE if now == "look" else 0.0):
		npc.rotation.y = lerp_angle(npc.rotation.y, atan2(to.x, to.z), 0.3)
		return "look"
	return ""

## crowd._step, standing: to the floor of their cell, like a walker (panic/crowd.gd _follow). Not who sits, leans or uses a prop
static func settle(c, p: Dictionary, dt: float) -> void:
	var off: float = c._floor_y(c.layers[p.layer], p.pos) - p.pos.y
	if absf(off) < 0.005 or absf(off) > 0.5 or p.has("sl") or p.get("u371_on", false): return
	p.pos.y += off * (1.0 - exp(-12.0 * dt)) if absf(off) > 0.01 else off

## spike447.gd, a layer's new grid goes in: the cells closed since it was begun (`was` = its walk grid then)
static func closed_since(ly: Dictionary, was: PackedByteArray) -> PackedInt32Array:
	var out := PackedInt32Array(); var walk: PackedByteArray = ly.walk
	if walk == was: return out
	var w: int = ly.w
	for r in range(0, walk.size(), w):      # row by row: most are the same
		if walk.slice(r, r + w) == was.slice(r, r + w): continue
		for i in range(r, mini(r + w, walk.size())):
			if walk[i] == 0 and was[i] != 0: out.append(i)
	return out

## clip231, life496 and crowd488, what stands in people's way for good: not this, it is gone after the fight
static func passing(n: Object) -> bool:
	return n is Node and ((n as Node).is_in_group("barricade") or String((n as Node).name).begins_with("ScrapBurst"))
