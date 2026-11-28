extends Node
## Vesk's fight barks (2026-11-28; lines in art/voice_vesk.py, audio/voice/vesk_<kind>_<n>): rare grumbles
## for a Plated Roller's shell cracking (crack), jumping a Quake Stomp shockwave (quakeJump), the FIGHT CLEAR
## stamp (clear) and a route skirmish starting (skirmish). Each waits a beat after its moment and only
## speaks if nobody is talking: never over a voice line, and not within a couple of seconds of Dodger
## (who often reacts to the same moment). Long cooldowns and a chance roll keep them rare.
## `--no-vesk-calls` turns them off; `--vesk-calls-debug` prints each decision.

## kind -> [delay s, chance, cooldown s]
const CALLS := {"crack": [1.1, 0.45, 30.0], "quakeJump": [0.45, 0.5, 20.0], "clear": [1.4, 0.6, 40.0], "skirmish": [1.8, 0.75, 60.0]}

var on := true
var debug := false
var next_ok := {}               # kind -> time it may speak again
var dodger_until := 0.0         # quiet until then (Dodger just spoke)
var last_stamp := 0.0
var skirmish_was := false
var _tick := 0.0
var every_frame := OS.get_cmdline_user_args().has("--no-lite-extra")
var ring_seen := {}             # quake rings already judged

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	on = not args.has("--no-vesk-calls")
	debug = args.has("--vesk-calls-debug")
	if not on: return
	Game.combat_event.connect(func(kind: String, _at: Vector3): if kind == "plated_crack": _want("crack"))
	Snd.line_started.connect(_on_line)

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _on_line(id: String, speaker: String, _text: String) -> void:
	if speaker == "dodger" or id.begins_with("dodger"):
		var n := 2.5
		var path := "res://audio/voice/%s.ogg" % id
		if ResourceLoader.exists(path): n += (load(path) as AudioStream).get_length()
		dodger_until = maxf(dodger_until, _now() + n)

func _want(kind: String) -> void:
	if _now() < float(next_ok.get(kind, 0.0)): return
	get_tree().create_timer(CALLS[kind][0]).timeout.connect(_try.bind(kind, 0))

func _talking() -> bool:
	return Snd.voice_player != null and Snd.voice_player.playing

func _try(kind: String, tries: int) -> void:
	if Game.input_locked or not is_instance_valid(Game.player): return
	var now := _now()
	if now < float(next_ok.get(kind, 0.0)): return
	if _talking() or now < dodger_until:
		# a skirmish or fight-clear line can answer Dodger once he's done; the rest let the moment go
		if kind in ["skirmish", "clear"] and tries < 7: get_tree().create_timer(1.0).timeout.connect(_try.bind(kind, tries + 1))
		elif debug: print("[vesk-calls] %s skipped (someone talking)" % kind)
		return
	next_ok[kind] = now + float(CALLS[kind][2]) * 0.5   # even a lost roll waits a while
	if randf() > float(CALLS[kind][1]):
		if debug: print("[vesk-calls] %s lost the roll" % kind)
		return
	next_ok[kind] = now + float(CALLS[kind][2])
	Snd.bark("vesk", kind)
	if debug: print("[vesk-calls] %s spoken" % kind)

func _process(dt: float) -> void:
	if not on or Game.main == null: return
	# 10 Hz is plenty for these checks (two node lookups and a group query each time)
	_tick -= dt
	if _tick > 0.0 and not every_frame: return
	_tick = 0.1
	# FIGHT CLEAR (and SKIRMISH CLEAR) stamp went up
	var fr: Node = Game.main.get_node_or_null("FightReward")
	if fr and fr.get("stamp_t") != null:
		var st: float = fr.stamp_t
		if st > last_stamp + 0.5: _want("clear")
		last_stamp = st
	# a route skirmish started
	var rs: Node = Game.main.get_node_or_null("RouteSkirmish")
	if rs and rs.get("active") != null:
		var a: bool = not (rs.active as Dictionary).is_empty()
		if a and not skirmish_was: _want("skirmish")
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
