## o694 bench, no level: what the frame costs in which img495 or img496 first sets its material on the RenderingServer, with and without
## o694's share of the warm-up. Real Forward+ on a software renderer; give each run empty caches.
##   xvfb-run godot --path . --rendering-method forward_plus --resolution 320x180 -s res://scripts/level/o631/o694_bench.gd -- --quality=pc --part=0 [--no-o631]
## `--part=0..2`: a third of the looks each (every one is built from nothing, 2 to 3 s here).
extends SceneTree
## [img496's switches ("LINE" = img495's line shader), vertex layout], as `--warm500-log` listed them on a quiet run
const ROWS := [["LINE", "prim"], ["FADE", "prim"], ["", "prim"], ["TRI FADE", "prim"], ["TRI", "prim"], ["FADE TWO", "prim"], ["TRI OBJ FADE THIN", "prim"],
	["TRI OBJ FADE DET THIN", "prim"], ["VCOL FADE", "prim"], ["VCOL FADE THIN", "prim"], ["VCOL FADE", "34359742495/3"], ["VCOL FADE", "34359738383/3"],
	["TWO", "34359742471/3"], ["TWO", "prim"], ["TWO", "34896613399/3"], ["FADE THIN", "prim"], ["FADE", "34359742471/3"], ["", "34359738391/3"]]
func _initialize() -> void: _go.call_deferred()
func _frames(n: int) -> float:      # the worst of n frames, ms
	var worst := 0.0
	for i in n:
		var t := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
	return worst
func _go() -> void:
	var part := 0
	for a in OS.get_cmdline_user_args(): if a.begins_with("--part="): part = int(a.get_slice("=", 1))
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var cam := Camera3D.new(); cam.position = Vector3(0, 0, 5); w.add_child(cam); cam.current = true
	var sun := DirectionalLight3D.new(); sun.shadow_enabled = true; sun.rotation = Vector3(-0.8, 0.4, 0); w.add_child(sun)
	var W: Script = load("res://scripts/level/warm500/warm500.gd"); var O: Script = load("res://scripts/level/o631/o631.gd")
	var quiet := GDScript.new(); quiet.source_code = "extends \"res://scripts/level/warm500/warm500.gd\"\nfunc _ready() -> void: pass\n"; quiet.reload()
	var crisp: Node = load("res://scripts/level/img496/img496.gd").new()
	var line: Shader = load("res://scripts/level/img495/img495.gd").LINE
	var plain := StandardMaterial3D.new()
	var mis: Array = []; var ms: Array = []
	var warm = quiet.new(); w.add_child(warm)
	for i in ROWS.size():      # the pieces stand there with their own material, as in the level
		if i % 3 != part: continue
		var m := ShaderMaterial.new(); m.shader = line if ROWS[i][0] == "LINE" else crisp._shader(ROWS[i][0]); ms.append(m)
		var mi := MeshInstance3D.new(); mi.mesh = O.box("34359742487/3" if ROWS[i][1] == "prim" else ROWS[i][1]); mi.material_override = plain; mi.scale = Vector3.ONE * 0.5
		mi.position = Vector3(-1.5 + 0.8 * (mis.size() % 4), -0.6 + 0.9 * (mis.size() / 4), 0); w.add_child(mi); mis.append(mi)
		if O.ON: warm._want(m, null, ROWS[i][1])
	await _frames(20)
	var n: int = warm._todo.size(); var t0 := Time.get_ticks_msec()
	await warm._draw()
	print("[o694b] warm-up: %d looks, %d ms, out of sight" % [n, Time.get_ticks_msec() - t0])
	await _frames(20)
	var base: float = await _frames(10)
	var sum := 0.0; var worst := 0.0; var late := 0
	for i in mis.size():
		RenderingServer.instance_geometry_set_material_override(mis[i].get_instance(), ms[i].get_rid())
		var f: float = await _frames(3)
		sum += maxf(0.0, f - base); worst = maxf(worst, f); if f > base * 2.0: late += 1
	print("[o694b] o631 %s: %d looks first set in play, quiet frame %.0f ms, extra %.0f ms in all, worst frame %.0f ms, %d long frames" % ["on" if O.ON else "off", mis.size(), base, sum, worst, late])
	crisp.free(); quit()
