extends Node
## texcomp look-comparison stills (`--texcomp-shots=<prefix>`): fixed cameras at close and mid range, saves <prefix>_NN_<name>.png,
## prints texture memory and quits. `--texcomp-only=<name>` renders one view. Report-only tool.
const Spread := preload("res://scripts/level/layout/spread.gd")
## kind "r": ORIGINAL coords for player p (Spread.at), cam = p + off (rotated: off.z is distance back along heading to face), looks at p + look
## kind "a": final-coordinate camera pos / target
const V := [
	["vesk_closeup", "p", Vector3(0, 0.1, 90.5), Vector3(0.7, 1.3, 2.1), Vector3(0, 1.0, 0), 38.0],
	["flatbed", "o", Vector3(33.4, 2.2, 88.0), Vector3(-8.5, 1.5, 10.0), Vector3(0, 0.3, 0), 55.0],
	["junkyard", "r", Vector3(-6, 0.1, 82), Vector3(7, 86, 0), 0, 65.0],
	["plaza_market", "r", Vector3(8, 0.1, 30), Vector3(18, 22, 0), 0, 65.0],
	["docks", "r", Vector3(40, 0.1, 36), Vector3(55, 22, 0), 0, 65.0],
	["gardens", "r", Vector3(-24, 8.9, -16), Vector3(-23, -37, 0), 0, 65.0],
	["crane_yard", "r", Vector3(0, 0.1, -70), Vector3(-34, -64, 0), 0, 65.0],
	["sign_notices", "r", Vector3(-16, 0.1, 30), Vector3(-36, 37, 0), 0, 50.0],
	["ground_closeup", "a", Vector3(0, 0.55, 46), Vector3(0, 0.0, 40), 0, 60.0],
	["wide_vista", "a", Vector3(-30, 14, 20), Vector3(20, 3, -10), 0, 80.0],
]
var prefix := ""
var only := ""
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--texcomp-shots="): prefix = a.substr(16)
		elif a.begins_with("--texcomp-only="): only = a.substr(15)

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
	if _i < 0 or _f > 70:
		_i += 1; _f = 0
		while _i < V.size() and only != "" and not (V[_i][0] in only.split(",")): _i += 1
		if _i >= V.size(): get_tree().quit(); return
		var s: Array = V[_i]
		if _i == 0 or only != "":
			for tp2 in ["res://textures/brass_albedo.png", "res://textures/brass_normal.png", "res://models/hero_dome_Image_0.jpg", "res://models/hero_dome_normal.jpg", "res://textures/ground/cobble_albedo.png"]:
				var t2: Texture2D = load(tp2); var im := t2.get_image()
				print("[texcomp] fmt ", tp2, " ", im.get_format(), " compressed=", im.is_compressed(), " mips=", im.has_mipmaps(), " ", im.get_width(), "x", im.get_height())
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
		_cam.fov = s[5]; _cam.current = true; _cam.far = 1000.0
		var pl: CharacterBody3D = game.player
		if s[1] == "p":
			var p: Vector3 = Spread.at(s[2]); p.y = _floor_y(p.x, p.y, p.z)
			pl.global_position = p; pl.velocity = Vector3.ZERO
			pl.face_yaw = 0.0
			_cam.global_position = p + s[3]; _cam.look_at(p + s[4])
		elif s[1] == "r":
			var p: Vector3 = Spread.at(s[2]); p.y = _floor_y(p.x, p.y, p.z)
			var tp: Vector3 = Spread.at(Vector3(s[3].x, s[2].y, s[3].y))
			var d := Vector3(tp.x - p.x, 0, tp.z - p.z).normalized()
			pl.global_position = p; pl.velocity = Vector3.ZERO
			_cam.global_position = p - d * 6.0 + Vector3(0, 3.0, 0); _cam.look_at(p + d * 4.0 + Vector3(0, 1.0, 0))
		elif s[1] == "o":
			var f: Vector3 = Spread.at(s[2])
			pl.global_position = f + s[3] + Vector3(0, -1.5, 0); pl.velocity = Vector3.ZERO
			_cam.global_position = f + s[3]; _cam.look_at(f + s[4])
		else:
			pl.global_position = s[2] + Vector3(0, -1, 0); pl.velocity = Vector3.ZERO
			_cam.global_position = s[2]; _cam.look_at(s[3])
		return
	if _f == 60:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%02d_%s.png" % [prefix, _i, V[_i][0]])
		print("[texcomp] ", V[_i][0], " texmem MB ", snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.01), " rs ", snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, 0.01))
