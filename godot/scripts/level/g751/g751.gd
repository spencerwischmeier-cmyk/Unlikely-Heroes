extends Node3D
## g751 (level 1, PC, `--no-g751` = off): the far islands' outlines against the sky, as the Crane Bot fight shows them.
##   rock     the eight floating districts' rocks were 14 sides by 7 rings, so their outline was a few long straight cuts with
##            sharp corners, and a flat shard could stick out through a cloud. Same rock (size, place, lean, both ends), drawn
##            as a curve through its old corners, with ledges and crags. sky171 calls rock() where it makes them
##   finials  the rod on top of the Meshy towers is broken into loose bits in the model: a string of dots on the sky. One whole
##            turned rod stands round the bits. One multimesh, one draw for all of them
##   spires   the far towers' spires end in a point thinner than a pixel, so the red tip came and went and the spire looked cut
##            short. The point stays a pixel wide (spire(), called by docks/skyline_look.gd)
## Nothing per frame, no light, nothing collides. The sky, the fog and the grade are not touched.
const Device := preload("res://scripts/device.gd")
static var ON: bool = Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g751")

var L: Node3D

func _ready() -> void:
	if ON: _finials()

# ------------------------------------------------------------------ rock
const ACROSS := 4        # new corners for one old side
const DOWN := 5          # and for one old ring

## sky171's rock (its first surface: rings of `sides` corners from the top down) drawn finer; its caps are kept
static func rock(old: Mesh, sides: int, seed_: int) -> Mesh:
	if not ON: return old
	# o929: kept on disk between launches (load614), named by the old rock's own corners
	var said := [sides, seed_]
	for i in old.get_surface_count(): said.append(old.surface_get_arrays(i))
	var h := HashingContext.new(); h.start(HashingContext.HASH_MD5); h.update(var_to_bytes(said))
	return preload("res://scripts/level/load614/load614_mesh.gd").mesh("g751 rock " + h.finish().hex_encode(), func() -> Mesh: return _rock(old, sides, seed_))

static func _rock(old: Mesh, sides: int, seed_: int) -> Mesh:
	var arr := old.surface_get_arrays(0)
	var drawn: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var rings := ix.size() / (6 * sides)
	if rings < 2 or ix.size() != 6 * sides * rings: return old
	# generate_normals() stores the corners in the order the triangles use them, so the rings are read back through the triangles:
	# six indices a face, the first is the upper corner, the second the one below it
	var v := PackedVector3Array()
	for j in rings:
		for i in sides: v.append(drawn[ix[6 * (j * sides + i)]])
	for i in sides: v.append(drawn[ix[6 * ((rings - 1) * sides + i) + 1]])
	var ns := sides * ACROSS; var nr := rings * DOWN
	var top := v[0].y; var tall := top - v[rings * sides].y
	var mid := PackedVector3Array()      # the middle of each old ring: the rock leans
	for j in rings + 1:
		var c := Vector3.ZERO
		for i in sides: c += v[j * sides + i] / sides
		mid.append(c)
	var wide := 0.0
	for i in sides: wide = maxf(wide, (v[i] - mid[0]).length())
	var nz := FastNoiseLite.new(); nz.seed = seed_; nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; nz.frequency = 1.6 / wide; nz.fractal_octaves = 3
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nr + 1:
		var t := float(j) / nr; var oj := mini(j / DOWN, rings - 1); var fj := float(j) / DOWN - oj
		var keep := smoothstep(0.0, 0.05, t) * smoothstep(1.0, 0.86, t)      # both ends stay as they were: the deck and the engine sit on them
		var c := _curve(mid[maxi(oj - 1, 0)], mid[oj], mid[oj + 1], mid[mini(oj + 2, rings)], fj)
		for i in ns:
			var oi := i / ACROSS; var fi := float(i % ACROSS) / ACROSS
			var row := []
			for k in 4:
				var b := clampi(oj - 1 + k, 0, rings) * sides
				row.append(_curve(v[b + (oi + sides - 1) % sides], v[b + oi], v[b + (oi + 1) % sides], v[b + (oi + 2) % sides], fi))
			var p := _curve(row[0], row[1], row[2], row[3], fj)
			var out := Vector3(p.x - c.x, 0, p.z - c.z); var r := out.length(); out /= maxf(r, 0.001)
			# crags, then ledges: every few metres the rock steps out and draws back in below, never at one height all the way round
			var crag := nz.get_noise_3dv(p * Vector3(1.0, 0.55, 1.0))
			var y := (top - p.y) / tall * 6.5 + nz.get_noise_3dv(p * 0.5 + Vector3(70, 0, 0)) * 1.6
			var step_ := fposmod(y, 1.0); var ledge := (1.0 - step_) * smoothstep(0.0, 0.18, step_) - 0.4
			p += out * (minf(r, wide * 0.7) * keep * (0.2 * crag + 0.09 * ledge))
			st.set_uv(Vector2(float(i) / ns, t)); st.add_vertex(p)
	for j in nr:
		for i in ns:
			var a := j * ns + i; var b := j * ns + (i + 1) % ns; var c := a + ns; var d := b + ns
			for x in [a, c, b, b, c, d]: st.add_index(x)      # clockwise from outside, as norm558 has it
	st.generate_normals()
	var m := st.commit()
	for s in range(1, old.get_surface_count()): m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, old.surface_get_arrays(s))
	return m

## a curve through b (t 0) and c (t 1): the corners go, the shape stays
static func _curve(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	return b.cubic_interpolate(c, a, d, t)

# ------------------------------------------------------------------ finials
const AXIS := Vector2(0.1888, 0.218)      # sky_tower.glb's rod, in the model's own space
const TURNED := [[0.762, 0.0145], [0.79, 0.0135], [0.797, 0.0095], [0.822, 0.009], [0.826, 0.0125], [0.839, 0.0125], [0.843, 0.0088], [0.9, 0.0082], [0.904, 0.0105], [0.917, 0.0105], [0.921, 0.0066], [0.95, 0.0055], [0.972, 0.0]]

func _finials() -> void:
	var sw := L.get_node_or_null("SkyWorld")
	if sw == null: return
	var at: Array[Transform3D] = []
	for h in sw.get_children():
		if h is GeometryInstance3D: continue
		for m: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
			if m.mesh and m.mesh.resource_path.contains("sky_tower.glb"): at.append(global_transform.affine_inverse() * m.global_transform)
	if at.is_empty(): print("[g751] no towers here"); return
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in TURNED.size():
		for i in 8: st.add_vertex(Vector3(AXIS.x + cos(TAU * i / 8.0) * TURNED[j][1], TURNED[j][0], AXIS.y + sin(TAU * i / 8.0) * TURNED[j][1]))
	for j in TURNED.size() - 1:
		for i in 8:
			var a := j * 8 + i; var b := j * 8 + (i + 1) % 8
			for x in [a, b, a + 8, b, b + 8, a + 8]: st.add_index(x)
	st.generate_normals()
	var bronze := StandardMaterial3D.new(); bronze.albedo_color = Color(0.4, 0.27, 0.2); bronze.metallic = 0.2; bronze.roughness = 0.5
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = st.commit(); mm.instance_count = at.size()
	for i in at.size(): mm.set_instance_transform(i, at[i])
	var g := MultiMeshInstance3D.new(); g.name = "Finials"; g.multimesh = mm; g.material_override = bronze
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(g)
	print("[g751] finials %d" % at.size())

# ------------------------------------------------------------------ spires
const LINE := "	seed509 = inst.z;\n"
const POINT := LINE + """	// g751: the spire's point stays a pixel wide on screen, so its red tip is always there (the camera's view only, not the sun's)
	if (kind == 1 && VERTEX.y > 0.4 && abs(PROJECTION_MATRIX[2][3]) > 0.5 && length(NORMAL.xz) > 0.1) {
		float px = length((VIEW_MATRIX * vec4(wp, 1.0)).xyz) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		VERTEX.xz += normalize(NORMAL.xz) * max(px * 0.5 - length(VERTEX.xz) * inst.x, 0.0) / inst.x;
	}
"""

static func spire(code: String) -> String:
	if not ON: return code
	if not code.contains(LINE): print("[g751] the far towers' shader has changed, spires left as they were"); return code
	return code.replace(LINE, POINT)
