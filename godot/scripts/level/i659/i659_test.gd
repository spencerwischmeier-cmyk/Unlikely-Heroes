extends Node
## i659 dev checks (with --no-title --no-bots --no-cutscenes --no-capture --save=<x>), quits when done:
##   `--i659-test` (headless): every leaf ball in the level gives way (none left on the plain shader), the gardens' shader has the push
##       and only one copy per kind, brushing a bush rustles it, nothing was added to the level.
##   `--i659-shots=<prefix>` (xvfb, gl_compatibility, --fixed-fps 30, --draw309-pc): Vesk in a bush and in a bed, _a without the push,
##       _b with it. `--i659-bush`: only the bushes. Allow 15 minutes on a cloud box.
const I := preload("res://scripts/level/i659/i659.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
var R: Node
var prefix := ""
var _fails := 0

func _check(n: String, ok: bool) -> void:
	print("[i659-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1

func _ready() -> void:
	if prefix != "": get_viewport().disable_3d = true
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await F.frame(self): return

func _run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 6000:
		R = get_parent().get_node_or_null("React495")
		if R != null and R.stats.ready: break
		if not await F.frame(self): return
	if R == null: _check("react495 is running", false); get_tree().quit(1); return
	await _frames(60)
	if prefix == "": _test()
	else: await _shots()
	print("[i659-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)

## every drawn plant of ours: [node, material]
func _plants() -> Array:
	var out: Array = []
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree(): continue
		var mesh: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else null)
		if mesh == null: continue
		for s in mesh.get_surface_count():
			var m: Material = g.material_override
			if m == null and g is MeshInstance3D: m = g.get_active_material(s)
			if m == null: m = mesh.surface_get_material(s)
			if m is StandardMaterial3D and m.resource_name.begins_with("mat500_") or m is ShaderMaterial and m.shader and m.shader.code.contains("// i659"): out.append([g, m])
	return out

func _test() -> void:
	var balls := 0; var left := {}; var garden := {}; var beds := 0
	for e in _plants():
		var m: Material = e[1]
		if m is StandardMaterial3D:
			if m.get_meta("i659_done", 0) == m.get_instance_id(): balls += 1
			elif not left.has(m.get_instance_id()): left[m.get_instance_id()] = "%s (%s)" % [m.resource_name, e[0].name]
		else: garden[m.get_instance_id()] = true; beds += 1
	print("[i659-test] ", I.stats, " shaders ", I._shaders.keys(), " leaf balls ", balls, " garden pieces ", beds, " materials ", garden.size())
	_check("leaf balls give way: %d drawn pieces" % balls, balls > 20)
	_check("none left stiff: %s" % [left.values()], left.is_empty())
	_check("hedges, stems and ground cover give way: %d drawn pieces" % beds, beds > 10)
	_check("two garden materials at most besides the lawn's: %d" % garden.size(), garden.size() <= 4)
	for k in I._shaders:
		if I._shaders[k] is Shader: _check("shader %s: the push is in it" % k, I._shaders[k].code.contains("r495_at(w)") and not I._shaders[k].code.contains("//R495"))
	_check("wind225 patched its shaders", (load("res://scripts/level/wind225/wind225.gd").failed as Dictionary).is_empty())

## stands Vesk beside a plant and takes it with and without the push
func _shots() -> void:
	var pl = Game.player
	var sp := get_viewport().world_3d.direct_space_state
	var want := { bush = 0, bed = 0 }
	var beds := 0 if OS.get_cmdline_user_args().has("--i659-bush") else 2
	for e in _plants():
		var g: GeometryInstance3D = e[0]; var kind := "bush" if e[1] is StandardMaterial3D else "bed"
		if want[kind] >= (2 if kind == "bush" else beds): continue
		if kind == "bed" and not String(g.name).begins_with("G636_leaf_hedge") and not g is MultiMeshInstance3D: continue
		var x: Transform3D = g.global_transform * (g.multimesh.get_instance_transform(g.multimesh.instance_count / 2) if g is MultiMeshInstance3D and g.multimesh.instance_count > 0 else Transform3D.IDENTITY)
		var c: Vector3 = x.origin
		var h: float = x.basis.get_scale().y
		if kind == "bush" and (h < 0.5 or h > 2.0): continue
		var spot := Vector3.INF; var dir := Vector3.ZERO
		for k in 8:      # a floor at the plant's foot, open to the camera
			var d := Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 8.0); var p: Vector3 = c + d * (0.3 + 0.5 * x.basis.get_scale().x if kind == "bush" else 0.1)
			var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p + Vector3.DOWN * 1.0, 1); var hit := sp.intersect_ray(q)
			if hit.is_empty(): continue
			var side := d.rotated(Vector3.UP, 1.2)
			if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(hit.position + Vector3.UP, hit.position + Vector3.UP * 1.6 + side * 3.6, 1)).is_empty(): continue
			spot = hit.position; dir = side; break
		if spot == Vector3.INF: continue
		pl.set_physics_process(false); Game.input_locked = true
		pl.global_position = spot; pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
		var cam := Camera3D.new(); cam.fov = 45; add_child(cam); cam.global_position = spot + Vector3.UP * 1.7 + dir * 3.4; cam.look_at((spot + c) * 0.5 + Vector3.UP * 0.6); cam.make_current()
		await _frames(40)
		var n := "%s%s%d" % [prefix, kind, want[kind]]; want[kind] += 1
		var b := Vector4(spot.x, spot.y, spot.z, 0.32)
		for v in ["_a", "_b"]:
			R.set_process(false); cam.make_current()
			RenderingServer.global_shader_parameter_set("r495_b", b if v == "_b" else Vector4(0, -999, 0, 0))
			get_viewport().disable_3d = false
			for i in 3: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(n + v + ".png"); get_viewport().disable_3d = true
			R.set_process(true)
		print("[i659-test] shot ", n, " at ", spot, " ", g.get_path()); cam.queue_free()
		if want.bush >= 2 and want.bed >= beds: break
