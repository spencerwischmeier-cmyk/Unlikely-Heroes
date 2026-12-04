extends Node
## Headless Dodger test (`--dodger-test`): drives Vesk (physics paused, positions set at 60 Hz), the real camera
## rig and Dodger's follow through scripted cases far out in the sky beside test walls, once with the old
## shoulder follow (`--no-dodger-life`) and once with the life layer (scripts/dodger_life.gd), and prints:
##   clip   frames Dodger's body (0.26 m sphere) overlaps level geometry
##   face   frames he is within 0.6 m of Vesk's head
##   occl   frames he sits in the camera's sight line to Vesk's body
##   lens   frames he is within 1 m of the camera (fills the screen)
##   dist   distance to Vesk's head (min / mean / max); corridor vs open mean shows tucking in vs ranging out
##   cost   mean time of one follow step (us)
## then the reactions (fired by hand) and idle look-arounds, and a few PASS/FAIL checks, then quits.
##   godot --headless --path . -- --no-title --no-bots --no-capture --dodger-test
## The test turns the cutscenes off itself (the opening one holds Game.input_locked, which keeps Dodger from idling),
## so --no-cutscenes is optional.

var on := OS.get_cmdline_user_args().has("--dodger-test")
var t := 0.0
var stage := 0
var O := Vector3(-4000, 420, 4000)
var cam: Node3D
var p: CharacterBody3D
var dg: Node
var life: RefCounted
var dt := 1.0 / 60.0
var mode := ""
var res := {}
var tot := {}
var _sq := PhysicsShapeQueryParameters3D.new()
var _ball := SphereShape3D.new()
# per-case
var _n := 0
var _clip := 0
var _face := 0
var _occl := 0
var _lens := 0
var _lmin := INF
var _dmin := INF
var _dmax := 0.0
var _dsum := 0.0
var _us := 0

func _ready() -> void:
	if not on:
		set_physics_process(false); return
	_ball.radius = 0.26
	_sq.shape = _ball; _sq.collision_mask = 1
	# as with --no-cutscenes: any cutscene that starts finishes at once (installed before us: systems go A-Z)
	var cs: Node = get_parent().get_node_or_null("Cutscenes")
	if cs and cs.get("start_args") is Dictionary: cs.start_args["no-cutscenes"] = true

func _physics_process(delta: float) -> void:
	t += delta
	if stage == 0:
		if t < 1.5 or Game.player == null or Game.cam == null or Game.main.get_node_or_null("Dodger") == null: return
		p = Game.player; cam = Game.cam; dg = Game.main.get_node("Dodger")
		if dg.drone == null or not dg.drone.is_inside_tree(): return
		# a cutscene that got going anyway is skipped; whatever still holds the input lock after that gets 6 s,
		# then the test lets go of it itself (a locked Dodger never idles, so the look-around check would fail)
		var cs: Node = Game.main.get_node_or_null("Cutscenes")
		if cs and cs.get("playing") != "" and cs.has_method("_skip"):
			if not cs.get("skipping"): cs._skip()
			return
		if Game.input_locked:
			if t < 7.5: return
			print("[dodger-test] input was still locked at %.1f s: unlocking it for the test" % t)
			Game.input_locked = false
		if dg.get("drone") == null or not dg.has_method("_follow"): print("[dodger-test] FAIL no Dodger"); get_tree().quit(1); return
		p.set_physics_process(false)
		dg.set_process(false)
		dg.state = "follow"
		life = dg.life
		if life == null: life = preload("res://scripts/dodger_life.gd").new(dg)
		_sq.exclude = [p.get_rid()]
		_build()
		stage = 1
		return
	if stage == 1:
		stage = 2
		return
	if stage == 2:
		for m in [false, true]:
			mode = "on" if m else "off"
			dg.life = life if m else null
			if not m: life.rest()
			_run_all()
		_reactions()
		_report()
		stage = 3
		get_tree().quit()

func _box(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new(); b.collision_layer = 1
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh
	b.add_child(cs); add_child(b); b.global_position = O + at

func _build() -> void:
	# floors (Vesk's own physics is off, so these are only for looks and the camera's ground ray)
	for x in [0.0, 60.0, 120.0, 180.0, 240.0]: _box(Vector3(x, -0.5, 15), Vector3(30, 1, 60))
	# corridor: 2.2 m wide, 3.2 m ceiling, 30 m long (x = 60)
	_box(Vector3(60 - 1.35, 1.6, 15), Vector3(0.5, 3.2, 30))
	_box(Vector3(60 + 1.35, 1.6, 15), Vector3(0.5, 3.2, 30))
	_box(Vector3(60, 3.45, 15), Vector3(3.2, 0.5, 30))
	# a wall along his camera-right side, 0.9 m away (x = 120; camera yaw 0 -> right is -x)
	_box(Vector3(120 - 1.15, 2.0, 15), Vector3(0.5, 4.0, 30))
	# a low overhang: 2.45 m clearance for 12 m (x = 180)
	_box(Vector3(180, 2.7, 15), Vector3(6, 0.5, 12))
	# a wall right behind Vesk, so the camera pulls in close (x = 300)
	_box(Vector3(300, 2.0, -1.6), Vector3(8, 4.0, 0.5))
	# a pillar forest the camera swings round (x = 240)
	for i in 6:
		var a := TAU * i / 6.0
		_box(Vector3(240 + sin(a) * 2.2, 2.0, cos(a) * 2.2), Vector3(0.4, 4.0, 0.4))

func _reset(at: Vector3, yaw: float) -> void:
	cam.yaw = yaw; cam.pitch = -0.08; cam.look_idle = 0.0; cam.shake = 0.0; cam.kick = 0.0
	cam.lead = Vector3.ZERO; cam.dip = 0.0; cam.slide_drop = 0.0; cam.fov_kick = 0.0
	p.global_position = O + at; p.velocity = Vector3.ZERO; p.grounded = true; p.riding = false; p.face_yaw = yaw
	p.aim_hold = 0.0; p.using_pad = false; p.cam_hold = 0.0; p.vis_off = Vector3.ZERO; p.land_t = 0.0; p.sliding = false
	cam.snap(p)
	var right := Vector3(-cos(yaw), 0, sin(yaw))
	dg.drone.global_position = p.global_position + Vector3(0, 1.9, 0) + right * 0.85
	dg.vel = Vector3.ZERO; dg.zip_t = 0.0
	if life:
		life.idle_t = 0.0; life.poi_on = false; life.poi_k = 0.0; life.hide_t = 0.0; life.hide_k = 0.0; life.reach = 0.7
		life.side = 1.0; life.side_w = 1.0
	for i in 40: _step(at, Vector3.ZERO, yaw, false)
	_n = 0; _clip = 0; _face = 0; _occl = 0; _lens = 0; _lmin = INF; _dmin = INF; _dmax = 0.0; _dsum = 0.0; _us = 0

func _step(pos: Vector3, vel: Vector3, cam_yaw = null, count := true) -> void:
	p.global_position = O + pos; p.velocity = vel; p.grounded = true
	if Vector2(vel.x, vel.z).length() > 0.3: p.face_yaw = atan2(vel.x, vel.z)
	if cam_yaw != null: cam.yaw = cam_yaw
	cam.update(dt, p)
	var c: Camera3D = cam.camera
	c.global_position = cam.pitch_node.global_transform * Vector3(0, 0, cam.arm.spring_length)
	var t0 := Time.get_ticks_usec()
	dg._follow(dt)
	_us += Time.get_ticks_usec() - t0
	if not count: return
	_n += 1
	var dp: Vector3 = dg.drone.global_position
	var head := p.global_position + Vector3(0, 1.55, 0)
	var dd := dp.distance_to(head)
	_dmin = minf(_dmin, dd); _dmax = maxf(_dmax, dd); _dsum += dd
	if dd < 0.6: _face += 1
	if dp.distance_to(c.global_position) < 1.0: _lens += 1
	_lmin = minf(_lmin, dp.distance_to(c.global_position))
	_sq.transform = Transform3D(Basis(), dp)
	if not p.get_world_3d().direct_space_state.intersect_shape(_sq, 1).is_empty(): _clip += 1
	# in the camera's sight line to Vesk's body: within his silhouette's width (~0.3 m) of a line from the
	# lens to his hips, chest or head, and between the lens and him
	var cp := c.global_position
	for hy in [0.5, 1.1, 1.6]:
		var v := p.global_position + Vector3(0, hy, 0)
		var s := v - cp
		var u := clampf((dp - cp).dot(s) / s.length_squared(), 0.0, 1.0)
		if u > 0.02 and u < 0.97 and dp.distance_to(cp + s * u) < 0.26 + 0.3 * u:
			_occl += 1; break

func _put(k: String) -> void:
	if not res.has(k): res[k] = {}
	res[k][mode] = "clip %3d  face %3d  occl %3d  lens %3d (closest %.2f m)  dist %.2f / %.2f / %.2f m  cost %.0f us" % [_clip, _face, _occl, _lens, _lmin,
		_dmin, _dsum / maxf(1, _n), _dmax, float(_us) / maxf(1, _n)]
	if not tot.has(mode): tot[mode] = {clip = 0, face = 0, occl = 0, lens = 0, frames = 0, dmin = INF, dmax = 0.0, us = 0}
	var T: Dictionary = tot[mode]
	T.clip += _clip; T.face += _face; T.lens += _lens; T.occl += _occl; T.frames += _n; T.us += _us
	T.dmin = minf(T.dmin, _dmin); T.dmax = maxf(T.dmax, _dmax)
	T[k + "_mean"] = _dsum / maxf(1, _n)

func _run_all() -> void:
	# open: run, turn, stop, stand 6 s
	_reset(Vector3(0, 0, 0), 0.0)
	var x := Vector3.ZERO
	for i in 600:
		var v := Vector3(0, 0, 9) if i < 90 else (Vector3(9, 0, 0) if i < 180 else Vector3.ZERO)
		x += v * dt; _step(x, v)
	_put("open")
	# corridor
	_reset(Vector3(60, 0, -4), 0.0)
	x = Vector3(60, 0, -4)
	for i in 300:
		var v := Vector3(0, 0, 6)
		x += v * dt; _step(x, v)
	_put("corridor")
	# wall close on the camera-right side
	_reset(Vector3(120, 0, 0), 0.0)
	x = Vector3(120, 0, 0)
	for i in 300:
		var v := Vector3(0, 0, 4)
		x += v * dt; _step(x, v)
	_put("wall")
	# low overhang (2.45 m clearance)
	_reset(Vector3(180, 0, 4), 0.0)
	x = Vector3(180, 0, 4)
	for i in 300:
		var v := Vector3(0, 0, 3)
		x += v * dt; _step(x, v)
	_put("overhang")
	# runs back toward the camera, then turns and strafes
	_reset(Vector3(0, 0, 40), 0.0)
	x = Vector3(0, 0, 40)
	for i in 240:
		var v := Vector3(0, 0, -7) if i < 120 else Vector3(6, 0, 0)
		x += v * dt; _step(x, v)
	_put("toward")
	# the camera swings a full turn round Vesk standing among pillars
	_reset(Vector3(240, 0, 0), 0.0)
	for i in 300:
		_step(Vector3(240, 0, 0), Vector3.ZERO, TAU * i / 300.0)
	_put("orbit")
	# backed up to a wall: the camera is pulled in close; stand, then sidestep along it
	_reset(Vector3(300, 0, 0), 0.0)
	x = Vector3(300, 0, 0)
	for i in 300:
		var v := Vector3.ZERO if i < 150 else Vector3(-2.5, 0, 0)
		x += v * dt; _step(x, v)
	_put("backwall")

func _reactions() -> void:
	_reset(Vector3(0, 0, 0), 0.0)
	life.stats.clear()
	var x := Vector3.ZERO
	p.perfect_n += 1
	_step(x, Vector3.ZERO)
	for i in 50: _step(x, Vector3.ZERO)
	life.react("hop"); for i in 50: _step(x, Vector3.ZERO)
	life.react("flinch"); for i in 50: _step(x, Vector3.ZERO)
	life.react("spin"); for i in 80: _step(x, Vector3.ZERO)
	life.react("cheer"); for i in 100: _step(x, Vector3.ZERO)
	var hide_d := 0.0
	life.hide(O + Vector3(0, 0, 12), 2.4)
	for i in 120:
		_step(x, Vector3.ZERO)
		if i == 90:
			# behind Vesk (relative to the threat) by now?
			var to_t := (O + Vector3(0, 0, 12)) - p.global_position
			hide_d = (dg.drone.global_position - p.global_position).dot(to_t.normalized())
	for i in 300: _step(x, Vector3.ZERO)
	# idle: 20 s of standing (no shops/landmarks out here: glances around and at Vesk)
	var looks0 := int(life.stats.get("look", 0))
	for i in 1200: _step(x, Vector3.ZERO)
	res["_react"] = life.stats.duplicate()
	res["_hide_d"] = hide_d
	res["_looks"] = int(life.stats.get("look", 0)) - looks0

func _report() -> void:
	for k in res:
		if k.begins_with("_"): continue
		print("[dodger-test] %-9s off: %s" % [k, res[k].get("off", "-")])
		print("[dodger-test] %-9s on : %s" % [k, res[k].get("on", "-")])
	for m in ["off", "on"]:
		var T: Dictionary = tot[m]
		print("[dodger-test] TOTAL %-3s  frames %d  clip %d  face %d  lens %d  occl %d (%.1f%%)  dist %.2f-%.2f m  corridor mean %.2f  open mean %.2f  cost %.0f us" % [m,
			T.frames, T.clip, T.face, T.lens, T.occl, 100.0 * T.occl / maxf(1, T.frames), T.dmin, T.dmax, T.corridor_mean, T.open_mean, float(T.us) / maxf(1, T.frames)])
	print("[dodger-test] reactions fired: %s" % str(res["_react"]))
	print("[dodger-test] hide: %.2f m on Vesk's far side from the threat; idle look-arounds in 20 s: %d" % [res["_hide_d"], res["_looks"]])
	var a: Dictionary = tot.off
	var b: Dictionary = tot.on
	var checks := [
		["no wall clipping with life on", b.clip == 0],
		["clipping not worse than before", b.clip <= a.clip],
		["never in Vesk's face", b.face == 0],
		["never fills the lens (within 1 m of the camera)", b.lens == 0],
		["occludes Vesk under a fifth as often as before", b.occl <= a.occl * 0.2],
		["tucks in in the corridor (mean dist below open)", b.corridor_mean < b.open_mean - 0.1],
		["hides behind Vesk from a big bot", res["_hide_d"] < -0.2],
		["looks around while idle (>= 3 in 20 s)", res["_looks"] >= 3],
		["follow step under 150 us", float(b.us) / maxf(1, b.frames) < 150.0],
	]
	var fails := 0
	for c in checks:
		print("[dodger-test] %s %s" % ["PASS" if c[1] else "FAIL", c[0]])
		if not c[1]: fails += 1
	print("[dodger-test] summary: %d/%d checks pass" % [checks.size() - fails, checks.size()])
