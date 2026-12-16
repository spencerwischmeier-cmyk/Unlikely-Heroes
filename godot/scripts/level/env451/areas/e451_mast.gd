extends RefCounted
## env451 mast: the Signal Mast's decks high in the wind (the gallery, the landing, the dish deck, the relay pylon and its
## top, the terminal, the cable station). Cloud wisps welling up past the rims (env422's rim mist), cup anemometers spinning
## on two rim brackets, and long wind streaks racing over the pylon top and the dish deck. The pylon deck is a fight
## floor: nothing on it. `--no-env451-mast` = off.
const R := preload("res://scripts/level/env451/areas/_rim.gd")
const K5 := preload("res://scripts/level/env451/env451_kit.gd")
const A22 := preload("res://scripts/level/env422/env422_air.gd")
const Air := preload("res://scripts/level/env451/env451_air.gd")
static func build(L, B, host: Node3D) -> void:
	var an: Array = R.anemometers(L, B, host, ["mast_pylon_top", "dish_deck", "gallery"], 2)
	R.log_pts("mast anemometer", an)
	var i := 0
	for s in K5.rim_spots(L, ["gallery", "mast_pylon", "mast_landing", "mast_pylon_top"], 14.0, 4, 3.0, an):
		var p: Vector3 = (s[0] as Vector3) + (s[1] as Vector3) * 0.9 - Vector3.UP * 0.6
		var e: CPUParticles3D = A22.rim_mist(p, 50 + i, s[1], 3.0)
		e.name = "E451_near_mist_%d" % i
		host.add_child(e); i += 1
		R.log_pts("mast mist", [p])
	for nm in ["mast_pylon_top", "dish_deck"]:
		if not L.islands.has(nm): continue
		var rc: Rect2 = L.islands[nm]
		var c := Vector3(rc.get_center().x, float(L.heights[nm]) + 3.0, rc.get_center().y)
		host.add_child(Air.streaks(c, i, 14.0, 4.0)); i += 1
		R.log_pts("mast streaks", [c])
