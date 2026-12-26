extends Node
const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
## snag320 runtime (added by the late file unless --no-snag320): once the fight hazards are placed (their 4th physics
## frame), fills the narrow slots between small boxes (snag320.gd fill) in one pass and adds the filler layer to Vesk's
## mask. A filler beside a fight cover then follows the cover: up while the cover is solid, gone when it is down or
## freed. It stays up to keep the layer in his mask (a respawn may rebuild him). The wall glide runs from player.gd (snag320.gd after_slide).
const O610 := preload("res://scripts/level/o610/o610.gd")
const S := preload("res://scripts/level/snag320/snag320.gd")
const S497 := preload("res://scripts/level/stuck497/stuck497.gd")   # stuck497: corner gaps, long walls, round props
var _f := 0
var _follow: Array = []   # [filler body, cover body]

func _physics_process(_dt: float) -> void:
	_f += 1
	if O610.AB: O610.ab()
	if _f < 8 or Game.main == null: return
	if _f == 8: _fill()
	var here: bool = Game.player != null and is_instance_valid(Game.player)
	if here and (Game.player.collision_mask & S.SLOT_LAYER) == 0: Game.player.collision_mask |= S.SLOT_LAYER
	if O610.ON and here and _f % 12 != 0:
		_near_look()
		if _f == 40 and OS.get_cmdline_user_args().has("--snag320-who"): _who()
		return
	var i := _follow.size() - 1
	while i >= 0:
		var fb: StaticBody3D = F1167.here(_follow[i][0]); var cv = _follow[i][1]
		if not is_instance_valid(cv) or not cv.is_inside_tree():
			if is_instance_valid(fb): fb.queue_free()
			_follow.remove_at(i)
		elif fb != null:
			fb.collision_layer = S.SLOT_LAYER if ((cv as CollisionObject3D).collision_layer & 1) != 0 else 0
		i -= 1

	if _f == 40 and OS.get_cmdline_user_args().has("--snag320-who"): _who()

func _fill() -> void:
	var found: Variant = null
	if S.O1051.ON:      # o1051: the search in shares; the fillers then go in together, as before
		found = await S.slots_shared(Game.main, self)
		if found == null: return
	var t0 := Time.get_ticks_usec()
	var n := S.fill(get_parent(), Game.main, _follow, found)
	var more := S497.new(); more.name = "Stuck497"; more.follow = _follow; get_parent().add_child(more)
	if " --snag320-" in " " + " ".join(OS.get_cmdline_user_args()):
		print("[snag320] filled %d narrow slots (%d beside covers) in %.1f ms" % [n, _follow.size(), (Time.get_ticks_usec() - t0) / 1000.0])

## o610: between the full rounds (every 12th tick) only the ones near him
var _nears := O610.Near.new()
func _near_look() -> void:
	if _nears.stale(Game.player.global_position, _follow.size()):
		for i in _follow.size():
			var cv = _follow[i][1]
			if is_instance_valid(cv) and cv.is_inside_tree(): _nears.add(i, (cv as Node3D).global_position)
	for i in _nears.ids:
		var fb: StaticBody3D = F1167.here(_follow[i][0]); var cv = _follow[i][1]
		var up: bool = is_instance_valid(cv) and cv.is_inside_tree() and ((cv as CollisionObject3D).collision_layer & 1) != 0
		var want: int = S.SLOT_LAYER if up else 0
		if fb != null and fb.collision_layer != want: fb.collision_layer = want
	if not O610.CHECK: return
	for e in _follow:
		if not is_instance_valid(e[1]) or not e[1].is_inside_tree() or e[1].global_position.distance_to(Game.player.global_position) > O610.NEAR: continue
		O610.count("snag", e[0].collision_layer == (S.SLOT_LAYER if (e[1].collision_layer & 1) != 0 else 0))

## `--snag320-who`: proof the fillers touch nothing but Vesk. Lists every body or area whose mask holds the filler layer,
## every body sharing that layer, and casts a mask-1 ray (cameras, crowd, bots, pickups, ledges) and an all-but-filler
## ray down through each filler: neither may hit a filler; a ray with the filler layer must.
func _who() -> void:
	var seen_mask: Array = []; var on_layer := 0; var fills: Array = []
	var st: Array = [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		if n is CollisionObject3D:
			var co := n as CollisionObject3D
			if (co.collision_mask & S.SLOT_LAYER) != 0: seen_mask.append(str(co.get_path()))
			if n.has_meta("snag320"): fills.append(co)
			elif (co.collision_layer & S.SLOT_LAYER) != 0: on_layer += 1
	var space := Game.player.get_world_3d().direct_space_state
	var hit1 := 0; var hit_all := 0; var hit_slot := 0; var shapes := 0
	for fb in fills:
		for cs in (fb as Node).get_children():
			if not (cs is CollisionShape3D): continue
			shapes += 1
			var pts: PackedVector3Array = ((cs as CollisionShape3D).shape as ConvexPolygonShape3D).points
			var c := Vector3.ZERO
			for p in pts: c += p
			c = (cs as CollisionShape3D).global_transform * (c / pts.size())
			for m in [1, 0xFFFFFFFF & ~S.SLOT_LAYER, S.SLOT_LAYER]:
				var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 3, 0), c); q.collision_mask = m
				var h := space.intersect_ray(q)
				if not h.is_empty() and (h.collider as Node).has_meta("snag320"):
					if m == 1: hit1 += 1
					elif m == S.SLOT_LAYER: hit_slot += 1
					else: hit_all += 1
	print("[snag320-who] masks with the filler layer: %s" % [seen_mask])
	print("[snag320-who] other bodies on the filler layer: %d; filler bodies %d, shapes %d" % [on_layer, fills.size(), shapes])
	print("[snag320-who] rays down through fillers hit a filler: mask 1 %d, all-but-filler %d, filler layer %d of %d" % [hit1, hit_all, hit_slot, shapes])
