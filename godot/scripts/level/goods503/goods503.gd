extends RefCounted
## goods503: what the market stalls sell looked like balls and tubes up close. The same pieces in the same places and
## colours now read as fruit, hats, prop-pops, lidded jars, bowls of heaped spice, filled sacks and stool cushions.
## PC tier only, `--no-goods503` turns it off. Every shape here fits the unit ball or unit tube it stands in for
## (radius 0.5, height 1), so each caller keeps its own transform. Shape maker: look501's lathe.
const Look501 := preload("res://scripts/level/look501/look501.gd")
const Device := preload("res://scripts/device.gd")

static var ON := not OS.get_cmdline_user_args().has("--no-goods503")
static var _made := {}

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

## the finished shape called `what`, or `plain` when this is off
static func pick(what: String, plain: Mesh) -> Mesh:
	if not on(): return plain
	match what:
		"jar0": return Look501._lathe("g_jar0", [0, -0.5, 0.36, -0.5, 0.42, -0.46, 0.49, -0.2, 0.5, -0.02, 0.46, 0.16, 0.36, 0.28, 0.31, 0.33, 0.31, 0.36, 0.39, 0.38, 0.39, 0.45, 0.33, 0.48, 0.0, 0.5], 16)
		"jar1": return Look501._lathe("g_jar1", [0, -0.5, 0.42, -0.5, 0.46, -0.47, 0.46, 0.22, 0.42, 0.25, 0.5, 0.26, 0.5, 0.36, 0.44, 0.4, 0.13, 0.41, 0.1, 0.43, 0.13, 0.48, 0.08, 0.5, 0.0, 0.5], 16)
		"bowl": return Look501._lathe("g_bowl", [0, -0.5, 0.27, -0.5, 0.3, -0.45, 0.28, -0.36, 0.4, -0.1, 0.48, 0.3, 0.5, 0.42, 0.5, 0.5, 0.455, 0.5, 0.42, 0.25, 0.0, 0.2], 18)
		"pot": return Look501._lathe("g_pot", [0, -0.5, 0.3, -0.5, 0.34, -0.47, 0.46, -0.15, 0.5, 0.06, 0.47, 0.24, 0.37, 0.36, 0.36, 0.4, 0.43, 0.44, 0.45, 0.48, 0.42, 0.5, 0.36, 0.5, 0.31, 0.38, 0.0, 0.3], 18)
		"spice": return Look501._lathe("g_spice", [0.5, -0.1, 0.47, 0.02, 0.38, 0.13, 0.22, 0.33, 0.1, 0.455, 0.03, 0.49, 0.0, 0.5], 18)
		"cushion": return Look501._lathe("g_cushion", [0, -0.5, 0.3, -0.46, 0.44, -0.26, 0.465, -0.08, 0.5, -0.04, 0.5, 0.04, 0.465, 0.08, 0.44, 0.26, 0.3, 0.44, 0.1, 0.42, 0.06, 0.36, 0.0, 0.36], 20)
		"teapot": return Look501._lathe("g_teapot", [0, -0.5, 0.27, -0.5, 0.31, -0.45, 0.46, -0.2, 0.5, 0.0, 0.45, 0.2, 0.31, 0.33, 0.31, 0.36, 0.17, 0.42, 0.06, 0.44, 0.05, 0.47, 0.085, 0.52, 0.06, 0.58, 0.0, 0.6], 18)
		"bolt": return Look501._lathe("g_bolt", [0, -0.485, 0.12, -0.485, 0.12, -0.5, 0.45, -0.49, 0.5, -0.47, 0.5, -0.2, 0.485, -0.17, 0.5, -0.14, 0.5, 0.14, 0.485, 0.17, 0.5, 0.2, 0.5, 0.47, 0.45, 0.49, 0.12, 0.5, 0.12, 0.485, 0.0, 0.485], 18)
		"sack": return Look501._lathe("g_sack", [0, -0.5, 0.29, -0.5, 0.42, -0.44, 0.48, -0.28, 0.5, -0.06, 0.475, 0.16, 0.4, 0.34, 0.33, 0.41, 0.35, 0.45, 0.37, 0.49, 0.345, 0.5, 0.31, 0.48, 0.28, 0.42, 0.0, 0.42], 20)
		"fruit": return _fruit()
		"hat": return Look501._lathe("g_hat", [0.0, -0.3, 0.32, -0.3, 0.49, -0.34, 0.505, -0.32, 0.49, -0.29, 0.36, -0.245, 0.335, -0.22, 0.345, -0.21, 0.345, -0.1, 0.325, -0.09, 0.315, 0.12, 0.28, 0.25, 0.2, 0.33, 0.1, 0.33, 0.0, 0.3], 20)
		"pop": return _pop()
	return plain

## a plaza stall's ball becomes what its sign says
static func dress(ball: MeshInstance3D, title: String) -> void:
	if not on(): return
	var what: String = {"SKY-FRUIT": "fruit", "PROP-POPS": "pop", "HATS FOR HEADS": "hat"}.get(title, "")
	if what == "": return
	var r := (ball.mesh as SphereMesh).radius
	ball.mesh = pick(what, ball.mesh)
	ball.scale = Vector3.ONE * r * 2.0 * (1.25 if what == "hat" else 1.0)
	if what == "hat": ball.position.y -= r * 0.25          # the brim rests where the ball did
	ball.rotation.y = ball.position.x * 9.0

## a fruit with a dimple round a short stalk and five soft sides
static func _fruit() -> Mesh:
	if _made.has("fruit"): return _made.fruit
	var seg := 20; var rings := 10
	var at := func(i: int, j: int) -> Vector3:
		var ph := TAU * i / seg; var th := PI * j / rings
		var r := 0.5 * (1.0 - 0.035 * (1.0 + cos(ph * 5.0)) * sin(th))
		var y := cos(th) * 0.47 - 0.11 * pow(maxf(cos(th), 0.0), 8.0) + 0.05 * pow(maxf(-cos(th), 0.0), 8.0)
		return Vector3(cos(ph) * sin(th) * r, y, sin(ph) * sin(th) * r)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(Look501._blob(at, seg, rings), 0, Transform3D())
	st.append_from(Look501._wire("g_stalk", [Vector3(0, 0.33, 0), Vector3(0.01, 0.44, 0), Vector3(0.05, 0.53, 0.02)], 0.028), 0, Transform3D())
	_made["fruit"] = st.commit()
	return _made.fruit

## a sweet on a stick with a little propeller on top
static func _pop() -> Mesh:
	if _made.has("pop"): return _made.pop
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(Look501._lathe("g_pop", [0, -0.44, 0.2, -0.4, 0.36, -0.27, 0.43, -0.09, 0.44, -0.06, 0.49, -0.05, 0.5, 0.0, 0.49, 0.05, 0.44, 0.06, 0.43, 0.09, 0.36, 0.27, 0.2, 0.4, 0.05, 0.44, 0.05, 0.62, 0.0, 0.63], 18), 0, Transform3D())
	var blade := BoxMesh.new(); blade.size = Vector3(0.36, 0.03, 0.13)
	for s in [0.0, PI]:
		st.append_from(blade, 0, Transform3D(Basis(Vector3.UP, s) * Basis(Vector3.RIGHT, 0.45), Vector3(cos(s) * 0.2, 0.58, 0)))
	_made["pop"] = st.commit()
	return _made.pop
