## o727 bench, no level: what the frame costs that first shows a look, with and without o727's share of the warm-up. Real Forward+ on a
## software renderer; give each run empty caches (its own XDG_CACHE_HOME and XDG_DATA_HOME, MESA_SHADER_CACHE_DISABLE=true).
##   xvfb-run godot --path . --rendering-method forward_plus --resolution 320x180 -s res://scripts/level/o727/o727_bench.gd -- --quality=pc --step=4 [--no-o727]
extends SceneTree
func _initialize() -> void: _go.call_deferred()
func _worst(n: int) -> float:
	var worst := 0.0
	for i in n:
		var t := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
	return worst
func _fill(w, O: Script) -> void:
	var o = O.new(); o.last(w)
	for l: String in O.LIST.split("\n", false):
		var look := l.get_slice(" @", 0); var lay := l.get_slice(" @", 1)
		var m: Material = w._from_key(look)
		if look.begins_with("shader "): m = ShaderMaterial.new(); m.shader = load(look.trim_prefix("shader "))
		w._want(m, null, lay)
func _go() -> void:
	var step := 4
	for a in OS.get_cmdline_user_args(): if a.begins_with("--step="): step = int(a.get_slice("=", 1))
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var i496: Node = load("res://scripts/level/img496/img496.gd").new(); i496.name = "Img496"; w.add_child(i496); i496.set_process(false)
	var cam := Camera3D.new(); cam.position = Vector3(0, 0, 5); w.add_child(cam); cam.current = true
	var sun := DirectionalLight3D.new(); sun.shadow_enabled = true; sun.rotation = Vector3(-0.8, 0.4, 0); w.add_child(sun)
	var W: Script = load("res://scripts/level/warm500/warm500.gd"); var O: Script = load("res://scripts/level/o727/o727.gd")
	var quiet := GDScript.new(); quiet.source_code = "extends \"res://scripts/level/warm500/warm500.gd\"\nfunc _ready() -> void: pass\n"; quiet.reload()
	var use = quiet.new(); use.L = w; _fill(use, O)
	var looks: Array = []
	for i in use._todo.size(): if i % step == 0 or use._todo[i][1] == null: looks.append(use._todo[i])
	W._held.clear()
	await _worst(20)
	if O.ON:
		var warm = quiet.new(); warm.L = w; w.add_child(warm); warm._todo = looks.map(func(l: Array) -> Array: return [_fresh(l[0]), l[1], l[2]])
		for l: Array in warm._todo: W._held[l[0].get_instance_id()] = l[0]      # as _want() does: the shader lives on
		var t0 := Time.get_ticks_msec()
		await warm._draw()
		print("[o727b] warm-up: %d of %d looks, %d ms, out of sight" % [looks.size(), use._todo.size(), Time.get_ticks_msec() - t0])
	await _worst(20)
	var base: float = await _worst(10)
	var sum := 0.0; var top := 0.0; var late := 0
	for i in looks.size():
		if looks[i][1] == null:
			var c := ColorRect.new(); c.size = Vector2(60, 60); c.position.x = 70 * (i % 4); c.material = looks[i][0]; root.add_child(c)
		else:
			var mi := MeshInstance3D.new(); mi.mesh = looks[i][1]; mi.material_override = _fresh(looks[i][0]); mi.scale = Vector3.ONE * 0.5
			mi.position = Vector3(-3.0 + 0.7 * (i % 9), -1.0 + 0.7 * (i / 9), 0); w.add_child(mi)
		var f: float = await _worst(3)
		sum += maxf(0.0, f - base); top = maxf(top, f)
		if f > base * 2.0: late += 1; print("[o727b] long: %.0f ms %s @%s" % [f, load("res://scripts/level/warm500/warm500_log.gd").key(looks[i][0]).left(90), looks[i][2]])
	print("[o727b] o727 %s: %d looks first shown in play, quiet frame %.0f ms, extra %.0f ms in all, worst frame %.0f ms, %d long frames" % ["on" if O.ON else "off", looks.size(), base, sum, top, late])
	quit()
func _fresh(m: Material) -> Material:      # another material of the same look, as play makes them
	return m if m is ShaderMaterial else m.duplicate()
