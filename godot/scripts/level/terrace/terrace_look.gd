extends RefCounted
## The Market Terrace look pass (run by areas/y_terrace_look.gd in final coordinates, after the market build-up
## and the ground pass). Gives the market district a cosy-but-busy identity of its own on top of the shops and
## stalls that are already there:
##   - glazed tile mosaics set into the paving: a star rosette in the terrace lane, a ring round the bazaar's
##     spice pyramid, a checker runner along the shop-house fronts and a welcome strip inside the arch
##   - warm pools of lamplight on the ground under the lamp posts, the shop doors and the stall lanterns
##     (flat additive discs: no extra lights, one draw)
##   - Parasol Lane: open paper parasols strung high over the terrace on two wires (dappled shade, and the
##     market's silhouette from across the city)
##   - a lantern crown hung over the rosette from the shop-house balconies and the lamp posts
##   - potted flowers and herb pots at corners, flower baskets on the terrace masts and lamp posts
##   - a flower cart parked by the shop-houses
## Everything goes through the terrace kit's batcher (tkit.gd): a dozen MultiMeshes in all. Materials and
## meshes are cached; on the phone tier the batches stop drawing sooner and cast no shadows (look_trim.gd).
##   --no-terrace-look   leave the market as it was (for before/after shots)

const TK := preload("res://scripts/level/terrace/tkit.gd")
const M := preload("res://scripts/mats.gd")
const C577 := preload("res://scripts/level/crown577/crown577.gd")   # crown577: shapes of their own on PC

static var _mats := {}
static var _meshes := {}

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-terrace-look")

# ------------------------------------------------------------------ cached materials and meshes
## glazed tile: per-instance colour, glossy
static func glaze() -> Material:
	if not _mats.has("glaze"):
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true
		m.roughness = 0.28; m.metallic = 0.0; m.albedo_color = Color(1, 1, 1)
		preload("res://scripts/level/g704/g704.gd").std(m)      # g704: its colours as written, on PC too
		_mats["glaze"] = m
	return _mats["glaze"]

## flower heads: per-instance colour, soft
static func petals() -> Material:
	if not _mats.has("petals"):
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true
		m.roughness = 0.85; m.albedo_color = Color(1, 1, 1)
		preload("res://scripts/level/g704/g704.gd").std(m)      # g704: its colours as written, on PC too
		_mats["petals"] = m
	return _mats["petals"]

## a soft warm glow on the floor: additive, unshaded, no depth write
static func pool_mat() -> Material:
	if not _mats.has("pool"):
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.55))
		var t := GradientTexture2D.new(); t.gradient = g; t.width = 64; t.height = 64
		t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.albedo_texture = t
		m.albedo_color = Color(1.0, 0.62, 0.3, 0.42)
		_mats["pool"] = m
	return _mats["pool"]

static func pool_mesh() -> Mesh:
	if not _meshes.has("pool"):
		var q := PlaneMesh.new(); q.size = Vector2(1, 1)
		_meshes["pool"] = q
	return _meshes["pool"]

const TILE := {
	teal = Color(0.12, 0.56, 0.6), deep = Color(0.08, 0.3, 0.46), saffron = Color(1.0, 0.7, 0.22),
	cream = Color(0.98, 0.93, 0.8), terra = Color(0.84, 0.4, 0.26), plum = Color(0.55, 0.28, 0.55),
}
const FLOWERS := [Color(1.0, 0.45, 0.55), Color(1.0, 0.82, 0.25), Color(0.98, 0.95, 0.88), Color(0.75, 0.45, 0.95), Color(1.0, 0.55, 0.2)]

# ------------------------------------------------------------------ build
## adds the pieces to the terrace kit's batcher (areas/y_terrace_look.gd opens and flushes it)
static func build(L: Node3D) -> void:
	_mosaics()
	_light_pools()
	_lantern_crown()
	_parasols()
	_planters()
	_flower_cart(Vector3(-77.2, 0, 37.4), 0.2)
	L.debug_spots["terrace_look"] = [Vector3(-60.0, 0.1, 31.0), -PI / 2]

# ------------------------------------------------------------------ glazed tile mosaics
static func _tile(pos: Vector3, size: Vector3, yaw: float, c: Color) -> void:
	TK.add(C577.mesh("tile_long" if maxf(size.x, size.z) > 1.6 * minf(size.x, size.z) and size.z > size.x and size.z < 1.0 else "tile", TK.box_mesh()), glaze(), TK.tf(pos, size, Vector3(0, yaw, 0)), false, c)

## a star rosette: a sun disc, eight diamond points, a dotted ring and a segmented band
static func _rosette(c: Vector3, r: float) -> void:
	var y := c.y + 0.014
	# grouted backing: a cream outer disc and a deep teal field, so the pieces read as one medallion
	TK.add(TK.cyl_mesh(32), glaze(), TK.tf(Vector3(c.x, c.y + 0.006, c.z), Vector3(r * 2.24, 0.012, r * 2.24)), false, TILE.cream)
	TK.add(TK.cyl_mesh(32), glaze(), TK.tf(Vector3(c.x, c.y + 0.008, c.z), Vector3(r * 1.84, 0.014, r * 1.84)), false, TILE.deep)
	TK.add(TK.cyl_mesh(16), glaze(), TK.tf(Vector3(c.x, y + 0.002, c.z), Vector3(r * 0.62, 0.022, r * 0.62)), false, TILE.saffron)
	TK.add(TK.cyl_mesh(16), glaze(), TK.tf(Vector3(c.x, y + 0.006, c.z), Vector3(r * 0.3, 0.022, r * 0.3)), false, TILE.terra)
	for i in 8:
		var a := i * TAU / 8
		var p := Vector3(c.x + cos(a) * r * 0.52, y, c.z + sin(a) * r * 0.52)
		_tile(p, Vector3(r * 0.36, 0.02, r * 0.16), -a, TILE.teal if i % 2 == 0 else TILE.saffron)
	for i in 16:
		var a := (i + 0.5) * TAU / 16
		_tile(Vector3(c.x + cos(a) * r * 0.78, y, c.z + sin(a) * r * 0.78), Vector3(r * 0.09, 0.02, r * 0.09), PI / 4 - a, TILE.cream if i % 2 == 0 else TILE.saffron)
	var n := 28
	for i in n:
		var a := i * TAU / n
		_tile(Vector3(c.x + cos(a) * r, y, c.z + sin(a) * r), Vector3(r * 0.08, 0.02, TAU * r / n * 0.86), -a, TILE.teal if i % 2 == 0 else TILE.cream)

static func _mosaics() -> void:
	# the lane rosette, under the lantern crown
	_rosette(Vector3(-67.5, 0, 32.2), 2.4)
	# a ring round the bazaar's spice pyramid
	for i in 24:
		var a := i * TAU / 24
		_tile(Vector3(-95 + cos(a) * 2.75, 0.014, 42.8 + sin(a) * 2.75), Vector3(0.2, 0.02, 0.64), -a, TILE.saffron if i % 2 == 0 else TILE.teal)
	for i in 32:
		var a := (i + 0.5) * TAU / 32
		_tile(Vector3(-95 + cos(a) * 3.25, 0.014, 42.8 + sin(a) * 3.25), Vector3(0.28, 0.02, 0.28), PI / 4 - a, TILE.cream if i % 2 == 0 else TILE.terra)
	# a two-row checker runner along the shop-house fronts
	var x := -79.6
	var k := 0
	while x < -58.4:
		_tile(Vector3(x, 0.014, 25.95), Vector3(0.38, 0.02, 0.38), 0.0, TILE.teal if k % 2 == 0 else TILE.cream)
		_tile(Vector3(x, 0.014, 26.35), Vector3(0.38, 0.02, 0.38), 0.0, TILE.cream if k % 2 == 0 else TILE.teal)
		x += 0.4; k += 1
	# a welcome strip just inside the entrance arch: diamonds between two bands
	for i in 18:
		var z := 29.3 + i * 0.44
		_tile(Vector3(-60.0, 0.014, z), Vector3(0.3, 0.02, 0.3), PI / 4, TILE.saffron if i % 3 else TILE.plum)
	for s in [-1, 1]:
		_tile(Vector3(-60.0 + s * 0.42, 0.014, 33.0), Vector3(0.12, 0.02, 7.9), 0.0, TILE.teal)

# ------------------------------------------------------------------ warm light pools
static func _pool(x: float, z: float, r: float, y := 0.0) -> void:
	TK.add(pool_mesh(), pool_mat(), TK.tf(Vector3(x, y + 0.035, z), Vector3(r * 2, 1, r * 2)), false)

static func _light_pools() -> void:
	# lamp posts (terrace, bazaar)
	for p in [Vector2(-74, 37.9), Vector2(-63, 37.9), Vector2(-100.6, 40.4), Vector2(-88.4, 45.6)]: _pool(p.x, p.y, 3.0)
	# the shop doors' lamps
	for x in [-79.75, -74.55, -69.15, -62.95]: _pool(x, 25.4, 2.0)
	# the market build-up's lit stalls
	for p in [Vector2(-71, 39.4), Vector2(-104.6, 51.6), Vector2(-83.0, 43.4), Vector2(-89.6, 49.4)]: _pool(p.x, p.y, 2.4)
	# the cliff stalls and the south rows (their lanterns hang at the awning front)
	for x in [-101.0, -96.0, -88.5, -83.5]: _pool(x, 33.2, 2.0)
	for x in [-106.5, -101.0, -73.0, -67.5, -62.0]: _pool(x, 51.2 if x < -90.0 else 47.2, 2.0)
	# the entrance arch lanterns and the rosette under the crown
	for z in [28.6, 37.4]: _pool(-59.0, z, 1.8)
	_pool(-67.5, 32.2, 3.4)
	# the tea terrace (3.6)
	for p in [Vector2(-97.5, 21.0), Vector2(-104.5, 25.0)]: _pool(p.x, p.y, 2.6, 3.6)

# ------------------------------------------------------------------ the lantern crown over the rosette
static func _lantern_crown() -> void:
	var hub := Vector3(-67.5, 6.0, 32.2)
	# a brass hoop with lanterns round it
	var tor := _hoop()
	TK.add(tor, TK.mat("brass"), TK.tf(hub, Vector3(1, 1, 1)), false)
	for i in 8:
		var a := i * TAU / 8
		TK.lantern(hub + Vector3(cos(a) * 1.1, -0.45, sin(a) * 1.1), 0.8, ["lantern", "lantern_red", "lantern", "lantern_teal"][i % 4])
	TK.lantern(hub + Vector3(0, -0.9, 0), 1.3, "lantern")
	# lantern strings out to the shop-house balconies and the two lamp posts
	# (none to the east: the Lantern Line comes down through there, rooftop_run.gd)
	for p in [Vector3(-72.1, 6.6, 24.4), Vector3(-74, 3.6, 37.9), Vector3(-63, 3.6, 37.9)]:
		TK.lantern_string(hub + (p - hub).normalized() * 1.1, p, 0.45, 1.5)

static func _hoop() -> Mesh:
	if not _meshes.has("hoop"):
		var t := TorusMesh.new(); t.inner_radius = 1.05; t.outer_radius = 1.15; t.rings = 24; t.ring_segments = 6
		_meshes["hoop"] = t
	return C577.mesh("hoop", _meshes["hoop"])

# ------------------------------------------------------------------ Parasol Lane
static func canopy_mat() -> Material:
	if not _mats.has("canopy"):
		var m := M.cloth(Color.WHITE).duplicate() as StandardMaterial3D
		m.vertex_color_use_as_albedo = true
		preload("res://scripts/level/g704/g704.gd").std(m)      # g704: its colours as written, on PC too
		_mats["canopy"] = m
	return _mats["canopy"]

static func _parasols() -> void:
	var cols := [TK.CLOTH.saffron, TK.CLOTH.teal, TK.CLOTH.crimson, TK.CLOTH.cream, TK.CLOTH.plum, TK.CLOTH.sky, TK.CLOTH.green]
	var crown := Vector2(-67.5, 32.2)
	var k := 0
	# from the shop-house fronts out to the stall row's masts (clear of the Lantern Line, rooftop_run.gd)
	for w in [[Vector3(-77.4, 9.8, 24.3), Vector3(-75.5, 6.2, 44.6)], [Vector3(-69.6, 8.0, 24.3), Vector3(-60.2, 6.2, 44.6)]]:
		var a: Vector3 = w[0]; var b: Vector3 = w[1]
		TK.rope(a, b, 0.7, 12, 0.02)
		var n := int(a.distance_to(b) / 2.6)
		for i in n:
			var u := (i + 0.6) / (n + 0.2)
			var p := a.lerp(b, u) + Vector3(0, -0.7 * 4.0 * u * (1.0 - u), 0)
			if Vector2(p.x, p.z).distance_to(crown) < 2.4: continue
			var tilt := Vector3(0.12 * sin(k * 1.7), k * 0.9, 0.12 * cos(k * 2.3))
			var c: Color = cols[k % cols.size()]
			TK.add(TK.cyl_mesh(5), TK.mat("rope"), TK.tf(p + Vector3(0, -0.2, 0), Vector3(0.025, 0.4, 0.025)), false)
			TK.add(C577.mesh("parasol", TK.cone_mesh()), canopy_mat(), TK.tf(p + Vector3(0, -0.62, 0), Vector3(2.1, 0.5, 2.1), tilt), true, c)
			TK.add(TK.cyl_mesh(5), TK.mat("wood_dark"), TK.tf(p + Vector3(0, -1.15, 0), Vector3(0.05, 0.9, 0.05), tilt), false)
			TK.add(TK.sphere_mesh(), TK.mat("brass"), TK.tf(p + Vector3(0, -1.62, 0), Vector3.ONE * 0.12), false)
			k += 1

# ------------------------------------------------------------------ planters
## a terracotta pot (or a cluster of them) of flowers; col = a small collider (only where it can't block a route)
static func _pots(pos: Vector3, n := 3, seed_ := 0, col := true) -> void:
	for i in n:
		var a := i * TAU / maxf(n, 1) + seed_
		var off := Vector3(cos(a), 0, sin(a)) * (0.0 if n == 1 else 0.42)
		var s := 0.8 + 0.25 * ((i + seed_) % 3)
		var p := pos + off
		TK.add(C577.mesh("pot", TK.cyl_mesh(10)), TK.mat("pot"), TK.tf(p + Vector3(0, 0.22 * s, 0), Vector3(0.5, 0.44, 0.5) * s))
		TK.add(C577.mesh("rim", TK.cyl_mesh(10)), TK.mat("terracotta"), TK.tf(p + Vector3(0, 0.45 * s, 0), Vector3(0.56, 0.06, 0.56) * s), false)
		C577.soil(TK, TK.tf(p + Vector3(0, 0.442 * s, 0), Vector3(0.46, 0.02, 0.46) * s), true)
		for j in 4:
			var b := j * TAU / 4 + i
			TK.add(C577.mesh("leaf", TK.sphere_mesh()), TK.mat("leaf"), TK.tf(p + Vector3(cos(b) * 0.13 * s, 0.56 * s, sin(b) * 0.13 * s), Vector3.ONE * 0.24 * s), false)
			TK.add(C577.mesh("bloom", TK.sphere_mesh()), petals(), TK.tf(p + Vector3(cos(b + 0.6) * 0.15 * s, 0.68 * s, sin(b + 0.6) * 0.15 * s), Vector3.ONE * 0.13 * s), false, FLOWERS[(i + j + seed_) % FLOWERS.size()])
	if col: TK.solid(pos + Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 0.9) if n > 1 else Vector3(0.45, 0.6, 0.45))

## a long wooden trough of flowers against a wall
static func _trough(pos: Vector3, len: float, yaw: float, seed_ := 0) -> void:
	var T := Transform3D(Basis(Vector3.UP, yaw), pos)
	TK.add(C577.mesh("trough", TK.box_mesh()), TK.mat("wood_dark"), T * TK.tf(Vector3(0, 0.28, 0), Vector3(len, 0.56, 0.5)))
	TK.add(C577.mesh("trough_rim", TK.box_mesh()), TK.mat("wood"), T * TK.tf(Vector3(0, 0.57, 0), Vector3(len + 0.08, 0.05, 0.56)), false)
	C577.soil(TK, T * TK.tf(Vector3(0, 0.555, 0), Vector3(len - 0.02, 0.02, 0.44)), false)
	var n := int(len / 0.22)
	for i in n:
		var x := -len / 2 + 0.11 + i * (len - 0.22) / maxf(1, n - 1)
		TK.add(C577.mesh("leaf", TK.sphere_mesh()), TK.mat("leaf" if i % 2 else "leaf_dark"), T * TK.tf(Vector3(x, 0.66, ((i * 7) % 3 - 1) * 0.1), Vector3.ONE * 0.26), false)
		if i % 2 == 0: TK.add(C577.mesh("bloom", TK.sphere_mesh()), petals(), T * TK.tf(Vector3(x + 0.05, 0.8, ((i * 5) % 3 - 1) * 0.1), Vector3.ONE * 0.15), false, FLOWERS[(i / 2 + seed_) % FLOWERS.size()])
	TK.solid(T * Vector3(0, 0.3, 0), Vector3(len, 0.6, 0.5), Basis(Vector3.UP, yaw))

static func _planters() -> void:
	# along the shop-house fronts, between the doorways
	_trough(Vector3(-75.9, 0, 24.35), 1.4, 0.0, 1)
	_trough(Vector3(-70.5, 0, 24.3), 1.0, 0.0, 3)
	# inside the arch, at the corners of the welcome strip
	_pots(Vector3(-59.9, 0, 27.7), 3, 0)
	_pots(Vector3(-60.4, 0, 38.9), 2, 2)
	# the terrace's south rail, either end of the stall row
	_pots(Vector3(-76.6, 0, 49.4), 3, 4)
	_pots(Vector3(-58.9, 0, 49.3), 2, 1)
	# the bazaar: against the cliff and the rails
	_pots(Vector3(-109.2, 0, 33.0), 3, 3)
	_pots(Vector3(-109.3, 0, 53.0), 3, 2)
	_pots(Vector3(-80.9, 0, 52.9), 2, 0)
	# the tea terrace rail
	_pots(Vector3(-92.6, 3.6, 29.2), 3, 1)
	_pots(Vector3(-109.2, 3.6, 21.5), 2, 4)
	# flower baskets on the terrace masts and lamp posts
	for p in [Vector3(-75.5, 0, 44.6), Vector3(-60.2, 0, 44.6), Vector3(-75.5, 0, 27.2)]:
		TK.flower_basket(p + Vector3(0.4, 3.6, 0))
	for p in [Vector3(-74, 0, 37.9), Vector3(-63, 0, 37.9)]:
		TK.flower_basket(p + Vector3(0.35, 2.5, 0))

# ------------------------------------------------------------------ a flower cart
static func _flower_cart(pos: Vector3, yaw: float) -> void:
	var T := Transform3D(Basis(Vector3.UP, yaw), pos)
	TK.add(C577.mesh("cart", TK.box_mesh()), TK.mat("teal"), T * TK.tf(Vector3(0, 0.72, 0), Vector3(1.9, 0.42, 1.0)))
	TK.add(C577.mesh("cart_bed", TK.box_mesh()), TK.mat("wood"), T * TK.tf(Vector3(0, 0.95, 0), Vector3(2.0, 0.06, 1.1)), false)
	for s in [-1, 1]:
		TK.add(C577.mesh("wheel", TK.cyl_mesh(14)), TK.mat("wood_dark"), T * TK.tf(Vector3(0.35, 0.42, s * 0.58), Vector3(0.84, 0.1, 0.84), Vector3(PI / 2, 0, 0)))
		TK.add(TK.cyl_mesh(8), TK.mat("brass"), T * TK.tf(Vector3(0.35, 0.42, s * 0.64), Vector3(0.18, 0.06, 0.18), Vector3(PI / 2, 0, 0)), false)
		TK.add(C577.mesh("bar", TK.box_mesh()), TK.mat("wood_dark"), T * TK.tf(Vector3(-1.35, 0.85, s * 0.36), Vector3(0.9, 0.06, 0.06), Vector3(0, 0, 0.25)), false)
		TK.add(TK.cyl_mesh(8), TK.mat("wood_dark"), T * TK.tf(Vector3(-0.85, 0.3, s * 0.4), Vector3(0.07, 0.6, 0.07)), false)
	# a striped canopy on four poles
	for p in [Vector3(-0.9, 0, -0.48), Vector3(0.9, 0, -0.48), Vector3(-0.9, 0, 0.48), Vector3(0.9, 0, 0.48)]:
		TK.add(TK.cyl_mesh(8), TK.mat("brass"), T * TK.tf(p + Vector3(0, 1.55, 0), Vector3(0.06, 1.2, 0.06)), false)
	for i in 5:
		TK.add(C577.mesh("canopy", TK.box_mesh()), TK.mat("cloth_" + ("saffron" if i % 2 == 0 else "cream")), T * TK.tf(Vector3(-0.9 + 0.2 + i * 0.35, 2.17, 0), Vector3(0.36, 0.04, 1.25), Vector3(0, 0, 0)))
	for i in 6:
		TK.add(TK.pennant_mesh(), TK.mat("flutter"), T * TK.tf(Vector3(-0.9 + 0.15 + i * 0.32, 2.03, 0.64), Vector3(0.3, 0.26, 1)), false, TK.CLOTH["saffron" if i % 2 == 0 else "teal"])
	# buckets of flowers on the bed
	for i in 4:
		var bp := Vector3(-0.65 + i * 0.44, 0.98, -0.18 + (i % 2) * 0.36)
		TK.add(C577.mesh("bucket", TK.cyl_mesh(10)), TK.mat("iron"), T * TK.tf(bp + Vector3(0, 0.17, 0), Vector3(0.34, 0.34, 0.34)), false)
		for j in 5:
			var a := j * TAU / 5 + i
			TK.add(C577.mesh("bloom", TK.sphere_mesh()), petals(), T * TK.tf(bp + Vector3(cos(a) * 0.11, 0.44 + (j % 2) * 0.06, sin(a) * 0.11), Vector3.ONE * 0.16), false, FLOWERS[(i * 2 + j) % FLOWERS.size()])
		TK.add(C577.mesh("leaf", TK.sphere_mesh()), TK.mat("leaf"), T * TK.tf(bp + Vector3(0, 0.38, 0), Vector3.ONE * 0.26), false)
	TK.solid(T * Vector3(-0.2, 0.6, 0), Vector3(2.6, 1.2, 1.2), Basis(Vector3.UP, yaw))
