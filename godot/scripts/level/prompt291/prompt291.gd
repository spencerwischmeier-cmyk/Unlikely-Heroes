extends RefCounted
## prompt291 (2026-12-11): the press-to-use prompts level 1 has (SHOP at the two Gizmart kiosks, SWING at the hook
## rings) checked with prompt291_probe.gd and fixed in their own code. `--no-prompt291` puts the old rules back.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-prompt291")

## the key / button word gizmart puts in front of SHOP AT GIZMART
static func shop_key(pad: bool) -> String:
	if not ON: return preload("res://scripts/pad.gd").text("interact") if pad else "E"
	return preload("res://scripts/pad.gd").btn("interact") if pad else "E"

## the key the NO HOOK IN REACH card names
static func miss_key(pad: bool) -> String:
	if not ON: return preload("res://scripts/pad.gd").btn("hook") if pad else "E"
	return preload("res://scripts/level/i676/i676.gd").hook_word() if pad else preload("res://scripts/pc_settings.gd").label("hook", "E")   # i676: its name, not the keycap's letter

# ---------------------------------------------------------------- SHOP: which kiosk Vesk is at
## gizmart's pick, the old one with three rules added: Vesk on the counter's side (not behind or beside the kiosk),
## on its floor (within 1 m, was 2 m: the balcony over kiosk 0 showed it), and the counter in sight; once shown it
## holds until 0.4 m past the reach (no blink on the edge)
const BACK := 0.0
const DY := 1.0
const HOLD := 0.4

static func kiosk_near(g: Node, p: Vector3) -> int:
	var best := -1
	var bd := INF
	for i in g.kiosks.size():
		var k: Dictionary = g.kiosks[i]
		var f: Vector3 = k.front
		var reach: float = g.RANGE + (HOLD if i == g.get_meta("p291_near", -1) else 0.0)
		var d := Vector2(p.x - f.x, p.z - f.z).length()
		if d >= reach or absf(p.y - f.y) >= DY: continue
		var kp: Vector3 = (k.node as Node3D).global_position
		var yaw: float = float(k.spot.get("yaw", 0.0))
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		if (p - kp).dot(fwd) < BACK: continue
		if not seen(p, kp + Vector3(0, 1.0, 0) + fwd * 0.6, 0.9): continue
		if d < bd: bd = d; best = i
	g.set_meta("p291_near", best)
	return best

# ---------------------------------------------------------------- SWING: no ring through a wall or a floor
const ZONE := 1 << 10     # rails31's ZONE_LAYER: invisible edge guards (late197, edge97) that only Vesk collides with
const GUARD := 1 << 9     # rails31's GUARD_LAYER: the invisible guard over a railing (3 m up; it hid the dish deck's hook 3 from its ledge)
## line of sight from Vesk (chest or head) to `t`: a ray that gets within `slack` m of it counts
## (hooks also from 2.6 m: a waist-to-head-high railing or parapet is jumped over on the way into a swing)
static func seen(p: Vector3, t: Vector3, slack := 0.8, heights: Array = [1.0, 1.6]) -> bool:
	var pl: Node = Game.player
	if pl == null: return true
	var space: PhysicsDirectSpaceState3D = (pl as Node3D).get_world_3d().direct_space_state
	for hgt in heights:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, hgt, 0), t)
		q.exclude = [(pl as CollisionObject3D).get_rid()]
		q.collision_mask = 0xFFFFFFFF & ~ZONE & ~GUARD & ~(1 << 23)     # (and snag320 slot fillers) (not the invisible edge / railing guards only Vesk bumps into: a swing goes over them)
		var h := space.intersect_ray(q)
		if h.is_empty() or (h.position as Vector3).distance_to(t) < slack: return true
	return false

static func hook_ok(p: Node3D, h: Node3D) -> bool:
	return not ON or seen(p.global_position, h.global_position, 0.8, [1.0, 1.6, 2.6])
