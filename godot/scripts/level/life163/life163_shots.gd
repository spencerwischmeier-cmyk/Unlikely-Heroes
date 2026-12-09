extends Node
## Dev tool for life163. `--life163-audit=<prefix>`: Vesk is put at each spot on the main route (debug spots + zone centres, or the
## spots named in `--life163-spots=a,b`), the chase camera looks from behind him, and two frames half a second apart are compared:
## the share of changed pixels is printed ("[life163-audit] name 3.2%") and, with `--life163-save`, both frames are saved
## (<prefix>_<name>_a.png / _b.png). `--life163-shots=<prefix>` does the same for the fixed list in life163.gd (spots) with saves.
var prefix := ""
var save := false
var L
var spots: Array = []     # [name, pos, yaw]
var _cam: Camera3D
var _i := -1
var _f := 0
var _ta := 0
var _img_a: Image
const WAIT := 40

func _ready() -> void:
	process_priority = 900
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life163-spots="): only = a.substr(16).split(",")
	save = OS.get_cmdline_user_args().has("--life163-save")
	for k in L.debug_spots:
		var s: Array = L.debug_spots[k]
		spots.append([k, s[0], s[1]])
	for z in L.zones:
		if z.has("rect"):
			var r: Rect2 = z.rect; var c := r.get_center()
			spots.append(["z_" + str(z.id), Vector3(c.x, float(z.get("y", 0.0)) + 0.1, c.y), PI])
	if not only.is_empty():
		var keep := []
		for s in spots: if only.has(s[0]): keep.append(s)
		spots = keep
	print("[life163-audit] ", spots.size(), " spots ", spots.map(func(s): return s[0]))

func _grab() -> Image:
	var im := get_viewport().get_texture().get_image()
	return im

func _diff(a: Image, b: Image) -> float:
	var x := a.duplicate(); var y := b.duplicate()
	x.resize(160, 90, Image.INTERPOLATE_BILINEAR); y.resize(160, 90, Image.INTERPOLATE_BILINEAR)
	var n := 0
	for j in 90:
		for i in 160:
			var p: Color = x.get_pixel(i, j); var q: Color = y.get_pixel(i, j)
			if maxf(absf(p.r - q.r), maxf(absf(p.g - q.g), absf(p.b - q.b))) > 0.035: n += 1
	return 100.0 * n / (160.0 * 90.0)

func _process(_dt: float) -> void:
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null or spots.is_empty(): return
	_f += 1
	if _i < 0 or _f > WAIT + 40:
		_i += 1; _f = 0
		if _i >= spots.size():
			get_tree().quit(); return
		var s: Array = spots[_i]
		var pos: Vector3 = s[1]
		game.player.global_position = pos; game.player.velocity = Vector3.ZERO
		if _cam == null:
			_cam = Camera3D.new(); _cam.fov = 65.0; get_tree().root.add_child(_cam)
		var a: float = float(s[2]) + PI
		_cam.global_position = pos + Vector3(sin(a) * 6.5, 3.2, cos(a) * 6.5)
		_cam.look_at(pos + Vector3(0, 1.4, 0), Vector3.UP)
		_cam.make_current()
		_ta = 0
		return
	if _cam: _cam.make_current()
	if _f == WAIT:
		await RenderingServer.frame_post_draw
		_img_a = _grab()
		if save: _img_a.save_png("%s_%s_a.png" % [prefix, spots[_i][0]])
		_ta = Time.get_ticks_msec()
	elif _ta > 0 and Time.get_ticks_msec() - _ta >= 500:
		await RenderingServer.frame_post_draw
		var b := _grab()
		if save: b.save_png("%s_%s_b.png" % [prefix, spots[_i][0]])
		print("[life163-audit] %s %.1f%% at %s" % [spots[_i][0], _diff(_img_a, b), spots[_i][1]])
		_ta = 0

## `--life163-inv=<x>,<z>,<r>`: headless dump of node names (class, name, parent) near a point, for picking what to animate.
static func inventory(L: Node, spec: String) -> void:
	var p := spec.split(",")
	var c := Vector3(float(p[0]), 0, float(p[1])); var r := float(p[2])
	var cnt := {}
	for n in L.find_children("*", "Node3D", true, false):
		var g := (n as Node3D).global_position
		if Vector2(g.x - c.x, g.z - c.z).length() > r: continue
		if n is MeshInstance3D or n is MultiMeshInstance3D or n is GPUParticles3D or n is CPUParticles3D or n is AnimationPlayer or n is Light3D:
			var k := "%s|%s|%s" % [n.get_class(), String(n.name).rstrip("0123456789"), n.get_parent().name]
			cnt[k] = cnt.get(k, 0) + 1
	for k in cnt: print("[life163-inv] ", k, " x", cnt[k])

## `--life163-names`: headless dump of every distinct node name (digits stripped) in the level with its count and class.
static func names(L: Node) -> void:
	var cnt := {}
	for n in L.find_children("*", "Node3D", true, false):
		var nm := String(n.name)
		if nm.begins_with("@"): continue
		var k := "%s|%s" % [n.get_class(), nm.rstrip("0123456789")]
		cnt[k] = cnt.get(k, 0) + 1
	for k in cnt: print("[life163-names] ", k, " x", cnt[k])
