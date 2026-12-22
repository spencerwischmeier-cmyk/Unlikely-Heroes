extends RefCounted
## kit511 (`--no-kit511` leaves it out; PC only): the round parts bolted to the bots (the Crew Chief's megaphone, the hat
## beacons, antennas, rivets) were ten-sided tubes and coarse balls in flat clean paint. They get enough sides to look
## round, a small rounded lip instead of a razor edge, the megaphone is a hollow horn with a rolled rim, and the painted
## parts wear metal507's worn set. Same sizes, places, colours and glow. Nothing here can be hit.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-kit511") and preload("res://scripts/device.gd").tier() == "pc"
const SIDES := 28
static var _tubes := {}      # "r2 r1 h" -> mesh, shared by every bot

## A capped tube like CylinderMesh (top radius `rt`, bottom `rb`, height `h`, centred), with a rounded lip at both ends.
static func tube(rt: float, rb: float, h: float) -> Mesh:
	var key := "%.4f %.4f %.4f" % [rt, rb, h]
	if not _tubes.has(key):
		var b := minf(minf(rt, rb) * 0.3, h * 0.2)
		_tubes[key] = _lathe([Vector2(0, h * 0.5), Vector2(rt - b, h * 0.5), Vector2(rt - b * 0.3, h * 0.5 - b * 0.3), Vector2(rt, h * 0.5 - b),
			Vector2(rb, -h * 0.5 + b), Vector2(rb - b * 0.3, -h * 0.5 + b * 0.3), Vector2(rb - b, -h * 0.5), Vector2(0, -h * 0.5)])
	return _tubes[key]

## The megaphone's bell: narrow end down, flared and open at the top, with a wall you can see inside.
static func horn(mouth: float, throat: float, h: float) -> Mesh:
	var key := "horn %.4f %.4f %.4f" % [mouth, throat, h]
	if not _tubes.has(key):
		var line: Array[Vector2] = []
		for i in 9:       # inside, from the throat plug out to the mouth
			var k := i / 8.0
			line.append(Vector2(lerpf(throat, mouth, pow(k, 1.5)) - 0.012, lerpf(-h * 0.32, h * 0.5, k)))
		line.insert(0, Vector2(0, -h * 0.32))
		for i in range(8, -1, -1):
			var k := i / 8.0
			line.append(Vector2(lerpf(throat, mouth, pow(k, 1.5)), lerpf(-h * 0.5, h * 0.5, k)))
		line.append(Vector2(0, -h * 0.5))
		_tubes[key] = _lathe(line)
	return _tubes[key]

## The rolled rim round the bell's mouth.
static func rim(r: float, thick: float) -> Mesh:
	var t := TorusMesh.new(); t.inner_radius = r - thick; t.outer_radius = r + thick; t.rings = SIDES; t.ring_segments = 10
	return t

## Worn paint on a painted part (metal507 leaves glowing parts alone).
static func wear(mi: MeshInstance3D) -> void:
	preload("res://scripts/level/metal507/metal507.gd").wear(mi.material_override as StandardMaterial3D, 4.0)

## Spins `line` (radius, height; from the top centre round to the bottom centre) about Y. Corners sharper than 50 degrees
## stay sharp, the rest shade smoothly.
static func _lathe(line: Array[Vector2]) -> ArrayMesh:     # load614: kept on disk between launches
	return preload("res://scripts/level/load614/load614_mesh.gd").mesh("k511 %d " % SIDES + preload("res://scripts/level/load614/load614_mesh.gd").hex(line), func() -> Mesh: return _lathe614(line))
static func _lathe614(line: Array[Vector2]) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var norm: Array[Vector2] = []
	for i in line.size() - 1:
		var d := (line[i + 1] - line[i]).normalized(); norm.append(Vector2(-d.y, d.x))
	for i in line.size() - 1:
		var n0 := norm[i]; var n1 := norm[i]
		if i > 0 and norm[i - 1].dot(norm[i]) > 0.64: n0 = (norm[i - 1] + norm[i]).normalized()
		if i < norm.size() - 1 and norm[i + 1].dot(norm[i]) > 0.64: n1 = (norm[i + 1] + norm[i]).normalized()
		for s in SIDES:
			var q := [[line[i], n0, s], [line[i + 1], n1, s], [line[i + 1], n1, s + 1], [line[i], n0, s + 1]]
			for t in [0, 2, 1, 0, 3, 2]:
				var p: Vector2 = q[t][0]; var n: Vector2 = q[t][1]; var a: float = TAU * float(q[t][2]) / SIDES
				st.set_normal(Vector3(n.x * sin(a), n.y, n.x * cos(a)))
				st.set_uv(Vector2(float(q[t][2]) / SIDES, float(i) / line.size()))
				st.add_vertex(Vector3(p.x * sin(a), p.y, p.x * cos(a)))
	st.index()
	return st.commit()
