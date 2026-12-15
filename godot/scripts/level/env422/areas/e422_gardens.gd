extends RefCounted
## env422 gardens: the Roof Gardens complex is already dense with beds, hedges, arches and trees, so this round adds
## life rather than things: bees busy round the Hive Grove's three hives (a small swarm at each hive's sunny side, clear
## of the climb up the tall ones), plus the follow-me pollen and butterflies in env422_air.gd. Nothing is built on a
## deck. `--no-env422-gardens` = off (the follow-me set is `--no-env422-air`).
const Air := preload("res://scripts/level/env422/env422_air.gd")

## the hives (final coordinates: gardens.gd's HIVES moved by the spread, x - 30): base, radius, height
const HIVES := [[Vector3(-67.0, 10.0, -60.5), 1.4, 2.0], [Vector3(-68.5, 10.0, -66.3), 1.4, 4.0], [Vector3(-75.5, 10.0, -58.5), 0.9, 1.5]]

static func build(L, B, host: Node3D) -> void:
	var i := 0
	for h in HIVES:
		var base: Vector3 = h[0]; var r: float = h[1]; var hh: float = h[2]
		# the south-east side, at two thirds of the height, a little out from the wall
		var side := Vector3(0.6, 0, 0.8).normalized()
		host.add_child(Air.bees(base + side * (r + 0.7) + Vector3(0, hh * 0.66, 0), i))
		i += 1
