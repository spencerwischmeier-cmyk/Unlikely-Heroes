extends Node
## glow170 dev stills (`--glow170-shots=<prefix>` and optional `--glow170-spots=a,b,c`): same camera as the audit168
## tour (its waypoint tables are reused), only for the named spots, then quits.
const A := preload("res://scripts/level/audit168/audit168_shots.gd")
const Spread := preload("res://scripts/level/layout/spread.gd")
var prefix := ""
var spots: Array = ["viaduct_mid", "junk_crank", "pierB_mid", "pierC_mid", "terrace_cp", "gallery_cp", "dish_cp", "row_west"]
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--glow170-shots="): prefix = a.substr(16)
		elif a.begins_with("--glow170-spots="): spots = a.substr(16).split(",")

func _floor_y(x: float, y: float, z: float) -> float:
	var sp: PhysicsDirectSpaceState3D = (get_parent() as Node3D).get_world_3d().direct_space_state
	var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y + 3.0, z), Vector3(x, y - 6.0, z)))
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
		if _i >= spots.size(): get_tree().quit(); return
		var s: Array = []
		for r in A.R:
			if r[0] == spots[_i]: s = r
		var p: Vector3 = Spread.at(Vector3(s[1], s[2], s[3])); p.y = _floor_y(p.x, p.y, p.z)
		var t: Array = A.FACE[s[0]]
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
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, spots[_i]])
		print("[glow170-shots] ", spots[_i])
