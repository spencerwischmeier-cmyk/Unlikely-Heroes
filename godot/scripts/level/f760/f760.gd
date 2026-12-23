extends RefCounted
## f760 (`--no-f760`; PC only): no unfair hits in the Crew Chief's fight. His damage, speed, health, wind-ups and attack
## choice are unchanged. Measured with f760_log.gd, f760_census.gd and f760_cases.gd (manager/f760/report.md):
##   LANE     running into the Chief while he revved shoved him along at Vesk's own speed, up to 3.6 m, while his red lane
##            stayed where it had been drawn: he then charged beside it (about 1 forced charge in 11). The lane now goes with
##            him (chief495.lane_follow), so what is painted is where he'll run.
##   BLAST    a Roller's blast only asked how near Vesk was, so it hurt him through a crate or the generator. On the Chief's
##            deck it is stopped when something solid covers all of him: chest, head, feet and both shoulders.
##   VIEW     with the lens out past the edge fence, chief423 stopped at the fence and didn't clear the crate behind it, so the
##            crate hid Vesk or the Chief for up to 0.9 s. It now looks through the fence.
##   RIVETS   with cover right in front of the Chief his riveter stuck out through it and the rivets left from the far side.
##            They now leave from his side of it, and the cover takes them if it is in the way.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f760") and preload("res://scripts/device.gd").tier() == "pc"

## a railing round the deck, the open fence above it or the lift's gate: posts and bars, the eye goes through
static func open_fence(o: Object) -> bool:
	var pn := String((o as Node).get_parent().name)
	return pn.contains("Guards") or pn.contains("LiftGate") or pn.begins_with("Spread_")

static func mid(b: Node3D) -> Vector3:
	return b.call("center") if b.has_method("center") else b.global_position + Vector3(0, 0.8, 0)

## the first solid thing between two points (Vesk himself doesn't count), or {}
static func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1, [Game.player.get_rid()])
	return Game.player.get_world_3d().direct_space_state.intersect_ray(q)

## is Vesk wholly behind something solid as seen from `a`: his chest, head, feet and both shoulders?
static func walled(a: Vector3) -> bool:
	var p: Vector3 = Game.player.global_position
	var side := Vector3(-(p.z - a.z), 0, p.x - a.x).normalized() * 0.3
	for o in [Vector3(0, 0.9, 0), Vector3(0, 1.55, 0), Vector3(0, 0.25, 0), Vector3(0, 0.9, 0) + side, Vector3(0, 0.9, 0) - side]:
		if _ray(a, p + o).is_empty(): return false
	return true

## does a muzzle at `m` poke out through something solid from the body of the bot that holds it?
static func behind(b: Node3D, m: Vector3) -> bool:
	var g := b.global_position
	return not _ray(Vector3(g.x, m.y, g.z), m).is_empty()

## is this on the Chief's deck?
static func on_deck(p: Vector3) -> bool:
	var C423 := load("res://scripts/level/chief423/chief423.gd")     # (load: it preloads this one)
	return is_instance_valid(C423.inst) and (C423.inst.deck as AABB).has_point(p)

## enemy_roller.gd: is Vesk covered from this Roller's blast?
static func covered(b: Node3D) -> bool:
	return ON and (on_deck(b.global_position) or load("res://scripts/level/f1043/f1043.gd").arena(b)) and walled(mid(b))

## enemy_chief.gd: where a rivet leaves from
static func muzzle(b: Node3D, m: Vector3) -> Vector3:
	if not ON: return m
	var a := Vector3(b.global_position.x, m.y, b.global_position.z)
	var h := _ray(a, m)
	return m if h.is_empty() else (h.position as Vector3) + (a - m).normalized() * 0.12
