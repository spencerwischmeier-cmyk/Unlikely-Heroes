extends RefCounted
## g1086 (`--no-g1086` leaves it out; PC only): the wrench. The hints, the HUD and Dodger all speak of Vesk's wrench, but none was ever
## drawn: he swung whichever gun he was holding. Now a big open-ended wrench slides out of his fist for a swing, the slam and a wrench
## vault, and back in at the end; the gun is out of sight meanwhile. A shot fired in the middle of a swing brings the gun straight back.
## Only what is drawn: reach, damage, timing, the muzzle and the swings are the same (the gun's holder stays where it was, unseen).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1086") and preload("res://scripts/device.gd").tier() == "pc"
const G784 := preload("res://scripts/level/g784/g784.gd")
const Gun506 := preload("res://scripts/level/gun506/gun506.gd")
const OUT := 0.05           # s to slide out, and back in
const PALM := Vector3(0.0, 0.17, -0.075)      # the middle of the grip in the hand bone's frame, metres: y runs to the fingertips, -z out of the palm
const LEAN := 0.8            # rad, from the fingertips toward the thumb: a diagonal grip (his fingers are half curled and have no bones)
static var _head: ArrayMesh
static var _shaft: ArrayMesh
static var _grip: ArrayMesh
static var _cap: ArrayMesh

## player._build_weapons, dome hero only
static func build(p: Node3D) -> void:
	if not ON: return
	if _head == null: _make()
	var w := Node3D.new(); w.name = "Wpn_wrench"; w.top_level = true; w.visible = false
	var steel := _paint("wrench_steel", Color(0.52, 0.54, 0.57), 0.85, 0.42, [0.9, 0.0, 1.0])
	var amber := _paint("wrench_amber", Color(0.86, 0.45, 0.1), 0.1, 0.5, [0.8, 0.0, 1.0])
	var rubber := _paint("wrench_grip", Color(0.06, 0.065, 0.075), 0.0, 0.8, [0.0, 0.0, 0.2])
	for part: Array in [["head", _head, steel], ["shaft", _shaft, amber], ["grip", _grip, rubber], ["cap", _cap, steel]]:
		var mi := MeshInstance3D.new(); mi.name = part[0]; mi.mesh = part[1]; mi.material_override = part[2]; w.add_child(mi)
	p.body.add_child(w); p.set_meta("g1086", w); w.set_meta("k", 0.0); w.set_meta("shot", false)

## player._update_weapon, after the gun was placed
static func step(p: Node3D, dt: float) -> void:
	if not ON or not p.has_meta("g1086"): return
	var w: Node3D = p.get_meta("g1086")
	var busy: bool = p.melee_t > OUT or p.slam != 0 or p.vault_dur > 0.0
	var k: float = w.get_meta("k")
	if not busy and k <= 0.0: return
	if not busy: w.set_meta("shot", false)
	elif p.weapon_kick > 0.3: w.set_meta("shot", true)
	var shot: bool = w.get_meta("shot")
	k = move_toward(k, 1.0 if busy and not shot else 0.0, dt / OUT) if not shot else 0.0
	w.set_meta("k", k)
	var gun: Node3D = p.weapon_models.get(p.held_weapon)
	w.visible = k > 0.0 and gun != null and gun.visible
	for id: String in p.weapon_models:
		for c: Node3D in p.weapon_models[id].get_children(): c.visible = k <= 0.0 or not w.visible
	if not w.visible: return
	if p.lancer_fx.visible: p.lancer_fx.visible = false
	var sk: Skeleton3D = p.skel
	var h := (sk.global_transform * sk.get_bone_global_pose(sk.get_bone_parent(p.gun_bone))).orthonormalized()
	var out := h.basis * Vector3(-sin(LEAN), cos(LEAN), 0.0)
	w.global_transform = Transform3D(Basis(h.basis.z.cross(out) * -1.0, h.basis.z * -1.0, out * lerpf(0.3, 1.0, k)), h * PALM)

static func _paint(n: String, c: Color, metal: float, rough: float, look: Array) -> Material:
	var m := StandardMaterial3D.new(); m.resource_name = n; m.albedo_color = c; m.metallic = metal; m.roughness = rough
	return Gun506._mat(m, look) if Gun506.ON else m

# ---- the shapes, metres; z runs from his fist to the jaw, y is up through the flat of the wrench
static func _make() -> void:
	_head = _slab(_outline(), 0.036, 0.013)
	_shaft = _along([[0.09, 0.03], [0.1, 0.036], [0.4, 0.036], [0.41, 0.03]], 4.0, 1.35)
	var rows := [[-0.15, 0.03]]
	for i in 33:
		var u := i / 32.0
		rows.append([-0.145 + 0.235 * u, 0.0375 - 0.0035 * cos(u * TAU * 5.0)])
	rows.append([0.095, 0.03])
	_grip = _along(rows, 2.4, 1.15)
	_cap = _along([[-0.195, 0.02], [-0.19, 0.034], [-0.182, 0.041], [-0.16, 0.044], [-0.15, 0.04]], 2.4, 1.15)

static func _along(rows: Array, power: float, wide: float) -> ArrayMesh:
	var a := G784._sweep(rows, power, wide, 28).surface_get_arrays(0)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		var v: PackedVector3Array = a[k]
		for i in v.size(): v[i] = Vector3(-v[i].z, v[i].y, v[i].x)
		a[k] = v
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

## the head seen from above: x across, y along the wrench
static func _outline() -> PackedVector2Array:
	var c := Vector2(0.0, 0.565)
	var disc := PackedVector2Array()
	for i in 64: disc.append(c + Vector2.from_angle(TAU * i / 64.0) * Vector2(0.135, 0.13))
	var neck := PackedVector2Array([Vector2(-0.042, 0.36), Vector2(0.042, 0.36), Vector2(0.05, 0.52), Vector2(-0.05, 0.52)])
	var s: PackedVector2Array = Geometry2D.merge_polygons(disc, neck)[0]
	var turn := Transform2D(-0.26, c)              # a spanner's mouth looks a little to one side
	var mouth := PackedVector2Array()
	for q in [Vector2(-0.058, 0.3), Vector2(-0.058, 0.0), Vector2(-0.03, -0.045), Vector2(0.03, -0.045), Vector2(0.058, 0.0), Vector2(0.058, 0.3)]: mouth.append(turn * q)
	s = Geometry2D.clip_polygons(s, mouth)[0]
	s = Geometry2D.offset_polygon(s, 0.03, Geometry2D.JOIN_ROUND)[0]       # a soft inner corner where head and neck meet
	s = Geometry2D.offset_polygon(s, -0.042, Geometry2D.JOIN_ROUND)[0]
	s = Geometry2D.offset_polygon(s, 0.012, Geometry2D.JOIN_ROUND)[0]
	var r := PackedVector2Array()                   # no crumbs
	for q in s: if r.is_empty() or r[-1].distance_to(q) > 0.0025: r.append(q)
	if Geometry2D.is_polygon_clockwise(r): r.reverse()
	return r

## a flat piece `half` thick each way with rounded edges
static func _slab(o: PackedVector2Array, half: float, round_: float) -> ArrayMesh:
	var n := o.size()
	var en := PackedVector2Array(); var vn := PackedVector2Array()
	for i in n: var e := (o[(i + 1) % n] - o[i]).normalized(); en.append(Vector2(e.y, -e.x))       # outward, the outline runs anticlockwise
	for i in n: vn.append((en[i] + en[(i + n - 1) % n]).normalized())
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof := []                                   # [inset, height, normal out, normal up]
	for i in 6: var a := PI * 0.5 * i / 5.0; prof.append([round_ * (1.0 - sin(a)), half - round_ + round_ * cos(a), sin(a), cos(a)])
	for i in range(5, -1, -1): prof.append([prof[i][0], -prof[i][1], prof[i][2], -prof[i][3]])
	for r in prof.size() - 1:
		for i in n:
			var j := (i + 1) % n
			var q := []
			for c: Array in [[r, i], [r, j], [r + 1, j], [r + 1, i]]:
				var f: Array = prof[c[0]]; var w: Vector2 = o[c[1]] - vn[c[1]] * f[0]
				var nn: Vector2 = vn[c[1]] if vn[c[1]].dot(en[i]) > 0.85 else en[i]
				q.append([Vector3(w.x, f[1], w.y), Vector3(nn.x * f[2], f[3], nn.y * f[2]).normalized()])
			for c in [0, 1, 2, 0, 2, 3]: st.set_normal(q[c][1]); st.add_vertex(q[c][0])
	var inner := PackedVector2Array()
	for i in n: inner.append(o[i] - vn[i] * round_)
	var tri := Geometry2D.triangulate_polygon(o)       # (the inner line may cross itself by a hair, which it refuses)
	for side in [1.0, -1.0]:
		for t in range(0, tri.size(), 3):
			var v := [inner[tri[t]], inner[tri[t + 1]], inner[tri[t + 2]]]
			var cw: bool = (v[1] - v[0]).cross(v[2] - v[0]) > 0.0
			if cw == (side > 0.0): v.reverse()
			for q: Vector2 in v: st.set_normal(Vector3(0, side, 0)); st.add_vertex(Vector3(q.x, half * side, q.y))
	st.index(); return st.commit()
