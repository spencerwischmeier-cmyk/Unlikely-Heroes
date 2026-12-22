extends "res://scripts/level/roam496/roam496_probe.gd"
## voice498 probe: who talks around City Runs, and what lands on top of what. On a copy of a finished save (roam495's `--roam495-make`):
##   `--auto-continue --no-cutscenes --no-capture --save=<copy> --voice498-probe=<mode>[,<mode>..] [--roam496-only=docks,mast]`
##   runs   each course driven with real input twice, from 14 s of standing by the pad to 8 s after the finish
##   off    each course called off half-way by three rollers, which go down one by one from 7 s on; then 10 s of quiet
##   talk   as `off`, with an idle exchange of the pair already going as the run starts (the worst case for stacking)
## Rows: LINE   phase, seconds in the phase, id, priority, seconds between being asked for and starting (stack219's "late")
##       OVER   two voices at once for more than 0.3 s: the two files and for how long
##       SUM    per phase: seconds, lines, seconds of cast talk
const V176 := preload("res://scripts/level/voice176/voice176.gd")
const L61 := preload("res://scripts/systems/lines61.gd")
var modes: Array = []
var phase := "wait"
var phase_t := 0.0
var _seen_rec := 0
var _asked := {}
var _players: Array = []
var _scan := 0.0
var _over := {}
var _sum := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--voice498-probe="): modes = Array(a.get_slice("=", 1).split(","))
		if a.begins_with("--roam496-only="): only = Array(a.get_slice("=", 1).split(","))
	process_physics_priority = -55
	V176.log_on = true
	Snd.line_started.connect(_line)
	_run.call_deferred()

func _row(s: String) -> void: print("[voice498] ", s)

func _sync() -> void:
	while _seen_rec < V176.rec.size():
		var r: Array = V176.rec[_seen_rec]; _seen_rec += 1
		if r[1] == "snd" and r[5]: _asked[r[4]] = float(r[0])
		elif r[1] == "snd": _row("NO\t%s\t%.1f\t%s\tp%d" % [phase, t - phase_t, r[4], r[3]])

func _line(id: String, sp: String, _tx: String) -> void:
	_sync()
	var late := V176.now() - float(_asked.get(id, V176.now()))
	_asked.erase(id)
	_sum_of(phase).lines += 1
	_row("LINE\t%s\t%.1f\t%s\t%s\tp%d\tlate %.1f" % [phase, t - phase_t, id, sp, V176.prio_of(id, false), late])

func _sum_of(p: String) -> Dictionary:
	if not _sum.has(p): _sum[p] = { secs = 0.0, lines = 0, talk = 0.0 }
	return _sum[p]

func _set_phase(p: String) -> void: phase = p; phase_t = t

func _process(dt: float) -> void:
	_sync()
	_scan -= dt
	if _scan <= 0.0:
		_scan = 1.0
		_players = get_tree().root.find_children("*", "AudioStreamPlayer", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false)
	var s := _sum_of(phase); s.secs += dt
	if Snd.voice_player != null and Snd.voice_player.playing: s.talk += dt
	var on: Array = []
	var ear := _pp() if is_instance_valid(Game.player) else Vector3.ZERO
	for p in _players:
		if not is_instance_valid(p) or not p.playing or p.stream == null or not p.stream.resource_path.contains("/audio/voice"): continue
		if p is AudioStreamPlayer3D and p.max_distance > 0.0 and p.global_position.distance_to(ear) > p.max_distance * 0.7: continue
		on.append(p.stream.resource_path.get_file().get_basename())
	on.sort()
	var now := {}
	for i in on.size():
		for j in range(i + 1, on.size()): now[on[i] + " + " + on[j]] = true
	for k in now: _over[k] = float(_over.get(k, 0.0)) + dt
	for k in _over.keys():
		if now.has(k): continue
		if _over[k] > 0.3: _row("OVER\t%s\t%.1f\t%s\t%.1f s" % [phase, t - phase_t, k, _over[k]])
		_over.erase(k)

func _run() -> void:
	var ms := Time.get_ticks_msec()
	while R.inst == null or R.inst.pads.is_empty():
		await get_tree().physics_frame
		if Time.get_ticks_msec() - ms > 900000: _row("the pads never came"); get_tree().quit(); return
	P.inst.bake_now()
	Game.combat.invuln = 9999.0
	for m in modes:
		for r in R.RUNS:
			if not only.is_empty() and not r.id in only: continue
			if m == "runs": await _full(r)
			else: await _called_off(r, m == "talk")
	for p in _sum: _row("SUM\t%s\t%.0f s\t%d lines\t%.0f s cast talk" % [p, _sum[p].secs, _sum[p].lines, _sum[p].talk])
	_row("END"); get_tree().quit()

func _full(r: Dictionary) -> void:
	for k in 2:
		_set_phase("before"); _row("RUN %s %d" % [r.id, k + 1])
		_go((r.pad as Vector3) + Vector3(5, 0.5, 0)); await _wait(14.0)
		_mark_go()
		await _drive(r, R.course(r), k)
		_set_phase("after"); _row("  card %s | %s" % [R.inst.card.get("title", "-"), R.inst.card.get("sub", "-")])
		await _wait(8.0)

## the phase follows the run from here: count, go
func _mark_go() -> void:
	while R.inst.run.is_empty():
		await get_tree().physics_frame
		if t - phase_t > 40.0: return
	_set_phase("run")

func _called_off(r: Dictionary, talk: bool) -> void:
	_set_phase("before"); _row("%s %s" % ["TALK" if talk else "OFF", r.id])
	var pad: Vector3 = (R.inst.pads[r.id].node as Node3D).global_position
	_go(pad + Vector3(2.9, 0.3, 0)); await _wait(10.0)
	if talk:
		L61.inst.quiet_until = 0.0
		for k in L61.inst.chat_ok: L61.inst.chat_ok[k] = 0.0
		L61.say("idle", { "force": true })
		var e := t + 12.0
		while L61.inst.cur.is_empty() and t < e: await get_tree().physics_frame
		_row("  exchange %s" % [L61.inst.cur])
	_go(pad)
	var e2 := t + 8.0
	while R.inst.run.get("phase", "") != "go" and t < e2: await get_tree().physics_frame
	_set_phase("run")
	for i in 2:
		if R.inst.run.is_empty(): break
		_go(R.inst.gates[R.inst.run.next].pos - Vector3(0, 1.0, 0)); await _wait(1.0)
	_set_phase("off")
	var bots: Array = []
	for i in 3: bots.append(Game.main.spawn_bot("roller", _pp() + Vector3(6 - i * 5, 0.5, 6), Rect2()))
	await _wait(0.5)
	_row("  card %s" % R.inst.card.get("title", "-"))
	await _wait(6.5)
	for b in bots:
		if is_instance_valid(b) and not b.get("dead"): b.die(true)
		await _wait(1.5)
	_set_phase("after_off"); await _wait(10.0)
