extends Node
## decal358 stills (`--decal358-shots=<prefix>`, under xvfb; Forward+ draws Decal nodes, gl_compatibility does not). One shot per view,
## named <prefix>_<view>.png. `--decal358-only=<view>` runs one. `--decal358-gl` marks the renderer in the log.
## Views: [name, camera, target, stand Vesk here (or INF)]
const VIEWS := [
	["scorch_depot", Vector3(34.2, 4.6, -118.3), Vector3(31.5, 0.9, -121.5), Vector3.INF],
	["scorch_garden", Vector3(-66.0, 9.6, 24.0), Vector3(-69.0, 6.2, 21.0), Vector3.INF],
	["scorch_wreck", Vector3(0.6, 5.0, -53.6), Vector3(-2.6, 1.0, -57.0), Vector3.INF],
	["vesk_oil", Vector3(-43.0, 2.4, -122.5), Vector3(-47.0, 0.4, -127.0), Vector3(-47.0, 0.0, -127.0)],
	["rug_table", Vector3(-101.5, 6.6, 22.0), Vector3(-104.1, 3.8, 19.7), Vector3.INF],
]
var prefix := ""
var t := 0.0
var started := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--decal358-shots="): prefix = a.substr(17)

func _process(dt: float) -> void:
	t += dt
	if started or t < 16.0: return
	var b = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
	if b != null and "done" in b and not b.done and t < 240.0: return
	started = true
	print('[decal358] shots start t=', t)
	_run()

func _run() -> void:
	var F := preload("res://scripts/level/flake265/flake265.gd")
	var cam := Camera3D.new(); cam.fov = 60.0; cam.far = 2000.0
	get_parent().add_child(cam)
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--decal358-only="): only = a.substr(16)
	for i in 120:
		if not await F.frame(self): return
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false): (cl as CanvasLayer).visible = false     # (stills: no HUD)
	for v in VIEWS:
		if only != "" and v[0] != only: continue
		if FileAccess.file_exists("%s_%s.png" % [prefix, v[0]]): continue      # (resumable: a run killed for memory keeps what it saved)
		var tgt: Vector3 = v[2]
		if Game.player:
			if (v[3] as Vector3).is_finite():
				Game.player.global_position = (v[3] as Vector3) + Vector3(0, 0.05, 0)
				if "velocity" in Game.player: Game.player.velocity = Vector3.ZERO
			else:
				Game.player.global_position = tgt + Vector3(0, 60, 0)
				Game.player.visible = false
		_boxes(tgt)
		cam.look_at_from_position(_clear_cam(v[1], tgt, v[3] as Vector3), tgt)
		cam.current = true
		for f in 25:
			if not await F.frame(self): return
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s_%s.png" % [prefix, v[0]])
		print("[decal358] shot ", v[0])
		for b in _drawn: if is_instance_valid(b): b.queue_free()
		_drawn.clear()
	get_tree().quit()

var _drawn: Array = []
var _mat: StandardMaterial3D
## the renderer here draws no Decal nodes: show each one's projection box (red, see-through) near the target instead.
## What is inside the red box is what the decal would paint.
func _boxes(tgt: Vector3) -> void:
	if _mat == null:
		_mat = StandardMaterial3D.new(); _mat.albedo_color = Color(1.0, 0.1, 0.1, 0.30); _mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for n in Game.level.find_children("*", "Decal", true, false):
		var d := n as Decal
		if d.global_position.distance_to(tgt) > 7.0: continue
		var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = d.size; m.mesh = b; m.material_override = _mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_parent().add_child(m); m.global_transform = d.global_transform; _drawn.append(m)

## the listed camera spot if it sees the target; else the first of 16 spots around it (4.5 m out, 2.3 m up) with a clear line
func _clear_cam(want: Vector3, tgt: Vector3, vesk: Vector3) -> Vector3:
	var sp := Game.level.get_world_3d().direct_space_state
	var aim := tgt + Vector3(0, 0.3, 0)
	var cands: Array = [want]
	for k in 16:
		var a := k * TAU / 16.0
		cands.append(tgt + Vector3(cos(a) * 4.5, 2.3, sin(a) * 4.5))
	for c in cands:
		var q := PhysicsRayQueryParameters3D.create(c, aim); q.collision_mask = 1
		var h := sp.intersect_ray(q)
		var q2 := PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.4, 0), aim); q2.collision_mask = 1
		if h.is_empty() and sp.intersect_ray(q2).is_empty(): return c
	return want
