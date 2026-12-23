extends Node
## Vesk's fight barks (2026-11-28; lines in art/voice_vesk.py, audio/voice/vesk_<kind>_<n>): grumbles for a
## Plated Roller's shell cracking (crack), jumping a Quake Stomp shockwave (quakeJump), a fight clearing
## (clear) and a route skirmish starting (skirmish). Never over a voice line.
## Shared moments: when Dodger would react to the same thing (a shell cracking, a skirmish starting) the two
## take turns leading (`leads(kind)`, asked by dodger.gd and route_skirmish.gd): on Vesk's turn he speaks and
## Dodger stays quiet or chips in with a short follow-up after; on Dodger's turn Vesk may answer once he's done.
## A story fight's clear: if nothing is playing or queued at that moment, Vesk's line goes out right away, so it
## plays before the story's clear lines (which queue behind it) instead of waiting them out.
## `--no-vesk-calls` turns them off; `--vesk-calls-debug` prints each decision and a count summary at exit.

## kind -> [delay s, chance, cooldown s]
const CALLS := {"crack": [1.1, 0.5, 20.0], "quakeJump": [0.45, 0.55, 18.0], "clear": [1.4, 0.75, 25.0], "skirmish": [1.8, 0.8, 45.0]}

var on := true
var debug := false
var next_ok := {}               # kind -> time it may speak again
var dodger_until := 0.0         # quiet until then (Dodger just spoke)
var last_stamp := 0.0
var last_clear := -99.0
var skirmish_was := false
var _tick := 0.0
var every_frame := OS.get_cmdline_user_args().has("--no-lite-extra")
var ring_seen := {}             # quake rings already judged
var turn := {}                  # kind -> true when it's Vesk's turn to lead
var counts := {}                # "kind:outcome" -> n (debug summary)
var last_busy := -99.0          # last time a voice line was playing

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	on = not args.has("--no-vesk-calls")
	debug = args.has("--vesk-calls-debug")
	if not on: return
	Snd.line_started.connect(_on_line)
	Game.zone_cleared.connect(_on_zone_cleared)
	# a shell crack Dodger didn't ask about (his own call on cooldown, first sighting...): Vesk's own chance
	Game.combat_event.connect(func(kind: String, _at: Vector3):
		if kind == "plated_crack": _crack_check.call_deferred(Engine.get_process_frames()))

func _exit_tree() -> void:
	if debug: print("[vesk-calls] summary ", counts)

func _count(k: String) -> void:
	counts[k] = int(counts.get(k, 0)) + 1
	if debug: print("[vesk-calls] ", k, " ", counts)

func _now() -> float:
	return preload("res://scripts/level/f939/f939.gd").sec()

func _on_line(id: String, speaker: String, _text: String) -> void:
	if speaker == "dodger" or id.begins_with("dodger"):
		var n := 2.5
		var path := Snd.vpath(id)
		if ResourceLoader.exists(path): n += (load(path) as AudioStream).get_length()
		dodger_until = maxf(dodger_until, _now() + n)

## Asked by Dodger's side when both would react to `kind`: true = Vesk leads this one (and is already on it),
## so Dodger should hold back. Alternates, starting with Vesk; never when Vesk's line isn't ready.
func leads(kind: String) -> bool:
	asked[kind] = Engine.get_process_frames()
	if not on or not CALLS.has(kind) or Game.input_locked: return false
	if _now() < float(next_ok.get(kind, 0.0)) or _talking(): return false
	var v: bool = turn.get(kind, true)
	turn[kind] = not v
	if not v:
		_count(kind + ":dodger_leads")
		_want(kind)      # he may answer after Dodger
		return false
	_count(kind + ":vesk_leads")
	next_ok[kind] = _now() + float(CALLS[kind][2])
	get_tree().create_timer(0.25, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(_speak.bind(kind, 0))
	return true

var asked := {}                 # kind -> frame leads() was last asked
func _crack_check(frame: int) -> void:
	if int(asked.get("crack", -1)) != frame: _want("crack")

func _speak(kind: String, tries: int) -> void:
	if _talking():
		if tries < 6: get_tree().create_timer(0.5, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(_speak.bind(kind, tries + 1))
		return
	Snd.bark("vesk", kind)
	_count(kind + ":spoken")

func _want(kind: String) -> void:
	if _now() < float(next_ok.get(kind, 0.0)): return
	get_tree().create_timer(CALLS[kind][0], not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(_try.bind(kind, 0))

func _talking() -> bool:
	return Snd.voice_player != null and Snd.voice_player.playing

func _queued() -> bool:
	return _talking() or not Snd.voice_queue.is_empty()

func _try(kind: String, tries: int) -> void:
	if Game.input_locked or not is_instance_valid(Game.player): return
	var now := _now()
	if now < float(next_ok.get(kind, 0.0)): return
	if _talking() or now < dodger_until:
		# he can answer Dodger once Dodger is done (a quake jump is a now-or-never moment)
		if kind != "quakeJump" and tries < 7: get_tree().create_timer(1.0, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(_try.bind(kind, tries + 1))
		else: _count(kind + ":skipped_talking")
		return
	next_ok[kind] = now + float(CALLS[kind][2]) * 0.5   # even a lost roll waits a while
	if randf() > float(CALLS[kind][1]):
		_count(kind + ":lost_roll")
		return
	next_ok[kind] = now + float(CALLS[kind][2])
	Snd.bark("vesk", kind)
	_count(kind + ":spoken")

## a story fight cleared: speak now, ahead of the clear lines story.gd is about to queue, if the air is clear
func _on_zone_cleared(id: String) -> void:
	var fight := false
	if Game.story and "zones" in Game.story:
		for z in Game.story.zones: if z.get("id", "") == id and z.get("kind", "") in ["", "fight"]: fight = true   # as fight_reward.gd
	if not fight or Game.input_locked: return
	last_clear = _now()
	if _now() < float(next_ok.get("clear", 0.0)): return
	# needs about a second of quiet on the voice channel (nothing playing or queued)
	if _queued() or _now() - last_busy < 0.9:
		_count("clear:story_busy"); _want("clear"); return
	if randf() > float(CALLS.clear[1]): _count("clear:lost_roll"); return
	next_ok["clear"] = _now() + float(CALLS.clear[2])
	Snd.bark("vesk", "clear")
	_count("clear:spoken_before_story")

func _process(dt: float) -> void:
	if not on or Game.main == null: return
	if _talking(): last_busy = _now()
	# 10 Hz is plenty for the checks below (two node lookups and a group query each time)
	_tick -= dt
	if _tick > 0.0 and not every_frame: return
	_tick = 0.1
	# FIGHT CLEAR / SKIRMISH CLEAR stamp (a story fight's clear is handled in _on_zone_cleared)
	var fr: Node = Game.main.get_node_or_null("FightReward")
	if fr and fr.get("stamp_t") != null:
		var st: float = fr.stamp_t
		if st > last_stamp + 0.5 and _now() - last_clear > 2.0: _want("clear")
		last_stamp = st
	# a route skirmish started (route_skirmish.gd asks leads("skirmish") first; this catches Dodger's turn)
	var rs: Node = Game.main.get_node_or_null("RouteSkirmish")
	if rs and rs.get("active") != null:
		var a: bool = not (rs.active as Dictionary).is_empty()
		if a and not skirmish_was and _now() > float(next_ok.get("skirmish", 0.0)): _want("skirmish")
		skirmish_was = a
	_quake_jumps()

## a Quake Stomp ring rolled past Vesk while he was in the air (crane bot's ring didn't hit him)
func _quake_jumps() -> void:
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl): return
	for b in get_tree().get_nodes_in_group("boss"):
		var rings = b.get("quake_rings")
		if not (rings is Array): continue
		var bp: Vector3 = (b as Node3D).global_position
		var dist := Vector2(pl.global_position.x - bp.x, pl.global_position.z - bp.z).length()
		for q in rings:
			var key: int = (q.node as Object).get_instance_id() if is_instance_valid(q.get("node")) else 0
			if key == 0 or ring_seen.has(key): continue
			if float(q.r) > dist + 0.8:
				ring_seen[key] = true
				if not q.hit and pl.global_position.y - bp.y > 0.5: _want("quakeJump")
	if ring_seen.size() > 64: ring_seen.clear()
