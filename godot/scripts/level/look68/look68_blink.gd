extends Node3D
## look68: slow amber pulse on the hero masts' beacons (a few shared materials, PC only; no per-frame allocations).
var mats: Array = []
var _t := 0.0

func _process(dt: float) -> void:
	_t += dt
	for i in mats.size():
		var m: StandardMaterial3D = mats[i]
		m.emission_energy_multiplier = 2.0 + 2.6 * maxf(0.0, sin(_t * 2.2 + i * 1.7))
