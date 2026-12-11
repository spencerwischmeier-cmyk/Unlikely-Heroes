extends Node
## arrive248 (`--no-arrive248` = off): the first 30-60 s after arriving in each later story area, played as a new player by
## arrive248_probe.gd (open237's walkers, started where the previous area ends). What it found and what is changed here:
##  - REVEAL  out of the junkyard, the signal-beam reveal is a two-line exchange: Dodger's "Whoa! Vesk, look! That beam on the
##            mast. That's the signal!" and, 3.7 s later, Vesk's "Course it's on top of something tall." The Dock Plaza begins
##            ~2 s after the first line (Dodger's "Bots! On OUR dock!" and Vesk's reply are queued), so Vesk's answer about the
##            beam came 8.6 s late, after the plaza talk and as the first bots arrived. His reply now goes to the front of the
##            queue, straight after Dodger's line, while that line is playing or just finished. (Headless runs play voice
##            on the wall clock, which runs ahead of game time under load: there "Bots! On OUR dock!" seemed to cut the
##            beam line 2 s in. In a real-time game it queues behind it.)
##  - DOCKS   the arrival bark "Cargo Docks! I can smell the rust from here." started on the same frame as the docks'
##            own intro ("Cargo docks. Lots of boxes...", held by stack219 behind the notice), whose YIELD cut it at once.
##            While the story is waiting to begin a zone Vesk is already in, lines61 chatter and arrival barks wait too,
##            and an arrival bark still waiting when that zone's intro starts is dropped (the intro names the place;
##            the pair came 10 s later as a second "Cargo docks!"). Not marked heard: a later visit can still use it.
##  - MAST    from the pylon's checkpoint the beacon skipped the pylon lift (Vesk was nearer the goal than the lift is,
##            but 10 m under it) and stood on the pylon top: a way-in is now only passed by distance once Vesk is up
##            at its height when the goal is above it (wayfinding._via_or_goal, one line, same flag).
## Flags: --no-arrive248 (all of it), --arrive248-log (prints what it does).
var log_on := OS.get_cmdline_user_args().has("--arrive248-log")
var _now := 0.0
var _rev1_t := -1.0

func _ready() -> void:
	Snd.line_started.connect(_on_line)
	Game.zone_entered.connect(_on_zone)

func _log(s: String) -> void:
	if log_on: print("[arrive248] %.1f %s" % [_now, s])

func _on_line(id: String, _sp: String, _tx: String) -> void:
	if id == "junk_reveal_1": _rev1_t = _now
	elif id == "junk_reveal_2": _rev1_t = -1.0

func _process(dt: float) -> void:
	_now += dt
	if _rev1_t >= 0.0: _reveal_reply()
	_zone_wait()

## the reveal's reply right behind its line (queued after the plaza talk otherwise)
func _reveal_reply() -> void:
	if _now - _rev1_t > 12.0: _rev1_t = -1.0; return
	var i := Snd.voice_queue.find("junk_reveal_2")
	if i > 0:
		Snd.voice_queue.remove_at(i); Snd.voice_queue.insert(0, "junk_reveal_2")
		_log("reveal: Vesk's reply moved ahead of %d queued line(s)" % i)


## the story is waiting to begin the zone Vesk is in (stack219 holding it behind talk): no chatter or arrival bark now,
## or it starts on the very frame the zone's own intro cuts it
func _zone_wait() -> void:
	var st = Game.story
	if st == null or Game.player == null or st.get("active") != false or not st.has_method("_inside"): return
	var i: int = st.index
	if i < 0 or i >= st.zones.size(): return
	if _l61s == null: _l61s = load("res://scripts/systems/lines61.gd")
	var L61: Node = _l61s.inst
	if L61 == null or not is_instance_valid(L61): return
	if st._inside(st.zones[i], Game.player.global_position):
		L61._hold(0.6)
		if not _waited: _waited = true; _log("zone wait: chatter held while %s waits to begin" % st.zones[i].id)
	else: _waited = false

var _waited := false

func _on_zone(id: String) -> void:
	if not _waited: return
	_waited = false
	if _l61s == null: _l61s = load("res://scripts/systems/lines61.gd")
	var L61: Node = _l61s.inst
	if L61 == null or not is_instance_valid(L61): return
	var pend: Array = L61.get("pend")
	for i in range(pend.size() - 1, -1, -1):
		if String(pend[i].key).begins_with("arrive_"):
			_log("zone wait: %s began, its arrival bark %s dropped" % [id, pend[i].key]); pend.remove_at(i)
var _l61s: Script = null
