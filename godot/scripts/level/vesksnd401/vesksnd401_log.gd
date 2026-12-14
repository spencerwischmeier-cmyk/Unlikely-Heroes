extends Node
## vesksnd401 logger (`--vesksnd401-log[=out.tsv]`): every sound Vesk makes, against the mix it plays into and the action
## that made it. Each Vesk sound start (Snd._play2 / _play3 hook, vesksnd401.is_vesk keys) writes a SND row:
##   level  - estimated level at the ear: file active RMS (mix233 rms.json) + volume_db + bus chain (+ 3D roll-off),
##   others - everything else playing then (no voice, no Vesk), the same estimate, summed; music/amb split out,
##   pan    - 3D: where it sits left/right from the camera (-1..1); 2D: where Vesk is on screen (-1..1),
##   rep    - same file as the last play of this key (within 4 s), and the pitch step from it.
## Actions read from the player each physics tick (jump/air jump, dash, land, wrench swing/slam, shot, hurt, grind,
## swing cancel) write ACT rows and are matched to a Vesk sound within MATCH frames (GAP if none); a swing cancelled while
## its whoosh still rings writes CUTRING. Steps during a steady run write the cadence (STEPRUN). Prints SUMMARY at exit.
const V := preload("res://scripts/level/vesksnd401/vesksnd401.gd")
const MATCH := 14          # physics frames (120 Hz) either side
const REPEAT_S := 4.0
var out := "user://vesksnd401.tsv"
var rows: PackedStringArray = []
var rms := {}
var pl: Node = null
var players: Array = []
var _players_t := -99.0
var _seen := {}            # 3D player id -> stream (for near-Vesk 3D starts not through the hook)
var _pos := {}
var last_play := {}        # key -> [file, t, pitch]
var sounds: Array = []     # [frame, key, file]
var acts: Array = []       # [frame, kind, fight]
var stats := {}            # key -> {n, lv:[], mg:[], fight_mg:[], calm_mg:[], rep, rep_single, pan:[]}
var steps: Array = []      # [t, speed] of steps
var cuts := {"cancel": 0, "ringing": 0}
var prev := {}
var t := 0.0
var _done := false
var _hurt := false
var _cut_check: Array = []

func _ready() -> void:
	V.inst = self
	process_physics_priority = 200
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vesksnd401-log="): out = a.substr(17)
	var f := FileAccess.open("res://scripts/level/mix233/rms.json", FileAccess.READ)
	if f: rms = JSON.parse_string(f.get_as_text())
	Game.player_hurt.connect(func(_h): _hurt = true)
	rows.append("kind\tt\tframe\tkey\tfile\tdim\tlevel\tothers\tmusic_amb\tmargin\tfight\tpan\tsurface\trep\tpitch\tbus\tspeed")

func _exit_tree() -> void:
	if V.inst == self: V.inst = null
	report()

func _bus_db(bus: StringName) -> float:
	var db := 0.0
	var i := AudioServer.get_bus_index(bus)
	var guard := 0
	while i >= 0 and guard < 8:
		db += AudioServer.get_bus_volume_db(i)
		if AudioServer.is_bus_mute(i): return -200.0
		for k in AudioServer.get_bus_effect_count(i):
			var e := AudioServer.get_bus_effect(i, k)
			if e is AudioEffectAmplify and AudioServer.is_bus_effect_enabled(i, k): db += (e as AudioEffectAmplify).volume_db
		if i == 0: break
		i = AudioServer.get_bus_index(AudioServer.get_bus_send(i)); guard += 1
	return db

func _fname(p: Node) -> String:
	var s: AudioStream = p.stream
	if s == null: return ""
	if s.resource_path != "": return s.resource_path.get_file().get_basename()
	return str(p.get_meta("n", "?"))

## estimated level of a playing player at the ear (dB), -200 when silent
func _level(p: Node, file: String, ear: Vector3) -> float:
	var r: Array = rms.get(file, rms.get(file.rstrip("0123456789").trim_suffix("_"), [-22.0, -10.0, 1.0]))
	var db: float = p.volume_db + _bus_db(p.bus) + float(r[0])
	if p is AudioStreamPlayer3D:
		var d: float = maxf(ear.distance_to(p.global_position), 0.1)
		var g: float = (p as AudioStreamPlayer3D).unit_size / d
		var md: float = p.max_distance
		if md > 0.0: g *= maxf(0.0, 1.0 - d / md)
		if g <= 0.0: return -200.0
		if p.attenuation_model != AudioStreamPlayer3D.ATTENUATION_DISABLED: db += minf(linear_to_db(g), 0.0)
	return db

func _top(bus: StringName) -> String:
	var i := AudioServer.get_bus_index(bus)
	var guard := 0
	while i > 0 and guard < 8:
		var nm := String(AudioServer.get_bus_name(i))
		if nm in ["Music", "SFX", "Amb", "World", "Voice", "UI"]: return nm
		i = AudioServer.get_bus_index(AudioServer.get_bus_send(i)); guard += 1
	return "Master"

func _vesk_player(p: Node) -> bool:
	var k := str(p.get_meta("n", ""))
	return k != "" and not (p is AudioStreamPlayer3D) and V.is_vesk(k)

func _ear() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam else (pl.global_position if pl else Vector3.ZERO)

func _fight() -> bool:
	var st = Game.story
	if st and st.get("active") and (st.alive as Array).size() > 0: return true
	return get_tree().get_nodes_in_group("bots").size() > 0 if get_tree().has_group("bots") else false

func _refresh() -> void:
	if t - _players_t < 2.0: return
	_players_t = t
	players = get_tree().root.find_children("*", "AudioStreamPlayer", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false)

## the mix without Vesk and without voice: [all, music+amb] in dB
func _others(skip: Node, ear: Vector3) -> Array:
	_refresh()
	var all := 0.0; var bed := 0.0
	for p in players:
		if not is_instance_valid(p) or p == skip or not p.playing or p.stream == null: continue
		var b := _top(p.bus)
		if b == "Voice": continue
		if _vesk_player(p): continue
		var f := _fname(p)
		if f.contains("grind_loop") or f.contains("glide") or f.contains("jet_loop") or f.contains("air_rush"): continue
		var db := _level(p, f, ear)
		if db < -90.0: continue
		var w := pow(10.0, db / 10.0)
		all += w
		if b == "Music" or b == "Amb": bed += w
	return [_db(all), _db(bed)]

static func _db(w: float) -> float:
	return 10.0 * log(maxf(w, 1e-12)) / log(10.0)

func _pan(p: Node) -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return 0.0
	if p is AudioStreamPlayer3D:
		var l: Vector3 = cam.global_transform.affine_inverse() * (p as Node3D).global_position
		return clampf(l.x / maxf(Vector2(l.x, l.z).length(), 0.01), -1.0, 1.0)
	if pl == null: return 0.0
	return V.screen_x(cam, pl, 16.0 / 9.0)   # where Vesk sits across a 16:9 PC screen (headless windows are square)

## Snd hook: a sound just started on p (key = the Snd.play / Snd.at name, c = the file)
func heard(p: Node, key: String, c: String) -> void:
	if _done or pl == null: return
	if not V.is_vesk(key) or p is AudioStreamPlayer3D: return   # Vesk's own are all 2D (a 3D "land" is a bot or crate)
	var ear := _ear()
	var lv := _level(p, c, ear)
	var o := _others(p, ear)
	var fight := _fight()
	var surf := ""
	if key.begins_with("step_"): surf = key.substr(5)
	var lp: Array = last_play.get(key, ["", -99.0, 0.0])
	var rep := ""
	if lp[0] == c and t - float(lp[1]) < REPEAT_S: rep = "same %.3f" % absf(float(p.pitch_scale) - float(lp[2]))
	last_play[key] = [c, t, p.pitch_scale]
	var spd: float = Vector2(pl.velocity.x, pl.velocity.z).length()
	var pan := _pan(p)
	rows.append("SND\t%.2f\t%d\t%s\t%s\t%s\t%.1f\t%.1f\t%.1f\t%.1f\t%s\t%.2f\t%s\t%s\t%.3f\t%s\t%.1f" % [t, Engine.get_physics_frames(), key, c,
		"3d" if p is AudioStreamPlayer3D else "2d", lv, o[0], o[1], lv - o[0], "fight" if fight else "calm", pan, surf, rep, p.pitch_scale, p.bus, spd])
	sounds.append([Engine.get_physics_frames(), key, c])
	var sk := "step" if key.begins_with("step_") else key
	var s: Dictionary = stats.get_or_add(sk, {"n": 0, "lv": [], "fight_mg": [], "calm_mg": [], "rep": 0, "pan3": [], "pan2": [], "surf": {}})
	s.n += 1; s.lv.append(lv)
	(s.fight_mg if fight else s.calm_mg).append(lv - o[0])
	if rep != "": s.rep += 1
	(s.pan3 if p is AudioStreamPlayer3D else s.pan2).append(pan)
	if surf != "":
		var e: Array = s.surf.get_or_add(surf + ("_fight" if fight else "_calm"), [])
		e.append(lv - o[0])
		var e2: Array = s.surf.get_or_add(surf + "_lv", [])
		e2.append(lv)
		steps.append([t, spd])

func _physics_process(dt: float) -> void:
	if _done: return
	if pl == null or not is_instance_valid(pl):
		pl = Game.player
		return
	t += dt
	var f := Engine.get_physics_frames()
	var vy: float = pl.velocity.y
	var g: bool = pl.grounded
	var at: Vector3 = pl.global_position
	var cur := {"vy": vy, "g": g, "dash_t": float(pl.dash_t), "melee_t": float(pl.melee_t), "slam": int(pl.slam),
		"kick": float(pl.weapon_kick), "riding": bool(pl.riding), "at": at}
	if not prev.is_empty() and (at - (prev.at as Vector3)).length() > maxf(pl.velocity.length(), 4.0) * dt * 3.0 + 0.3:
		prev = {}   # a teleport (respawn, test placement): no actions read across it
	if not prev.is_empty():
		var fight := _fight()
		if vy - float(prev.vy) > 4.0 and vy > 3.0 and not g and not bool(cur.riding) and float(pl.vault_dur) <= 0.0 and pl.swing_hook == null:
			_act(f, "jump" if bool(prev.g) else "airjump", fight)
		if float(cur.dash_t) > 0.0 and float(prev.dash_t) <= 0.0: _act(f, "dash", fight)
		if g and not bool(prev.g) and float(prev.vy) < -3.0: _act(f, "land", fight)
		if float(cur.melee_t) > float(prev.melee_t) + 0.05: _act(f, "swing", fight)
		if int(cur.slam) == 1 and int(prev.slam) == 0: _act(f, "slam", fight)
		if float(cur.kick) > float(prev.kick) + 0.05: _act(f, "shot", fight)
		if bool(cur.riding) and not bool(prev.riding): _act(f, "grind", fight)
		if _hurt: _act(f, "hurt", fight)
		# a swing cut short (dash/jump cancel) while its whoosh still rings
		if float(prev.melee_t) > 0.12 and float(cur.melee_t) <= 0.05 and float(cur.melee_t) < float(prev.melee_t) - 0.05:
			cuts.cancel += 1
			_cut_check.append(f + 14)   # still ringing 0.12 s later?
			rows.append("CUT\t%.2f\t%d\tmelee_swing\t\t\t\t\t\t\t%s" % [t, f, "fight" if fight else "calm"])
	while not _cut_check.is_empty() and f >= int(_cut_check[0]):
		_cut_check.pop_front()
		var ring := 0.0
		for p in Snd.pool:
			if p.playing and str(p.get_meta("n", "")) == "melee_swing" and p.stream and p.volume_db > -45.0:
				ring = maxf(ring, p.stream.get_length() / maxf(p.pitch_scale, 0.1) - p.get_playback_position())
		if ring > 0.05: cuts.ringing += 1
		rows.append("CUTRING\t%.2f\t%d\tmelee_swing\t\t\t\t\t\t\t\t\t\t%.2f s left" % [t, f, ring])
	_hurt = false
	prev = cur
	_match(f)
	_flush_t += dt
	if _flush_t > 30.0: _flush_t = 0.0; report(false)   # story-auto runs are killed, so keep the file current

func _act(f: int, kind: String, fight: bool) -> void:
	acts.append([f, kind, fight, false])

const WANT := {"jump": ["jump", "double_jump", "bounce_pad", "move_"], "airjump": ["double_jump", "jump", "move_", "bounce_pad"],
	"dash": ["dash"], "land": ["land", "slam_impact", "move_perfect_land", "step_"], "swing": ["melee_swing"], "slam": ["melee_swing"],
	"shot": ["blaster", "scatter_", "lobber_fire", "seeker_fire", "a35_", "lance", "overheat", "ammo_empty"], "grind": ["grind_start"],
	"hurt": ["hurt"]}
## settle actions older than MATCH frames: a sound of the wanted kind within MATCH frames either side
func _match(f: int) -> void:
	while not acts.is_empty() and f - int(acts[0][0]) > MATCH:
		var a: Array = acts.pop_front()
		var ok := false
		for s in sounds:
			if absi(int(s[0]) - int(a[0])) > MATCH: continue
			for w in WANT.get(a[1], []):
				if String(s[1]).begins_with(w): ok = true
		var st: Dictionary = stats.get_or_add("act_" + a[1], {"n": 0, "gap": 0, "gap_fight": 0})
		st.n += 1
		if not ok:
			st.gap += 1
			if a[2]: st.gap_fight += 1
			rows.append("GAP\t%.2f\t%d\t%s\t\t\t\t\t\t\t%s" % [t, a[0], a[1], "fight" if a[2] else "calm"])
	while not sounds.is_empty() and f - int(sounds[0][0]) > MATCH * 3: sounds.pop_front()

static func _med(a: Array) -> float:
	if a.is_empty(): return NAN
	var b := a.duplicate(); b.sort()
	return float(b[b.size() / 2])

static func _pct(a: Array, lo: float, hi: float) -> String:
	if a.is_empty(): return "-"
	return "%d%%" % roundi(100.0 * a.filter(func(x): return x >= lo and x < hi).size() / a.size())

var _flush_t := 0.0
func report(final := true) -> void:
	if _done: return
	if final:
		_done = true
		_match(Engine.get_physics_frames() + 1000)
	var L: PackedStringArray = []
	L.append("SUMMARY key n level_med margin_calm_med margin_fight_med calm>+6 fight<-12 same_file_rep pan2_med pan3_absmed")
	var keys := stats.keys(); keys.sort()
	for k in keys:
		var s: Dictionary = stats[k]
		if String(k).begins_with("act_"): continue
		var p3: Array = s.pan3.map(func(x): return absf(x))
		L.append("SUMMARY %s %d %.1f %.1f %.1f %s %s %d %.2f %.2f" % [k, s.n, _med(s.lv), _med(s.calm_mg), _med(s.fight_mg),
			_pct(s.calm_mg, 6.0, 999.0), _pct(s.fight_mg, -999.0, -12.0), s.rep, _med(s.pan2), _med(p3)])
		if k == "step":
			var sk: Array = s.surf.keys(); sk.sort()
			for x in sk: L.append("SURF %s n %d med %.1f" % [x, (s.surf[x] as Array).size(), _med(s.surf[x])])
	for k in keys:
		if String(k).begins_with("act_"):
			var s: Dictionary = stats[k]
			L.append("ACTION %s n %d gap %d gap_in_fight %d" % [String(k).substr(4), s.n, s.gap, s.gap_fight])
	# step cadence at a steady run: intervals between steps while speed stays within 0.6 of the last
	var iv: Array = []
	for i in range(1, steps.size()):
		var a: Array = steps[i - 1]; var b: Array = steps[i]
		if float(b[1]) > 6.0 and absf(float(b[1]) - float(a[1])) < 0.6 and float(b[0]) - float(a[0]) < 0.6: iv.append(float(b[0]) - float(a[0]))
	if iv.size() > 4:
		var m := 0.0
		for x in iv: m += x
		m /= iv.size()
		var v := 0.0
		for x in iv: v += (x - m) * (x - m)
		L.append("STEPRUN n %d mean %.3f cv %.3f" % [iv.size(), m, sqrt(v / iv.size()) / m])
	L.append("CUT swings_cancelled %d whoosh_still_ringing %d" % [cuts.cancel, cuts.ringing])
	if final: for x in L: print("[vesksnd401] ", x)
	var fa := FileAccess.open(out, FileAccess.WRITE)
	if fa: fa.store_string("\n".join(rows) + "\n" + "\n".join(L) + "\n"); fa.close()
	if final: print("[vesksnd401] wrote ", out)
