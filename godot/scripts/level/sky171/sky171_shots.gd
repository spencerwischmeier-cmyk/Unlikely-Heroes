extends Node
## sky171 dev stills (`--sky171-shots=<prefix> [--sky171-only=a,b]`): the audit168 tour views (same cameras), a subset.
## Changes nothing in the game.
const Spread := preload("res://scripts/level/layout/spread.gd")
const Tour := preload("res://scripts/level/audit168/audit168_shots.gd")
var prefix := ""
var only: Array = []
var _list: Array = []
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sky171-shots="): prefix = a.substr(15)
		elif a.begins_with("--sky171-only="): only = Array(a.substr(14).split(","))
	for s in Tour.R:
		if only.is_empty() or only.has(s[0]): _list.append(s)

func _floor_y(x: float, y: float, z: float) -> float:
	var sp: PhysicsDirectSpaceState3D = (get_parent() as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y + 3.0, z), Vector3(x, y - 6.0, z))
	var h := sp.intersect_ray(q)
	return h.position.y if not h.is_empty() else y

func _process(_dt: float) -> void:
	if prefix == "": return
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	_f += 1
	if _i < 0 and _f < 100: return
	if _f % 10 == 0:
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	if _f > 36:
		_i += 1; _f = 0
		if _i >= _list.size(): get_tree().quit(); return
		var s: Array = _list[_i]
		var p: Vector3 = Spread.at(Vector3(s[1], s[2], s[3])); p.y = _floor_y(p.x, p.y, p.z)
		var t: Array = Tour.FACE[s[0]]
		var tp: Vector3 = Spread.at(Vector3(t[0], s[2], t[1]))
		var d := Vector3(tp.x - p.x, 0, tp.z - p.z).normalized()
		game.player.global_position = p; game.player.velocity = Vector3.ZERO
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
		_cam.fov = 65.0; _cam.current = true
		_cam.global_position = p - d * 6.0 + Vector3(0, 3.0, 0)
		_cam.look_at(p + d * 4.0 + Vector3(0, 1.0, 0))
		return
	if _f == 30 and _i >= 0:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, _list[_i][0]])
		print("[sky171-shots] ", _list[_i][0])
		if OS.get_cmdline_user_args().has("--sky171-tall"):
			for m in get_tree().root.find_children("*", "MeshInstance3D", true, false):
				var mi := m as MeshInstance3D
				if not mi.is_visible_in_tree(): continue
				var bb := mi.global_transform * mi.get_aabb()
				if bb.size.y > 20.0 and bb.size.y > bb.size.x * 3.0 and _cam.global_position.distance_to(bb.get_center()) < 120.0:
					print("[sky171-tall] ", mi.get_path(), " ", bb.position, bb.size, " ", mi.material_override)
