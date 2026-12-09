extends Node
## plat173 dev stills (`--plat173-shots=<prefix>`, optional `--plat173-only=a,b` name filters): a camera 7 m out and
## 4.5 m up from each platform, the hero standing on it, saves <prefix>_<name>.png and quits. Works with
## `--no-plat173` too (the "before" set).
const P := preload("res://scripts/level/plat173/plat173.gd")
var prefix := ""
var only: PackedStringArray = []
var L: Node3D
var _tg: Array = []
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	P.find_targets(L)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--plat173-shots="): prefix = a.substr(16)
		elif a.begins_with("--plat173-only="): only = a.substr(15).split(",")

func _process(_dt: float) -> void:
	if prefix == "": return
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	_f += 1
	if _i < 0:
		if _f < 110: return
		for t in P.find_targets(L):
			var ok := only.is_empty()
			for o in only: if String(t.name).find(o) >= 0: ok = true
			if ok: _tg.append(t)
		_i = 0; _f = 0
	if _f % 10 == 0:
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	if _i >= _tg.size(): get_tree().quit(); return
	var sz: Vector3 = _tg[_i].size
	var h := sz.y
	var mi = _tg[_i].mi
	var gp: Vector3 = mi.global_position if is_instance_valid(mi) and not _tg[_i].has("gpos") else _tg[_i].gpos
	var top := gp + Vector3(0, h * 0.5, 0)
	game.player.global_position = top + Vector3(sz.x * 0.28, 0.1, sz.z * 0.28); game.player.velocity = Vector3.ZERO
	if _cam == null:
		_cam = Camera3D.new(); get_parent().add_child(_cam)
	_cam.fov = 55.0; _cam.current = true
	var back := Vector3(-0.35, 0, 0.94).normalized()
	if String(_tg[_i].name).find("causeway") >= 0: back = Vector3(0.95, 0, 0.3).normalized()
	_cam.global_position = top + back * (4.0 + sz.x * 0.9) + Vector3(0, 3.2 + sz.x * 0.5, 0)
	_cam.look_at(top)
	if _f == 30:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, _tg[_i].name])
		print("[plat173-shots] ", _tg[_i].name)
		_i += 1; _f = 0
