extends RefCounted
## f1160 (`--no-f1160`, PC only): high in the air a wrench press is a slam, unless there is something to swing at up there. That check
## counted anything within 3.4 m and 2 m of height, through walls too, while the swing itself reaches about 2.6 m and stops at a wall. So by the
## side job's cameras on the plaza's stall roofs a slam came out as a swing at nothing (422 of 730 presses around them, manager/f1160).
## A thing that stands still now counts only where the swing could hit it. Bots and bosses count as before: they move.
const M330 := preload("res://scripts/level/melee330/melee330.gd")
const WrenchKit := preload("res://scripts/player/wrench_kit.gd")
const REACH := 2.6         # m, the swing's own (melee330), and
const HIGH := 1.8          # m over or under his middle
const LATE := 0.22         # s until the wrench has gone round: he flies on that long
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f1160") and preload("res://scripts/device.gd").tier() == "pc"

## player.gd _air_target_near; `wide` = how far the old check looked
static func near(p: CharacterBody3D, wide: float) -> bool:
	var o := p.global_position
	var fly := Vector3(p.velocity.x, clampf(p.velocity.y, 0.0, 4.0), p.velocity.z) * LATE
	var reach: float = REACH + WrenchKit.stats().reach
	for t in p.get_tree().get_nodes_in_group("targets"):
		if t.dead or t.is_in_group("crate"): continue
		var d: Vector3 = t.center() - o
		if Vector2(d.x, d.z).length() >= wide or absf(d.y - 0.8) >= 2.0: continue
		if t.is_in_group("bots") or t.is_in_group("boss"): return true
		# nearest he comes to it before the swing is over
		var way := Vector2(fly.x, fly.z); var to := Vector2(d.x, d.z)
		var k := clampf(to.dot(way) / maxf(way.length_squared(), 0.0001), 0.0, 1.0)
		if (to - way * k).length() >= reach or minf(absf(d.y - 0.8), absf(d.y - fly.y - 0.8)) >= HIGH: continue
		if M330.clear(p, t, t.center()) or fly.length_squared() > 0.04 and _open(p, o + Vector3(way.x * k, fly.y, way.y * k), t.center()): return true
	return false

## melee330's check for a wall in between, from where he will be
static func _open(p: CharacterBody3D, from: Vector3, c: Vector3) -> bool:
	var sp := p.get_world_3d().direct_space_state
	for pair in [[Vector3(0, 1.3, 0), Vector3(0, 0.3, 0)], [Vector3(0, 0.6, 0), Vector3.ZERO]]:
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(from + pair[0], c + pair[1], 1, [p.get_rid()]))
		if h.is_empty() or (h.position as Vector3).distance_to(c) < 0.7: return true
	return false
