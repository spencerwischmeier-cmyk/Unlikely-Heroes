extends Node
## life495 dev (`--life495-cell=x,z`): what is at one spot of the walk grid. Once the crowd is ready it prints the
## level colliders around the point (layer, shape, size) and the walk cells near it; then, every 0.5 s, the crowd people
## standing within 1.2 m of it (state, anim, how they got there).

const U371 := preload("res://scripts/level/use371/use371.gd")
var at := Vector3.ZERO
var acc := 0.0
var told := false
var seen := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life495-cell="):
			var s := a.substr(15).split(",")
			at = Vector3(float(s[0]), 0, float(s[1]))

func _process(dt: float) -> void:
	var crowd: Node = U371.find_crowd(get_tree())
	if crowd == null or not crowd.ready_: return
	if not told:
		var wl: Node = Game.level.get_node_or_null("Life495/Walls")
		if wl != null and not wl.done: return
		told = true
		_tell(crowd)
	acc += dt
	if acc < 0.5: return
	acc = 0.0
	for p in crowd.people:
		var d := Vector2(p.pos.x - at.x, p.pos.z - at.z).length()
		if d > 1.2: continue
		var keys := []
		for k in p.keys():
			if String(k).begins_with("l495") or String(k).begins_with("u371") or k == "sl": keys.append(k)
		var k2 := "%d|%s|%s|%s" % [p.node.get_instance_id(), p.state, p.anim, (p.pos as Vector3).snapped(Vector3.ONE * 0.1)]
		if seen.has(k2): continue
		seen[k2] = true
		var spot := ""
		if p.has("u371") and U371.inst != null:
			var sp: Dictionary = U371.inst.spots[int(p.u371)]
			spot = "spot %s %s at %s face %s" % [sp.kind, sp.prop.get("name", "?"), (sp.pos as Vector3).snapped(Vector3.ONE * 0.01), (sp.face as Vector3).snapped(Vector3.ONE * 0.01)]
		print("[life495-cell] t=%.1f d=%.2f at %s state %s anim %s role %s t=%.1f keys %s dest %s path %d %s" % [crowd.t, d, (p.pos as Vector3).snapped(Vector3.ONE * 0.01), p.state, p.anim, p.role, float(p.t), keys, p.get("dest"), (p.get("path", PackedVector3Array()) as PackedVector3Array).size(), spot])

func _tell(crowd: Node) -> void:
	var space := (Game.level as Node3D).get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new(); b.size = Vector3(3, 1.4, 3); q.shape = b
	q.collision_mask = 0xFFFFFFFF
	for ly_i in crowd.layers.size():
		var ly: Dictionary = crowd.layers[ly_i]
		if not (ly.rect as Rect2).has_point(Vector2(at.x, at.z)): continue
		q.transform = Transform3D(Basis(), Vector3(at.x, ly.y + 0.8, at.z))
		for r in space.intersect_shape(q, 16):
			var co := r.collider as CollisionObject3D
			if co == null or co is Area3D or co is CharacterBody3D: continue
			var ow := co.shape_find_owner(int(r.shape))
			var sh: Shape3D = co.shape_owner_get_shape(ow, 0) if ow >= 0 else null
			var on := co.shape_owner_get_owner(ow) as Node3D if ow >= 0 else null
			print("[life495-cell] collider %s layer %d shape %s owner %s at %s size %s" % [co.get_path(), co.collision_layer, sh.get_class() if sh else "?", on.name if on else "?", (on.global_position if on else Vector3.ZERO).snapped(Vector3.ONE * 0.01), (sh as BoxShape3D).size if sh is BoxShape3D else ""])
		var c: Vector2i = crowd._cell(ly, at)
		for dz in range(-3, 4):
			var row := ""
			for dx in range(-3, 4):
				row += str(crowd._walk_at(ly, c + Vector2i(dx, dz)))
			print("[life495-cell] layer %s cell %s row %+d: %s" % [ly.name, c, dz, row])
		print("[life495-cell] cell size %s" % crowd.CELL)
