extends Node
## dodgerctx405: Dodger's lines fit what just happened (`--no-dodgerctx405` = off). The logger (dodgerctx405_log.gd)
## uses classify() below, so what it flags is what the gate drops.
##
## A Dodger line is judged when it would START (Snd._voice_now), not when it was asked for: a reaction that waited in
## the voice queue, behind a story line or a retry timer, is checked against the game as it is now.
##   STALE      a reaction to something that happened too long ago (hurt / fall / kill praise / a fight call "Now!" /
##              a find), counted from the event it reacts to, not from when the line was asked for
##   GONE       a fight call about an enemy that is gone (the Chief is down, no plated roller left alive)
##   UNTRUE     "your hull is held together by spite" with the hull refilled; "Combo! Keep it going!" after the chain
##              ended; "Grind time!" off the rail; "Incoming bots" / taunts with no bot near
##   KO         anything but the fall line while the knockout has the screen black; a low-hull line at hull 0 (the knockout pending)
##   CP_CUE     chatter starting right on a checkpoint cue (the cue and the SAVED chip get the moment)
## Plus small per-category rests (CAT_GAP) so one kind of reaction doesn't fill a fight.

static var ON := not OS.get_cmdline_user_args().has("--no-dodgerctx405")
static var stats := {}          # reason -> lines dropped
static var ev := {}             # event -> time (s): hurt, fall, ko, kill, find, lvup, cp, resp, ride_end, call:<kind>
static var cat_t := {}          # category -> last time one played
static var _hooked := false
static var _probe := Callable()      # the first of our listeners: still connected = all are
static func now() -> float: return preload("res://scripts/level/f939/f939.gd").sec()

## (the level's node: keeps the ride / level-up watch current every frame)
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ev = {}; cat_t = {}      # (a reloaded level starts clean; the Game signals stay hooked once)
	# soak495: reload410.drop_script_links takes these lambdas off with the old scene (this script is on a node of it), so
	# after a Quit to Title nothing was noted here again in that session. Hook again when ours is gone
	if _hooked and preload("res://scripts/level/soak495/soak495.gd").ON and not (_probe.is_valid() and Game.player_hurt.is_connected(_probe)): _hooked = false
	_hook()

func _process(_dt: float) -> void:
	tick()

static func _hook() -> void:
	if _hooked: return
	_hooked = true
	# (first in line: Dodger's own handlers answer these signals with a line at once, inside the same emit, so the time
	# has to be set before they run or a fresh reaction is judged by the event before it)
	_probe = func(_h): ev.hurt = now()
	_first(Game.player_hurt, _probe)
	_first(Game.player_fell, func(): ev.fall = now())
	_first(Game.player_downed, func(): ev.ko = now())
	_first(Game.player_respawned, func(_p): ev.resp = now())
	_first(Game.bot_killed, func(_b, _p, _k): ev.kill = now())
	_first(Game.collectible_found, func(_k, _i): ev.find = now())
	_first(Game.checkpoint_reached, func(_p): ev.cp = now())
	_first(Game.combat_event, func(k, _a): ev["call:" + k] = now())

## connect `f` ahead of the signal's other listeners (they are reconnected after it, same flags, same order)
static func _first(sig: Signal, f: Callable) -> void:
	var cons := sig.get_connections()
	for c in cons: sig.disconnect(c.callable)
	sig.connect(f)
	for c in cons: sig.connect(c.callable, c.flags)

static func _ago(k: String) -> float: return now() - float(ev.get(k, -999.0))

## per-frame state the hook can't see (the weapon level-up signal lives on combat, riding on the player)
static var _ride := false
static var _lv_hooked: Object = null
static func tick() -> void:
	_hook()
	var c = Game.combat
	if c and is_instance_valid(c) and _lv_hooked != c and c.has_signal("weapon_level_up"):
		_lv_hooked = c; c.weapon_level_up.connect(func(_i, _l): ev.lvup = now())
	var pl = Game.player
	var r: bool = pl != null and is_instance_valid(pl) and pl.get("riding") == true
	if _ride and not r: ev.ride_end = now()
	_ride = r

# ---------------------------------------------------------------- what a line is
## the bark/call set of a Dodger line ("hurt", "plated", "rallyFirst" -> "rally"), "" for story and other lines
static func kind(id: String) -> String:
	if not id.begins_with("dodger_"): return ""
	var k := id.get_slice("_", 1)
	if k.ends_with("First"): k = k.substr(0, k.length() - 5)
	return k

## fight call set -> the combat_event it answers
const CALL_EV := {"plated": "plated_seen", "crack": "plated_crack", "phase2": "boss_phase2", "quake": "boss_quake",
	"deck": "boss_deck", "drained": "boss_drained", "patch": "patch_seen", "hoarder": "hoarder_seen", "scatter": "hoarder_scatter",
	"welder": "welder_seen", "vent": "welder_vent", "chief": "chief_seen", "rally": "chief_rally", "dazed": "chief_dazed",
	"down": "chief_down", "shield": "chief_shield", "medic": "chief_medic", "fried": "chief_fried", "flattened": "chief_flattened"}
## how long after its event a reaction still fits (s). Urgent "hit it now!" calls go stale fast; a first sighting's
## "how to beat it" lesson is still true while that enemy is about, so it gets longer.
const AGE := {"hurt": 3.0, "fall": 4.0, "air": 3.0, "far": 3.0, "multi": 3.0, "rate": 3.0, "combo": 3.0,
	"washer": 6.0, "page": 6.0, "levelup": 6.0, "crack": 3.0, "dazed": 3.0, "fried": 3.0, "flattened": 3.0, "vent": 3.0,
	"scatter": 3.0, "drained": 3.0, "rally": 4.0, "shield": 4.0, "medic": 5.0, "down": 5.0, "quake": 2.5, "deck": 3.0,
	"plated": 6.0, "patch": 6.0, "hoarder": 6.0, "welder": 6.0, "chief": 8.0, "phase2": 8.0}
const FIRST_AGE := 20.0         # a first sighting's lesson ("Plated one! Bolts just bounce off...") while one is about
const EV_OF := {"hurt": "hurt", "fall": "fall", "air": "kill", "far": "kill", "multi": "kill", "rate": "kill", "combo": "kill",
	"washer": "find", "page": "find", "levelup": "lvup"}
## small rests per category (s, after one played): one kind of reaction doesn't take over a fight
const CAT := {"air": "praise", "far": "praise", "multi": "praise", "rate": "praise", "combo": "praise", "comboEnd": "praise",
	"taunt": "taunt", "spawn": "spawn", "hurt": "hurt", "low": "hurt", "fall": "hurt"}
const CAT_GAP := {"praise": 7.0, "taunt": 25.0, "spawn": 12.0, "hurt": 6.0}

static func _bots(r: float, want := "") -> int:
	var n := 0
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or Game.player == null or not is_instance_valid(Game.player): return 0
	var pp: Vector3 = Game.player.global_position
	for b in tree.get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead") == true or not (b is Node3D) or not b.is_inside_tree(): continue
		if want != "" and not _is(b, want): continue
		if (b as Node3D).global_position.distance_to(pp) < r: n += 1
	return n

static func _is(b: Node, want: String) -> bool:
	if want == "plated": return b.get("plated") == true and float(b.get("armor")) > 0.0     # (a cracked one is a plain roller)
	if want == "chief": return b.has_method("kind") and str(b.kind()) == "chief"
	return true

static func ko_busy() -> bool:
	var k = Game.main.get_node_or_null("Knockout") if Game.main else null
	return k != null and k.get("busy") == true

static func hull_low() -> bool:
	var c = Game.combat
	return c != null and is_instance_valid(c) and int(c.get("hull")) <= 2

static func hull_out() -> bool:
	var c = Game.combat
	return c != null and is_instance_valid(c) and int(c.get("hull")) <= 0

static func combo_on() -> bool:
	var d = Game.main.get_node_or_null("Dodger") if Game.main else null
	return d != null and int(d.get("combo")) >= 3 and float(d.get("combo_t")) > 0.0

## the flags for a Dodger line starting now; [] = it fits
static func classify(id: String) -> Array:
	_hook()
	var f := []
	var k := kind(id)
	var first := id.contains("First_")
	if ko_busy() and k != "fall": f.append("KO")
	if k == "": return f        # story / zone lines: truth302, stack219 and bark388 judge those
	var age := -1.0
	if CALL_EV.has(k): age = _ago("call:" + CALL_EV[k])
	elif EV_OF.has(k): age = _ago(EV_OF[k])
	var lim: float = FIRST_AGE if (first and CALL_EV.has(k) and str(CALL_EV[k]).ends_with("_seen")) else float(AGE.get(k, -1.0))
	if lim > 0.0 and age > lim and age < 900.0: f.append("STALE")     # (an event from before the watch began is not judged)
	if k == "plated" and _bots(45.0, "plated") == 0: f.append("GONE")
	if k in ["rally", "dazed", "shield", "medic", "fried", "flattened", "chief"] and _bots(60.0, "chief") == 0: f.append("GONE")
	if k == "low" and hull_out(): f.append("KO")          # (beta 57: the hull is 0, the knockout is about to take the screen)
	if k == "low" and not hull_low(): f.append("UNTRUE")
	if k == "combo" and not combo_on(): f.append("UNTRUE")
	if k == "grind" and not (Game.player != null and is_instance_valid(Game.player) and Game.player.get("riding") == true) and _ago("ride_end") > 1.5: f.append("UNTRUE")     # (read now: the bark comes the frame the ride starts)
	if k in ["spawn", "taunt"] and _bots(40.0) == 0: f.append("UNTRUE")
	if k in ["taunt", "spawn", "combo", "comboEnd", "air", "far", "multi", "rate", "levelup", "grind"] and _ago("cp") < 1.6: f.append("CP_CUE")
	return f

static func _drop(why: String) -> bool:
	stats[why] = int(stats.get(why, 0)) + 1
	return true

## Snd._voice_now: true = skip this Dodger line (it no longer fits the moment)
static func drop(id: String) -> bool:
	if not ON: return false
	if not id.begins_with("dodger"):
		# Dodger's story / zone lines (us_, sky_, l61_...): only the knockout rule (nothing is said into the black)
		# (not the story's own zone lines, which carry the plot: those wait their turn as before)
		if ko_busy() and str(Snd.script_lines.get(id, [""])[0]) == "dodger" and not _zone_line(id): return _drop("KO")
		return false
	if Game.input_locked and not ko_busy(): return false       # cutscenes keep every line
	tick()
	var f := classify(id)
	if not f.is_empty(): return _drop(str(f[0]))
	var c: String = CAT.get(kind(id), "")
	if c != "":
		if now() - float(cat_t.get(c, -999.0)) < float(CAT_GAP.get(c, 0.0)): return _drop("rest_" + c)
		cat_t[c] = now()
	return false

static func _zone_line(id: String) -> bool:
	var T302 = preload("res://scripts/level/truth302/truth302.gd")
	T302._build_map()
	return T302._map.has(id)

## Snd.bark: the line of a set to say. A line not heard yet this session first, else the one heard longest ago (the
## old pick was any line but the last: over a long session two or three lines of a set came up again and again).
static var said := {}           # line id -> time it was picked
static func pick(ids: Array) -> String:
	if not ON or ids.is_empty(): return ids.pick_random() if not ids.is_empty() else ""
	var fresh := ids.filter(func(i): return not said.has(i))
	var id: String
	if not fresh.is_empty(): id = fresh.pick_random()
	else:
		id = ids[0]
		for i in ids: if float(said[i]) < float(said[id]): id = i
	said[id] = now()
	return id

## crowd / liberation one-shots (via bark388.world_ok): a citizen doesn't start a line over Dodger's (a line of his
## playing on the cast voice); the city's PA is a loudspeaker and keeps its own timing
static func world_ok(id: String) -> bool:
	if not ON or id.begins_with("panic_pa_"): return true
	var vp: AudioStreamPlayer = Snd.voice_player
	if vp == null or not vp.playing or vp.stream == null or vp.stream is AudioStreamWAV: return true
	if not vp.stream.resource_path.get_file().begins_with("dodger") and str(Snd.script_lines.get(vp.stream.resource_path.get_file().get_basename(), [""])[0]) != "dodger": return true
	return not _drop("over_dodger")
