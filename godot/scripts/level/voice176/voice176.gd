extends RefCounted
## voice176: one voice budget for the whole game (Spencer, 9 Dec: "the voice lines trigger a little too quickly, it
## sounds like they just keep going nonstop when you get to the main plaza", "mabbet starts to give you a mission
## before the fighting is over", "a lot of vesks voice lines get lost in other audible things").
##
## PACING. Every cast line that goes through Snd.voice() (barks, Dodger/Vesk call-outs, banter, discoveries,
## lines61 chatter, side-job and shop lines...) asks `line_ok()` first, and the world voices that do not (plaza
## PA ads, citizens' gasps and cheers, the panic crowd's shouts) ask `world_ok()`. Four priorities:
##   0 STORY    cutscenes, zone enter/clear lines, boss lines, anything with `interrupt`: never dropped, never delayed
##   1 MISSION  side-job and shop givers (Mabbet, the courier, Gizmart, set pieces): never dropped by pacing,
##              but held while a fight is on (see mission_blocked)
##   2 HINT     Dodger's tactical call-outs, Ping, route hints: dropped when the channel is busy or too soon
##   3 AMBIENT  barks, banter, discoveries, chatter, citizens, PA: dropped when busy, too soon, or over budget
## Low-priority lines are DROPPED, not queued (they are about the moment they were asked for). A reservation
## (`_until`) tracks when the channel is free, including queued story lines, so nothing slides in between a
## story line and its follow-up. Between exchanges: a minimum gap after the last line (GAP), a per-speaker cooldown
## (SPK_CD), and a rolling budget per 60 s (BUDGET), all longer in the Dock Plaza (PLAZA_X). The second line of an
## exchange (same id up to its last number, within 25 s) always goes through.
##
## MISSIONS. `mission_blocked()` is true while any bot is alive near Vesk, a story fight (waves left, 2+ bots)
## is on, or for GRACE seconds after the last bot fell: Teach holds every "job_*" hint (Mabbet's, the courier's
## and Dodger's side-job intros) and Mabbet's chatter waits for it.
##
## MIX. `line_gain()` lifts Vesk's lines (his deep voice sat 1.3 LUFS under Dodger's and vanished under blasters):
## +VESK_DB, +VESK_FIGHT_DB more while a fight is on. `duck()` (called by Snd after the mix53/63 dips) dips the
## music, SFX, World and Amb buses further under a cast line, more while a fight is on (sidechain-style: quick
## attack, slow release); cutscenes keep their own deeper dips.
##
## `--no-voice176` turns all of it off (the logging below still works, so before/after can be measured).
## `--voice176-log` prints every decision; `--voice176-walk=<secs>` (+ `--voice176-fight`) runs a scripted plaza
## walk and prints lines per minute (scripts/level/voice176/voice176_walk.gd).

static var off := OS.get_cmdline_user_args().has("--no-voice176")
static var log_on: bool = OS.get_cmdline_user_args().has("--voice176-log") or _walk_arg()
static func _walk_arg() -> bool:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--voice176-walk"): return true
	return false

const GAP := [0.0, 0.8, 2.5, 5.0]         # silence after the channel's last reserved end, by priority
const SPK_CD := [0.0, 0.0, 6.0, 11.0]     # start-to-start per speaker
const BUDGET := [999, 999, 6, 4]          # lines per rolling 60 s
const PLAZA_X := 1.6                      # gaps and cooldowns longer in the plaza; budgets shorter
const PLAZA_BUDGET := [999, 999, 5, 3]
const WORLD_CD := {"citizen": 12.0, "pa": 90.0}   # per kind, anywhere
const WORLD_CD_PLAZA := {"citizen": 22.0, "pa": 150.0}
const FIGHT_SHOUT_CD := 8.5               # fix186: in a plaza fight one short citizen panic shout gets through about every 8.5-10 s
const FIGHT_SHOUT_LEN := 3.0              # ...and only a short one (seconds)
const GRACE := 3.0                        # mission lines wait this long after the last live bot
const VESK_DB := 2.0
const VESK_FIGHT_DB := 1.0
const NEAR_FIGHT := 45.0

static var _until := 0.0                  # the channel is reserved until
static var _last_start := {}              # speaker -> time of its last accepted line start
static var _hist: Array = []              # [time, prio] of accepted lines, 60 s window
static var _world_t := {}                 # kind -> last accepted
static var _last_id := ""
static var _last_group := ""
static var _last_group_t := -99.0
static var _fight_seen := -99.0
static var _fight_chk := -99.0
static var _fight_now := false
static var _story_ids: Dictionary = {}
static var _story_for := -1
# log: [t, kind, who, prio, id, ok, plaza]
static var rec: Array = []
static var _re: RegEx

static func now() -> float:
	return preload("res://scripts/level/f939/f939.gd").sec()

static func in_plaza() -> bool:
	var L = Game.level
	if L == null or not is_instance_valid(L) or Game.player == null or not is_instance_valid(Game.player) or not ("islands" in L): return false
	var r = L.islands.get("plaza")
	if r == null: return false
	var p: Vector3 = Game.player.global_position
	return (r as Rect2).grow(14.0).has_point(Vector2(p.x, p.z)) and p.y < 12.0

# ------------------------------------------------------------------ classification
static func _story_set() -> Dictionary:
	var st = Game.story
	if st == null: return _story_ids
	if _story_for != st.zones.size():
		_story_for = st.zones.size()
		_story_ids.clear()
		for z in st.zones:
			for k in ["enter_lines", "clear_lines"]:
				for l in z.get(k, []): _story_ids[l] = true
			var cue: String = z.get("first_wave_cue", "")
			if cue != "": _story_ids[cue] = true
	return _story_ids

const STORY_PRE := ["cs_", "intro_", "outro_", "boss_", "bp_", "s30_", "dock_", "cargo_", "terrace_intro", "gardens_intro", "mast_", "sky_", "yard_", "swing_hint", "m22_"]
const MISSION_PRE := ["mabbet_", "courier_", "dodger_job", "vesk_job", "gizmart_", "vesk_buy", "depot_", "sp_", "us_"]
const HINT_PRE := ["dodger_ping", "dodger_low", "ws_", "junk_route", "junk_hornet", "junk_reveal", "vesk_skirmish", "vesk_quakeJump", "gardens_", "terrace_"]
const HINT_KINDS := ["chief", "plated", "welder", "hoarder", "medic", "shield", "patch", "vent", "crack", "dazed", "quake", "rally", "scatter", "phase2", "deck", "drained", "down", "fried", "flattened"]

static func prio_of(id: String, interrupt: bool) -> int:
	if interrupt: return 0
	if preload("res://scripts/level/hurt298/hurt298.gd").ensuring: return 1     # hurt298: the first low-hull warning waits its turn, never dropped
	var l210: int = load("res://scripts/level/lines210/lines210.gd").prio(id); if l210 >= 0: return l210   # lines210: first-time tips queue, never dropped
	for p in STORY_PRE: if id.begins_with(p): return 0
	if _story_set().has(id): return 0
	if id.begins_with("l61_first_") or id.begins_with("l61_escape_") or id.begins_with("l61_chain_"): return 1   # dodger496: rare moments, already waited for a quiet spot
	for p in MISSION_PRE: if id.begins_with(p): return 1
	for p in HINT_PRE: if id.begins_with(p): return 2
	if id.begins_with("dodger_"):
		var kind := id.get_slice("_", 1)
		if kind.ends_with("First") or HINT_KINDS.has(kind): return 2
	return 3

static func speaker_of(id: String) -> String:
	if Snd.script_lines.has(id): return str(Snd.script_lines[id][0])
	return id.get_slice("_", 0)

const EXCH_PRE := ["l61_", "banter_", "pz_", "tp_", "yp_", "skp_", "junkyard_", "fund_", "junk_", "gardens_", "terrace_", "us_", "ws_"]
## the next line of an exchange that is under way (same id up to its last number, which counts up; l61_x_1_1 -> l61_x_1_2)
static func _is_next(id: String, grp: String, t: float) -> bool:
	if grp != _last_group or t - _last_group_t > 25.0 or _last_id == id: return false
	for p in EXCH_PRE: if id.begins_with(p): return true
	return false

static func _group(id: String) -> String:
	if _re == null: _re = RegEx.create_from_string("_\\d+$")
	return _re.sub(id, "")

# ------------------------------------------------------------------ fights
## a fight is on near Vesk (cached a quarter second)
static func fight_on() -> bool:
	var t := now()
	if t - _fight_chk < 0.25: return _fight_now
	_fight_chk = t
	_fight_now = false
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or Game.player == null or not is_instance_valid(Game.player) or not Game.player.is_inside_tree(): return false   # quit221
	var pp: Vector3 = Game.player.global_position
	for b in tree.get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead") == true or not (b is Node3D) or not b.is_inside_tree(): continue
		if (b as Node3D).global_position.distance_to(pp) < NEAR_FIGHT: _fight_now = true; break
	if not _fight_now:
		var T = load("res://scripts/systems/teach.gd")
		_fight_now = T.hard_fight()
	if _fight_now: _fight_seen = t
	return _fight_now

## mission givers hold their lines while a fight is on (and a breath after)
static func mission_blocked() -> bool:
	if off: return false
	return fight_on() or now() - _fight_seen < GRACE

# ------------------------------------------------------------------ the gate for Snd.voice
## true if the line may play now; false = drop it (never for story)
static func line_ok(id: String, interrupt: bool, dur: float) -> bool:
	if load("res://scripts/level/lines210/lines210.gd").blocked(id, interrupt): return false   # lines210: no gameplay line inside a cutscene
	var t := now()
	var pr := prio_of(id, interrupt)
	var who := speaker_of(id)
	var plaza := in_plaza()
	var ok := true
	var why := ""
	var grp := _group(id)
	var cont: bool = _is_next(id, grp, t)
	if off or pr == 0 or cont:
		pass
	elif pr == 1:
		if mission_blocked() and not id.contains("smash") and (id.begins_with("mabbet_") or id.begins_with("courier_") or id.begins_with("dodger_job") or id.begins_with("vesk_job")):
			ok = false; why = "fight"
	else:
		var x := PLAZA_X if plaza else 1.0
		var spk := who
		if t < _until + GAP[pr] * x: ok = false; why = "busy"
		elif t < float(_world_t.get("amb_until", 0.0)) and pr == 3: ok = false; why = "citizen"
		elif t - float(_last_start.get(spk, -99.0)) < SPK_CD[pr] * x: ok = false; why = "speaker"
		else:
			var n := 0
			for h in _hist: if int(h[1]) >= 2 and t - float(h[0]) < 60.0 and int(h[1]) <= pr: n += 1   # (hints count too)
			if n >= (PLAZA_BUDGET[pr] if plaza else BUDGET[pr]): ok = false; why = "budget"
		if ok and id.begins_with("mabbet_") and mission_blocked(): ok = false; why = "fight"
	if log_on: _log(t, "snd", who, pr, id, ok, plaza, why)
	if ok:
		var start := maxf(t, _until) if not off else t
		_until = maxf(_until, start + dur)
		_last_start[who] = start
		_hist.append([t, pr])
		while _hist.size() > 0 and t - float(_hist[0][0]) > 60.0: _hist.pop_front()
		_last_group = grp; _last_group_t = t; _last_id = id
	return ok if not off else true

## a world voice (citizen, PA) asks to speak: kind is "citizen" or "pa"; dur is its length
static func world_ok(kind: String, dur: float) -> bool:
	var t := now()
	var plaza := in_plaza()
	var ok := true
	var why := ""
	if not off:
		var cd: float = (WORLD_CD_PLAZA if plaza else WORLD_CD).get(kind, 10.0)
		var shout := kind == "citizen" and plaza and not OS.get_cmdline_user_args().has("--no-fix186") and fight_on()
		if shout: cd = 0.0     # fix186: a plaza fight has its own, shorter shout clock (below)
		if t - float(_world_t.get(kind, -999.0)) < cd: ok = false; why = "cooldown"
		elif Game.input_locked: ok = false; why = "cutscene"
		elif kind == "citizen" and not load("res://scripts/level/voice498/voice498.gd").citizen_ok(): ok = false; why = "other"   # voice498
		elif t < _until + 1.2: ok = false; why = "cast"
		elif Snd.voice_player != null and Snd.voice_player.playing: ok = false; why = "cast"
		elif kind == "citizen" and plaza and fight_on():
			# fix186 (`--no-fix186` restores the old silence): Spencer wants the plaza frantic, so a fight lets one short panic shout through
			# about every 8.5-10 s (lowest priority: the cast checks above already hold it back under any story, mission or cast line)
			if not shout: ok = false; why = "fight"
			elif dur > FIGHT_SHOUT_LEN: ok = false; why = "long"
			elif t - float(_world_t.get("fight_shout", -999.0)) < FIGHT_SHOUT_CD + float(hash(int(t / 10.0)) % 15) * 0.1: ok = false; why = "fight cd"
			else: _world_t["fight_shout"] = t
	if log_on: _log(t, "world", kind, 3, kind, ok, plaza, why)
	if ok:
		_world_t[kind] = t
		if not (kind == "citizen" and plaza and _world_t.get("fight_shout", -999.0) == t): _world_t["amb_until"] = t + dur + 1.5   # (a fight shout does not hold the cast's barks back)
	return ok

static func _log(t: float, kind: String, who: String, pr: int, id: String, ok: bool, plaza: bool, why: String) -> void:
	rec.append([t, kind, who, pr, id, ok, plaza])
	print("[v176] %.1f %s %s p%d %s %s%s" % [t, "PLAY" if ok else "drop", kind, pr, who if kind == "snd" else "", id, "" if ok else " (" + why + ")"])

## counts of the accepted lines by class between two times (the walk uses it)
static func summary(t0: float, t1: float) -> Dictionary:
	var d := {"cast": 0, "citizen": 0, "pa": 0, "dropped": 0, "p0": 0, "p1": 0, "p2": 0, "p3": 0}
	for r in rec:
		if float(r[0]) < t0 or float(r[0]) > t1: continue
		if not r[5]: d.dropped += 1; continue
		if r[1] == "world": d[r[2]] += 1
		else: d.cast += 1; d["p%d" % int(r[3])] += 1
	return d

# ------------------------------------------------------------------ mix
## gain for the cast voice player while this line plays
static func line_gain(id: String) -> float:
	if off: return 0.0
	if speaker_of(id) != "vesk": return 0.0
	return VESK_DB + (VESK_FIGHT_DB if fight_on() else 0.0)

static var _d := 0.0
const DUCK := {"Music": [1.5, 3.0], "SFX": [1.5, 3.5], "World": [1.5, 3.0], "Amb": [2.0, 3.0]}   # extra dB [calm, fight]
## after Snd._duck_process: a further dip under a cast line (sidechain-style: quick in, slow out)
static func duck(snd: Node, dt: float) -> void:
	if off: return
	var talking: bool = snd.talking() and not Game.input_locked
	_d = move_toward(_d, 1.0 if talking else 0.0, dt * (14.0 if talking else 1.6))
	if _d <= 0.001: return
	var f := 1 if fight_on() else 0
	for b in DUCK:
		var e = snd.bus_fx(b, "AudioEffectAmplify")
		if e: e.volume_db -= float(DUCK[b][f]) * _d
