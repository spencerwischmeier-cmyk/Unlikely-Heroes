extends Node
## a11y498 stills: the 12-22 cues at their real places, each frame twice, with the cue and without (paused, so nothing else moves).
## `--a11y498-shots=<dir> [--a11y498-do=glint,lamp,rail,marks]` under xvfb GL compat, `--resolution 480x270 --fixed-fps 30`, with --no-title --no-bots --no-cutscenes
## --no-capture --set260-force-pc --save=<scratch>. Writes <name>__<state>.png and shots.json (where the cue is on screen); scored by
## /mnt/project-files/manager/a11y498/tools/score498.py (cvd272's simulation).
const I336 := preload("res://scripts/level/impactfx336/impactfx336.gd")
const H381 := preload("res://scripts/level/hitsurf381/hitsurf381.gd")
var X496 = load("res://scripts/level/fx496/fx496.gd")
const PER := 5            # places per surface
const FOV := 26.9        # a 480x270 window at this angle has the pixels of the middle of a 1280x720 one at 65 degrees, and draws in a seventh of the time
var dir := ""
var only: PackedStringArray = []      # --a11y498-surf=grass,foliage
var todo: PackedStringArray = ["glint", "lamp", "rail", "marks"]
var cam: Camera3D
var log := {}
var space: PhysicsDirectSpaceState3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a11y498-shots="): dir = a.substr(16)
		elif a.begins_with("--a11y498-surf="): only = a.substr(15).split(",")
		elif a.begins_with("--a11y498-do="): todo = a.substr(13).split(",")
	DirAccess.make_dir_recursive_absolute(dir)
	RenderingServer.render_loop_enabled = false
	_run.call_deferred()

func _wait(s: float) -> void:
	var t := 0.0
	while t < s: await get_tree().process_frame; t += get_process_delta_time()

func _view(eye: Vector3, at: Vector3) -> void:
	cam.global_position = eye; cam.look_at(at, Vector3.UP); cam.current = true

func _snap(n: String, frames: int) -> void:
	RenderingServer.render_loop_enabled = true
	for i in frames: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])
	RenderingServer.render_loop_enabled = false

## states: [[name, Callable that puts it so], ...]; at / r: the cue's middle and half width in metres
func _set_of(n: String, at: Vector3, r: float, states: Array) -> void:
	get_tree().paused = true
	var t0 := Time.get_ticks_msec()
	for i in states.size():
		(states[i][1] as Callable).call()
		await _snap("%s__%s" % [n, states[i][0]], 2 if i == 0 else 1)
	var c := cam.unproject_position(at)
	log[n] = { x = c.x, y = c.y, r = c.distance_to(cam.unproject_position(at + cam.global_basis.x * r)), d = cam.global_position.distance_to(at), states = states.map(func(s): return s[0]) }
	print("[a11y498] %d s: %s, %d ms" % [Time.get_ticks_msec() / 1000, n, Time.get_ticks_msec() - t0])
	get_tree().paused = false

func _clear(a: Vector3, b: Vector3) -> bool:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b - (b - a).normalized() * 0.4, 1)).is_empty()

func _run() -> void:
	await _wait(20.0)
	while not I336.ready: await get_tree().process_frame
	Game.complete("dodger_launch")
	space = (Game.level as Node3D).get_world_3d().direct_space_state
	Game.player.visible = false
	var hud = Game.main.get("hud")
	if hud is CanvasLayer: hud.visible = false
	cam = Camera3D.new(); cam.fov = FOV; print("[a11y498] ready at %d s" % (Time.get_ticks_msec() / 1000)); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam)
	# no light shadows: drawing the level into them takes most of a frame here, and an additive glow is hardest to see in full sun
	for l in get_tree().root.find_children("*", "Light3D", true, false): (l as Light3D).shadow_enabled = false
	if "glint" in todo or "lamp" in todo: await _finds()
	if "rail" in todo: await _rails()
	if "marks" in todo: await _marks()
	var f := FileAccess.open(dir + "/shots.json", FileAccess.WRITE); f.store_string(JSON.stringify(log)); f.close()
	print("[a11y498] done")
	get_tree().quit()

func _finds() -> void:
	var f: Node = Game.level.get_node("Finds496")
	f.process_mode = Node.PROCESS_MODE_DISABLED
	for s in f.spots:
		var lamp: Vector3 = s.lamp + Vector3(0, 0.25, 0)
		if "lamp" in todo:
			for d: float in [5.0, 12.0]:
				var eye := Vector3.INF
				for a in 24:
					var e := lamp + Vector3(cos(TAU * a / 24), 0.3, sin(TAU * a / 24)) * d
					if _clear(e, lamp): eye = e; break
				if eye == Vector3.INF: print("[a11y498] lamp %s hidden from %d m" % [s.id, d]); continue
				_view(eye, lamp)
				var put := func(on: bool) -> void:
					s.mat.emission_energy_multiplier = f.GLOW if on else 0.0
					if f.light: f.light.visible = on; f.light.light_energy = f.LIGHT; f.light.global_position = s.lamp + Vector3(0, 0.6, 0)
				await _set_of("lamp_%s_%d" % [s.id, d], lamp, 0.25, [["on", put.bind(true)], ["off", put.bind(false)]])
				s.mat.emission_energy_multiplier = 0.0
		if "glint" in todo:
			var at := Vector3(s.pos.x, s.floor + 0.05, s.pos.z)
			Game.player.global_position = at; f.cur = s
			var find: Vector3 = f._find_in_sight()
			f.cur = {}
			if find == Vector3.INF: continue
			var back := at - find; back.y = 0.0
			var eye := at + Vector3(0, 2.5, 0) + back.normalized() * 3.8
			_view(eye, find)
			var g: MeshInstance3D = f.glint
			g.global_position = find.lerp(eye, 0.35)
			var d := g.global_position.distance_to(eye)
			g.scale = Vector3.ONE * clampf(d * 0.085, 1.0, 7.0)
			var put := func(k: float) -> void: g.visible = k > 0.0; f.glint_mat.albedo_color = Color(1.0, 0.82, 0.42) * k
			await _set_of("glint_%s" % s.id, g.global_position, g.scale.x * 0.5, [["on", put.bind(2.6)], ["soft", put.bind(1.2)], ["off", put.bind(0.0)]])

func _rails() -> void:
	var L = Game.level
	var n: Node = L.get_node("Rail497")
	n.process_mode = Node.PROCESS_MODE_DISABLED
	for h in n.halos:
		var i: int = h[0]; var halo: Node3D = h[1]; var w := halo.global_position
		var got := 0; var dirs: Array = []
		for d: float in [5.0, 9.0, 16.0, 26.0]:
			for a in 24:
				var v := Vector3(cos(TAU * a / 24), 0, sin(TAU * a / 24))
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(w + v * d + Vector3(0, 3, 0), w + v * d - Vector3(0, 4, 0), 1))
				if hit.is_empty() or hit.normal.y < 0.7: continue
				var eye: Vector3 = hit.position + Vector3(0, 2.4, 0)
				if not _clear(eye, w + Vector3(0, 0.2, 0)) or dirs.has([d, a / 6]): continue
				dirs.append([d, a / 6])
				_view(eye, w + Vector3(0, 0.5, 0))
				var put := func(open: bool, glow: bool) -> void: L.set_rail_locked(i, not open); halo.visible = glow
				await _set_of("rail%d_%d_%d" % [i, d, a], w, 0.9, [["open", put.bind(true, true)], ["bare", put.bind(true, false)], ["locked", put.bind(false, false)]])
				got += 1
				if dirs.filter(func(z): return z[0] == d).size() >= 2: break
		print("[a11y498] rail %d: %d views" % [i, got])

func _marks() -> void:
	X496._ring()
	cam.far = 30.0
	var rng := RandomNumberGenerator.new(); rng.seed = 498
	var picks := {}      # surface -> [[p, n, collider], ...]
	for k in 60000:
		var p := Vector3(rng.randf_range(-95, 140), rng.randf_range(0.5, 16.0), rng.randf_range(-130, 125))
		var v := Vector3.DOWN if k % 3 == 0 else Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + v * 12.0, 1))
		if h.is_empty(): continue
		var s: String = I336.resolve(h.collider, h.position)
		if not X496.stats.has(s) or s in ["marks", "thin", "moved"]: continue
		if (s in ["grass", "gravel"]) != (h.normal.y > 0.8): continue
		if not picks.has(s): picks[s] = []
		var l: Array = picks[s]
		if l.size() >= PER or l.any(func(z): return (z[0] as Vector3).distance_to(h.position) < 14.0): continue
		var eye: Vector3 = _eye(h.position, h.normal, 5.0)
		if not _clear(h.position + h.normal * 0.3, eye) or not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + Vector3.UP * 0.1)).is_empty(): continue
		if s != "foliage" and I336.fit(space, h.position, h.normal, 0.45) < 0.4: continue
		if X496.MARK.has(s) and not s in ["grass", "gravel"] and (not I336.markable(h.collider, s) or H381.flags_at(h.position, h.normal) != 0): continue
		l.append([h.position, h.normal, h.collider])
	for s in picks: print("[a11y498] %s: %d places" % [s, picks[s].size()])
	for s in picks:
		if not only.is_empty() and not s in only: continue
		for i in picks[s].size():
			var p: Vector3 = picks[s][i][0]; var nn: Vector3 = picks[s][i][1]; var col: Object = picks[s][i][2]
			_view(_eye(p, nn, 5.0), p)
			if s != "foliage":
				for c in X496._cards.slots: c.node.visible = false
				seed(498 + i)
				if s == "grass": X496._soil(p, nn, 0.34, s)
				elif s == "gravel": X496._soil(p, nn, 0.34, s)
				else: X496._card(p, nn, s, 0.36, col)
				await _set_of("mark_%s_%d" % [s, i], p, 0.25, [["on", _cards.bind(true)], ["off", _cards.bind(false)], ["off2", _cards.bind(false)]])
			X496._cards.visible = false
			X496._frame = -1; seed(498 + i)
			X496._burst(p, nn, s, 1.0, true)
			for k in 5: await get_tree().process_frame      # (--fixed-fps 30: 0.17 s)
			await _set_of("bits_%s_%d" % [s, i], p + nn * 0.35, 0.6, [["on", func() -> void: FX.visible = true], ["off", func() -> void: FX.visible = false], ["off2", func() -> void: pass]])
			FX.visible = true; X496._cards.visible = true
			await _wait(1.0)

func _cards(on: bool) -> void: X496._cards.visible = on

func _eye(p: Vector3, n: Vector3, d: float) -> Vector3:
	if n.y > 0.8: return p + Vector3(0.6, 0.5, 0.62).normalized() * d
	return p + (n + Vector3(0, 0.25, 0) + n.cross(Vector3.UP) * 0.3).normalized() * d
