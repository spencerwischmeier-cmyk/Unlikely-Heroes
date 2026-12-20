extends RefCounted
## small490 (H290): small fixes from health487. `--no-small490` turns the game changes off.
##  - Crowd starts in step (health487 issue 4): a shared trigger (liberation cheers, a fight's alarm, Vesk landing in
##    a crowd) made the panic crowd start the same canned clip on one frame; repeat271's phase() starts each at a
##    point of its own, but the starts were still together. Now the first person to start a canned clip does so at
##    once, and anyone starting the same clip within WINDOW s after waits DELAY s more (a ripple through the crowd,
##    not one beat). A lone reaction is not held up. The delays come from this file's own generator, seeded, so
##    the global RNG that blob262 pins for the level's dressing is never drawn from.
##  - Plaza notice corner (health487 issue 7): see small490_snag.gd.

static var ON := not OS.get_cmdline_user_args().has("--no-small490")
const STAGGER := ["wave", "hop", "shout", "cower", "cheer"]
const WINDOW := 0.35
const DELAY := Vector2(0.12, 0.85)
static var _rng: RandomNumberGenerator = null
static var _last := {}      # clip name -> game time of the latest start of it

static func _now() -> float:
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)

## crowd.gd's _play, once p.anim is set: true when the start of `clip` is held back (tick() starts it)
static func defer(p: Dictionary, clip: String, blend: float) -> bool:
	if not ON or not (clip in STAGGER):
		p.erase("s490"); return false
	var now := _now()
	var last := float(_last.get(clip, -99.0))
	_last[clip] = now
	if now - last > WINDOW:
		p.erase("s490"); return false
	if _rng == null:
		_rng = RandomNumberGenerator.new(); _rng.seed = 490
	p.s490 = [clip, blend, _rng.randf_range(DELAY.x, DELAY.y)]
	return true

## crowd.gd's _step: start a held clip once its delay is up
static func tick(p: Dictionary, dt: float) -> void:
	var s: Array = p.s490
	s[2] = float(s[2]) - dt
	if float(s[2]) > 0.0: return
	p.erase("s490")
	if String(p.get("anim", "")) != String(s[0]): return      # moved on to another clip meanwhile
	var ap: AnimationPlayer = p.ap
	if ap == null or not ap.has_animation(String(s[0])): return
	ap.play(String(s[0]), float(s[1])); preload("res://scripts/level/repeat271/repeat271.gd").phase(ap, String(s[0]))
