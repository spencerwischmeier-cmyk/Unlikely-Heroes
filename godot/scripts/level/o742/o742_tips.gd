## o742: the grateful citizen whose tip came to nothing is used again (systems/liberation.gd `_tips`; `--no-o742` = off).
## A citizen with a tip is made near Vesk and jogs over. When Vesk moves on he stays behind as one more passer-by, and the next
## try made a new one: 19 extra people (skeleton, animation, four pose layers each) in 50 minutes of free roam, without end.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o742") and Device.tier() == "pc"
const L1065 := preload("res://scripts/level/l1065/l1065.gd")
const MOST := 2                # at most this many of one species wait at once; when neither fits (in sight, but not near), the tip waits too
const NEAR := 26.0             # m: one this close, on Vesk's floor, simply comes over from where he is

## the one to send, taken off the list, or {} (none fits: a new one may be made)
static func again(crowd: Node, left: Array, species: String, layer: int, ring: Rect2, pp: Vector3) -> Dictionary:
	for i in range(left.size() - 1, -1, -1):
		if not is_instance_valid(left[i].node): left.remove_at(i)
	for i in left.size():
		var p: Dictionary = left[i]
		if p.species != species or p.state == "gone": continue
		var d := (p.pos as Vector3).distance_to(pp)
		if p.layer == layer and d < NEAR and d > 6.0: left.remove_at(i); return p
		if _seen(crowd, p.pos): continue
		for k in 4:            # out of sight: he turns up nearer, where a new one would have
			var c: Vector2i = crowd._random_cell(crowd.layers[layer], ring, 60)
			if c.x < 0: return {}
			var at: Vector3 = crowd._world(crowd.layers[layer], c)
			if at.distance_to(pp) <= 6.0: continue
			if L1065.ON and not L1065.L949.tip_ok(at): continue      # l1065: he stood there from one frame to the next, 7 m off in plain view
			p.layer = layer; p.pos = at; p.home = ring; p.flee_from = Vector3.ZERO; p.want_path = false
			p.path = PackedVector3Array(); p.pi = 0; p.skip = 0
			p.node.position = at; p.node.visible = true
			crowd._react(p, ["look", "idle", "wave"].pick_random(), randf_range(0.3, 2.5))
			left.remove_at(i)
			return p
	return {}

static func waiting(left: Array, species: String) -> int:
	return left.filter(func(p): return p.species == species).size()

static func _seen(crowd: Node, at: Vector3) -> bool:
	var cam := crowd.get_viewport().get_camera_3d()
	if cam == null: return false
	return cam.global_position.distance_to(at) < 60.0 and (cam.is_position_in_frustum(at + Vector3(0, 1.6, 0)) or cam.is_position_in_frustum(at))
