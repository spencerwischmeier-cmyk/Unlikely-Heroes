extends Node
## a11y499 probe, on a copy of a finished save (roam495's `--roam495-make`), with --auto-continue --no-cutscenes --no-capture:
##   `--a11y499-probe=pa`     a city PA at three distances: is it captioned
##   `--a11y499-probe=text`   (headless) every string a City Run draws at LARGE, the off-screen pointer included: none under MIN px at 720p
##   `--a11y499-probe=rings`  (xvfb, `--resolution 480x270 --fixed-fps 30`) `--a11y499-out=<dir>`: each course's first ring from its pad as the
##                            next one, as a later one, and gone; the pad there and gone. Scored by manager/a11y498/tools/score498.py
const R := preload("res://scripts/level/roam496/roam496.gd")
const MIN := 13.8
var mode := ""
var dir := ""
var got := {}
var log := {}
var cam: Camera3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a11y499-probe="): mode = a.get_slice("=", 1)
		if a.begins_with("--a11y499-out="): dir = a.get_slice("=", 1)
	if mode == "rings": RenderingServer.render_loop_enabled = false
	_run.call_deferred()

func _run() -> void:
	var t := 0.0
	while not R.on():
		await get_tree().process_frame
		t += get_process_delta_time()
		if t > 240.0: print("[a11y499] FAIL the pads never came"); get_tree().quit(1); return
	await get_tree().create_timer(3.0).timeout
	await call("_" + mode)
	print("[a11y499] done")
	get_tree().quit()

# ---------------------------------------------------------------- text
func txt(ci: CanvasItem, _f: Font, _p: Vector2, s: String, size: int) -> void:
	if ci == R.inst.over: got[s] = size * _k
func pan(_ci: CanvasItem, _r: Rect2) -> void: pass
var _k := 1.0

func _text() -> void:
	var I: Node = R.inst
	I.set_physics_process(false)
	Game.hud.sub_large = true
	Engine.set_meta("t264", self)
	var px := 0.8      # a 1280x720 window over the 1600x900 layout
	var bad := 0
	for part in ["card", "count", "aim", "result"]:
		got.clear()
		_k = I.A497.card() if part != "aim" and I.A497 else 1.0
		I.run = { id = "terrace", phase = "count" if part == "count" else "go", t = 2.4, next = 1, splits = [] } if part != "result" else {}
		I.card = { title = "RUN CALLED OFF", sub = "A FIGHT BROKE OUT", col = R.GOLD, t = 2.0 } if part == "result" else {}
		I.gates = R.course(R.def("terrace"))
		I._aim = I.gates[1].pos if part == "aim" else null; I._aim_d = 28.0
		for i in 4: I.over.visible = true; I.over.queue_redraw(); await get_tree().process_frame
		for s in got:
			var own: bool = part != "aim" or s.ends_with(" M")
			if part == "aim" and not own: continue
			var p: float = got[s] * px
			if p < MIN: bad += 1
			print("[a11y499] %s %s '%s' %.1f px" % ["FAIL" if p < MIN else "PASS", part, s, p])
	print("[a11y499] TEXT %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad))
	Engine.remove_meta("t264"); I.run = {}; I.card = {}; I.gates = []; I._aim = null

# ---------------------------------------------------------------- rings
func _snap(n: String, frames: int) -> void:
	RenderingServer.render_loop_enabled = true
	for i in frames: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])
	RenderingServer.render_loop_enabled = false

func _set_of(n: String, at: Vector3, r: float, states: Array) -> void:
	get_tree().paused = true
	for i in states.size():
		(states[i][1] as Callable).call()
		await _snap("%s__%s" % [n, states[i][0]], 2 if i == 0 else 1)
	var c := cam.unproject_position(at)
	log[n] = { x = c.x, y = c.y, r = c.distance_to(cam.unproject_position(at + cam.global_basis.x * r)), d = cam.global_position.distance_to(at), states = states.map(func(s): return s[0]) }
	print("[a11y499] %d s: %s" % [Time.get_ticks_msec() / 1000, n])
	get_tree().paused = false

func _rings() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	Game.player.visible = false
	Game.main.hud.visible = false
	for l in get_tree().root.find_children("*", "Light3D", true, false): (l as Light3D).shadow_enabled = false      # for speed, as a11y498
	cam = Camera3D.new(); cam.fov = 26.9; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.current = true
	var I: Node = R.inst
	I.set_physics_process(false); I.over.modulate.a = 0.0
	for r in R.RUNS:
		I._start(r.id)
		for g in I.gates: g.node.visible = false
		var from: Vector3 = (I.pads[r.id].node as Node3D).global_position
		for i in mini(3, I.gates.size()):
			var g: Dictionary = I.gates[i]
			var p: Vector3 = g.pos
			var back := (from - p); back.y = 0.0
			var eye := p + back.normalized() * clampf(back.length(), 10.0, 22.0) + Vector3(0, 1.8, 0)
			cam.global_position = eye; cam.look_at(p, Vector3.UP)
			var mi: MeshInstance3D = g.node.get_child(0)
			var put := func(m: Variant) -> void: g.node.visible = m != null; mi.material_override = m if m != null else mi.material_override
			await _set_of("ring_%s_%d" % [r.id, i], p, float(g.r), [["next", put.bind(I.J.mats.ring)], ["later", put.bind(I.J.mats.ring_dim)], ["off", put.bind(null)]])
			from = p
		var pad: Node3D = I.pads[r.id].node
		var pp := pad.global_position
		cam.global_position = pp + Vector3(7, 4, 7); cam.look_at(pp + Vector3(0, 1, 0), Vector3.UP)
		await _set_of("pad_%s" % r.id, pp + Vector3(0, 1.2, 0), 1.5, [["on", func() -> void: pad.visible = true], ["off", func() -> void: pad.visible = false]])
		pad.visible = true
		I._clear()
	var f := FileAccess.open(dir + "/shots.json", FileAccess.WRITE); f.store_string(JSON.stringify(log)); f.close()

# ---------------------------------------------------------------- captions
## a city PA playing 30, 80 and 94 m off: does its caption come up on the HUD
func _pa() -> void:
	var R5: Node = preload("res://scripts/level/roam495/roam495.gd").inst
	R5.set_process(false); R5.set_physics_process(false)
	var pl: AudioStreamPlayer3D = R5._panic().get("pa_player")
	var heard := []
	Snd.line_started.connect(func(id: String, _w: String, _s: String) -> void: heard.append(id))
	var bad := 0
	for d in [30.0, 80.0, 94.0]:
		heard.clear()
		pl.global_position = Game.player.global_position + Vector3(d, 0, 0)
		pl.stream = load("res://audio/voice/free_pa_6.ogg"); pl.play()
		R5._pa_line = 6; R5._pa_next = 0
		await get_tree().process_frame
		R5._pa_started()
		var ok := heard.has("free_pa_6")
		if not ok: bad += 1
		print("[a11y499] %s PA line %d m off: caption %s" % ["PASS" if ok else "FAIL", d, "shown" if ok else "missing"])
		pl.stop(); await get_tree().create_timer(1.0).timeout
	print("[a11y499] PA %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad))
