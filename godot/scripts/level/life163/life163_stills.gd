extends Node
## Stills for life163 (--life163-shots=<prefix>): Vesk is put near each swaying thing, a free camera looks at it, and two frames a
## third of a second apart are saved (<prefix>_<name>_a.png / _b.png). Dev helper. `--life163-only=<name>` takes just one.
var prefix := ""
var D
var spots: Array = []
var _cam: Camera3D
var _i := -1
var _f := 0
var _ta := 0
const WAIT := 80

func _first_mm_lantern(L: Node) -> Array:
	# a lantern in the market with others strung beside it
	for m in L.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (m as MultiMeshInstance3D).multimesh
		var mat = (m as MultiMeshInstance3D).material_override
		if mm and mm.mesh is SphereMesh and mat is ShaderMaterial and mm.instance_count > 20 and mat.get_shader_parameter("hang") == 0.8:
			var xf: Transform3D = (m as Node3D).global_transform * mm.get_instance_transform(mm.instance_count / 2)
			return [xf.origin, xf.origin + Vector3(3.5, 0.2, 4.5)]
	return []

func _ready() -> void:
	process_priority = 900
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life163-only="): only = a.substr(15)
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	spots = D.spots.duplicate()
	print("[life163-shots] spots: ", spots.map(func(x): return x[0]))
	if only != "":
		var keep := []
		for s in spots: if s[0] == only: keep.append(s)
		spots = keep

func _process(_dt: float) -> void:
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null or spots.is_empty(): return
	_f += 1
	if _i < 0 or _f > WAIT + 60:
		_i += 1; _f = 0
		if _i >= spots.size():
			get_tree().quit(); return
		var s: Array = spots[_i]
		var tgt: Vector3 = s[1]
		game.player.global_position = (s[2] as Vector3) + Vector3(0, -2.0, -6.0); game.player.velocity = Vector3.ZERO
		if _cam == null:
			_cam = Camera3D.new(); _cam.fov = 50.0; get_tree().root.add_child(_cam)
		_cam.global_position = s[2]
		_cam.look_at(tgt, Vector3.UP)
		_cam.make_current()
		_ta = 0
		return
	if _cam: _cam.make_current()
	if _f == WAIT:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s_a.png" % [prefix, spots[_i][0]])
		_ta = Time.get_ticks_msec()
	elif _ta > 0 and Time.get_ticks_msec() - _ta >= 333:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s_b.png" % [prefix, spots[_i][0]])
		_ta = 0
