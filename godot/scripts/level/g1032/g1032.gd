extends RefCounted
## g1032: roof gardens and market terrace seen from Vesk's height, the five worst spots (PC). The fifth, a stall inside a stall, is in market_look.gd.
## --no-g1032 brings the old look back. Colliders stay, but for the spice stall, whose box moves and shrinks with it.

const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1032") and Device.tier() == "pc" and not Device.lite()
static func on() -> bool: return ON

# ------------------------------------------------------------------ 1. the promenade's rose arches
# The bought model stood on slabs of earth cut off in mid-air over the path, with metre-wide smeared leaves.
# Here: three white hoops with rungs whose feet stand in the two flower beds, the gardens' own leaves climbing them.
const HALF := 2.52        # the beds' middles are 2.55 m either side of the path's middle
const TOP := 5.1
const ZS := [-0.42, 0.0, 0.42]
const TUBE := 0.075
const NAME := "rose_arch"

## The hoop's line at u (0 = left foot, 1 = right foot): straight legs, then half a circle.
static func _line(u: float) -> Vector3:
	var leg := TOP - HALF
	var arc := PI * HALF
	var s := u * (2.0 * leg + arc)
	if s < leg: return Vector3(-HALF, s, 0)
	if s < leg + arc:
		var a := PI - (s - leg) / HALF
		return Vector3(cos(a) * HALF, leg + sin(a) * HALF, 0)
	return Vector3(HALF, leg - (s - leg - arc), 0)

static var _arch: ArrayMesh
static func arch_mesh() -> ArrayMesh:
	if _arch: return _arch
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = [_line(0.0)]
	var leg := (TOP - HALF) / (2.0 * (TOP - HALF) + PI * HALF)
	for i in 25: pts.append(_line(lerpf(leg, 1.0 - leg, i / 24.0)))
	pts.append(_line(1.0))
	for z: float in ZS: _pipe(st, pts, Vector3(0, 0, z), TUBE, 10)
	# rungs across the three hoops, a ladder for the roses
	for i in 19:
		var p := _line((i + 1.0) / 20.0)
		_pipe(st, [p + Vector3(0, 0, ZS[0]), p + Vector3(0, 0, ZS[2])], Vector3.ZERO, 0.032, 6)
	_arch = st.commit()
	return _arch

static func _pipe(st: SurfaceTool, pts: Array, off: Vector3, r: float, seg: int) -> void:
	var rows := []
	for i in pts.size():
		var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := Vector3.BACK if absf(d.z) < 0.9 else Vector3.UP
		var x := side.cross(d).normalized(); var y := d.cross(x)
		var row := []
		for k in seg + 1:
			var a := k * TAU / seg
			var n := x * cos(a) + y * sin(a)
			row.append([pts[i] + off + n * r, n])
		rows.append(row)
	for i in rows.size() - 1:
		for k in seg:
			var q := [rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]]
			for t in [0, 2, 1, 0, 3, 2]:
				st.set_normal(q[t][1]); st.add_vertex(q[t][0])

static var _white: StandardMaterial3D
static func arch(K, pos: Vector3) -> void:
	if _white == null:
		_white = StandardMaterial3D.new()
		_white.albedo_color = Color(0.8, 0.79, 0.76); _white.roughness = 0.5
	var mi: MeshInstance3D = K.mesh(arch_mesh(), _white, pos)
	mi.name = NAME
	# roses on the climbing side; the kit's dice are put back so the rest of the gardens stays where it was
	var dice: int = K.rng.state
	var rng := RandomNumberGenerator.new(); rng.seed = 1032 + int(absf(pos.z) * 10.0)
	for i in 26:
		var u := 1.0 - pow(rng.randf(), 1.25) * 0.66
		if u > 0.93: u = 0.93 - rng.randf() * 0.3
		var p := _line(u)
		var out := Vector3(p.x, maxf(p.y - (TOP - HALF), 0.0), 0).normalized()
		var side := 1.0 if i % 2 == 0 else -1.0
		p += out * rng.randf_range(0.04, 0.28) + Vector3(0, 0, side * rng.randf_range(0.3, 0.6))
		K.flower(pos + p, Color(1.0, 0.45, 0.72) if i % 4 else Color(1.0, 0.72, 0.84), rng.randf_range(0.2, 0.3))
	K.rng.state = dice

## Leaf clumps up the hoops: thick on the right leg, thinning out over the top, a little on the left foot.
static func arch_leaves(root: Node3D) -> Array:
	var out := []
	var rng := RandomNumberGenerator.new(); rng.seed = 8383
	for c in root.get_children():
		if not (c is MeshInstance3D and String(c.name).begins_with(NAME)): continue
		var o: Vector3 = (c as MeshInstance3D).position
		for i in 44:
			var u := i / 43.0
			var full := clampf(inverse_lerp(0.12, 0.8, u), 0.0, 1.0)      # how grown over
			if u < 0.2: full = 0.35 * (1.0 - u / 0.2)
			var n := 1 + int(round(full * 2.4))
			for k in n:
				if full < 0.3 and rng.randf() > 0.35 + full: continue
				var r := rng.randf_range(0.2, 0.3) + full * 0.12
				var g := _line(clampf(u + rng.randf_range(-0.01, 0.01), 0.0, 1.0)) + Vector3(rng.randf_range(-0.12, 0.12), 0.0, rng.randf_range(-0.45, 0.45))
				g.y = maxf(g.y, 0.62)
				out.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, r * 0.9, r)), o + g), Color(0.32, 0.6, 0.3) * rng.randf_range(0.88, 1.08)])
			if i % 5 == 2 and u > 0.32 and u < 0.72:      # short strands hanging from the top
				var z := rng.randf_range(-0.4, 0.4)
				var g0 := _line(u) + Vector3(0, -0.2, z)
				for k in 5 + rng.randi() % 3:
					var rr := lerpf(0.14, 0.08, k / 7.0)
					out.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rr, rr * 1.3, rr)), o + g0 + Vector3(0, -k * 0.23, 0)), Color(0.3, 0.58, 0.28)])
	return out

# ------------------------------------------------------------------ 2. the potted trees' crowns
## The leaves sat around a point 10% of the tree's height too low: the crown's smooth plastic balls showed bare above them.
## Leaf clumps all over the crown as it is in the model (60 to 100% of the height). foot = the pot's foot, h = the tree's height.
static func crown(foot: Vector3, h: float, seed_: int) -> Array:
	var out := []
	var rng := RandomNumberGenerator.new(); rng.seed = 1032 + seed_
	var c := foot + Vector3(0, h * 0.8, 0)
	var n := 30
	for i in n:
		var y := 1.0 - (i + 0.5) / n * 2.0
		var rr := sqrt(1.0 - y * y); var a := i * 2.39996 + rng.randf_range(-0.2, 0.2)
		var r := h * rng.randf_range(0.095, 0.125)
		var p := c + Vector3(cos(a) * rr * 0.245, y * 0.175, sin(a) * rr * 0.245) * h
		out.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, r * 0.9, r)), p), Color(0.36, 0.64, 0.3) * rng.randf_range(0.86, 1.08)])
	return out

# ------------------------------------------------------------------ 3. the greenhouse's glass
## Godot closes a half sphere with a flat bottom. On the glass dome that was a sheet of glass across the whole greenhouse,
## 1.4 m above the floor: from inside, everything below it was milky behind a hard level line.
static func open_dome(m: SphereMesh) -> Mesh:
	var a := m.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for i in range(0, ix.size(), 3):
		if maxf(v[ix[i]].y, maxf(v[ix[i + 1]].y, v[ix[i + 2]].y)) > 0.001: keep.append_array([ix[i], ix[i + 1], ix[i + 2]])
	a[Mesh.ARRAY_INDEX] = keep
	var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out

# ------------------------------------------------------------------ 4. petals and leaves in the beds
## The heads' petals and the leaf rosettes were lit triangle by triangle and looked like folded paper from Vesk's height.
## The direction of one half of a blade at row i, averaged over the rows beside it: same triangles, the crease in the middle stays.
static func petal_normal(rows: Array, i: int, s: float, dir: Vector3, side: Vector3, up: float) -> Vector3:
	var sum := Vector3.ZERO
	for k in [i - 1, i]:
		if k < 0 or k + 1 >= rows.size(): continue
		var p: Array = rows[k]; var q: Array = rows[k + 1]
		var along := dir * (float(q[0]) - float(p[0])) + Vector3(0, float(q[2]) - float(p[2]), 0)
		var r: Array = rows[i]
		var across := side * s * maxf(float(r[1]), 0.02) + Vector3(0, r[3], 0)
		var n := along.cross(across)
		if n.length_squared() < 1e-12: continue
		sum += (n if n.y > 0.0 else -n).normalized()
	return (sum.normalized() + Vector3.UP * up).normalized()
