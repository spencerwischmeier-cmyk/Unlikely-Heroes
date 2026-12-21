extends RefCounted
## env422 market: the Market Terrace and the Spice Bazaar are full of stalls, goods and panic already; what they lacked
## was the small life of a working market:
##  - hanging goods under the stall canopies (strings of dried chillies, garlic plaits, herb bundles, little baskets),
##    hung from the canopy's front and back edges, the lowest point at least 2.0 m up, so nothing reaches a floor or a
##    lane (the stalls are found from market_look's batches, so the goods follow the stalls if they move);
##  - steam rising off the pots stall's pots and a thread of incense from the spice stall (env422_air.gd emitters).
## No colliders, nothing on the terrace floor, no signs. `--no-env422-market` = off.
const K4 := preload("res://scripts/level/env422/env422_kit.gd")
const Air := preload("res://scripts/level/env422/env422_air.gd")
const ML := preload("res://scripts/level/terrace/market_look.gd")
const VIS := 70.0

## stall prop -> [hanging goods kinds (cycled), steam points in the stall's frame (x along, y up, z out to the front), incense]
const STALLS := {
	"mk_stall_fruit": [[3, 2, 3], [], false],
	"mk_stall_spice": [[0, 1, 2, 0, 1], [Vector3(0.6, 1.15, 0.2)], true],
	"mk_stall_pots": [[3, 2, 1, 3], [Vector3(-0.5, 1.1, 0.25), Vector3(0.55, 1.1, 0.15)], false],
	"mk_stall_cloth": [[2, 3, 2], [], false],
}
const MIN_Y := 2.0

static func build(L, B, host: Node3D) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 422
	var steam := 0
	var hung := 0
	for mi in (L as Node).find_children("Market_*", "MultiMeshInstance3D", true, false):
		var nm := String(mi.name)
		var prop := ""
		for k in STALLS:
			if nm.ends_with(k): prop = k
		if prop == "": continue
		var mm: MultiMesh = (mi as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null: continue
		var bb: AABB = mm.mesh.get_aabb()
		var xfs: Array = mi.get_meta("xforms", [])
		var kinds: Array = STALLS[prop][0]
		for xf in xfs:
			var t := xf as Transform3D
			# the canopy: hang from 0.5 m under the top of the stall's bounds, along both long edges, inset from the corners
			var top_y: float = bb.end.y - 0.5
			var long_x: bool = bb.size.x >= bb.size.z
			var span: float = (bb.size.x if long_x else bb.size.z) * 0.62
			var mid := bb.get_center()
			var edge: float = (bb.size.z if long_x else bb.size.x) * 0.5 - 0.3
			var n := 3
			for s in [-1.0, 1.0]:
				for j in n:
					var a: float = -span * 0.5 + span * (j + 0.5) / n + rng.randf_range(-0.12, 0.12)
					var lp := Vector3(mid.x + a, top_y, mid.z + s * edge) if long_x else Vector3(mid.x + s * edge, top_y, mid.z + a)
					var wp: Vector3 = t * lp
					var kind: int = kinds[(j + (0 if s < 0 else 2)) % kinds.size()]
					var ln := 0.8 if kind == 0 else (0.65 if kind == 1 else 0.6)
					if wp.y - ln < t.origin.y + MIN_Y: continue
					preload("res://scripts/level/react495/react495.gd").goods(K4, B, wp, kind, rng, ln); hung += 1   # react495: they swing when hit
			for sp in STALLS[prop][1]:
				host.add_child(Air.stall_steam(t * (sp as Vector3), steam, false)); steam += 1
			if STALLS[prop][2]:
				host.add_child(Air.stall_steam(t * Vector3(-0.7, 1.2, 0.1), steam, true)); steam += 1
	if OS.get_cmdline_user_args().has("--env422-log"):
		print("[env422] market: ", hung, " hanging goods, ", steam, " steam/incense emitters")
