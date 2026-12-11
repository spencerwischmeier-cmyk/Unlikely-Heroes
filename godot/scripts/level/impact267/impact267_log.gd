extends Node
## impact267: what every hit gives (`--impact267-log[=out]`, `--impact267-secs=N` quits after N s).
## Per hit (Game.bot_hit): the bot kind, what hit it (combat.src for wrench / finisher / slam, else the weapon in
## hand), damage, kill; and the feedback in that physics frame and the next two: hit-stop requested (FX.stop), camera
## shake requested (FX.shake), rumble a pad would feel (Pad.rumble), sounds started (Snd pools), and whether the bot
## flashed. Over-stacking: each freeze (Engine.time_scale held low) and how long it really lasted, freeze time in any
## 1 s, the camera's shake peaks and the rumble calls per second.
## Summary per source x kind at the end (and every 10 s, so a timeout still leaves one).

const I267 := preload("res://scripts/level/impact267/impact267.gd")
var out := "/tmp/impact267.txt"
var secs := 0.0
var t := 0.0
var hits := []         # {f, t, kind, src, amt, kill, flash}
var frames := {}       # physics frame -> {stop:[], shake:[], rumble:[], snd:[]}
var freezes := []      # [start t, real s]
var _frz := -1.0
var _frz_t0 := 0.0
var shake_peaks := []  # [t, peak]
var _sh_prev := 0.0
var _sh_rise := false
var _seen_p := {}
var _write_t := 0.0
var lines := []

func _ready() -> void:
	process_priority = 1000
	process_physics_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--impact267-log="): out = a.get_slice("=", 1)
		elif a.begins_with("--impact267-secs="): secs = float(a.get_slice("=", 1))
	I267.logger = self
	Game.bot_hit.connect(_on_hit)
	print("[impact267] logging to %s (fix %s)" % [out, "off" if I267.off else "on"])

func _exit_tree() -> void:
	I267.logger = null
	_write()

func _fr() -> Dictionary:
	var f := Engine.get_physics_frames()
	if not frames.has(f): frames[f] = { stop = [], shake = [], rumble = [], snd = [] }
	return frames[f]

func on_stop(asked: float, given: float) -> void: _fr().stop.append([asked, given])
func on_shake(asked: float, given: float) -> void: _fr().shake.append([asked, given])
func on_rumble(w: float, s: float, d: float) -> void: _fr().rumble.append([w, s, d])

func _kind(b: Node) -> String:
	if b.is_in_group("boss"): return "crane"
	var s: Script = b.get_script()
	var f := s.resource_path.get_file().get_basename() if s else "?"
	match f:
		"enemy_roller": return "plated" if b.get("plated") == true else "roller"
		"enemy_hornet": return "hornet"
		"enemy_crew_roller": return "riveter"
		"enemy_chief": return "chief"
	return f.trim_prefix("enemy_")

func _src() -> String:
	var c = Game.combat
	if c == null: return "?"
	var s := String(c.get("src")) if c.get("src") != null else ""
	if s != "": return s
	return "other:" + String(c.current)

func _on_hit(bot: Node, amount: float) -> void:
	if not is_instance_valid(bot): return
	_fr()
	hits.append({ f = Engine.get_physics_frames(), t = t, kind = _kind(bot), src = _src(), amt = amount,
		kill = bot.get("hp") != null and float(bot.get("hp")) - amount <= 0.0, bot = bot })

var frozen_steps := 0
var slow_steps := 0
func _physics_process(_dt: float) -> void:
	if Engine.time_scale < 0.1: frozen_steps += 1
	elif Engine.time_scale < 0.99: slow_steps += 1
	# sounds that started this frame (both Snd pools)
	for arr in [Snd.get("pool"), Snd.get("pool3")]:
		if arr == null: continue
		for pl in arr:
			var pid: int = pl.get_instance_id()
			var on: bool = pl.playing and pl.get_playback_position() < 0.06
			if on and not _seen_p.get(pid, false): _fr().snd.append(String(pl.get_meta("n", "?")))
			_seen_p[pid] = on

var _scale_prev := 1.0
var _ran_frozen := false
func _process(dt: float) -> void:
	var real := dt / maxf(_scale_prev, 0.01)     # dt ran at the scale set last frame (main.gd sets it before us)
	_scale_prev = Engine.time_scale
	t += real
	# freezes: hit-stop holds time_scale at 0.06 (main.gd)
	if _ran_frozen:
		if _frz < 0.0: _frz = 0.0; _frz_t0 = t
		_frz += real
	elif _frz >= 0.0:
		freezes.append([_frz_t0, _frz]); _frz = -1.0
	_ran_frozen = Engine.time_scale < 0.1      # the next frame runs frozen
	var cam = Game.cam
	if cam and "shake" in cam:
		var s: float = cam.shake
		if s > _sh_prev + 0.01: _sh_rise = true
		elif _sh_rise and s < _sh_prev: shake_peaks.append([t, _sh_prev]); _sh_rise = false
		_sh_prev = s
	_write_t += real
	if _write_t > 10.0: _write_t = 0.0; _write()
	if secs > 0.0 and t > secs: _write(); get_tree().quit()

func _feedback(f: int) -> Dictionary:
	var r := { stop = 0.0, nstop = 0, shake = 0.0, nshake = 0, rumble = 0.0, nrumble = 0, snd = [] }
	for k in 3:
		var e: Dictionary = frames.get(f + k, {})
		if e.is_empty(): continue
		for s in e.stop: r.stop = maxf(r.stop, s[1]); r.nstop += 1
		for s in e.shake: r.shake = maxf(r.shake, s[1]); r.nshake += 1
		for s in e.rumble: r.rumble = maxf(r.rumble, s[1]); r.nrumble += 1
		r.snd += e.snd
	return r

func _write() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null: return
	f.store_line("# impact267 log  t %.0f s  fix %s  hits %d" % [t, "off" if I267.off else "on", hits.size()])
	# per source x kind, light hits and kills apart
	var agg := {}
	var by_frame := {}
	for h in hits: by_frame[h.f] = int(by_frame.get(h.f, 0)) + 1
	for h in hits:
		var fb := _feedback(h.f)
		var key := "%s|%s|%s" % [h.src, h.kind, "kill" if h.kill else "hit"]
		if not agg.has(key): agg[key] = { n = 0, stop = 0.0, maxstop = 0.0, shake = 0.0, maxshake = 0.0, nsnd = 0, weightless = 0, multi = 0, amt = 0.0, rum = 0.0 }
		var a: Dictionary = agg[key]
		a.n += 1; a.stop += fb.stop; a.maxstop = maxf(a.maxstop, fb.stop); a.shake += fb.shake; a.maxshake = maxf(a.maxshake, fb.shake)
		a.nsnd += fb.snd.size(); a.amt += h.amt; a.rum += fb.rumble
		if fb.stop <= 0.0 and fb.shake <= 0.0: a.weightless += 1
		if int(by_frame[h.f]) > 1: a.multi += 1
	f.store_line("## source\tkind\thit/kill\tn\tdmg\tstop ms avg/max\tshake avg/max\trumble avg\tsounds/hit\tno stop+no shake\tin multi-hit frames")
	var ks := agg.keys(); ks.sort()
	for k in ks:
		var a: Dictionary = agg[k]
		var p: PackedStringArray = k.split("|")
		f.store_line("T\t%s\t%s\t%s\t%d\t%.1f\t%.0f/%.0f\t%.2f/%.2f\t%.2f\t%.1f\t%d%%\t%d%%" % [p[0], p[1], p[2], a.n, a.amt / a.n, 1000.0 * a.stop / a.n, 1000.0 * a.maxstop,
			a.shake / a.n, a.maxshake, a.rum / a.n, float(a.nsnd) / a.n, int(100.0 * a.weightless / a.n), int(100.0 * a.multi / a.n)])
	# over-stacking
	var fr_max := 0.0; var fr_sum := 0.0
	for z in freezes: fr_max = maxf(fr_max, z[1]); fr_sum += z[1]
	var worst_win := 0.0
	for i in freezes.size():
		var s := 0.0
		for j in range(i, freezes.size()):
			if freezes[j][0] - freezes[i][0] > 1.0: break
			s += freezes[j][1]
		worst_win = maxf(worst_win, s)
	var sh_max := 0.0; var sh_big := 0
	for p in shake_peaks: sh_max = maxf(sh_max, p[1]); if p[1] > 1.2: sh_big += 1
	var r_n := 0; var r_sat := 0; var r_sec := {}
	var multi_stop := 0; var multi_shake := 0; var sum_ask := 0.0
	for fk in frames:
		var e: Dictionary = frames[fk]
		r_n += e.rumble.size()
		for r in e.rumble: if r[1] >= 0.9: r_sat += 1
		if e.stop.size() > 1: multi_stop += 1
		if e.shake.size() > 2: multi_shake += 1
	var asked := 0.0
	for fk in frames: for sx in frames[fk].stop: asked += sx[1]
	f.store_line("## hit-stop asked %.2f s in all; physics steps run frozen (time_scale 0.06) %d, slowed %d" % [asked, frozen_steps, slow_steps])
	f.store_line("## freezes %d, total %.2f s, longest %.0f ms, most freeze in any 1 s %.0f ms" % [freezes.size(), fr_sum, fr_max * 1000.0, worst_win * 1000.0])
	f.store_line("## shake peaks %d, highest %.2f, peaks over 1.2: %d" % [shake_peaks.size(), sh_max, sh_big])
	f.store_line("## rumble calls %d (%.1f per min), strong motor >= 0.9: %d" % [r_n, r_n / maxf(t / 60.0, 0.01), r_sat])
	f.store_line("## frames with 2+ hit-stop requests %d, with 3+ shake requests %d" % [multi_stop, multi_shake])
	f.store_line("## freezes over 100 ms:")
	for z in freezes: if z[1] > 0.1: f.store_line("F\t%.1f\t%.0f ms" % [z[0], z[1] * 1000.0])
	f.close()
