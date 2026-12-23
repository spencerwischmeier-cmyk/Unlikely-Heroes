extends Node
## `--f785-test` (headless, --no-title --no-bots --no-cutscenes): measures how fast the dock turbines really turn: before their breakers are
## thrown, then after. With `--story-from=<a zone after the turbines>` they must be at full speed from the start, as after a Continue.
var L: Node3D
var bad := 0

func _ready() -> void: _run()

func _wait(s: float) -> void:
	for i in roundi(s * Engine.physics_ticks_per_second): await get_tree().physics_frame

## rad/s over half a second, measured on the blades
func _speeds() -> Array:
	var sum := [0.0, 0.0, 0.0]; var was := []
	for tb in L.turbines: was.append((tb.rotor as Node3D).rotation.z)
	for i in 30:
		await get_tree().physics_frame
		for k in 3:
			var z: float = (L.turbines[k].rotor as Node3D).rotation.z
			sum[k] += angle_difference(was[k], z); was[k] = z      # signed: twitching to and fro is not turning
	return sum.map(func(a): return absf(a) * Engine.physics_ticks_per_second / 30.0)

func _check(what: String, s: Array, from: float, to: float) -> void:
	var ok := s.all(func(v): return v >= from and v <= to)
	if not ok: bad += 1
	print("[f785-test] %s: %s rad/s, wanted %.1f to %.1f: %s" % [what, s.map(func(v): return snappedf(v, 0.01)), from, to, "PASS" if ok else "FAIL"])

func _run() -> void:
	await _wait(6.0)
	if Game.is_complete("turbines"): _check("already powered (Continue)", await _speeds(), 8.5, 9.5)
	else:
		_check("breakers not thrown", await _speeds(), 0.05, 1.0)
		for tb in L.turbines: tb.spin = 9.0
		await _wait(1.0)
		_check("a second after power", await _speeds(), 2.0, 6.0)
		await _wait(4.0)
		_check("five seconds after power", await _speeds(), 8.5, 9.5)
	print("[f785-test] %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad))
	get_tree().quit(1 if bad else 0)
