extends Node
## open495, live: the talk from the launch crank to the plaza reveal keeps up with the player.
##  - CRANK   whacking the crank while Dodger is still asking for it cuts to "I'm up! I'm up!" (he used to go on with
##            "...Okay, not gently. It's stuck." for up to 5 s, already in the air, and everything after ran late).
##  - ROUTE   "The plaza's down the old tram line! Jump the gap..." is dropped once Vesk is at the gap.
##  - REVEAL  "Whoa! Vesk, look!" belongs to the leap over the gap, while the view is open (3.3 s). It came up to 4 s late,
##            behind the launch talk: whatever of that is still queued goes, and Dodger cuts his own line short for it.
## Asleep once the reveal line has been said. `--open495-log` prints what it does.
const S219 := preload("res://scripts/level/stack219/stack219.gd")
const GAP_Z := 78.0      # final coordinates: the viaduct's broken edge is at z 73
var log_on := OS.get_cmdline_user_args().has("--open495-log")
var _jo: Node

func _ready() -> void:
	_jo = get_parent().get_node_or_null("JunkOpening")     # (Game.level is not set yet while the level builds)
	Game.zone_cleared.connect(_on_clear)
	if _jo == null: set_process(false)

func _log(s: String) -> void:
	if log_on: print("[open495] ", s)

func _playing(id: String) -> bool:
	return S219._cur == id and Snd.talking()

func _on_clear(id: String) -> void:
	if id == "plaza": set_process(false)
	elif id == "dodger_launch": _crank.call_deferred()     # (after the zone's clear lines are queued)

func _crank() -> void:
	if not _playing("sky_junk_clear_1") or not Snd.voice_queue.has("sky_dodger_up_1"): return
	Snd.voice_queue.erase("sky_dodger_up_1")
	Snd.voice("sky_dodger_up_1", true)
	_log("crank: straight to I'm up")

func _process(_dt: float) -> void:
	if float(_jo._route_line) > 0.0 and Game.player and (Game.player as Node3D).global_position.z < GAP_Z:
		_jo._route_line = -1.0
		_log("route line dropped at the gap")
	if float(_jo._reveal_t) < 0.0: return
	for l in ["sky_dodger_up_2", "junk_route_1"]:
		if Snd.voice_queue.has(l): Snd.voice_queue.erase(l); _log("reveal: dropped queued " + l)
	if Snd.voice_queue.has("junk_reveal_1") and (_playing("sky_dodger_up_1") or _playing("junk_route_1")):
		Snd.voice_queue.erase("junk_reveal_1")
		Snd.voice("junk_reveal_1", true)
		_log("reveal: Dodger cuts himself short")
	if _playing("junk_reveal_1"): set_process(false)
