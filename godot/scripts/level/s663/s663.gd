extends RefCounted
## s663 (2026-12-22, `--no-s663` turns it off): a gap filler never carries Vesk off sideways in a jump.
## snag320's and stuck497's fillers close gaps he doesn't fit through; nobody can see them. Across two corners a filler stands
## at a slant, so a jump straight at the ledge beside it slid off the slant and left it with 3 to 4 m/s to the side: at the
## Signal Mast's first climbing block (32, 4.9, -46) he came up over the ledge and sailed off its far end.
## In the air, off a filler, he keeps the speed he has along his stick; the part across it that the filler gave him is dropped.
## Speed he brought himself stays, and nothing changes on the ground, off real walls, or with the stick at rest. Only where
## there is a ledge to climb the way he pushes.
const S := preload("res://scripts/level/snag320/snag320.gd")
const S722 := preload("res://scripts/level/s722/s722.gd")
const CLIMB := 3.3             # m
static var ON: bool = not OS.get_cmdline_user_args().has("--no-s663")
static var TAKEOFF: bool = not OS.get_cmdline_user_args().has("--no-s694")
const SLID := 0.1              # s after a slide along a filler on the floor
static var _slid := 0.0
static var _y0 := 0.0          # the height he last stood at

## a solid top he can get onto lies the way he pushes, at most CLIMB over the floor he jumped from, with room to stand on it.
## s694: held straight against a filler beside a market stall he got onto its 3 m roof 4-8 times in 20 instead of 0-2, so a
## thin roof, or a counter under one, doesn't count and he slides off there as before.
static func _climb_ahead(p: CharacterBody3D, w: Vector3) -> bool:
	var ss := p.get_world_3d().direct_space_state
	for d in [0.5, 0.8, 1.1]:
		var a: Vector3 = p.global_position + w * d
		var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(a.x, _y0 + CLIMB, a.z), Vector3(a.x, _y0 + 0.3, a.z), 1))
		if h.is_empty() or (h.normal as Vector3).y <= 0.7: continue
		var at: Vector3 = h.position
		var q := PhysicsPointQueryParameters3D.new(); q.position = at - Vector3(0, minf(0.4, (at.y - _y0) * 0.5), 0); q.collision_mask = 1
		if ss.intersect_point(q, 1).is_empty(): continue
		return ss.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.05, 0), at + Vector3(0, 1.9, 0), 1)).is_empty()
	return false

static func _filler(p: CharacterBody3D) -> bool:
	for i in p.get_slide_collision_count():
		var o := p.get_slide_collision(i).get_collider() as CollisionObject3D
		if o != null and o.collision_layer == S.SLOT_LAYER and (not S722.ON or o.has_meta(S722.M)): return true      # s722: snag320's own were there before
	return false

## player.gd, after the tick's move: hv_before = his level speed before it
static func after_slide(p: CharacterBody3D, hv_before: Vector3, wish: Vector3) -> void:
	if not ON: return
	_slid -= p.get_physics_process_delta_time()
	if p.grounded:
		_y0 = p.global_position.y
		if p.is_on_wall() and _filler(p): _slid = SLID
		return
	# s694: sliding along the filler on the floor just before the jump, he took that slide up with him past the ledge
	var off_floor := TAKEOFF and _slid > 0.0 and p.velocity.y > 2.0
	_slid = 0.0
	if not off_floor and not (p.is_on_wall() and _filler(p)): return
	var w := Vector3(wish.x, 0, wish.z)
	if w.length() < 2.0: return
	w = w.normalized()
	if not _climb_ahead(p, w): return
	var side := Vector3(-w.z, 0, w.x)
	var now := p.velocity.dot(side)
	var was := 0.0 if off_floor else hv_before.dot(side)
	if S722.ON and not off_floor:      # s722: what the real corner behind the filler would have thrown him aside stays
		var r := S722.real(p, hv_before, side)
		if absf(r) > absf(was) and r * now > 0.0: was = r
	# only what the filler added: no more across the stick than before the move
	if absf(now) > absf(was) or now * was < 0.0:
		var d := (was if now * was > 0.0 else 0.0) - now
		p.velocity.x += side.x * d; p.velocity.z += side.z * d
