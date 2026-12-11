extends Node
## arrive248 (`--no-arrive248` = off): the first 30-60 s after arriving in each later story area, played as a new player by
## arrive248_probe.gd (open237's walkers, started where the previous area ends). What it found and what is changed here:
##  - REVEAL  out of the junkyard, the signal-beam reveal is a two-line exchange: Dodger's "Whoa! Vesk, look! That beam on the
##            mast. That's the signal!" and, 3.7 s later, Vesk's "Course it's on top of something tall." The Dock Plaza begins
##            ~2 s after the first line (Dodger's "Bots! On OUR dock!" and Vesk's reply are queued), so Vesk's answer about the
##            beam came 8.6 s late, after the plaza talk and as the first bots arrived. His reply now goes to the front of the
##            queue, straight after Dodger's line, while that line is playing or just finished.
## Flags: --no-arrive248 (all of it), --arrive248-log (prints what it does).
var log_on := OS.get_cmdline_user_args().has("--arrive248-log")
var _now := 0.0
var _rev1_t := -1.0

func _ready() -> void:
	Snd.line_started.connect(_on_line)

func _log(s: String) -> void:
	if log_on: print("[arrive248] %.1f %s" % [_now, s])

func _on_line(id: String, _sp: String, _tx: String) -> void:
	if id == "junk_reveal_1": _rev1_t = _now
	elif id == "junk_reveal_2": _rev1_t = -1.0

func _process(dt: float) -> void:
	_now += dt
	if _rev1_t >= 0.0: _reveal_reply()

## the reveal's reply right behind its line (queued after the plaza talk otherwise)
func _reveal_reply() -> void:
	if _now - _rev1_t > 12.0: _rev1_t = -1.0; return
	var i := Snd.voice_queue.find("junk_reveal_2")
	if i > 0:
		Snd.voice_queue.remove_at(i); Snd.voice_queue.insert(0, "junk_reveal_2")
		_log("reveal: Vesk's reply moved ahead of %d queued line(s)" % i)
