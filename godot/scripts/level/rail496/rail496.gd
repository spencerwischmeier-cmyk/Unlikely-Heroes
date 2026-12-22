extends RefCounted
## rail496 (2026-12-21): how the 14 rails connect (`--no-rail496` turns it off). rail496_probe.gd got on every rail from the
## floor round it, left every rail at both ends and at every fifth of the way, and hopped between all lines that run side by side.
##   - Ride ends: the yard descent (24 m/s) and the cableway put him down half a metre short of a pallet pile and a wall, so
##     with the stick at rest he ran into them and stopped dead. When a rail runs out and the flight, or the few steps after
##     it, would end against a wall, he now leaves the rail only as fast as lets him land and stop clear of it.
##     Only with the stick at rest: while the player steers, nothing is changed. A flight that has no floor under it (the Pop
##     Line needs its pop) or that already ends clear is never touched, and neither are jumps, pops and hops.
## Report: /mnt/project-files/manager/rail496/report.md.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-rail496")

const GRAV := 28.0
const DT := 0.025
const CLEAR := 1.0             # m from his middle to the wall once he stands
const MIN_SHARE := 0.4         # never slower than this share of the speed he came with
const STOP := 1.0 / 16.0       # s: how far he runs on after touchdown with the stick at rest, per m/s (player.gd: exp(-16 t))

## player.gd _step_rail, as a rail runs out (velocity already set)
static func ends(p: CharacterBody3D) -> void:
	if not ON or p.wish_dir().length() > 2.0: return
	if _flight(p, 1.0) != BUMP: return
	var k := 0.95
	while k > MIN_SHARE - 0.001:
		if _flight(p, k) == LANDS:
			p.velocity.x *= k; p.velocity.z *= k
			return
		k -= 0.05

enum { LANDS, BUMP, NOTHING }

## where the flight off the end finishes at `k` of his sideways speed: clear on a floor, against a wall, or nowhere
static func _flight(p: CharacterBody3D, k: float) -> int:
	var pos := p.global_position
	var y0 := pos.y
	var v := Vector3(p.velocity.x * k, p.velocity.y, p.velocity.z * k)
	var t := 0.0
	while t < 1.5:
		v.y -= GRAV * (0.7 if absf(v.y) < 2.5 else (1.25 if v.y < 0.0 else 1.0)) * DT
		var drag := exp(-(0.35 if t < 0.7 else 2.5) * DT)
		v.x *= drag; v.z *= drag
		var to := pos + v * DT
		if _wall(p, pos, to): return BUMP
		var h := _ray(p, pos + Vector3(0, 0.3, 0), to)
		if not h.is_empty() and (h.normal as Vector3).y > 0.7:
			var hv := Vector3(v.x, 0, v.z)
			var stand: Vector3 = h.position
			return BUMP if _wall(p, stand, stand + hv * STOP + hv.normalized() * CLEAR) else LANDS
		pos = to; t += DT
		if pos.y < y0 - 8.0: break
	return NOTHING

static func _wall(p: CharacterBody3D, a: Vector3, b: Vector3) -> bool:
	for y in [0.6, 1.2]:
		var h := _ray(p, a + Vector3(0, y, 0), b + Vector3(0, y, 0))
		if not h.is_empty() and absf((h.normal as Vector3).y) < 0.5: return true
	return false

static func _ray(p: CharacterBody3D, a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = p.collision_mask; q.exclude = [p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_ray(q)
