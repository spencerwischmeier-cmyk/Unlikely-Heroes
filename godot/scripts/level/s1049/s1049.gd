extends RefCounted
## s1049 (2026-12-23, `--no-s1049` turns it off): stuck497's gap fillers are solid for Vesk only while he stands on something.
## They are there so that he doesn't run into a gap he can't fit through and stand pinned. In a jump nobody needs them, and there
## they changed the climbs beside them: of 739 ledges tried, four were easier than on 12-21 (by the junkyard at
## (-22.8, 1.8, 88.4) 7 of 20 instead of 2) and about ten harder (the block at (18, 2.5, 120.5) 1 instead of 9).
## Now a jump meets only what is really there, as before the fillers. If he comes down where one stands, it stays open until he
## has stepped clear of it, so it never shoves him. snag320's own fillers, there long before, are not touched.
const S := preload("res://scripts/level/snag320/snag320.gd")
const S497 := preload("res://scripts/level/stuck497/stuck497.gd")
const M := "stuck497"          # meta on stuck497's bodies
static var ON: bool = not OS.get_cmdline_user_args().has("--no-s1049") and not S497.off
static var _who := 0           # whose state this is (instance id)
static var _open := false      # he passes through them now
static var _cap: CapsuleShape3D

## player.gd, right before the tick's move
static func before_move(p: CharacterBody3D) -> void:
	if not ON: return
	if p.get_instance_id() != _who: _who = p.get_instance_id(); _open = false
	var air: bool = not p.grounded or p.velocity.y > 0.1
	if air == _open: return
	if not air and _inside(p): return
	_open = air
	for b in S.bodies:
		if not is_instance_valid(b) or not b.has_meta(M): continue
		if air: p.add_collision_exception_with(b)
		else: p.remove_collision_exception_with(b)

## he stands where a filler is (touching one doesn't count)
static func _inside(p: CharacterBody3D) -> bool:
	var cs: CollisionShape3D = null
	for c in p.get_children():
		if c is CollisionShape3D and not c.disabled and c.shape is CapsuleShape3D: cs = c; break
	if cs == null: return false
	if _cap == null: _cap = CapsuleShape3D.new()
	_cap.height = cs.shape.height - 0.06; _cap.radius = cs.shape.radius - 0.03
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _cap; q.transform = cs.global_transform; q.collision_mask = S.SLOT_LAYER
	for h in p.get_world_3d().direct_space_state.intersect_shape(q, 8):
		if h.collider.has_meta(M): return true
	return false
