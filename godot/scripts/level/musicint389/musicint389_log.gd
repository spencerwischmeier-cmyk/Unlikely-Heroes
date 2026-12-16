extends Node
## musicint389 logger: `--musicint389-log=<file>` (with a story-auto run: --no-title --story-auto --no-cutscenes
## --flow-pace; or with the idle driver `--musicint389-idle=<s>`). Every 0.25 s one TICK row of the music against the
## moment, plus EVT rows. tools/musicint389_sum.py turns it into the per-fight / per-area timeline and the flags.
## TICK t track lvl bus lp peak combat near alive hull boss lift spd still talk area
##   lvl   the playing track's level as Snd sets it (music_db + track db + fade + lift - sting duck - impact + trim), dB
##   bus   the Music bus amplifier now (voice duck, duck284 dip, SFX side-chain), dB
##   lp    the Music low-pass cutoff (hurt / pause), Hz
##   peak  the Music bus peak over the last 0.25 s as mixed (dBFS)
##   near  live bots within the director's 30 m; alive = live bots within 60 m
##   still seconds Vesk has stayed within half a metre
const MI := preload("res://scripts/level/musicint389/musicint389.gd")
var f: FileAccess
var acc := 0.0
var t := 0.0
var still := 0.0
var peak := -200.0
var last_area := ""
var last_combat := false
var mi := -1
var boss_frac := -1.0
var anchor := Vector3(1e9, 0, 0)
var proc_sum := 0.0
var proc_n := 0

static func wanted() -> bool:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--musicint389-log"): return true
	return false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 900
	var out := "user://musicint389.log"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--musicint389-log="): out = a.substr(18)
	f = FileAccess.open(out, FileAccess.WRITE)
	_w("RUN musicint389=%s" % ["on" if MI.usable() else "off"])
	Game.bot_killed.connect(func(_b, _p, k): _w("EVT %.2f kill %s left %d" % [t, k, _near(30.0)]); _endblast())
	Game.zone_cleared.connect(func(id): _w("EVT %.2f zone_cleared %s" % [t, id]))
	Game.zone_entered.connect(func(id): _w("EVT %.2f zone_entered %s" % [t, id]))
	Game.collectible_found.connect(func(k, id): _w("EVT %.2f found %s %s" % [t, k, id]))
	Game.boss_started.connect(func(n): _w("EVT %.2f boss_started %s" % [t, n]))
	Game.boss_health.connect(func(n, fr): boss_frac = fr; _w("EVT %.2f boss_health %s %.2f" % [t, n, fr]))
	Game.boss_defeated.connect(func(n): boss_frac = -1.0; _w("EVT %.2f boss_defeated %s" % [t, n]))
	Game.cutscene_started.connect(func(id): _w("EVT %.2f cutscene %s" % [t, id]))
	Game.cutscene_finished.connect(func(id): _w("EVT %.2f cutscene_end %s" % [t, id]))
	Game.player_hurt.connect(func(h): _w("EVT %.2f hurt %d" % [t, h]))

## `--musicint389-endblast`: a fight's last kill near Vesk also sets off a big blast (explode_big, 3 m away), the path
## the beta's plaza run took (fix-back, beta pass 56); the run then shows how far the music falls at that fight end
func _endblast() -> void:
	if not OS.get_cmdline_user_args().has("--musicint389-endblast") or not String(Snd.track).begins_with("combat_"): return
	if _near(30.0) > 0 or Game.player == null or not is_instance_valid(Game.player): return
	Snd.at("explode_big", Game.player.global_position + Vector3(3, 0.5, 0), -1)
	_w("EVT %.2f endblast impact %.1f sting %.2f" % [t, Snd.impact, Snd.sting_t])

func _w(s: String) -> void:
	if f: f.store_line(s); f.flush()

func _near(r: float) -> int:
	if Game.player == null or not is_instance_valid(Game.player): return 0
	var n := 0
	var pp: Vector3 = Game.player.global_position
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.get("dead"): continue
		var d: Vector3 = (b as Node3D).global_position - pp
		if absf(d.y) < 14.0 and Vector2(d.x, d.z).length() < r: n += 1
	return n

## every track's level as Snd sets it (music_db + track db + fade + lift - sting duck - impact + trim), power-summed
## over the tracks that are sounding: what the crossfades add up to
func _lvl() -> float:
	var e := 0.0
	for k in Snd.tracks:
		var tr: Dictionary = Snd.tracks[k]
		if float(tr.fade) <= 0.0: continue
		var l: float = Snd.music_db + float(tr.db) + linear_to_db(maxf(float(tr.fade), 0.001)) - Snd.sting_depth * Snd.sting_duck - Snd.impact \
			+ preload("res://scripts/mix53.gd").music_trim(k) + (2.5 * Snd.music_lift if k == Snd.track else 0.0)
		e += db_to_linear(l) * db_to_linear(l)
	return 10.0 * log(maxf(e, 1e-20)) / log(10.0)

func _process(dt: float) -> void:
	t += dt
	proc_sum += Performance.get_monitor(Performance.TIME_PROCESS) * 1e6; proc_n += 1
	if mi < 0: mi = AudioServer.get_bus_index("Music")
	if mi >= 0: peak = maxf(peak, maxf(AudioServer.get_bus_peak_volume_left_db(mi, 0), AudioServer.get_bus_peak_volume_right_db(mi, 0)))
	var pl = Game.player
	if pl != null and is_instance_valid(pl):
		# still = has not moved half a metre (story-auto moves Vesk without velocity)
		var gp: Vector3 = pl.global_position
		if gp.distance_to(anchor) > 0.5: anchor = gp; still = 0.0
		else: still += dt
	acc += dt
	if acc < 0.25: return
	acc = 0.0
	var d = Snd.director
	if d == null or Game.level == null or pl == null or not is_instance_valid(pl): return
	var amp = Snd.bus_fx("Music", "AudioEffectAmplify")
	var lp = Snd.bus_fx("Music", "AudioEffectLowPassFilter")
	var hull: int = Game.combat.get("hull") if Game.combat and Game.combat.get("hull") != null else -1
	var spd := 0.0
	if "velocity" in pl: var v: Vector3 = pl.velocity; spd = v.length()
	if String(d.area) != last_area: _w("EVT %.2f area %s -> %s" % [t, last_area, d.area]); last_area = String(d.area)
	if bool(d.combat) != last_combat: _w("EVT %.2f combat %s" % [t, "on" if d.combat else "off"]); last_combat = bool(d.combat)
	_w("TICK %.2f %s %.1f %.1f %.0f %.1f %d %d %d %d %.2f %.2f %.1f %.1f %d %s" % [t, Snd.track if Snd.track != "" else "-", _lvl(),
		amp.volume_db if amp else 0.0, lp.cutoff_hz if lp else 20500.0, peak, 1 if d.combat else 0, _near(30.0), _near(60.0), hull,
		boss_frac, Snd.music_lift, spd, still, 1 if Snd.talking() else 0, d.area])
	peak = -200.0

func _exit_tree() -> void:
	var m = MI.inst
	if m != null and is_instance_valid(m) and int(m.frames) > 0:
		_w("COST %.1f us/frame over %d frames" % [float(m.us_sum) / float(m.frames), int(m.frames)])
	_w("FRAMES %d mean process %.0f us" % [proc_n, proc_sum / maxf(1.0, proc_n)])
