extends RefCounted
## g1151: the routes between the areas up close, second look after g967. PC only; each part has its own switch, `--no-g1151` = all off.
##  legs    `--no-g1151-legs`: g873 and g965 both turned the road barriers' upside-down legs round, and the second turn undid the first:
##          every barrier stood on two points again, open at the top. One turn is left, and legs and low rail are in worn
##          cream paint like the board, not flat brown.
##  brace   `--no-g1151-brace`: the thin cross braces of the cableway's two bullwheel towers ran through the middle of each leg and stuck
##          out past it. The legs have flat bars on all four sides instead, from corner to corner, with a tie at every joint.
##  drum    `--no-g1151-drum`: every deck has a glowing drum under its rock for an engine. under500 made nozzles of them or hid them, but
##          left out those above y 0: under the mast's decks, which stand on steel and have no rock, blank mint drums hung in the air
##          (one round the mast itself). Those are hidden.
##  leaf    `--no-g1151-leaf`: the lift bridge's raised leaf was striped all over like a warning sign. Its roadway is tread plate now,
##          with the stripes only round the edge.
##  post    `--no-g1151-post`: the two blocks that hold the fallen board on the Freight Approach were flat yellow boxes. They are steel
##          posts with a foot plate, bolts and a saddle under the board.
## Same places, sizes and colliders, no lights, nothing runs per frame.
const Device := preload("res://scripts/device.gd")
const M := preload("res://scripts/mats.gd")
const P532 := preload("res://scripts/level/plot532/plot532.gd")
const T593 := preload("res://scripts/level/tower593/tower593.gd")
const J535 := preload("res://scripts/level/jib535/jib535.gd")
static var ON: bool = Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g1151")
static var LEGS: bool = _on("legs")
static var BRACE: bool = _on("brace")
static var DRUM: bool = _on("drum")
static var LEAF: bool = _on("leaf")
static var POST: bool = _on("post")

static func _on(part: String) -> bool: return ON and not OS.get_cmdline_user_args().has("--no-g1151-" + part)

# ------------------------------------------------------------------ legs
static var _leg: Material

## g965 dress(): a part of the road barrier, already set right by g873. True = g965 leaves it alone.
static func barrier(mi: MeshInstance3D, k: String) -> bool:
	if not LEGS or not preload("res://scripts/level/g873/g873.gd").wanted(): return false
	if not (k.begins_with("leg") or k == "rail_lo"): return false
	if _leg == null: _leg = M.paint(Color(0.8, 0.75, 0.64)); _leg.resource_name = "g1151_leg"
	mi.material_override = _leg
	return true

# ------------------------------------------------------------------ brace
## a leg of the tower (art/route_kit.py cable_tower): four tubes, +-0.25 round (0, 3.0) at y 0.36 and +-0.15 round (0, 2.76) at y 4.9
static func _corner(sx: float, sz: float, side: float, y: float) -> Vector3:
	var k := (y - 0.36) / 4.54
	return Vector3(sx * lerpf(0.25, 0.15, k), y, side * lerpf(3.0, 2.76, k) + sz * lerpf(0.25, 0.15, k))

static func dress(path: String, am: ArrayMesh) -> ArrayMesh:
	if not BRACE or am == null or not path.get_file().begins_with("rt_cable_tower."): return am
	var out := ArrayMesh.new(); var done := false
	for s in am.get_surface_count():
		var a := am.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var keep := PackedInt32Array(); var cut := 0
		if not done:
			for l in T593._pieces(v, ix):
				var tris := PackedInt32Array(l); var box := AABB(v[tris[0]], Vector3.ZERO)
				for i in tris: box = box.expand(v[i])
				# a brace: 0.9 high, inside the leg's width
				if box.size.y > 0.6 and box.size.y < 1.2 and box.position.y > 0.3 and box.end.y < 5.05 and absf(box.position.x) < 0.35 and absf(box.end.x) < 0.35 \
						and absf(absf(box.get_center().z) - 2.9) < 0.3 and box.size.z < 0.7: cut += 1
				else: keep.append_array(tris)
		if cut >= 20:
			done = true
			var k := P532.Kit532.new(); _bars(k)
			var add: Array = (k.meshes()["a"] as ArrayMesh).surface_get_arrays(0); var base := v.size()
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			v.append_array(add[Mesh.ARRAY_VERTEX]); n.append_array(add[Mesh.ARRAY_NORMAL])
			for i: int in add[Mesh.ARRAY_INDEX]: keep.append(base + i)
			var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_VERTEX] = v; b[Mesh.ARRAY_NORMAL] = n; b[Mesh.ARRAY_INDEX] = keep
			for c in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
				if a[c] == null: continue
				var x = a[c]; x.resize(v.size())
				if c == Mesh.ARRAY_COLOR:
					for i in range(base, v.size()): x[i] = Color.WHITE
				b[c] = x
			a = b
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(s, am.surface_get_material(s))
	return out if done else am

static func _bars(k: P532.Kit532) -> void:
	const AT := [0.55, 1.6, 2.65, 3.7, 4.65]
	const RING := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for side: float in [-1.0, 1.0]:
		for f in 4:
			var p: Vector2 = RING[f]; var q: Vector2 = RING[(f + 1) % 4]
			var way := Vector3(p.x + q.x, 0, p.y + q.y).normalized()      # out of this side of the leg
			for i in AT.size():
				var a := _corner(p.x, p.y, side, AT[i]); var b := _corner(q.x, q.y, side, AT[i])
				_bar(k, a, b, way, 0.0, 0.05)
				if i == 0: continue
				var c := _corner(p.x, p.y, side, AT[i - 1]); var d := _corner(q.x, q.y, side, AT[i - 1])
				_bar(k, c, b, way, 0.034, 0.036); _bar(k, d, a, way, 0.046, 0.036)      # one bar passes in front of the other

## a flat bar from a to b on the outside of the tubes
static func _bar(k: P532.Kit532, a: Vector3, b: Vector3, way: Vector3, off: float, w: float) -> void:
	var x := (b - a).normalized(); var z := (way - x * way.dot(x)).normalized()
	k.boxt("a", Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5 + z * off), Vector3((b - a).length() + 0.05, w, 0.012), 0.003)

# ------------------------------------------------------------------ drum
## the decks above y 0 that stand on steel, without rock (level_skyharbor.gd island)
const BARE := ["dish_deck", "mast_pylon", "mast_pylon_top", "mast_terminal"]
static func drum(island: String, mi: MeshInstance3D) -> void:
	if DRUM and BARE.has(island): mi.visible = false

# ------------------------------------------------------------------ leaf
## w_routes.gd: `plate` is the leaf's roadway, 0.05 x 7.6 x 6.6, seen from -x
static func leaf(plate: MeshInstance3D) -> void:
	if not LEAF: return
	var edge := J535._tool()
	for s: float in [-1.0, 1.0]:
		J535._box(edge, Vector3(0.06, 7.6, 0.34), Vector3(0, 0, s * 3.13), 0.01)
		J535._box(edge, Vector3(0.06, 0.34, 5.92), Vector3(0, s * 3.63, 0), 0.01)
	plate.mesh = edge.commit()
	var road := J535._tool(); var bolts := J535._tool()
	for i in 4:
		for j in 2:
			var c := Vector3(0.005, -2.595 + i * 1.73, (j - 0.5) * 2.96)
			J535._box(road, Vector3(0.05, 1.71, 2.94), c, 0.01)
			for y: float in [-0.76, 0.0, 0.76]:
				for z: float in [-1.38, 1.38]: J535._bolt(bolts, c + Vector3(-0.025, y, z), 0.035, 0.018, Vector3.LEFT)
	var m := StandardMaterial3D.new(); m.resource_name = "g1151_tread"
	m.albedo_texture = load("res://textures/g1033/tread_albedo.png"); m.normal_enabled = true; m.normal_texture = load("res://textures/g1033/tread_normal.png")
	m.albedo_color = Color(1.25, 1.2, 1.12); m.metallic = 0.15; m.roughness = 0.62
	m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * 0.6; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for e: Array in [[road, m], [bolts, M.metal(Color(0.27, 0.29, 0.33))]]:
		var mi := MeshInstance3D.new(); mi.name = "Road1151"; mi.mesh = (e[0] as SurfaceTool).commit(); mi.material_override = e[1]; plate.add_child(mi)

# ------------------------------------------------------------------ post
static var _post: Mesh
## fix185: a post 1.45 high round its middle, with the board (0.12 thick, along x) on top
static func post(mi: MeshInstance3D) -> void:
	if not POST: return
	if _post == null:
		var st := J535._tool()
		J535._box(st, Vector3(0.34, 0.03, 0.34), Vector3(0, -0.71, 0), 0.008)
		J535._box(st, Vector3(0.025, 1.4, 0.15), Vector3(0, 0, 0), 0.004)
		for s: float in [-1.0, 1.0]:
			J535._box(st, Vector3(0.18, 1.4, 0.025), Vector3(0, 0, s * 0.08), 0.006)
			J535._box(st, Vector3(0.2, 0.26, 0.02), Vector3(0, 0.79, s * 0.073), 0.006)      # the saddle's two cheeks hold the board
			for x: float in [-0.05, 0.05]: J535._bolt(st, Vector3(x, 0.84, s * 0.083), 0.018, 0.014, Vector3(0, 0, s))
			for x: float in [-0.13, 0.13]: J535._bolt(st, Vector3(x, -0.695, s * 0.13), 0.022, 0.02, Vector3.UP)
		J535._box(st, Vector3(0.22, 0.03, 0.2), Vector3(0, 0.708, 0), 0.006)
		_post = st.commit()
	mi.mesh = _post; mi.scale = Vector3.ONE
	mi.material_override = preload("res://scripts/level/yard/yard_kit.gd").mat("yellow_obj")
