extends Node
## sitfight493 test (`--sitfight493-test[=<trials>]`, default 3). With `--no-title --no-cutscenes --no-bots` Vesk is put
## in the plaza by the fountain benches; with `--story-auto` the story runs and nobody is moved.
## When someone is settled on a seat or a wall (sitlean373 ph "on") within 40 m of Vesk, in the crowd's active range,
## with no bot near, a roller is dropped 5 m from them (a real bot: main.spawn_bot). Then for 6 s every person who was
## on a seat or wall within 12 m of the drop is followed:
##   UP    got up with sitlean373's stand-up (ph "out", the sl/sit_up clip or the lean push-off)
##   POP   slid off by a take-over instead (ph "pop": 0.25 s under a cower / run clip)
##   STAY  still on the seat or wall 3 s after the drop
##   SNAP  their body (the model node) moved more than 0.25 m in one frame, net of the holder's own walk
##         (run with `--fixed-fps 60` before the `--`: on a slow machine a frame is long enough to trip this)
##   PANIC within 6 s: cowering, or walking off at run speed (4+ m/s), or gone
## The next trial waits 25 s after the last bot is gone. PASS: every trial has someone followed, no POP, STAY or SNAP,
## and everyone followed reaches PANIC.
const SL := preload("res://scripts/level/sitlean373/sitlean373.gd")
const U := preload("res://scripts/level/use371/use371.gd")
const SNAP := 0.25
var trials := 3
var t := 0.0
var crowd: Node
var phase := "wait"
var t0 := 0.0
var quiet_t := 0.0
var moved := false
var follow := {}         # person node id -> { m = model id, last = pos, hold = pos, seen = {ph: true}, panic, snap }
var n_trial := 0
var res: Array = []
var fails := 0
var pops_seen := 0
var bot_ids: Array = []

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sitfight493-test="): trials = maxi(1, a.substr(19).to_int())
	process_mode = Node.PROCESS_MODE_PAUSABLE

func _people() -> Array: return crowd.people if crowd else []

func _process(dt: float) -> void:
	if get_tree().paused: return
	t += dt
	if crowd == null or not is_instance_valid(crowd):
		crowd = U.find_crowd(get_tree()); return
	if SL.inst == null or Game.player == null: return
	if not moved and t > 3.0 and not OS.get_cmdline_user_args().has("--story-auto"):
		moved = true
		Game.player.global_position = Vector3(0, 0.6, 40); Game.player.velocity = Vector3.ZERO
	if t > 900.0: _end(); return
	match phase:
		"wait":
			if t - quiet_t < 15.0 or t < 20.0: return
			var vp: Vector3 = Game.player.global_position
			var n_on := 0
			for p in _people():
				if not p.has("sl") or p.sl.ph != "on" or not p.get("active", true): continue
				n_on += 1
				if (p.pos as Vector3).distance_to(vp) > 40.0: continue
				var calm_here := true
				for b in crowd.bots: if (b as Vector3).distance_to(p.pos) < 30.0: calm_here = false
				if not calm_here: continue
				_drop(p)
				return
			if int(t / 20.0) != int((t - get_process_delta_time()) / 20.0):
				print("[sitfight493-test] waiting at %.0f s: %d settled on seats / walls (active), Vesk (%.0f, %.0f, %.0f), bots %d" % [t, n_on, vp.x, vp.y, vp.z, crowd.bots.size()])
		"watch":
			_watch()
			if t - t0 > 6.0: _close()

func _drop(p: Dictionary) -> void:
	n_trial += 1
	var at: Vector3 = p.pos
	var away: Vector3 = (Game.player.global_position - at); away.y = 0
	away = away.normalized() if away.length() > 0.5 else Vector3.FORWARD
	var pos := at + away * 5.0
	follow.clear()
	for q in _people():
		if not q.has("sl") or (q.pos as Vector3).distance_to(pos) > 12.0: continue
		if q.sl.ph != "on" and q.sl.ph != "in": continue
		var m := (q.node as Node3D).get_child(0) as Node3D
		follow[int(q.node.get_instance_id())] = { m = m.get_instance_id(), last = m.global_position, hold = (q.node as Node3D).global_position,
			seen = {}, panic = false, snap = 0.0, mode = q.sl.mode, up_t = -1.0 }
	var b: Node3D = Game.main.spawn_bot("roller", pos)
	if b: bot_ids.append(b.get_instance_id())
	print("[sitfight493-test] trial %d at %.0f s: roller dropped at (%.1f, %.1f, %.1f), %d people on seats / walls within 12 m" % [n_trial, t, pos.x, pos.y, pos.z, follow.size()])
	phase = "watch"; t0 = t

func _watch() -> void:
	for q in _people():
		var id: int = int(q.node.get_instance_id())
		if not follow.has(id): continue
		var f: Dictionary = follow[id]
		if q.has("sl"):
			f.seen[q.sl.ph] = true
			if q.sl.ph == "out" and float(f.up_t) < 0.0: f.up_t = t - t0
		if t - t0 > 3.0 and q.has("sl") and (q.sl.ph == "on" or q.sl.ph == "in"): f.seen["stay"] = true
		if q.state == "cower" or q.state == "gone" or (q.state == "walk" and float(q.get("speed", 0.0)) >= 4.0): f.panic = true
		var m := instance_from_id(int(f.m)) as Node3D
		if m == null: continue
		var hp: Vector3 = (q.node as Node3D).global_position
		var d: float = maxf(0.0, (f.last as Vector3).distance_to(m.global_position) - (f.hold as Vector3).distance_to(hp))
		if d > SNAP:
			print("[sitfight493-test]   snap %.2f m at +%.2f s: ph %s state %s anim %s holder moved %.2f, body (%.2f, %.2f, %.2f) local (%.2f, %.2f, %.2f)" % [d, t - t0, q.sl.ph if q.has("sl") else "-", q.state, q.get("anim", ""), (f.hold as Vector3).distance_to(hp), m.global_position.x, m.global_position.y, m.global_position.z, m.position.x, m.position.y, m.position.z])
		f.snap = maxf(float(f.snap), d)
		f.last = m.global_position; f.hold = hp

func _close() -> void:
	var n_up := 0; var n_pop := 0; var n_stay := 0; var n_snap := 0; var n_panic := 0; var worst := 0.0; var up_ts: Array = []
	for id in follow.keys():
		var f: Dictionary = follow[id]
		if f.seen.has("out"): n_up += 1; up_ts.append("%.2f" % float(f.up_t))
		if f.seen.has("pop"): n_pop += 1
		if f.seen.has("stay"): n_stay += 1
		if float(f.snap) > SNAP: n_snap += 1
		if f.panic: n_panic += 1
		worst = maxf(worst, float(f.snap))
	var ok := follow.size() > 0 and n_pop == 0 and n_stay == 0 and n_snap == 0 and n_panic == follow.size()
	if not ok: fails += 1
	print("[sitfight493-test] trial %d %s: followed %d, UP %d (after %s s), POP %d, STAY %d, SNAP %d (worst %.3f m/frame), PANIC %d" % [n_trial, "PASS" if ok else "FAIL", follow.size(), n_up, ",".join(up_ts), n_pop, n_stay, n_snap, worst, n_panic])
	res.append(ok)
	if n_pop > 0:
		for q in SL.inst.pops: if float(q[0]) >= SL.inst.t - (t - t0) - 0.1: print("[sitfight493-test]   pop: %s" % str(q))
	pops_seen += n_pop
	for bid in bot_ids:     # the roller goes again (no fight is left running for the next trial)
		var b := instance_from_id(bid) as Node
		if b and is_instance_valid(b) and not b.is_in_group("dead"): (b.call("die") if b.has_method("die") else b.queue_free())
	bot_ids.clear()
	quiet_t = t
	phase = "wait"
	if n_trial >= trials: _end()

func _end() -> void:
	print("[sitfight493-test] %s (%d of %d trials failed, %d run) sitfight493 %s, stats %s" % ["ALL PASS" if fails == 0 and n_trial >= trials else "FAILED", fails, trials, n_trial, "on" if preload("res://scripts/level/sitfight493/sitfight493.gd").ON else "off", str(preload("res://scripts/level/sitfight493/sitfight493.gd").stats)])
	get_tree().quit(0 if fails == 0 and n_trial >= trials else 1)
