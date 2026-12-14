extends Node
## cpfeel404 logger (`--cpfeel404-log=<tsv>`, `--cpfeel404-tag=`): every checkpoint touch and every knockout / fall respawn, in any run
## (story-auto for checkpoints; respawn323's forced deaths: --respawn323-probe --enemy-test=zone --story-from=<zone> --et-bot).
## Rows (tab separated):
##   cp    checkpoint index, first touch or again (and seconds since its last cue), fight on (story fight zone running with live bots),
##         a voice line playing, the cue sound heard, the HUD "saved" chip shown, the save written
##   resp  kind (ko / fall), seconds down -> black, black hold, down -> control, fade alpha at control, camera: angle from the way on
##         (the live fight's middle in a fight, else the objective / wayfinding goal), wall ahead (m, chest ray along the camera), camera
##         pulled in (m shorter than before the death), music track/position before -> after, restart from the top, longest music
##         silence and longest ambience silence in the 3 s after control (bus peaks), HUD hull/objective right at control, things
##         in view that popped in or jumped in the 2 s after the picture came back.
## A SUMMARY row ends the file (rewritten every 5 s).
var out := ""
var tag := "x"
var rows: Array = []
var _sum := { cp = 0, cp_again = 0, cp_fight = 0, cp_talk = 0, cp_nosnd = 0, resp = 0, ko = 0, fall = 0, nofade = 0, wall = 0, away = 0,
	restart = 0, mus_gap = 0, amb_gap = 0, hud_wrong = 0, pops = 0 }
var _cp_last := {}        # checkpoint index -> msec of its last cue
var _flush_t := 0.0
var _ko: Node = null
var _cur := {}            # the respawn being watched
var _geo: Array = []      # GeometryInstance3D in the level (built once)
var _boom0 := 0.0
var _snd_seen := {}
var DBG := OS.get_cmdline_user_args().has("--cpfeel404-debug")
var HITCH := OS.get_cmdline_user_args().has("--cpfeel404-hitch")

func _ready() -> void:
	process_priority = 450
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cpfeel404-log="): out = a.substr(16)
		elif a.begins_with("--cpfeel404-tag="): tag = a.substr(16)
	Game.checkpoint_reached.connect(_on_cp)
	Game.player_downed.connect(func(): _start("ko"))
	Game.player_fell.connect(func(): _start("fall"))
	if OS.get_cmdline_user_args().has("--cpfeel404-drive=cp"): _drive_cp.call_deferred()

## checkpoint driver: Vesk is set down on every checkpoint in turn, then back through them in reverse (a player going back
## for a find), 1.2 s on each; the cp rows show which touches cue again
func _drive_cp() -> void:
	for i in 240: await get_tree().process_frame
	var pl = Game.player
	var cps: Array = Game.level.checkpoints
	var order: Array = []
	for i in cps.size(): order.append(i)
	var back := order.duplicate(); back.reverse()
	for i in order + back:
		var c: Dictionary = cps[i]
		pl.global_position = (c.pos as Vector3) + Vector3(0, 0.4, 0); pl.velocity = Vector3.ZERO
		preload("res://scripts/level/afk301/afk301.gd").last_input = preload("res://scripts/level/afk301/afk301.gd").now()
		var t := 0.0
		while t < 1.2:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
	print("[cpfeel404] cp drive done, %d touches" % (order.size() * 2))
	_flush()
	get_tree().quit(0)

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _row(a: Array) -> void:
	var s: Array = [a[0], tag]
	for i in range(1, a.size()): s.append(str(a[i]))
	rows.append("\t".join(s))

func _fight_on() -> bool:
	var st = Game.story
	if st == null or not st.get("active"): return false
	for b in st.get("alive"):
		if is_instance_valid(b) and not b.get("dead"): return true
	return false

func _cp_index(p: Vector3) -> int:
	var best := -1; var bd := 1e9
	for i in Game.level.checkpoints.size():
		var d: float = (Game.level.checkpoints[i].pos as Vector3).distance_to(p)
		if d < bd: bd = d; best = i
	return best

func _cue_heard(key: String) -> bool:
	for p in Snd.pool:
		if p.playing and str(p.get_meta("n", "")) == key and p.get_playback_position() < 0.25: return true
	return false

# ---------------------------------------------------------------- checkpoints
func _on_cp(p: Vector3) -> void:
	var i := _cp_index(p)
	var now := Time.get_ticks_msec()
	var again := _cp_last.has(i)
	var gap := (now - int(_cp_last.get(i, now))) / 1000.0
	_cp_last[i] = now
	var fight := _fight_on(); var talk := Snd.talking()
	var save0 := int(Game.data.get("_cp404_saves", 0))
	await get_tree().process_frame
	await get_tree().process_frame
	var heard := _cue_heard("checkpoint")
	var chip: bool = Game.hud != null and float(Game.hud.get("save_t")) > 0.0
	_sum.cp += 1
	if again: _sum.cp_again += 1
	if fight: _sum.cp_fight += 1
	if talk: _sum.cp_talk += 1
	if not heard: _sum.cp_nosnd += 1
	_row(["cp", i, "again" if again else "first", "%.1f" % gap, int(fight), int(talk), int(heard), int(chip), "%.0f,%.0f,%.0f" % [p.x, p.y, p.z]])

# ---------------------------------------------------------------- respawns
func _start(kind: String) -> void:
	if not _cur.is_empty() and kind == "fall" and _cur.kind == "ko": return
	if _ko == null: _ko = Game.main.get_node_or_null("Knockout") if Game.main else null
	_cur = { kind = kind, t0 = _now(), black = -1.0, black_end = -1.0, ctrl = -1.0, a_ctrl = -1.0, music0 = _music(), boom0 = _boom(),
		amax = 0.0, mus_sil = 0.0, mus_run = 0.0, amb_sil = 0.0, amb_run = 0.0, vis = {}, pops = 0, jumps = 0, watch = -1.0, done = false }
	if kind == "fall": _cur.ctrl = _now()   # a fall puts him back at once
	# what is near the checkpoint he will come back to, to watch for pop-in
	if _geo.is_empty(): _geo = _all_geo()
	if DBG: print("[cpfeel404] start %s ko=%s" % [kind, _ko])

func _all_geo() -> Array:
	var a: Array = []
	var stack: Array = [Game.level]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GeometryInstance3D: a.append(n)
		stack.append_array(n.get_children())
	return a

func _alpha() -> float:
	if _ko == null or not is_instance_valid(_ko): return 0.0
	var f = _ko.get("fade")
	return float((f as ColorRect).color.a) if f is ColorRect else 0.0

func _boom() -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null or Game.player == null: return 0.0
	return cam.global_position.distance_to(Game.player.global_position + Vector3(0, 1.2, 0))

func _music() -> Dictionary:
	var tr: String = Snd.track
	var pos := -1.0
	if Snd.tracks.has(tr):
		var p = Snd.tracks[tr].get("p")
		if p is AudioStreamPlayer and (p as AudioStreamPlayer).playing: pos = (p as AudioStreamPlayer).get_playback_position()
	return { track = tr, pos = pos }

func _peak(bus: String) -> float:
	var i := AudioServer.get_bus_index(bus)
	if i < 0: return 0.0
	return maxf(AudioServer.get_bus_peak_volume_left_db(i, 0), AudioServer.get_bus_peak_volume_right_db(i, 0))

## the way on from where he stands: the live fight's middle, else the objective
func _way(p: Vector3) -> Variant:
	var st = Game.story
	if _fight_on():
		var c := Vector3.ZERO; var n := 0
		for b in st.get("alive"):
			if is_instance_valid(b) and not b.get("dead"): c += (b as Node3D).global_position; n += 1
		if n > 0: return c / n
	var wf: Node = Game.main.get_node_or_null("Wayfinding") if Game.main else null
	if wf and wf.has_method("target"):
		var t = wf.target()
		if t != null: return t
	if Game.hud and Game.hud.has_method("_objective_world"): return Game.hud._objective_world()
	return null

func _process(dt: float) -> void:
	_flush_t += dt
	if _flush_t > 5.0: _flush_t = 0.0; _flush()
	if _cur.is_empty() or _cur.done: return
	var now := _now()
	var a := _alpha()
	if DBG and Engine.get_process_frames() % 10 == 0: print("[cpfeel404] t %.2f a %.2f locked %s busy %s paused %s ts %.2f" % [now - float(_cur.t0), a, Game.input_locked, _ko.get("busy") if _ko else "-", get_tree().paused, Engine.time_scale])
	_cur.amax = maxf(float(_cur.amax), a)
	if a >= 0.99 and float(_cur.black) < 0.0: _cur.black = now
	if float(_cur.black) >= 0.0 and a < 0.99 and float(_cur.black_end) < 0.0: _cur.black_end = now
	# `--cpfeel404-hitch`: one 400 ms frame 0.25 s into the fade-in (a load / shader hitch on a real PC), to test knockout.gd
	if HITCH and float(_cur.black_end) >= 0.0 and now - float(_cur.black_end) > 0.25 and not _cur.has("hitched"):
		_cur.hitched = true; OS.delay_msec(400)
	if float(_cur.ctrl) < 0.0 and float(_cur.black) >= 0.0 and not Game.input_locked: _cur.ctrl = now
	if float(_cur.ctrl) < 0.0 and now - float(_cur.t0) > 4.0 and not Game.input_locked: _cur.ctrl = now   # never went black
	if float(_cur.ctrl) >= 0.0 and not _cur.has("at_ctrl"): _at_ctrl()
	if not _cur.has("at_ctrl"): return
	var since := now - float(_cur.ctrl)
	# silences (bus peaks below -60 dB) in the 3 s after control
	if since <= 3.0:
		var m := _peak("Music"); var am := _peak("Ambience") if AudioServer.get_bus_index("Ambience") >= 0 else _peak("Amb")
		_cur.mus_run = float(_cur.mus_run) + dt if m < -60.0 else 0.0; _cur.mus_sil = maxf(float(_cur.mus_sil), float(_cur.mus_run))
		_cur.amb_run = float(_cur.amb_run) + dt if am < -60.0 else 0.0; _cur.amb_sil = maxf(float(_cur.amb_sil), float(_cur.amb_run))
	# pop-in: things in view that appear, vanish or jump while the picture is back (alpha under 0.5) for 2 s
	# (the list of things near the checkpoint is made while the screen goes black; the watch starts once the picture is
	# fully back, so the logger never adds a long frame during knockout.gd's fade-in)
	if float(_cur.black) >= 0.0 and not _cur.has("near"): _near()
	if a < 0.02 and float(_cur.ctrl) >= 0.0:
		if float(_cur.watch) < 0.0: _cur.watch = now; _snap_vis()
		elif now - float(_cur.watch) <= 2.0: _check_vis()
	if since > 3.0 and float(_cur.watch) >= 0.0 and now - float(_cur.watch) > 2.0: _finish()
	elif since > 8.0: _finish()

## things within 30 m of where he will stand (the respawn point), not bots / shots / effects
func _near() -> void:
	var pp: Vector3 = Game.player.respawn_pos if Game.player else Vector3.ZERO
	var a: Array = []
	for g in _geo:
		if not is_instance_valid(g): continue
		if (g as Node3D).global_position.distance_to(pp) > 30.0: continue
		if _fighty(g): continue
		a.append(g)
	_cur.near = a

func _snap_vis() -> void:
	var cam := get_viewport().get_camera_3d()
	var v := {}
	if cam and Game.player:
		for g in _cur.get("near", []):
			if not is_instance_valid(g): continue
			var gp: Vector3 = (g as Node3D).global_position
			if not cam.is_position_in_frustum(gp): continue
			v[g.get_instance_id()] = [g, (g as GeometryInstance3D).is_visible_in_tree(), gp]
	_cur.vis = v

## bots, the boss, shots, pickups and effects come and go in a fight by design: only the place is watched
func _fighty(g: Node) -> bool:
	var n: Node = g
	while n != null and n != Game.level:
		if n.is_in_group("bots") or n.is_in_group("boss") or n.is_in_group("targets") or n == Game.combat: return true
		var nm := String(n.name)
		if nm.begins_with("FX") or nm.contains("Spark") or nm.contains("Flash") or nm.contains("Muzzle"): return true
		n = n.get_parent()
	return n == null

func _check_vis() -> void:
	for id in _cur.vis:
		var e: Array = _cur.vis[id]
		var g = e[0]
		if not is_instance_valid(g): continue
		var vis: bool = (g as GeometryInstance3D).is_visible_in_tree()
		if vis != bool(e[1]): _cur.pops = int(_cur.pops) + 1; e[1] = vis
		var gp: Vector3 = (g as Node3D).global_position
		if gp.distance_to(e[2]) > 2.0 and vis: _cur.jumps = int(_cur.jumps) + 1
		e[2] = gp

func _at_ctrl() -> void:
	_cur.at_ctrl = true
	_cur.a_ctrl = _alpha()
	var pl = Game.player; var cam := get_viewport().get_camera_3d()
	var fwd := Vector3(sin(float(Game.cam.yaw)), 0, cos(float(Game.cam.yaw))) if Game.cam and "yaw" in Game.cam else Vector3.FORWARD
	var p: Vector3 = pl.global_position
	# view line (1.5 m, about the camera's height): what blocks the picture; low line (1.0 m): rails and crates in front of him
	for hh in [[1.5, "wall"], [1.0, "wall_lo"]]:
		var o := p + Vector3(0, float(hh[0]), 0)
		var q := PhysicsRayQueryParameters3D.create(o, o + fwd * 4.0); q.collision_mask = 1; q.exclude = [pl.get_rid()]
		var h := pl.get_world_3d().direct_space_state.intersect_ray(q)
		_cur[hh[1]] = (h.position as Vector3).distance_to(o) if not h.is_empty() else 9.0
	var w = _way(p)
	_cur.away = -1.0
	if w != null:
		var d: Vector3 = (w as Vector3) - p; d.y = 0.0
		if d.length() > 2.0: _cur.away = rad_to_deg(fwd.angle_to(d.normalized()))
	_cur.boom1 = _boom()
	_cur.music1 = _music()
	var hud = Game.hud
	_cur.hud_ok = hud == null or (int(hud.get("hull")) == int(Game.combat.hull) if Game.combat else true)
	_cur.obj = str(hud.get("obj_text")) if hud else ""

func _finish() -> void:
	_cur.done = true
	var m0: Dictionary = _cur.music0; var m1: Dictionary = _music()
	var restart: bool = m0.track == m1.track and float(m0.pos) > 3.0 and float(m1.pos) >= 0.0 and float(m1.pos) < float(m0.pos) - 2.0 and float(m1.pos) < float(_now() - float(_cur.t0)) + 0.5
	var ctrl_t := float(_cur.ctrl) - float(_cur.t0)
	var black := (float(_cur.black) - float(_cur.t0)) if float(_cur.black) >= 0.0 else -1.0
	var hold := (float(_cur.black_end) - float(_cur.black)) if float(_cur.black_end) >= 0.0 else -1.0
	_sum.resp += 1; _sum[_cur.kind] += 1
	if float(_cur.amax) < 0.5: _sum.nofade += 1
	if float(_cur.wall) < 2.0: _sum.wall += 1
	if float(_cur.away) > 90.0: _sum.away += 1
	if restart: _sum.restart += 1
	if float(_cur.mus_sil) > 0.3: _sum.mus_gap += 1
	if float(_cur.amb_sil) > 0.3: _sum.amb_gap += 1
	if not _cur.hud_ok or str(_cur.obj) == "": _sum.hud_wrong += 1
	_sum.pops += int(_cur.pops) + int(_cur.jumps)
	_row(["resp", _cur.kind, "%.2f" % black, "%.2f" % hold, "%.2f" % ctrl_t, "%.2f" % float(_cur.a_ctrl), "%.2f" % float(_cur.amax),
		"%.0f" % float(_cur.away), "%.1f" % float(_cur.wall), "%.1f" % (float(_cur.boom0) - float(_cur.get("boom1", 0.0))),
		"%s@%.1f" % [m0.track, float(m0.pos)], "%s@%.1f" % [m1.track, float(m1.pos)], int(restart), "%.2f" % float(_cur.mus_sil), "%.2f" % float(_cur.amb_sil),
		int(_cur.hud_ok), str(_cur.obj).left(40), int(_cur.pops), int(_cur.jumps), "%.1f" % float(_cur.get("wall_lo", 9.0))])
	_cur = {}

func _flush() -> void:
	if out == "": return
	var s := rows.duplicate()
	var sm: Array = ["SUMMARY", tag]
	for k in _sum: sm.append("%s=%s" % [k, str(_sum[k])])
	s.append("\t".join(sm))
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(s) + "\n"); f.close()

func _exit_tree() -> void:
	_flush()
