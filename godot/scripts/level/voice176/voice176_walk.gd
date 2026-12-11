extends Node
## voice176 dev tool: `--voice176-walk=<secs>`. Walks Vesk round the Dock Plaza (teleporting along a loop at ~6 m/s so no input
## is needed; `--voice176-fight` stands still instead, for use with `--enemy-test=zone --story-from=plaza --et-bot`),
## then prints the voice lines heard per minute by class. Run it with and without `--no-voice176` for before / after.
const V := preload("res://scripts/level/voice176/voice176.gd")
var secs := 180.0
var fight := false
var t0 := 0.0
var started := false
var wp: Array = []
var i := 0
var next_rep := 30.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--voice176-walk="): secs = float(a.get_slice("=", 1))
	fight = OS.get_cmdline_user_args().has("--voice176-fight")
	Snd.line_started.connect(_on_line)

func _process(dt: float) -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl) or Game.level == null or Game.input_locked: return
	if t0 == 0.0 and started: return
	if not started:
		started = true
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 4.0): return
		t0 = V.now()
		var r: Rect2 = Game.level.islands.plaza
		var c := r.get_center(); var hx := r.size.x * 0.3; var hz := r.size.y * 0.3
		for k in 12:
			var a := TAU * k / 12.0
			wp.append(Vector3(c.x + cos(a) * hx, 0.3, c.y + sin(a) * hz))
		print("[v176-walk] start, plaza centre %s, off=%s fight=%s" % [c, V.off, fight])
		return
	var el := V.now() - t0
	if not fight and not wp.is_empty():
		var to: Vector3 = (wp[i] as Vector3) - pl.global_position; to.y = 0.0
		if to.length() < 1.0: i = (i + 1) % wp.size()
		else:
			pl.global_position += to.normalized() * 6.0 * dt
			pl.velocity = Vector3.ZERO
	if el >= next_rep:
		next_rep += 30.0
		print("[v176-walk] %.0f s %s" % [el, V.summary(t0, V.now())])
	if el >= secs:
		var s := V.summary(t0, V.now())
		var mins := secs / 60.0
		var played := int(s.cast) + int(s.citizen) + int(s.pa)
		print("[v176-walk] DONE %.0f s: heard %d lines = %.1f/min (cast %d, citizens %d, PA %d); asked-but-dropped %d; by priority story %d mission %d hint %d ambient %d" % [secs, played, played / mins, s.cast, s.citizen, s.pa, s.dropped, s.p0, s.p1, s.p2, s.p3])
		get_tree().quit(0)

## 0.7 s into each cast line: where the buses sit (dB), once the dip has settled
func _on_line(id: String, who: String, _t: String) -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.7): return
	if Snd.voice_player == null or not Snd.talking(): return
	var d := []
	for b in ["Music", "SFX", "Amb", "World"]:
		var e = Snd.bus_fx(b, "AudioEffectAmplify")
		d.append("%s %.1f" % [b, e.volume_db if e else 0.0])
	print("[v176-duck] %s (%s) fight=%s voice gain %.1f dB | %s" % [id, who, V.fight_on(), Snd.voice_player.volume_db, ", ".join(d)])
