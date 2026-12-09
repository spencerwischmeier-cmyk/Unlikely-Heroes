extends Node
## plaza178 dev tool (`--plaza178-shots=<prefix>`, optional `--plaza178-only=a,b`): puts a free camera at each named spot of the dock
## plaza / market, saves <prefix>_<name>.png (HUD hidden) and quits. Spots are [name, camera pos, look-at] in ORIGINAL coordinates
## (converted with Spread.at). Report-only tool, changes nothing in the game.
const Spread := preload("res://scripts/level/layout/spread.gd")
const SPOTS := [
	["hats", Vector3(10, 3.0, 29.5), Vector3(16, 1.6, 36)],
	["hats2", Vector3(20, 3.2, 29), Vector3(15, 1.8, 36)],
	["pigeon", Vector3(-17.5, 5.2, 46.5), Vector3(-15.8, 3.4, 50.6)],
	["pigeon2", Vector3(-12.5, 4.4, 54), Vector3(-16, 3.2, 50.6)],
	["pigeon_park", Vector3(-12, 6.5, 47), Vector3(-18, 2.6, 54)],
	["bank_front", Vector3(3.5, 4.5, 40), Vector3(13, 5.5, 42)],
	["bank_roof", Vector3(16.5, 8.5, 38), Vector3(12, 6, 43.4)],
	["bank_back", Vector3(26, 7.5, 43), Vector3(18, 6, 43.4)],
	["plaza_north", Vector3(0, 6.5, 6), Vector3(0, 1.5, 28)],
	["plaza_south", Vector3(0, 6.5, 50), Vector3(0, 1.5, 27)],
	["plaza_west", Vector3(-8, 4.0, 30), Vector3(-19, 1.5, 33)],
	["market", Vector3(7, 4.5, 8), Vector3(7, 1.8, 16.5)],
	["market2", Vector3(-3, 3.5, 22), Vector3(8, 2.0, 16.5)],
	["gizmart", Vector3(-9, 3.0, 36), Vector3(-17, 1.8, 42)],
	["stall_awning", Vector3(-35, 3.5, 43), Vector3(-34.5, 2.6, 48.4)],
	["terrace_a", Vector3(-30, 5.0, 36), Vector3(-45, 2.0, 46)],
	["terrace_b", Vector3(-60, 5.0, 40), Vector3(-45, 2.5, 48)],
]
var prefix := ""
var only: PackedStringArray = []
var list: Array = []
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--plaza178-shots="): prefix = a.substr(17)
		elif a.begins_with("--plaza178-only="): only = a.substr(16).split(",")
	for s in SPOTS:
		if only.is_empty() or s[0] in only: list.append(s)
	_i = -1

func _process(_dt: float) -> void:
	if prefix == "": return
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	_f += 1
	if _i < 0 and _f < 160: return
	if _f % 10 == 0:
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	if _f > 40 or _i < 0:
		_i += 1; _f = 0
		if _i >= list.size(): get_tree().quit(); return
		var s: Array = list[_i]
		var c: Vector3 = Spread.at(s[1]); var t: Vector3 = Spread.at(s[2])
		game.player.global_position = Vector3(t.x, 0.1, t.z) if t.y < 3.0 else Vector3(c.x, 0.1, c.z)
		game.player.velocity = Vector3.ZERO
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
		_cam.fov = 65.0; _cam.current = true
		_cam.global_position = c
		_cam.look_at(t)
		return
	if _f == 32 and _i >= 0:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, list[_i][0]])
		print("[plaza178-shots] ", list[_i][0])
