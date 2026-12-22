## o631 bench, no level: what the frame costs that first shows a look, with and without o631's share of the warm-up. Real Forward+ on a
## software renderer; give each run empty caches. Every <step>-th of the looks o631 adds (its LIST, the shadow shaders, the unlit EXTRAs).
##   xvfb-run godot --path . --rendering-method forward_plus --resolution 320x180 -s res://scripts/level/o631/o631_bench.gd -- --quality=pc --step=4 [--no-o631]
extends SceneTree
func _initialize() -> void: _go.call_deferred()
func _frames(n: int) -> float:      # the worst of n frames, ms
	var worst := 0.0
	for i in n:
		var t := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
	return worst
func _go() -> void:
	var step := 4
	for a in OS.get_cmdline_user_args(): if a.begins_with("--step="): step = int(a.get_slice("=", 1))
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var cam := Camera3D.new(); cam.position = Vector3(0, 0, 5); w.add_child(cam); cam.current = true
	var sun := DirectionalLight3D.new(); sun.shadow_enabled = true; sun.rotation = Vector3(-0.8, 0.4, 0); w.add_child(sun)
	var floor_ := MeshInstance3D.new(); floor_.mesh = BoxMesh.new(); floor_.material_override = StandardMaterial3D.new(); floor_.scale = Vector3(9, 0.2, 9); floor_.position.y = -2; w.add_child(floor_)
	var W: Script = load("res://scripts/level/warm500/warm500.gd"); var O: Script = load("res://scripts/level/o631/o631.gd")
	var quiet := GDScript.new(); quiet.source_code = "extends \"res://scripts/level/warm500/warm500.gd\"\nfunc _ready() -> void: pass\n"; quiet.reload()
	var use = quiet.new(); O.new().last(use)       # the looks as the game makes them, in play
	for x in W.EXTRA: 
		var m: StandardMaterial3D = W._from_key(x[0]); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		use._want(m, null, W.PRIM)
	var looks: Array = []
	for i in use._todo.size(): if i % step == 0: looks.append(use._todo[i])
	W._held.clear()
	await _frames(20)
	var warm = quiet.new(); w.add_child(warm)
	if O.ON: O.new().last(warm)
	for x in W.EXTRA: warm._want(W._from_key(x[0]), null, W.PRIM)
	# only the warm looks this bench will use (and the EXTRAs as they are)
	var ks := {}
	for l in looks: ks[_key(l)] = true
	warm._todo = warm._todo.filter(func(l): return ks.has(_key(l)) or not O.ON)
	var n: int = warm._todo.size(); var t0 := Time.get_ticks_msec()
	await warm._draw()
	print("[o631b] warm-up: %d looks, %d ms, out of sight" % [n, Time.get_ticks_msec() - t0])
	await _frames(20)
	var base: float = await _frames(10)
	var sum := 0.0; var worst := 0.0; var late := 0
	for i in looks.size():
		var mi := MeshInstance3D.new(); mi.mesh = looks[i][1]; mi.material_override = _fresh(looks[i][0]); mi.scale = Vector3.ONE * 0.5
		mi.position = Vector3(-3.0 + 0.7 * (i % 9), -1.0 + 0.7 * (i / 9), 0); w.add_child(mi)
		var f: float = await _frames(3)
		sum += maxf(0.0, f - base); worst = maxf(worst, f); if f > base * 2.0: late += 1
	print("[o631b] o631 %s: %d looks first shown in play, quiet frame %.0f ms, extra %.0f ms in all, worst frame %.0f ms, %d long frames" % ["on" if O.ON else "off", looks.size(), base, sum, worst, late])
	quit()
func _key(l: Array) -> String:
	var m: Material = l[0]
	return (str(m.shader.code.hash()) if m is ShaderMaterial else load("res://scripts/level/warm500/warm500_log.gd").key(m)) + str(l[2])
func _fresh(m: Material) -> Material:      # another material of the same look, as play makes them
	return m if m is ShaderMaterial else m.duplicate()
