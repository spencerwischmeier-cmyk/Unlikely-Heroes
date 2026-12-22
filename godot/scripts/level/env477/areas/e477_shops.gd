extends RefCounted
## env477 shops: Gizmart and the shop fronts on the plaza's north side (facade z ~43.4, x ~-18..-10, roofs at 5 m; the
## street in front is the plaza's fight floor and the signs hang on the facade, so nothing goes on either). On the roofs:
## two brick chimney pots (their smoke is a calm-only sign of people at home, e477_calm.gd) and a pennant on the west
## building's front corner. Each spot is checked by a ray down onto a roof first. `--no-env477-shops` = off.
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const K5 := preload("res://scripts/level/env451/env451_kit.gd")
const K7 := preload("res://scripts/level/env477/env477_kit.gd")
const W516 := preload("res://scripts/level/wall516/wall516.gd")
const VIS := 110.0
const ROOF_Y := 5.0
const CHIMNEYS := [Vector2(-16.6, 44.7), Vector2(-11.8, 44.6)]

static func roof(L, x: float, z: float) -> float:
	var h := K7.ray(L, Vector3(x, 20.0, z), Vector3(x, 0.5, z))
	if h.is_empty() or absf((h.position as Vector3).y - ROOF_Y) > 0.4:
		if OS.get_cmdline_user_args().has("--env477-log"): print("[env477] no roof at ", Vector2(x, z), ": ", "none" if h.is_empty() else str(h.position) + " " + str(h.collider))
		return INF
	return (h.position as Vector3).y

## a chimney pot's top (world), for e477_calm's smoke
static func chimney_tops(L) -> Array:
	var out: Array = []
	for c in CHIMNEYS:
		var y := roof(L, c.x, c.y)
		if y != INF: out.append(Vector3(c.x, y + 1.7, c.y))   # tall enough to read over the parapet from the street
	return out

static func build(L, B, host: Node3D) -> void:
	var log_on := OS.get_cmdline_user_args().has("--env477-log")
	var brick := Kit.paint("chim477", Color(0.62, 0.36, 0.28), 0.85)
	if W516.on(): brick = W516.brick(Color(0.62, 0.36, 0.28), 0.85)
	var pot := Kit.paint("chimpot477", Color(0.72, 0.5, 0.36), 0.8)
	for top in chimney_tops(L):
		var t: Vector3 = top
		B.add("chim477", Kit.K.ubox(), brick, Transform3D(Basis().scaled(Vector3(0.55, 1.5, 0.55)), t - Vector3(0, 0.95, 0)))
		B.add("chimpot477", Kit.ucyl(), pot, Transform3D(Basis().scaled(Vector3(0.24, 0.3, 0.24)), t - Vector3(0, 0.08, 0)))
		if W516.on():      # wall516: two courses stepping out under the top, a mortar bed, a collar on the pot
			B.add("chim477", Kit.K.ubox(), brick, Transform3D(Basis().scaled(Vector3(0.63, 0.085, 0.63)), t - Vector3(0, 0.36, 0)))
			B.add("chim477", Kit.K.ubox(), brick, Transform3D(Basis().scaled(Vector3(0.7, 0.085, 0.7)), t - Vector3(0, 0.275, 0)))
			B.add("chimbed477", Kit.K.ubox(), Kit.paint("chimbed477", Color(0.7, 0.66, 0.6), 0.9), Transform3D(Basis().scaled(Vector3(0.48, 0.07, 0.48)), t - Vector3(0, 0.2, 0)))
			B.add("chimpot477", Kit.ucyl(), pot, Transform3D(Basis().scaled(Vector3(0.3, 0.05, 0.3)), t + Vector3(0, 0.05, 0)))
		if log_on: print("[env477] shops chimney at ", t)
	var f := Vector3(-21.5, 0.0, 36.0)
	f.y = roof(L, f.x, f.z)
	if f.y != INF and not K7.near_sign(L, f, 3.0):
		K5.pennant(B, host, f, 2.6, Color(0.98, 0.74, 0.2))
		if log_on: print("[env477] shops pennant at ", f)
