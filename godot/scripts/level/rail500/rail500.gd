extends RefCounted
## rail500 (2026-12-22, `--no-rail500` turns it off, `--rail500-log` prints every rescue): an edge guard never traps Vesk.
## A jump back off the junkyard line (rail 11) in a fight put him on the yard's south railing, where the guard stands 0.63 m
## in front of the shed: too narrow for him to stand in. He wedged in the slot, or rails31's hop off the guard's top
## threw him against the shed's roof and he fell back on the guard, over and over until the fight was over.
## Another such pocket is between the junkyard's west deck edge, a wall's end and the side platform's guard (-18.3, 125.6).
## When he has touched a guard or its railing, has not got away from the spot for STUCK s and there is no room to stand under
## him, he scrambles over to the nearest deck inside the guard that has room (player.gd's vault, so the camera and the
## clip are the usual ones). A guard stays up the whole time, and nobody is ever moved to its outside.
## Report: /mnt/project-files/manager/rail500/report.md.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-rail500")
static var _log: bool = OS.get_cmdline_user_args().has("--rail500-log")

const STUCK := 0.6         # s on the spot before he is helped
const SPOT := 0.6          # m: how far he may move and still be on the spot
const UPDOWN := 1.3        # m: the hop off a guard's top is 0.6 m, his own jump over 2 m
const REACH := 12.0        # m along the guard to look for room
const FAST := 12.0         # m/s of the scramble

static var _at := Vector3.INF
static var _t := 0.0
static var _guard_id := 0
static var saves := 0

## rails31.gd _physics_process: every tick; edges = its map of railing and guard ids -> inward (in the body's basis)
static func watch(p: CharacterBody3D, edges: Dictionary, dt: float) -> void:
	if not ON: return
	if p.riding or p.swing_hook != null or p.vault_dur > 0.0 or p.dash_t > 0.0: _at = Vector3.INF; return
	var on_deck := false
	for i in p.get_slide_collision_count():
		var c := p.get_slide_collision(i)
		var o := c.get_collider()
		if o == null: continue
		if edges.has(o.get_instance_id()):
			_guard_id = o.get_instance_id()
			if _at == Vector3.INF: _at = p.global_position; _t = 0.0
		elif c.get_normal().y > 0.7: on_deck = true
	if _at == Vector3.INF: return
	var d := p.global_position - _at
	if on_deck or Vector2(d.x, d.z).length() > SPOT or absf(d.y) > UPDOWN: _at = Vector3.INF; return
	_t += dt
	if _t < STUCK: return
	_t = 0.0
	var g := instance_from_id(_guard_id) as Node3D
	if g == null or not g.is_inside_tree(): _at = Vector3.INF; return
	var inward: Vector3 = g.global_basis * (edges.get(_guard_id, Vector3.ZERO) as Vector3); inward.y = 0.0
	if inward.length() < 0.1 or _room_below(p): return
	var to := _spot(p, g.global_position, inward.normalized())
	if _log: print("[rail500] stuck at %s: %s" % [p.global_position.snapped(Vector3.ONE * 0.1), "over to %s" % to.snapped(Vector3.ONE * 0.1) if to != Vector3.INF else "no room found"])
	if to == Vector3.INF: _t = STUCK - 2.0; return      # (look again in 2 s, not every tick)
	saves += 1; _at = Vector3.INF
	p.vault_from = p.global_position; p.vault_to = to
	p.vault_top = maxf(p.global_position.y, to.y) + 0.3
	p.vault_speed = 5.0
	p.vault_dur = clampf(Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length() / FAST, 0.3, 1.0)
	p.vault_t = 0.0

## he could simply drop and stand here (a jump or a hover beside a guard is no trap)
static func _room_below(p: CharacterBody3D) -> bool:
	var f := _floor(p, p.global_position + Vector3(0, 0.3, 0), 5.0)
	return f != Vector3.INF and _fits(p, f)

static func _floor(p: CharacterBody3D, from: Vector3, down: float) -> Vector3:
	var h := _ray(p, from, from + Vector3(0, -down, 0), 1)      # (world only: a guard's top is no floor)
	return h.position if not h.is_empty() and (h.normal as Vector3).y > 0.7 else Vector3.INF

static func _ray(p: CharacterBody3D, a: Vector3, b: Vector3, mask := 0) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = mask if mask else p.collision_mask; q.exclude = [p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_ray(q)

static func _fits(p: CharacterBody3D, foot: Vector3) -> bool:
	var cap := CapsuleShape3D.new(); cap.radius = 0.39; cap.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = cap; q.collision_mask = p.collision_mask; q.exclude = [p.get_rid()]
	q.transform = Transform3D(Basis(), foot + Vector3(0, 0.92, 0))
	return p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## the nearest place to stand inside the guard, reached along the guard and then straight in: never through a wall
static func _spot(p: CharacterBody3D, guard: Vector3, inward: Vector3) -> Vector3:
	var along := Vector3.UP.cross(inward)
	# just inside the guard, at his knees (wedged beside a deck his feet can be a little under it)
	var base := p.global_position + Vector3(0, 0.6, 0) + inward * (0.3 - (p.global_position - guard).dot(inward))
	var best := Vector3.INF; var near := INF
	var open := [true, true]      # which ways along the guard are still clear
	var u := 0.0
	while u <= REACH:
		for s in ([0] if u == 0.0 else [0, 1]):
			if not open[s]: continue
			var dir: Vector3 = along * (1.0 if s == 0 else -1.0)
			var line := base + dir * u
			if u > 0.0 and not _ray(p, line - dir * 0.1, line).is_empty(): open[s] = false; continue
			var w := 0.2
			while w <= 2.2:
				var at := line + inward * w
				if not _ray(p, line, at).is_empty(): break
				var f := _floor(p, at, 5.1)
				var far := u + w
				if f != Vector3.INF and far < near and _fits(p, f): near = far; best = f + Vector3(0, 0.03, 0)
				w += 0.25
		if best != Vector3.INF and u > near: break
		u += 0.1      # (the gaps beside a wall can be only a hand wider than he is)
	return best
