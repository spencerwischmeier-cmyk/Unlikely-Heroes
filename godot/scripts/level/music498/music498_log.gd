extends Node
## music498 logger (`--music498-log=<file>`, with any fight run): how the fight music sits against the effects in the real mix.
## Reads duck284's taps at the end of the Music and SFX buses (after every dip) while a fight theme plays, and sums them into
## one-second windows. A row per window: t, theme, bots near, bot-kind count, voice on, sting on, then dB of Music and SFX in
## three bands (low 60-300, mid 300-3400, high 3400-10000 Hz) and SFX's peak minus its mean in the mid band.
## At the end, per theme: median Music - SFX in each band, and the share of windows where the music is
##   BURIED   10 dB or more under the effects in all three bands
##   ON TOP   over the effects in the mid band, where the tells live
## TELL lines: every enemy warning (ears326's list and the 12-21 ones) as it starts: the mid band of the effects at its loudest in
## the next TELL_S s, over the music in that time, and over the effects just before it.
## Levels are relative, one scale for both buses (as duck284).
const D := preload("res://scripts/level/duck284/duck284.gd")
const E326 := preload("res://scripts/level/ears326/ears326.gd")
const BANDS := [[60.0, 300.0], [300.0, 3400.0], [3400.0, 10000.0]]
const TELLS := ["s496_pair_tell", "s496_hoist", "s496_rivet_load", "s496_cough", "s496_crew_rev", "s496_skid"]
const TELL_S := 0.6
var seen := {}             # sound -> Snd.last
var tells: Array = []      # running: [name, t left, sfx before, sfx peak, music sum, n]
var before := 0.0          # effects, mid band, smoothed over about 0.3 s
var f: FileAccess
var t := 0.0
var w := 0.0
var n := 0
var acc: Array = []
var peak := 0.0
var talk := false
var sting := false
var rows := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1001
	for a in OS.get_cmdline_user_args(): if a.begins_with("--music498-log="): f = FileAccess.open(a.substr(15), FileAccess.WRITE)
	_reset()

func _reset() -> void:
	w = 0.0; n = 0; peak = 0.0; talk = false; sting = false
	acc = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

func _tells(dt: float) -> void:
	var m := pow(10.0, D.band("Music") / 10.0)
	var s := pow(10.0, D.band("SFX") / 10.0)
	for k in Snd.last:
		if seen.get(k, -1.0) == Snd.last[k]: continue
		seen[k] = Snd.last[k]
		if (TELLS + E326.WARN).any(func(p): return String(k).begins_with(p)): tells.append([k, TELL_S, before, 0.0, 0.0, 0])
	before = lerpf(before, s, clampf(dt / 0.3, 0.0, 1.0))
	for q in tells: q[1] -= dt; q[3] = maxf(q[3], s); q[4] += m; q[5] += 1
	for q in tells.filter(func(x): return x[1] <= 0.0):
		if f: f.store_line("TELL\t%s\t%s\t%.1f\t%.1f\t%d" % [q[0], Snd.track, db(q[3]) - db(q[4] / q[5]), db(q[3]) - db(q[2]), int(talk)])
	tells = tells.filter(func(x): return x[1] > 0.0)

static func db(p: float) -> float: return 10.0 * log(maxf(p, 1e-14)) / log(10.0)

func _process(dt: float) -> void:
	t += dt
	var th: String = Snd.track
	if Snd.director == null or not is_instance_valid(Snd.director) or Game.player == null or not D.ensure(): return
	if not (th.begins_with("combat_") or th.begins_with("boss")) or Game.input_locked: _reset(); return
	for i in 3:
		acc[i] += pow(10.0, D.band("Music", BANDS[i][0], BANDS[i][1]) / 10.0)
		var s := pow(10.0, D.band("SFX", BANDS[i][0], BANDS[i][1]) / 10.0)
		acc[3 + i] += s
		if i == 1: peak = maxf(peak, s)
	talk = talk or Snd.talking(); sting = sting or Snd.sting_t > 0.0
	_tells(dt)
	n += 1; w += dt
	if w < 1.0: return
	var near := int(Snd.director._bots_near(Game.player.global_position))
	var v: Array = acc.map(func(x): return db(x / n))
	if f: f.store_line("%.1f\t%s\t%d\t%d\t%d\t%d\t%s\t%.1f" % [t, th, near, n, int(talk), int(sting), "\t".join(v.map(func(x): return "%.1f" % x)), db(peak) - v[4]])
	if near > 0: (rows.get_or_add(th, []) as Array).append([v[0] - v[3], v[1] - v[4], v[2] - v[5], talk])
	_reset()

func _exit_tree() -> void:
	for th in rows:
		for tk in [false, true]:
			var r: Array = rows[th].filter(func(x): return x[3] == tk)
			if r.is_empty(): continue
			var m: Array = []
			for i in 3:
				var a: Array = r.map(func(x): return x[i]); a.sort(); m.append(a[a.size() / 2])
			print("[music498] %s %s: %d s, music - effects low %+.1f mid %+.1f high %+.1f dB, buried %d%%, on top %d%%" % [th, "voice" if tk else "quiet", r.size(), m[0], m[1], m[2],
				100 * r.filter(func(x): return x[0] < -10.0 and x[1] < -10.0 and x[2] < -10.0).size() / r.size(), 100 * r.filter(func(x): return x[1] > 0.0).size() / r.size()])
	if f: f.close()
