extends Node
## dodger199 dev probe (`--dodger199-probe`, with --no-title --no-cutscenes --no-capture --no-bots --liberate=all --save=<name>):
## Dodger in the calm areas, measured on the real level with the real camera rig. At every checkpoint of the level Vesk is
## played by the walk162 monkey (random stick, jumps, dashes, camera swings) for `--d199-play=` seconds, then stands idle
## for `--d199-idle=` seconds (Dodger's idle drift / orbit / look-arounds), and a checkpoint plus (every other spot) two
## quick finds are signalled. Per frame while Dodger follows:
##   lens    Dodger within 1.0 m of the camera (fills the screen)       near   within 1.7 m (dodger_life's LENS_MIN)
##   occl    Dodger in the camera's sight line to Vesk's body           block  Dodger on screen centre, nearer than Vesk
##   clip    Dodger's body (0.26 m sphere) overlaps level colliders     mesh   Dodger's centre inside a visible mesh's box
##           that has no collider (props drawn without bodies)
## Voice: every line heard (Snd.line_started) with its speaker; Dodger's lines per minute, repeats, lines that start while
## another is still playing. Dodger's body reactions (Dodger.reacted) with times, and how fast he answered a checkpoint/find.
## Prints a table per spot and totals, then quits. Dev only.
const LIFE_LENS := 1.7
var play_s := 14.0
var idle_s := 10.0
var ts := 1.0
var rng := RandomNumberGenerator.new()
var base_hz := int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 120))
var dg: Node
var cur := {}
var rows: Array = []
var lines: Array = []           # [t, id, speaker, secs]
var reacts: Array = []          # [t, kind]
var events: Array = []          # [t, kind]
var on := false
var _sq := PhysicsShapeQueryParameters3D.new()
var _ball := SphereShape3D.new()
var _meshes: Array = []         # [AABB (global), MeshInstance3D] of collider-less visible props near the route
var only := ""
var dbg := OS.get_cmdline_user_args().has("--d199-debug")

func _ready() -> void:
	process_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--d199-play="): play_s = float(a.substr(12))
		elif a.begins_with("--d199-idle="): idle_s = float(a.substr(12))
		elif a.begins_with("--d199-ts="): ts = float(a.substr(10))
		elif a.begins_with("--d199-only="): only = a.substr(12)
	_ball.radius = 0.26
	_sq.shape = _ball; _sq.collision_mask = 1
	Snd.line_started.connect(func(id, sp, _tx):
		var secs := 0.0
		if Snd.has_method("vpath") and ResourceLoader.exists(Snd.vpath(id)): secs = (load(Snd.vpath(id)) as AudioStream).get_length()
		lines.append([_now(), String(id), String(sp), secs]))
	_go.call_deferred()

func _now() -> float: return Time.get_ticks_msec() * 0.001 * 1.0

func _hold(a: String, v: bool) -> void:
	if v and not Input.is_action_pressed(a): Input.action_press(a)
	elif not v and Input.is_action_pressed(a): Input.action_release(a)

func _reset() -> void:
	cur = {n = 0, hid = 0, lens = 0, near = 0, occl = 0, block = 0, clip = 0, mesh = 0, dmin = INF, lmin = INF}

func _physics_process(_dt: float) -> void:
	if not on or dg == null or dg.state != "follow" or Game.input_locked: return
	var dp: Vector3 = dg.drone.global_position
	var sp := get_viewport().world_3d.direct_space_state
	_sq.transform = Transform3D(Basis(), dp)
	_sq.exclude = [Game.player.get_rid()]
	var hits := sp.intersect_shape(_sq, 1)
	if not hits.is_empty():
		cur.clip += 1
		if dbg and cur.clip % 20 == 1: print("[d199-dbg] clip spot ", cur.get("spot_i", 0), " drone ", dp.snapped(Vector3(.01, .01, .01)), " vesk ", Game.player.global_position.snapped(Vector3(.01, .01, .01)), " in ", hits[0].collider, " ", (hits[0].collider as Node).get_path() if hits[0].collider is Node else "")

func _process(_dt: float) -> void:
	if not on or dg == null or dg.state != "follow" or Game.input_locked: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var pl: Node3D = Game.player
	var dp: Vector3 = dg.drone.global_position
	var cp := cam.global_position
	var chest := pl.global_position + Vector3(0, 1.0, 0)
	cur.n += 1
	var lc := dp.distance_to(cp)
	if not (dg.drone as Node3D).is_visible_in_tree():
		cur.hid += 1
		return
	cur.lmin = minf(cur.lmin, lc)
	if lc < 1.0: cur.lens += 1
	if lc < LIFE_LENS: cur.near += 1
	var dh := dp.distance_to(pl.global_position + Vector3(0, 1.55, 0))
	cur.dmin = minf(cur.dmin, dh)
	if dbg and dh < 0.5: print("[d199-dbg] face spot ", cur.get("spot_i", 0), " d ", snappedf(dh, 0.01), " drone ", dp.snapped(Vector3(.01, .01, .01)), " vesk ", pl.global_position.snapped(Vector3(.01, .01, .01)), " zip ", dg.zip_t, " hide ", dg.life.hide_k if dg.life else -1.0, " act ", dg.life.act if dg.life else "")
	if dbg and lc < 1.0 and cur.lens % 15 == 0: print("[d199-dbg] lens spot ", cur.get("spot_i", 0), " d ", snappedf(lc, 0.01), " drone ", dp.snapped(Vector3(.01, .01, .01)), " cam ", cp.snapped(Vector3(.01, .01, .01)), " vesk ", pl.global_position.snapped(Vector3(.01, .01, .01)))
	# sight line camera -> chest
	var seg := chest - cp
	var k := clampf((dp - cp).dot(seg) / seg.length_squared(), 0.0, 1.0)
	if k > 0.02 and k < 0.95 and (cp + seg * k).distance_to(dp) < 0.32: cur.occl += 1
	if not cam.is_position_behind(dp):
		var s := cam.unproject_position(dp)
		var vs := get_viewport().get_visible_rect().size
		var c := s / vs
		if absf(c.x - 0.5) < 0.18 and absf(c.y - 0.5) < 0.22 and lc < cp.distance_to(chest) - 0.5 and lc < 3.0: cur.block += 1
	for m in _meshes:
		if (m[0] as AABB).has_point(dp):
			cur.mesh += 1
			if dbg and cur.mesh % 10 == 1: print("[d199-dbg] mesh spot ", cur.get("spot_i", 0), " in ", (m[1] as Node).get_path(), " box ", m[0])
			break

func _gather_meshes(at: Vector3) -> void:
	_meshes.clear()
	for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not m.is_visible_in_tree() or m.mesh == null: continue
		var ab := m.global_transform * m.get_aabb()
		if ab.get_center().distance_to(at) > 40.0: continue
		var sz := ab.size
		if sz.x < 0.4 or sz.y < 0.4 or sz.z < 0.4 or sz.x > 8.0 or sz.z > 8.0 or sz.y > 8.0: continue      # props, not floors or buildings
		if m.is_ancestor_of(dg.drone) or dg.drone.is_ancestor_of(m) or Game.player.is_ancestor_of(m): continue
		# a prop with a body is covered by `clip`; this counts the ones drawn without one
		var has_body := false
		var n: Node = m
		for i in 4:
			if n == null: break
			for c in n.get_children(): if c is CollisionObject3D: has_body = true
			if n is CollisionObject3D: has_body = true
			n = n.get_parent()
		if has_body: continue
		_meshes.append([ab.grow(-0.1), m])

func _go() -> void:
	while Game.player == null or Game.cam == null or Game.level == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	for i in 300:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	dg = Game.main.get_node_or_null("Dodger")
	if not Game.is_complete("dodger_launch"): Game.complete("dodger_launch")
	dg.state = "follow"
	if dg.has_signal("reacted"): dg.reacted.connect(func(k, _at): reacts.append([_now(), String(k)]))
	var p: CharacterBody3D = Game.player
	Game.input_locked = false
	Engine.time_scale = ts
	Engine.physics_ticks_per_second = roundi(base_hz * ts)
	Engine.max_physics_steps_per_frame = maxi(8, ceili(ts * 6.0))
	var gdt := 1.0 / base_hz
	var cps: Array = Game.level.checkpoints
	var si := 0
	var t_start := _now()
	for cp in cps:
		si += 1
		if only != "" and not str(si) in only.split(","): continue
		var at: Vector3 = cp.pos
		rng.seed = 19900 + si
		var yaw := rng.randf_range(0.0, TAU)
		p.global_position = at + Vector3(0, 0.3, 0); p.velocity = Vector3.ZERO; p.respawn_pos = at; p.face_yaw = yaw; Game.cam.yaw = yaw
		dg.drone.global_position = at + Vector3(0, 2.0, 0)
		for i in 30:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		_gather_meshes(at)
		_reset()
		cur.spot_i = si
		on = true
		var t0 := _now()
		events.append([_now(), "checkpoint"]); Game.checkpoint_reached.emit(at)
		var t := 0.0; var hold_t := 0.0; var jump_t := 0.0; var found := 0
		while t < play_s + idle_s:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
			t += gdt
			if Game.combat: Game.combat.hull = Game.combat.max_hull
			if si % 2 == 0 and found < 2 and t > 3.0 + found * 1.5:
				found += 1
				events.append([_now(), "find"]); Game.collectible_found.emit("washer", "d199_probe_%d_%d" % [si, found])
			if t < play_s:
				hold_t -= gdt
				if hold_t <= 0.0:
					hold_t = rng.randf_range(0.3, 1.6)
					Game.cam.yaw += rng.randf_range(-2.0, 2.0)
					_hold("move_forward", rng.randf() < 0.8); _hold("move_left", rng.randf() < 0.2); _hold("move_right", rng.randf() < 0.2)
					_hold("dash", false)
					if rng.randf() < 0.1: Input.action_press("dash")
				jump_t -= gdt
				if jump_t <= 0.0:
					jump_t = rng.randf_range(0.4, 2.0)
					_hold("jump", false)
					if rng.randf() < 0.35: Input.action_press("jump")
			else:
				for a in ["move_forward", "move_left", "move_right", "dash", "jump"]: _hold(a, false)
				if fmod(t, 3.0) < gdt: Game.cam.yaw += 0.6          # the player looks round while standing
			if p.global_position.y < -25.0: break
		on = false
		cur.spot = si; cur.at = at; cur.secs = _now() - t0
		rows.append(cur.duplicate())
	for a in ["move_forward", "move_left", "move_right", "dash", "jump"]: _hold(a, false)
	Engine.time_scale = 1.0
	_report(_now() - t_start)
	get_tree().quit()

func _report(total: float) -> void:
	var tot := {n = 0, hid = 0, lens = 0, near = 0, occl = 0, block = 0, clip = 0, mesh = 0}
	print("[d199] spot  at                      frames  lens  near  occl  block  clip  mesh  lmin  dmin")
	for r in rows:
		for k in tot: tot[k] += r[k]
		print("[d199] %3d  %-22s %6d %5d %5d %5d %6d %5d %5d %5.2f %5.2f" % [r.spot, str((r.at as Vector3).snapped(Vector3(.1, .1, .1))), r.n, r.lens, r.near, r.occl, r.block, r.clip, r.mesh, r.lmin, r.dmin])
	print("[d199] TOTAL frames %d  lens %d  near %d  occl %d  block %d  clip %d  mesh %d  hidden %d" % [tot.n, tot.lens, tot.near, tot.occl, tot.block, tot.clip, tot.mesh, tot.hid])
	var fx := get_parent().get_node_or_null("Dodger199")
	if fx: print("[d199] dodger199 fixes: ", fx.stats)
	# voice
	var dl: Array = []
	var seen := {}
	var rep := 0
	for l in lines:
		if String(l[2]).to_lower().contains("dodger") or String(l[1]).begins_with("dodger") or (String(l[1]).begins_with("l61_") and String(l[2]).to_lower().contains("dodger")):
			dl.append(l)
			if seen.has(l[1]): rep += 1
			seen[l[1]] = true
	var over := 0
	for i in range(1, lines.size()):
		var prev: Array = lines[i - 1]
		if float(lines[i][0]) < float(prev[0]) + float(prev[3]) - 0.05: over += 1
	print("[d199] voice: %d lines (%d Dodger) in %.0f s real (x%.1f game time): Dodger %.1f/min game time, %d repeats, %d overlapping starts" % [lines.size(), dl.size(), total, ts, dl.size() / maxf(total * ts / 60.0, 0.01), rep, over])
	for l in lines: print("[d199]   line %.1f %s (%s) %.1fs" % [(float(l[0]) - float(lines[0][0])) * ts, l[1], l[2], l[3]])
	# reactions to events
	var kinds := {}
	for r in reacts: kinds[r[1]] = int(kinds.get(r[1], 0)) + 1
	print("[d199] reactions: ", kinds, " over ", events.size(), " events")
	for e in events:
		var ans := "none"
		for r in reacts:
			if float(r[0]) >= float(e[0]) and float(r[0]) < float(e[0]) + 3.0 / ts: ans = "%s +%.1fs" % [r[1], (float(r[0]) - float(e[0])) * ts]; break
		print("[d199]   %s -> %s" % [e[1], ans])
