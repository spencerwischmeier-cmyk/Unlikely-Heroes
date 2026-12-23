extends RefCounted
## f785 (level 1, PC, `--no-f785` = off): the dock wind turbines turn at the speed the story gives them. kit.gd spins every "rotor" with an
## endless tween, which wrote its own 1.8 rad/s over the level's speed each frame: they never idled before their breaker was thrown
## and never sped up after it. The tween goes, and the shown speed follows the level's (0.45 idle, up to 7 while a breaker charges,
## 9 with power) at the pace of a heavy rotor. After a Continue past the turbines they are at full speed at once.
static var ON: bool = preload("res://scripts/device.gd").tier() == "pc" and not OS.get_cmdline_user_args().has("--no-f785")
const PACE := 2.5        # rad/s gained or lost in a second

## turns one of level_skyharbor.gd's turbines, every physics tick
static func turn(tb: Dictionary, dt: float) -> void:
	var rotor: Node3D = tb.rotor
	if not ON:
		rotor.rotate_object_local(Vector3.FORWARD, tb.spin * dt)
		return
	if not tb.has("now"):
		var tw: Tween = rotor.get_meta("kit_spin") if rotor.has_meta("kit_spin") else null
		if tw: tw.kill()
		tb.now = 9.0 if Game.is_complete("turbines") else float(tb.spin)
	tb.now = move_toward(tb.now, tb.spin, PACE * dt)
	rotor.rotation.z = fposmod(rotor.rotation.z + tb.now * dt, TAU)       # the way round the tween turned them
