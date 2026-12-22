extends Node
## mix233: the level's sound mix after the new layers (`--no-mix233` = off). Measured with mix233_log.gd
## (`--mix233-log`, a player-paced story-auto run): per zone and bus loudness in calm and fight, how often a cast
## line has other sounds within 6 dB of it, sample repeats and level steps between zones. Found:
##  - the background ships' takeoff roar (panic/traffic.gd, a far 3D player heard up to 420 m) was the loudest sound
##    in nearly every zone and played every 1.5-3.5 s (16.7 a minute), often over a line;
##  - lines were covered by the combo / clear / rail-unlock stings, explosions, heavy landings and the Crane Yard siren;
##  - the yard's welding crackle (41 a minute), the mast's gust whoosh (27), the sky-car horns (18) and the mast
##    beacon ping repeated far more often than they read.
## Fixes, volumes / rates only (no new sounds, no shared-file edits): every one-shot player in the level is watched
## (refreshed every 2 s); when one starts a sample listed in RULES, the start is
##   - dropped if the same sample (or its family) started less than `gap` s ago,
##   - trimmed by `trim` dB,
##   - dipped `dip` dB more if a cast line is playing (Snd.talking()).
## Voice and music are never touched; of the loops only the LOOP_TRIM emitters (a one-time trim). PC and phone alike (it only lowers or thins sounds).

## sample name (or prefix ending in "_") -> { trim dB, gap s, dip dB under a cast line }
const RULES := {
	"panic_ship_takeoff": { trim = -4.0, gap = 14.0, dip = 6.0 },
	"panic_skycar_honk_": { trim = -1.0, gap = 5.0, dip = 6.0 },
	"panic_shuttle_horn": { trim = -2.0, gap = 8.0, dip = 6.0 },
	"yard_weld": { trim = -2.0, gap = 1.4, dip = 4.0 },
	"mast_wind_gust": { trim = -1.0, gap = 5.0, dip = 3.0 },
	"mast_beacon": { trim = 0.0, gap = 6.0, dip = 4.0 },
	"yard_siren": { trim = -1.0, gap = 0.0, dip = 6.0 },
	"combo_up": { trim = 0.0, gap = 0.0, dip = 4.0 },
	"fight_clear": { trim = 0.0, gap = 0.0, dip = 4.0 },
	"sting_clear": { trim = 0.0, gap = 0.0, dip = 4.0 },
	"rail_unlock": { trim = 0.0, gap = 0.0, dip = 5.0 },
	"explode_sub": { trim = 0.0, gap = 0.0, dip = 3.0 },
	"explode_small": { trim = 0.0, gap = 0.0, dip = 3.0 },
	"land_heavy": { trim = 0.0, gap = 0.0, dip = 3.0 },
	"grind_start": { trim = 0.0, gap = 0.0, dip = 3.0 },
	"melee_hit_": { trim = 0.0, gap = 0.0, dip = 2.0 },
	"panic_pa_": { trim = 0.0, gap = 0.0, dip = 4.0 },
}
const REFRESH := 2.0
## held loops (audio_director's "SndLoop" emitters) by the parent node's name: a one-time trim. The eight turbine
## loops (-12 dB each, 34 m) stacked into the loudest bed on the route: the step from the docks into the turbines
## was +8.5 dB in calm.
const LOOP_TRIM := {"wind_turbine": -3.5}

var log_on := Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--mix233-log="))
var watched: Array = []      # AudioStreamPlayer / AudioStreamPlayer3D
var _state := {}             # instance id -> [stream, last position]
var _last := {}              # rule key -> time of the last start let through
var _rule_of := {}           # stream -> rule key ("" = none)
var _refresh := 0.0
var stats := { dropped = 0, trimmed = 0, dipped = 0, loops = 0 }

func _ready() -> void:
	process_priority = 10000   # (after every node that starts a sound this frame)
	if P289.ON:
		# perf289: the player list follows node_added (two whole-tree searches every 2 s cost 20-50 ms each time).
		# New players still join on the 2 s refresh, as before, so nothing is picked up sooner than it was.
		get_tree().node_added.connect(_added)
		var root := get_tree().root
		for p in root.find_children("*", "AudioStreamPlayer3D", true, false) + root.find_children("*", "AudioStreamPlayer", true, false): _all[p.get_instance_id()] = p

const P289 := preload("res://scripts/level/perf289/perf289.gd")
const M496 := preload("res://scripts/level/mix496/mix496.gd")   # mix496: PCM copies' names, more rules
const A670 := preload("res://scripts/level/a670/a670.gd")   # a670: more rules
const S340 := preload("res://scripts/level/seams340/seams340.gd")   # seams340
var _all := {}           # instance id -> player (perf289)
var _pending: Array = []
func _added(n: Node) -> void:
	if n is AudioStreamPlayer or n is AudioStreamPlayer3D: _pending.append(n)

func _list() -> Array:
	if not P289.ON:
		var root := get_tree().root
		return root.find_children("*", "AudioStreamPlayer3D", true, false) + root.find_children("*", "AudioStreamPlayer", true, false)
	for p in _pending:
		if is_instance_valid(p): _all[p.get_instance_id()] = p
	_pending.clear()
	var out: Array = []
	for id in _all.keys():
		var p = _all[id]
		if not is_instance_valid(p): _all.erase(id); continue
		if p.is_inside_tree(): out.append(p)
	return out

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

const P499 := preload("res://scripts/level/perf499/perf499.gd")
## (--perf499-check) the old rule for "this sound has just started", over every sound
var _old := {}
func _fresh_old(id: int, s: AudioStream, pos: float) -> bool:
	var st: Array = _old.get(id, [null, 0.0])
	var fresh: bool = st[0] != s or pos + 0.02 < float(st[1])
	st[0] = s; st[1] = pos; _old[id] = st
	return fresh

var _none := {}          # stream -> true when it has no rule (perf499)
func _quiet_kind(s: AudioStream) -> bool:
	var q = _none.get(s)
	if q == null: q = _rule_key(s) == ""; _none[s] = q
	return q

func _rule_key(s: AudioStream) -> String:
	if _rule_of.has(s): return _rule_of[s]
	var nm := M496.file_of(s)   # mix496: sndpcm412's PCM copies too
	var k := ""
	if RULES.has(nm): k = nm
	else:
		for r in RULES:
			if String(r).ends_with("_") and nm.begins_with(r): k = r; break
	if k == "" and M496.ON:
		for r in M496.RULES:
			if nm == r or (String(r).ends_with("_") and nm.begins_with(r)): k = r; break
	if k == "" and A670.ON:
		for r in A670.RULES:
			if nm == r or (String(r).ends_with("_") and nm.begins_with(r)): k = r; break
	_rule_of[s] = k
	return k

func _process(dt: float) -> void:
	dt = preload("res://scripts/level/beat505/beat505.gd").step(1, dt)     # beat505: every other frame above ~100 fps
	if dt < 0.0: return
	_refresh -= dt
	if _refresh <= 0.0:
		_refresh = REFRESH
		watched = _list()
		if P289.CHECK and P289.ON:
			# perf289 check: the followed list against the old whole-tree search (same players in the tree)
			var root := get_tree().root
			var old := {}
			for p in root.find_children("*", "AudioStreamPlayer3D", true, false) + root.find_children("*", "AudioStreamPlayer", true, false): old[p.get_instance_id()] = true
			var mine := {}
			for p in watched: mine[p.get_instance_id()] = true
			P289.checks += 1
			if old.size() != mine.size() or old.keys().any(func(k): return not mine.has(k)): P289.misses += 1; print("[perf289] mix233 list differs: tree %d, followed %d" % [old.size(), mine.size()])
		watched = watched.filter(func(p): return p.bus != &"Voice" and p.bus != &"Music")
		for p in watched:
			if String(p.name) != "SndLoop" or p.has_meta("m233") or p.get_parent() == null: continue
			p.set_meta("m233", true)
			var par := String(p.get_parent().name)
			for k in LOOP_TRIM:
				if par.contains(k): p.volume_db += float(LOOP_TRIM[k]); stats.loops += 1; break
	var talking: bool = Snd.talking()
	var now := _now()
	for p in watched:
		if not is_instance_valid(p) or not p.playing or p.stream == null: continue
		var s: AudioStream = p.stream
		var id: int = p.get_instance_id()
		var was := P499.CHECK and _fresh_old(id, s, p.get_playback_position())
		if P499.ON and _quiet_kind(s):           # perf499: no rule for this sound, so its place in the file is not needed
			if _state.has(id): _state.erase(id)      # (a start after it counts as fresh, as it did)
			continue
		var pos: float = p.get_playback_position()
		var st: Array = _state.get(id, [null, 0.0])
		var fresh: bool = st[0] != s or pos + 0.02 < float(st[1])
		st[0] = s; st[1] = pos; _state[id] = st
		if P499.CHECK:
			P499.check("mix233 follows", fresh == was)
			if was: P499.check("mix233 starts", fresh)
		if not fresh: continue
		var k := _rule_key(s)
		if k == "": continue
		if s.get("loop") == true: continue
		var r: Dictionary = RULES.get(k, M496.RULES.get(k, A670.RULES.get(k)))
		if float(r.gap) > 0.0 and now - float(_last.get(k, -99.0)) < float(r.gap):
			S340.drop(p); stats.dropped += 1   # seams340: a 30 ms fade, not a dead stop
			continue
		_last[k] = now
		var d: float = float(r.trim)
		if talking: d -= float(r.dip); stats.dipped += 1
		if d != 0.0: p.volume_db += d; stats.trimmed += 1

func _exit_tree() -> void:
	if log_on: print("[mix233] starts dropped (too soon) %d, trimmed %d, dipped under a line %d, loops trimmed %d" % [stats.dropped, stats.trimmed, stats.dipped, stats.loops])
