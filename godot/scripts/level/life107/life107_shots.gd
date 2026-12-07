extends Node
## `--life107-shots=<prefix>` (xvfb, gl_compatibility, with --no-title --no-cutscenes --no-bots): stills of a walker mid-stride, a
## person glancing at Vesk, a chatter gesturing. Vesk is put 4.5 m from the person and the game camera looks at them.
var D: Node3D
var prefix := ""
var _stage := -1
var _f := 0
var _rig: Dictionary = {}
var _names := ["walker", "glance", "chat", "group"]

func _ready() -> void:
	process_priority = 900
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life107-shots="): prefix = a.substr(16)

func _pick(stage: int):
	var best = null
	for r in D.rigs:
		if r.p == null or not is_instance_valid(r.n): continue
		match stage:
			0: if r.p.state == "walk" and r.v > 2.0 and r.mod != null: best = r
			1: if r.p.state == "react" and r.p.anim == "idle": best = r
			3: if r.p.state == "walk" and r.v > 1.5: best = r
		if best != null: break
	if stage == 2:
		for r in D.rigs:
			if r.chat and is_instance_valid(r.n): best = r; break
	return best

func _process(_dt: float) -> void:
	if prefix == "" or Game.player == null or D.crowd == null or D.rigs.size() < 20: return
	_f += 1
	if _stage < 0 or _f > 140:
		_stage += 1; _f = 0
		if _stage >= _names.size(): get_tree().quit(); return
		_rig = {}
		return
	if _rig.is_empty() or not is_instance_valid(_rig.n) or (_stage == 0 and _rig.v < 1.0 and _f < 20):
		var r = _pick(_stage)
		if r == null:
			if _f > 100: _f = 999
			return
		_rig = r
	var n: Node3D = _rig.n
	var pl: Node3D = Game.player
	pl.velocity = Vector3.ZERO
	var tp := n.global_position
	var dir := Vector3(0.6, 0, 0.8)
	var cam_pos: Vector3 = tp + dir * 4.5
	if _stage == 1 or _stage == 2: cam_pos = tp + n.global_transform.basis.z * 3.2 + n.global_transform.basis.x * 1.5
	pl.global_position = cam_pos + Vector3(0, 0.1, 0)
	var yaw := atan2(tp.x - cam_pos.x, tp.z - cam_pos.z)
	pl.face_yaw = yaw
	var cam = Game.get("cam")
	if cam: cam.yaw = yaw; cam.pitch = -0.08; cam.cam_y = cam_pos.y
	if _stage == 2 and _f > 20: _rig.gest_t = 0.0; _rig.gest_v = 1.0; _rig.gest_len = 6.0
	if _f == 100:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, _names[_stage]])
