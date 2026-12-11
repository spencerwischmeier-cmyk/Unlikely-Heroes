extends Node
## cam149 dev diag (--cam149-diag): prints every mesh (with or without a collider) the lens sits inside / within 0.4 m of, big ones only.
var _list: Array = []
var _seen := {}
func _ready() -> void:
	_go.call_deferred()
func _go() -> void:
	while Game.level == null or Game.player == null or Game.cam == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 600:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for m in Game.level.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null: continue
		_list.append(mi)
	print("[cam149-diag] ", _list.size(), " meshes")
	var f := 0
	while true:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		f += 1
		var cam = Game.cam
		var lens: Vector3 = cam.camera.global_position
		for mi in _list:
			if not is_instance_valid(mi) or mi.layers == 0 or not mi.is_visible_in_tree(): continue
			var bx: AABB = mi.global_transform * mi.get_aabb()
			if bx.grow(0.4).has_point(lens) and bx.size.length() > 3.0 and not (str(mi.get_path().get_name(3)) in ["WorldBeyond", "SkyWorld", "StaticBatches"]):
				var k := str(mi.get_path())
				if _seen.get(k, -99) < f - 60:
					print("[cam149-diag] f%d lens %s in %s aabb %s size %s vesk %s coll %d" % [f, lens.snapped(Vector3(.1,.1,.1)), k, bx.position.snapped(Vector3(.1,.1,.1)), bx.size.snapped(Vector3(.1,.1,.1)), Game.player.global_position.snapped(Vector3(.1,.1,.1)), mi.get_children().filter(func(c): return c is CollisionObject3D).size()])
				_seen[k] = f
