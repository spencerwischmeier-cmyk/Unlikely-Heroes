extends RefCounted
## g1075: undersides seen from below, second look (routes/routes_look.gd kit, g874/g874.gd). PC only; `--no-g1075` = off.
##   sheaves  the two rope rollers beside the bullwheel of both cable car towers hung in the air, two metres from anything:
##            each now runs on an axle between two cheeks at the end of a steel arm from the cross girder
##   braces   the towers' legs lean in towards the top and their thin cross braces did not, so the upper ones hung in the air
##            beside the legs: they follow the legs now
##   ropes    the cableway's two haul ropes ended in the open sky past the towers: each end is made fast to its girder
##   twigs    g874's boughs under the garden's leaf roofs ended in blunt stubs as thick as a wrist: their ends run out thin
##            and fork into twigs
## No colliders here.
const P532 := preload("res://scripts/level/plot532/plot532.gd")
const T549 := preload("res://scripts/level/tree549/tree549.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1075") and preload("res://scripts/device.gd").tier() == "pc"

## the tower's model (art/route_kit.py cable_tower): rollers of 0.22 at (2.3, 5.0, +-1.15), the girder's face at x 0.3, the
## bullwheel turns above y 5.16. The arms are added to the surface the rollers are in.
static func dress(path: String, am: ArrayMesh) -> ArrayMesh:
	if not ON or am == null or not path.get_file().begins_with("rt_cable_tower."): return am
	var hit := -1
	for s in am.get_surface_count():
		for q: Vector3 in am.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			if absf(q.x - 2.3) < 0.24 and absf(absf(q.z) - 1.15) < 0.05 and absf(q.y - 5.0) < 0.24: hit = s; break
		if hit >= 0: break
	if hit < 0: return am
	var k := P532.Kit532.new(); _arms(k)
	var add: Array = (k.meshes()["a"] as ArrayMesh).surface_get_arrays(0)
	var out := ArrayMesh.new()
	for s in am.get_surface_count():
		var a := am.surface_get_arrays(s)
		if s == hit:
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var base := v.size()
			_lean(v)
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(base))
			v.append_array(add[Mesh.ARRAY_VERTEX]); n.append_array(add[Mesh.ARRAY_NORMAL])
			for i: int in add[Mesh.ARRAY_INDEX]: ix.append(base + i)
			var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_VERTEX] = v; b[Mesh.ARRAY_NORMAL] = n; b[Mesh.ARRAY_INDEX] = ix
			for c in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
				if a[c] == null: continue
				var x = a[c]; x.resize(v.size())
				if c == Mesh.ARRAY_COLOR:
					for i in range(base, v.size()): x[i] = Color.WHITE
				b[c] = x
			a = b
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(s, am.surface_get_material(s))
	return out

static func _arms(k: P532.Kit532) -> void:
	for z: float in [-1.15, 1.15]:
		k.box("a", Vector3(0.33, 4.92, z), Vector3(0.06, 0.4, 0.4), 0.015)                # the plate on the girder
		for s: float in [-1.0, 1.0]:
			k.box("a", Vector3(1.36, 4.9, z + s * 0.085), Vector3(2.02, 0.16, 0.035), 0.012)   # two flat bars, the roller runs between them
			k.box("a", Vector3(2.3, 4.93, z + s * 0.085), Vector3(0.2, 0.26, 0.05), 0.02)      # the bearing
		k.box("a", Vector3(1.0, 4.9, z), Vector3(0.1, 0.12, 0.17), 0.012); k.box("a", Vector3(1.8, 4.9, z), Vector3(0.1, 0.12, 0.17), 0.012)
		k.tube("a", [Vector3(2.3, 5.0, z - 0.15), Vector3(2.3, 5.0, z + 0.15)], 0.045, 10)
	k.tube("a", [Vector3(1.8, 4.9, -1.07), Vector3(1.8, 4.9, 1.07)], 0.035, 10)               # the tie that keeps them apart

## the braces stand between the legs (z +-3): the legs go from +-0.25 round (0, 3.0) at y 0.36 to +-0.15 round (0, 2.76) at y 4.9
static func _lean(v: PackedVector3Array) -> void:
	for i in v.size():
		var q := v[i]; var m := 3.0 * signf(q.z)
		if q.y > 5.0 or q.y < 0.36 or absf(q.z - m) > 0.3 or absf(q.x) > 0.29: continue
		if q.y > 4.7 and absf(q.x) > 0.23: continue           # the girder's corners
		var k := clampf((q.y - 0.36) / 4.54, 0.0, 1.0)
		v[i] = Vector3(q.x * lerpf(1.0, 0.6, k), q.y, m * lerpf(1.0, 0.92, k) + (q.z - m) * lerpf(1.0, 0.6, k))

## the rope ends (w_routes.gd haul_a/haul_b, route_life.gd RET_A/RET_B). The cable car's trolley runs right to the ends of the
## return rope (0.7 m to either side, 0.1 m over it), so that rope goes on for a metre and its beams pass half a metre above.
static func ropes(root: Node3D, tower: Mesh, car: bool) -> void:
	if not ON or tower == null: return
	var steel: Material = null
	for s in tower.get_surface_count():
		var m := tower.surface_get_material(s)
		if m and m.resource_name.contains("metal"): steel = m
	if steel == null: steel = tower.surface_get_material(mini(2, tower.get_surface_count() - 1))
	var k := P532.Kit532.new()
	# the stalled car's rope at the mast end: 1.2 m past the girder and under it
	_beam(k, Vector3(3.25, 11.5, -55.0), Vector3(4.62, 11.5, -55.0)); _clamp(k, Vector3(4.5, 11.0, -55.0), 11.5, Vector3(0.911, 0, -0.409))
	if car:
		var a := Vector3(-24.5, 11.5, -45.4); var b := Vector3(4.5, 11.0, -58.4); var d := (b - a).normalized()
		for e: Array in [[a, -d, Vector3(-24.5, 11.55, -43.45)], [b, d, Vector3(3.0, 11.55, -56.95)]]:
			var end: Vector3 = e[0] + e[1] * 1.0; var y := end.y + 0.55
			k.tube("a", [e[0] - e[1] * 0.1, end], 0.03, 8)
			_beam(k, Vector3(e[2].x, y, e[2].z), Vector3(end.x, y, end.z) + (Vector3(end.x, y, end.z) - Vector3(e[2].x, y, e[2].z)).normalized() * 0.12)
			k.box("a", Vector3(e[2].x, (y + 11.55) * 0.5, e[2].z), Vector3(0.44, absf(y - 11.55) + 0.36, 0.3), 0.02)      # the shoe on the girder's end
			_clamp(k, end, y, Vector3(e[1].x, 0, e[1].z).normalized())
	var mi := MeshInstance3D.new(); mi.name = "G1075Ropes"; mi.mesh = k.meshes()["a"]; mi.material_override = steel
	mi.visibility_range_end = 260.0; root.add_child(mi)

static func _beam(k: P532.Kit532, a: Vector3, b: Vector3) -> void:
	var d := b - a; k.boxt("a", Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), (a + b) * 0.5), Vector3(0.12, 0.18, d.length()), 0.015)

## a flat hanger from the beam at height `y` down to the rope's end at `p`, with the block that grips it
static func _clamp(k: P532.Kit532, p: Vector3, y: float, along: Vector3) -> void:
	var b := Basis.looking_at(along, Vector3.UP)
	k.boxt("a", Transform3D(b, Vector3(p.x, (p.y + y) * 0.5, p.z)), Vector3(0.05, y - p.y + 0.1, 0.12), 0.012)
	k.boxt("a", Transform3D(b, p), Vector3(0.15, 0.15, 0.26), 0.03)

## how thick g874 lets a bough end
static func tip(r: float) -> float: return r * 0.25 if ON else r

## two twigs off the last stretch of a bough: `a` to `b`, `r` its thickness at `a`
static func twigs(sh: T549.J500.Shapes500, a: Vector3, b: Vector3, r: float) -> void:
	if not ON: return
	var d := b - a; var side := d.cross(Vector3.UP).normalized()
	if side.length() < 0.5: side = Vector3.RIGHT
	for s: float in [-1.0, 1.0]:
		var from := a.lerp(b, 0.42 + s * 0.12); var L := d.length() * 0.5
		var out := (d.normalized() + side * s * 0.8 + Vector3.UP * 0.25).normalized()
		T549.limb(sh, "b", [from, from + out * L * 0.5 + Vector3.UP * L * 0.05, from + out * L + Vector3.UP * L * 0.2], [r * 0.5, r * 0.32, r * 0.1], 10)
