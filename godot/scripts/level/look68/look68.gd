extends RefCounted
## look68 (built by areas/y_zlook68.gd, final coordinates, after env42/react44/life48/snd50 and the other look passes):
## Vesk's Junkyard, the first place the player sees, raised toward the look target. Nothing the player stands on
## is moved; like look46 and look64 the pass reads the finished level with physics rays and drops dressing where it fits:
##   - ground: tyre tracks (paired tread strips that run along the yard), oil spills and oily puddles, rust and
##     dust patches, cracks, loose gravel, scattered bolts, nuts and washers
##   - scrap formations at wall feet (not blobs): crushed car wrecks, tyre towers, pipe racks, leaning sheet fans,
##     drum pyramids, gear-and-engine heaps and bale stacks, each with its own silhouette and its own wear
##   - walls: rust runs, foot grime, riveted patch panels in other colours, panel seams, vents and conduit
##   - hero landmarks beside the route (porch to gate to halt): striped scrap masts with a blinking amber
##     beacon, a hanging tyre and flags, so the eye is pulled along the way
##   - light pools: soft warm pools under the gate beacons and the masts, a cool one at the heap, two warm
##     omni lights and a couple of sun shafts on PC (none on phones)
## Spots near react44 clusters, checkpoints, life43/48 people and Label3D signs are left alone; standing props only
## go where a shape query says the spot is free and two metres of floor remain in front. Small colliders only.
## Everything is batched into a few MultiMeshes with shared materials (scrap pieces use the junk kit's own
## meshes and scrap shader); the phone tier gets fewer pieces, no shadows and no lights. No instance uniforms.
##   --no-look68   leave it out        --look68-stats   print counts and timing

const G1170 := preload("res://scripts/level/g1170/g1170.gd")      # rust flecks look like rust (PC)
const I919 := preload("res://scripts/level/i919/i919.gd")
const TK := preload("res://scripts/level/terrace/tkit.gd")
const JK := preload("res://scripts/level/junkyard/junk_kit.gd")
const G961 := preload("res://scripts/level/g961/g961.gd")      # wall pieces lie on the walls you see (PC)
const Market547 := preload("res://scripts/level/trim530/market547.gd")
const Yard546 := preload("res://scripts/level/trim530/yard546.gd")
const Trim := preload("res://scripts/level/look_trim.gd")
const Device := preload("res://scripts/device.gd")
const G752 := preload("res://scripts/level/g752/g752.gd")
const React := preload("res://scripts/level/areas/x_react44.gd")
const LifeData := preload("res://scripts/level/life/life_data.gd")

const ISLANDS := ["junkyard", "junk_heap", "junk_hull", "junk_halt", "junk_works", "junk_lookout"]
## hero landmark targets (final coordinates, just off the main route): [x, z, height]
const NOOK606 := Rect2(-11.2, 119.2, 1.6, 2.8)     # x, z
const MASTS := [[-9.5, 131.0, 7.2], [10.5, 121.5, 8.4], [-10.5, 103.0, 7.8], [9.5, 141.5, 6.4]]

static var _mats := {}
static var _meshes := {}
static var _b := {}
static var _n := 0
static var _rng := RandomNumberGenerator.new()
static var _space: PhysicsDirectSpaceState3D
static var _box: BoxShape3D
static var _root: Node3D
static var _keep: Array = []
static var _labels: Array = []
const L614 := preload("res://scripts/level/load614/load614.gd")
static var _near614 := L614.Near.new()
static var _placed := {}
static var _scale := 1.0
static var _blink_pos: Array = []   # snd83: where each beacon is, for its blip
static var _blink: Array = []      # beacon material list for the blinking pass
static var _masts_done: Array = []

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-look68")

# ------------------------------------------------------------------ materials and meshes
static func _tint() -> Material:
	if not _mats.has("tint"):
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.9
		preload("res://scripts/level/true583/true583.gd").yard(m)      # true602: its colours as written, on PC too
		_mats["tint"] = m
	return _mats["tint"]

static func _metal_tint() -> Material:
	if not _mats.has("mtint"):
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.55; m.metallic = 0.45
		preload("res://scripts/level/true583/true583.gd").yard(m)      # true602: its colours as written, on PC too
		_mats["mtint"] = m
	return _mats["mtint"]

static func _glow(c: Color, e := 3.0) -> Material:
	var k := "glow%s%s" % [c.to_html(), e]
	if not _mats.has(k):
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mats[k] = m
	return _mats[k]

static func _tex(kind: String) -> Texture2D:
	var k := "tex_" + kind
	if _mats.has(k): return _mats[k]
	var hd = preload("res://scripts/level/stain504/stain504.gd").tex("look68", kind)     # stain504: the same mask, sharp
	if hd != null: _mats[k] = hd; return hd
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new(); nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; nz.seed = 68
	nz.frequency = 0.2 if kind == "streak" else 0.07
	for y in s:
		for x in s:
			var a := 0.0
			match kind:
				"blot":
					var d := Vector2(x - s / 2.0, y - s / 2.0).length() / (s / 2.0)
					a = clampf((1.0 - d) * 2.2 + nz.get_noise_2d(x, y) * 1.1 - 0.25, 0.0, 1.0)
				"pool":   # smooth radial falloff for light pools
					var d2 := Vector2(x - s / 2.0 + 0.5, y - s / 2.0 + 0.5).length() / (s / 2.0)
					a = clampf(1.0 - d2, 0.0, 1.0); a = a * a * (3.0 - 2.0 * a)
				"speck":   # rust flecks: scattered dots in a loose patch
					var d3 := Vector2(x - s / 2.0, y - s / 2.0).length() / (s / 2.0)
					var v := nz.get_noise_2d(x * 3.1, y * 3.1)
					a = clampf((v - 0.15) * 4.0, 0.0, 1.0) * clampf(1.4 - d3 * 1.3, 0.0, 1.0)
				"streak":
					var col := 0.55 + 0.45 * nz.get_noise_2d(x * 3.0, 3.0)
					var fade := clampf(1.0 - (y / float(s)) * (0.9 + 0.5 * (1.0 - col)), 0.0, 1.0)
					var edge := clampf(1.0 - absf(x - s / 2.0) / (s / 2.0 * (0.35 + 0.65 * col)), 0.0, 1.0)
					a = fade * fade * edge * (0.7 + 0.3 * nz.get_noise_2d(x, y))
				"crack":
					var v2 := absf(nz.get_noise_2d(x * 1.6, y * 1.6))
					a = clampf(1.0 - v2 * 40.0, 0.0, 1.0)
					a *= clampf(1.0 - Vector2(x - s / 2.0, y - s / 2.0).length() / (s / 2.0), 0.0, 1.0) * 1.8
				"track":   # two-ish tread strips: x across the tread, y along the run (tiles), chevron-ish blocks
					var u := absf(x - s / 2.0 + 0.5) / (s / 2.0)
					var band := clampf((1.0 - u) * 5.0, 0.0, 1.0)
					var tread := 0.55 + 0.45 * (1.0 if int(floor((y + absf(x - s / 2.0) * 0.8) / 5.0)) % 2 == 0 else 0.0)
					a = band * tread * (0.7 + 0.3 * nz.get_noise_2d(x * 2.0, y * 2.0))
				"path":   # soft-edged trodden band across x, mottled
					var u2 := absf(x - s / 2.0 + 0.5) / (s / 2.0)
					a = clampf(1.0 - u2 * u2, 0.0, 1.0) * (0.75 + 0.25 * nz.get_noise_2d(x * 2.0, y * 2.0))
				"seam":   # a panel seam with a row of rivets, along x
					var line := absf(y - s / 2.0) < 1.4
					var rivet := absf(y - s / 2.0 + 5.0) < 2.0 and fposmod(x + 0.5, 8.0) < 3.0
					a = 0.8 if line else (0.9 if rivet else 0.0)
					a *= clampf(minf(x, s - 1 - x) / 3.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_mats[k] = t
	return t

static func _decal(kind: String, additive := false) -> Material:
	var k := "decal_" + kind + ("_add" if additive else "")
	if _mats.has(k): return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(kind)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	m.render_priority = 2
	if kind == "speck": G1170.fleck(m)
	if additive:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.render_priority = 4
	_mats[k] = m
	return m

static func _quad() -> Mesh:
	if not _meshes.has("quad"):
		var q := QuadMesh.new(); q.size = Vector2(1, 1); _meshes["quad"] = q
	return _meshes["quad"]

static func _flat() -> Mesh:
	if not _meshes.has("flat"):
		var q := PlaneMesh.new(); q.size = Vector2(1, 1); _meshes["flat"] = q
	return _meshes["flat"]

static func _hang() -> Mesh:
	if not _meshes.has("hang"):
		var q := QuadMesh.new(); q.size = Vector2(1, 1); q.center_offset = Vector3(0, -0.5, 0); _meshes["hang"] = q
	return _meshes["hang"]

static func _torus(inner: float, outer: float) -> Mesh:
	var k := "torus%s_%s" % [inner, outer]
	if not _meshes.has(k):
		var t := TorusMesh.new(); t.inner_radius = inner; t.outer_radius = outer; t.rings = 12; t.ring_segments = 6
		_meshes[k] = t
	return _meshes[k]

## add one instance to its batch; mat == null keeps the mesh's own materials (the junk kit's tyre and bale)
static func _add(mesh: Mesh, mat: Material, xf: Transform3D, col := Color.WHITE, shadow := false) -> void:
	if G961.ON and Market547.take(mesh, mat, xf, col, shadow): return      # g961: put up once its wall is found
	var key := "%d_%d" % [mesh.get_instance_id(), mat.get_instance_id() if mat != null else 0]
	if not _b.has(key): _b[key] = { mesh = mesh, mat = mat, xf = [], col = [], shadow = shadow }
	var d: Dictionary = _b[key]
	d.xf.append(xf); d.col.append(col)
	_n += 1

## yard546: what its finished pieces are drawn with
static func _k() -> Dictionary:
	return { add = _add, tint = _tint(), metal = _metal_tint() }

static func _flush(parent: Node3D) -> int:
	var batches := 0
	for key in _b:
		var d: Dictionary = _b[key]
		var kind := str(_mats.find_key(d.mat)); I919.floors(kind, d, _ray)      # i919: no stain without floor under it
		if G752.paints() and d.mesh is QuadMesh and G752.take(str(_mats.find_key(d.mat)), d.mat, d.mesh, d.xf, d.col): batches += 1; continue     # painted on the walls instead
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
		mm.mesh = d.mesh; mm.instance_count = d.xf.size()
		for i in d.xf.size():
			mm.set_instance_transform(i, d.xf[i]); mm.set_instance_color(i, d.col[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
		if d.mat != null: mi.material_override = d.mat
		mi.name = "L68_%d" % batches
		mi.set_meta("xforms", d.xf)   # ground321 sets the stain flats down from it (the dummy renderer can't read them back)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 130.0; mi.visibility_range_end_margin = 8.0
		Trim.tune(mi, false)
		parent.add_child(mi)
		batches += 1
	I919.report()
	_b.clear()
	G752.place(parent)
	return batches

static func _tf(pos: Vector3, size := Vector3.ONE, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos)

static func _solid(pos: Vector3, size: Vector3, basis := Basis()) -> void:
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var sh := BoxShape3D.new()
	sh.size = size; cs.shape = sh; sb.add_child(cs)
	sb.transform = Transform3D(basis, pos)
	_root.add_child(sb)

## scrap pieces from the junk kit (HD meshes + the scrap shader; the tyre keeps its own two materials)
static func _scrap(kind: String, T: Transform3D, local: Vector3, rot: Vector3, size: Vector3, col: Color, shadow := false) -> void:
	var mesh := JK.mesh(kind)
	var m: Material = JK.mat("scrap")
	if kind == "bale": m = JK.mat("bale")
	if kind in ["tire", "bale"] and mesh.get_surface_count() > 1: m = null   # the HD tyre and bale carry their own materials
	_add(mesh, m, T * _tf(local, size, rot), col, shadow)

static func _wear(c: Color) -> Color:
	var k := _rng.randf_range(0.5, 0.82)
	var r := c.lerp(JK.RUST, _rng.randf_range(0.15, 0.55)) * k
	r.a = 1.0
	return r

static func _paint() -> Color:
	var c: Color = JK.PALETTE[_rng.randi() % JK.PALETTE.size()]
	if c == JK.CREAM: c = c.darkened(0.45)
	return _wear(c)

# ------------------------------------------------------------------ physics probes
static func _ray(a: Vector3, b: Vector3, ex: Array = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.exclude = ex; q.collide_with_areas = false
	return _space.intersect_ray(q)

static func _free(center: Vector3, half: Vector3, yaw: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new(); _box.size = half * 2.0; q.shape = _box
	q.transform = Transform3D(Basis(Vector3.UP, yaw), center); q.collide_with_areas = false
	return _space.intersect_shape(q, 1).is_empty()

static func _near(kind: String, p: Vector3, d: float) -> bool:
	if not _placed.has(kind): return false
	for q: Vector3 in _placed[kind]:
		if q.distance_squared_to(p) < d * d: return true
	return false

static func _note(kind: String, p: Vector3) -> void:
	if not _placed.has(kind): _placed[kind] = []
	_placed[kind].append(p)

static func _kept(p: Vector3) -> bool:
	for k in _keep:
		if Vector2(p.x, p.z).distance_to(k[0]) < k[1]: return true
	return false

static func _by_label(p: Vector3, r: float) -> bool:
	if L614.ON: return _near614.hit(_labels, p, r)     # load614: only the labels in the cells round `p`
	for l: Vector3 in _labels:
		if absf(l.y - p.y) < 6.0 and Vector2(l.x, l.z).distance_to(Vector2(p.x, p.z)) < r: return true
	return false

static func _open_out(wp: Vector3, n: Vector3) -> bool:
	for d: float in [1.6, 2.6]:
		var q := wp + n * d
		var h := _ray(q + Vector3(0, 0.6, 0), q + Vector3(0, -0.5, 0))
		if h.is_empty() or absf(h.position.y - wp.y) > 0.12: return false
	return true

static func _flat_ok(p: Vector3, r := 1.3) -> bool:
	for d in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r), Vector2(r * 0.7, r * 0.7), Vector2(-r * 0.7, -r * 0.7)]:
		var h := _ray(Vector3(p.x + d.x, p.y + 0.6, p.z + d.y), Vector3(p.x + d.x, p.y - 0.5, p.z + d.y))
		if h.is_empty() or absf(h.position.y - p.y) > 0.08: return false
	return true

# ------------------------------------------------------------------ build
static func build(L: Node3D) -> void:
	if L.get_world_3d() == null: return
	_space = L.get_world_3d().direct_space_state
	var t0 := Time.get_ticks_msec()
	_box = BoxShape3D.new(); _b.clear(); _n = 0; _placed.clear(); _blink.clear(); _blink_pos.clear(); _masts_done.clear()
	_scale = 0.6 if Device.phone() else 1.0
	_rng.seed = 6868
	_root = Node3D.new(); _root.name = "Look68"; L.add_child(_root)
	_keep.clear(); _labels.clear()
	var areas: Array = []
	var hull := Rect2()
	var first := true
	for nm in ISLANDS:
		if L.islands.has(nm):
			var r: Rect2 = L.islands[nm]
			areas.append([nm, r])
			hull = r if first else hull.merge(r); first = false
	if areas.is_empty(): return
	hull = hull.grow(2.0)
	for l: Label3D in L.find_children("*", "Label3D", true, false):
		if hull.has_point(Vector2(l.global_position.x, l.global_position.z)): _labels.append(l.global_position)
	for cl in React.plan():
		var c: Vector3 = cl[0]
		if hull.has_point(Vector2(c.x, c.z)): _keep.append([Vector2(c.x, c.z), cl[1] * 0.55])
	for cp in L.checkpoints:
		if hull.has_point(Vector2(cp.pos.x, cp.pos.z)): _keep.append([Vector2(cp.pos.x, cp.pos.z), 2.6])
	for s: Dictionary in LifeData.SKYHARBOR:
		var at: Vector3 = s.at
		if not hull.has_point(Vector2(at.x, at.z)): continue
		var r := 3.2
		match s.k:
			"flag": r = 1.4
			"hoist": r = 4.5
			"ferry": r = 6.0
			"snd": r = 0.0
			"kids": r = maxf(3.2, float(s.get("rad", 3.0)) + 0.6)
			"sweep": r = 4.5
		if r > 0.0: _keep.append([Vector2(at.x, at.z), r])
	# the route lanes stay free of standing props: porch to gate, and the halt's walkway
	_keep.append([Vector2(0, 127), 4.0]); _keep.append([Vector2(0, 139), 4.5]); _keep.append([Vector2(0, 116), 3.5])
	var stats := OS.get_cmdline_user_args().has("--look68-stats")
	var counts := []
	G961.begin()
	for a in areas:
		var sc := _scan(a[1])
		counts.append("%s %d/%d/%d" % [a[0], sc.floors.size(), sc.walls.size(), sc.edges.size()])
		_dress(sc, a[0])
	_masts(L)
	_pools(L)
	_tracks()
	_sun_shafts(L)
	_lights(L)
	var n := _n
	if stats:
		for k in _placed: print("[look68] ", k, " ", _placed[k].size(), " ", _placed[k] if k.begins_with("f_") or k == "interior" else "")
	var batches := _flush(_root)
	G961.end(L, _root, areas.map(func(a: Array) -> Rect2: return a[1]))
	if not _blink.is_empty() and not Device.phone():
		var bl := Node3D.new(); bl.set_script(preload("res://scripts/level/look68/look68_blink.gd")); bl.name = "Look68Blink"
		bl.set("mats", _blink.duplicate()); bl.set("pos", _blink_pos.duplicate()); _root.add_child(bl)
	if stats:
		print("[look68] floors/walls/edges ", counts, " | ", n, " pieces in ", batches, " batches, ",
			_root.find_children("*", "StaticBody3D", true, false).size(), " bodies, ", Time.get_ticks_msec() - t0, " ms")

# ------------------------------------------------------------------ scan the finished level
static func _scan(r: Rect2) -> Dictionary:
	var pts: Array = []
	var step := 1.4 if not Device.phone() else 1.9
	var x := r.position.x + 0.7
	while x < r.end.x:
		var z := r.position.y + 0.7
		while z < r.end.y:
			var from := Vector3(x, 20.0, z)
			var ex: Array = []
			for k in 6:
				var h := _ray(from, Vector3(x, -1.0, z), ex)
				if h.is_empty(): break
				ex.append(h.rid)
				from = Vector3(x, h.position.y - 0.05, z)
				if h.normal.y < 0.9: continue
				pts.append(h.position)
			z += step
		x += step
	var hist := {}
	for p: Vector3 in pts:
		var key := roundi(p.y * 10.0)
		hist[key] = hist.get(key, 0) + 1
	var best := 0; var best_n := -1
	for k in hist:
		if hist[k] > best_n: best_n = hist[k]; best = k
	var gy := best / 10.0
	var floors: Array = []; var walls: Array = []; var edges: Array = []
	var dirs := [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]
	for p: Vector3 in pts:
		if absf(p.y - gy) > 0.12: continue
		var wall_dirs := 0
		for d: Vector3 in dirs:
			var up := Vector3(0, 0.9, 0)
			var w := _ray(p + up, p + up + d * 0.8)
			if not w.is_empty() and absf(w.normal.y) <= 0.2:
				wall_dirs += 1
				var wn := Vector3(w.normal.x, 0, w.normal.z).normalized()
				var hgt := 1.0
				while hgt < 9.0:
					var hh := _ray(Vector3(w.position.x, p.y + hgt + 0.5, w.position.z) + wn * 0.3, Vector3(w.position.x, p.y + hgt + 0.5, w.position.z) - wn * 0.3)
					if hh.is_empty(): break
					hgt += 1.0
				if hgt >= 2.0: walls.append({ p = w.position, n = wn, fy = p.y, h = hgt })
				continue
			var q := p + d * 1.1
			if _ray(q + Vector3(0, 0.5, 0), q + Vector3(0, -1.5, 0)).is_empty():
				edges.append({ p = p, n = -d })
		if wall_dirs == 0: floors.append({ p = p })
	return { floors = floors, walls = walls, edges = edges }

# ------------------------------------------------------------------ dressing
static func _dress(sc: Dictionary, area: String) -> void:
	var floors: Array = sc.floors; var walls: Array = sc.walls; var edges: Array = sc.edges
	var S := _scale
	var N := float(floors.size())
	# ---- ground: caps follow the amount of open floor
	var caps := { oil = int(N / 38.0 * S) + 1, rust = int(N / 24.0 * S) + 2, dust = int(N / 24.0 * S) + 1, crack = int(N / 70.0 * S),
		gravel = int(N / 14.0 * S) + 2, bolts = int(N / 14.0 * S) + 2, puddle = int(N / 220.0 * S) }
	var tries := 0
	var total := func() -> int: return caps.oil + caps.rust + caps.dust + caps.crack + caps.gravel + caps.bolts + caps.puddle
	while not floors.is_empty() and tries < floors.size() * 5 and total.call() > 0:
		tries += 1
		var p: Vector3 = floors[_rng.randi() % floors.size()].p
		if _by_label(p, 1.6): continue
		var roll := _rng.randf()
		var yaw := _rng.randf() * TAU
		var yy := 0.058 + _rng.randf() * 0.012
		if roll < 0.14 and caps.oil > 0 and not _near("oil", p, 4.5):
			var sz := _rng.randf_range(1.2, 2.8)
			_add(_flat(), _decal("blot"), _tf(p + Vector3(0, yy, 0), Vector3(sz, 1, sz * _rng.randf_range(0.6, 1.0)), Vector3(0, yaw, 0)), Color(0.07, 0.06, 0.08, 0.62))
			_add(_flat(), _decal("blot"), _tf(p + Vector3(0.2, yy + 0.004, 0.1), Vector3(sz * 0.55, 1, sz * 0.4), Vector3(0, yaw + 0.7, 0)), Color(0.32, 0.2, 0.46, 0.2))   # sheen
			for k in 2: _add(_flat(), _decal("blot"), _tf(p + Vector3(_rng.randf_range(-1.6, 1.6), yy, _rng.randf_range(-1.6, 1.6)), Vector3.ONE * _rng.randf_range(0.2, 0.5), Vector3(0, yaw, 0)), Color(0.07, 0.06, 0.08, 0.55))   # drips
			caps.oil -= 1; _note("oil", p)
		elif roll < 0.4 and caps.rust > 0 and not _near("rust", p, 2.8):
			var sz2 := _rng.randf_range(1.6, 3.6)
			var rc := Color(0.55, 0.28, 0.12, 0.34) if _rng.randf() < 0.6 else Color(0.42, 0.2, 0.1, 0.3)
			_add(_flat(), _decal("blot"), _tf(p + Vector3(0, yy, 0), Vector3(sz2, 1, sz2 * _rng.randf_range(0.6, 1.0)), Vector3(0, yaw, 0)), rc)
			_add(_flat(), _decal("speck"), _tf(p + Vector3(0, yy + 0.004, 0), Vector3(sz2 * 1.1, 1, sz2), Vector3(0, yaw + 1.3, 0)), Color(0.7, 0.36, 0.14, 0.75))
			caps.rust -= 1; _note("rust", p)
		elif roll < 0.55 and caps.dust > 0 and not _near("dust", p, 3.0):
			var sz3 := _rng.randf_range(2.6, 5.5)
			_add(_flat(), _decal("blot"), _tf(p + Vector3(0, yy - 0.01, 0), Vector3(sz3, 1, sz3 * _rng.randf_range(0.5, 0.8)), Vector3(0, yaw, 0)), Color(0.9, 0.78, 0.6, 0.24) if _rng.randf() < 0.55 else Color(0.2, 0.12, 0.08, 0.2))
			caps.dust -= 1; _note("dust", p)
		elif roll < 0.62 and caps.crack > 0 and not _near("crack", p, 3.4):
			_add(_flat(), _decal("crack"), _tf(p + Vector3(0, yy, 0), Vector3(2.4, 1, 2.4), Vector3(0, yaw, 0)), Color(0.1, 0.08, 0.07, 0.45))
			caps.crack -= 1; _note("crack", p)
		elif roll < 0.66 and caps.puddle > 0 and not _near("puddle", p, 9.0) and _flat_ok(p, 1.1) and not _kept(p):
			var sz4 := _rng.randf_range(1.4, 2.4)
			_add(_flat(), _decal("blot"), _tf(p + Vector3(0, 0.062, 0), Vector3(sz4, 1, sz4 * _rng.randf_range(0.6, 0.9)), Vector3(0, yaw, 0)), Color(0.12, 0.13, 0.15, 0.8))
			_add(_flat(), _decal("blot"), _tf(p + Vector3(0.1, 0.066, 0), Vector3(sz4 * 0.6, 1, sz4 * 0.4), Vector3(0, yaw + 0.5, 0)), Color(0.45, 0.35, 0.6, 0.3))
			caps.puddle -= 1; _note("puddle", p)
		elif roll >= 0.66 and roll < 0.84 and caps.gravel > 0 and not _near("gravel", p, 2.2):
			_gravel(p); caps.gravel -= 1; _note("gravel", p)
		elif roll >= 0.84 and caps.bolts > 0 and not _near("bolts", p, 2.4) and not _kept(p):
			_bolts(p); caps.bolts -= 1; _note("bolts", p)
	# ---- walls: wear on every face, then standing formations at the foot
	var wcaps := { streak = int(N / 10.0 * S) + 6, foot = int(N / 9.0 * S) + 6, patch = int(N / 22.0 * S) + 3, seam = int(N / 7.0 * S) + 6,
		vent = int(N / 70.0 * S) + 1, conduit = int(N / 70.0 * S) + 1 }
	var fcaps := { car = int(N / 60.0 * S) + 1, tyres = int(N / 55.0 * S) + 1, pipes = int(N / 55.0 * S) + 1, fan = int(N / 50.0 * S) + 1,
		drums = int(N / 60.0 * S) + 1, gears = int(N / 70.0 * S) + 1, bales = int(N / 70.0 * S) + 1 }
	var order := range(walls.size()); order.shuffle()
	for i in order:
		var w: Dictionary = walls[i]
		var p: Vector3 = w.p; var n: Vector3 = w.n; var fy: float = w.fy; var h: float = w.h
		if _by_label(p, 2.4): continue
		var wp := Vector3(p.x, fy, p.z)
		var T := Transform3D(Basis.looking_at(-n, Vector3.UP), wp)
		var kept := _kept(wp)
		var roll := _rng.randf()
		# formations against the wall foot
		if not kept and roll < 0.55 and (area != "junk_heap" or h >= 4.5) and not _near("form", wp, 3.6) and not _by_label(wp, 3.6):
			var kind := _rng.randi() % 7
			var done := false
			for tryk in 7:
				match (kind + tryk) % 7:
					0: if fcaps.car > 0: done = _car_wreck(T, wp, n); fcaps.car -= int(done)
					1: if fcaps.tyres > 0: done = _tyre_tower(T, wp, n); fcaps.tyres -= int(done)
					2: if fcaps.pipes > 0: done = _pipe_rack(T, wp, n); fcaps.pipes -= int(done)
					3: if fcaps.fan > 0: done = _sheet_fan(T, wp, n, h); fcaps.fan -= int(done)
					4: if fcaps.drums > 0: done = _drum_pyramid(T, wp, n); fcaps.drums -= int(done)
					5: if fcaps.gears > 0: done = _gear_heap(T, wp, n); fcaps.gears -= int(done)
					6: if fcaps.bales > 0: done = _bale_stack(T, wp, n); fcaps.bales -= int(done)
				if done: break
			if done: _note("form", wp); continue
		# wear
		if wcaps.vent > 0 and h >= 2.4 and roll > 0.9 and not _near("vent", wp, 7.0) and not _by_label(wp, 3.0) and not kept:
			_vent(T); G961.let_go(); wcaps.vent -= 1; _note("vent", wp)
		elif wcaps.conduit > 0 and h >= 2.6 and roll > 0.82 and not _near("conduit", wp, 8.0) and not _by_label(wp, 3.0) and not kept:
			_conduit(T, minf(h, 3.4)); G961.let_go(); wcaps.conduit -= 1; _note("conduit", wp)
		elif wcaps.patch > 0 and h >= 2.0 and roll > 0.62 and not _near("patch", wp, 3.2) and not _by_label(wp, 3.0):
			_patch_panel(T, h); G961.let_go(); wcaps.patch -= 1; _note("patch", wp)
		if wcaps.seam > 0 and h >= 2.0 and _rng.randf() < 0.5 and not _near("seam", wp, 2.2) and not _by_label(wp, 2.6):
			var sy := _rng.randf_range(1.2, minf(h - 0.3, 3.4))
			G961.hold("seam", T, [])
			_add(_hang() if G961.ON else _quad(), _decal("seam"), T * _tf(Vector3(0, sy + (0.1 if G961.ON else 0.0), 0.014), Vector3(_rng.randf_range(1.4, 2.4), 0.2, 1)), Color(0.08, 0.06, 0.05, 0.6))
			G961.let_go()
			wcaps.seam -= 1; _note("seam", wp)
		if wcaps.streak > 0 and _rng.randf() < 0.55 and not _near("streak", wp, 1.8):
			var len := _rng.randf_range(1.4, minf(h, 3.8))
			var col := Color(0.2, 0.14, 0.1, 0.5)
			var cr := _rng.randf()
			if cr < 0.45: col = Color(0.5, 0.25, 0.1, 0.5)
			elif cr < 0.6: col = Color(0.78, 0.74, 0.66, 0.22)   # salt-bleached run
			G961.hold("streak", T, [])
			_add(_hang(), _decal("streak"), T * _tf(Vector3(_rng.randf_range(-0.5, 0.5), minf(h, 4.2) - 0.15, 0.017), Vector3(_rng.randf_range(0.4, 1.1), len, 1)), col)
			G961.let_go()
			wcaps.streak -= 1; _note("streak", wp)
		if wcaps.foot > 0 and not _near("foot", wp, 1.5):
			var sw := _rng.randf_range(1.4, 2.8)
			G961.hold("foot", T, [])
			_add(_hang(), _decal("streak"), T * Transform3D(Basis(Vector3(0, 0, 1), PI) * Basis.from_scale(Vector3(sw, _rng.randf_range(0.5, 1.0), 1)), Vector3(0, 0.0, 0.019)), Color(0.08, 0.07, 0.06, 0.55))
			G961.let_go()
			wcaps.foot -= 1; _note("foot", wp)
	if area == "junkyard": _interior(floors, fcaps, true)
	_edges(edges)

## a few formations out on the open floor, off the route lanes (random facing); only where 3 m round are free
static func _interior(floors: Array, fcaps: Dictionary, yard: bool) -> void:
	var want := int(float(floors.size()) / 95.0 * _scale)
	var tries := 0
	while want > 0 and tries < 60 and not floors.is_empty():
		tries += 1
		var p: Vector3 = floors[_rng.randi() % floors.size()].p
		if _kept(p) or _by_label(p, 3.5) or _near("form", p, 6.0) or yard and absf(p.x) < 8.5: continue
		var yaw := _rng.randf() * TAU
		var n := Vector3(sin(yaw), 0, cos(yaw))
		var T := Transform3D(Basis.looking_at(-n, Vector3.UP), p)
		var done := false
		var kind := _rng.randi() % 6
		for tryk in 6:
			match (kind + tryk) % 6:
				0: if fcaps.car > 0: done = _car_wreck(T, p, n); fcaps.car -= int(done)
				1: if fcaps.tyres > 0: done = _tyre_tower(T, p, n); fcaps.tyres -= int(done)
				2: if fcaps.pipes > 0: done = _pipe_rack(T, p, n); fcaps.pipes -= int(done)
				3: if fcaps.drums > 0: done = _drum_pyramid(T, p, n); fcaps.drums -= int(done)
				4: if fcaps.gears > 0: done = _gear_heap(T, p, n); fcaps.gears -= int(done)
				5: if fcaps.bales > 0: done = _bale_stack(T, p, n); fcaps.bales -= int(done)
			if done: break
		if done: _note("form", p); _note("interior", p); want -= 1

## loose gravel: a handful of small pebbles scattered round p
static func _gravel(p: Vector3) -> void:
	var cnt := int(_rng.randf_range(7, 13) * (0.6 if Device.phone() else 1.0))
	var base := Color(0.46, 0.42, 0.38) if _rng.randf() < 0.6 else Color(0.55, 0.46, 0.36)
	for i in cnt:
		var a := _rng.randf() * TAU; var r := sqrt(_rng.randf()) * 0.55
		var sz := _rng.randf_range(0.025, 0.06)
		var c := base * _rng.randf_range(0.7, 1.15); c.a = 1.0
		_add(TK.box_mesh(), _tint(), _tf(p + Vector3(cos(a) * r, sz * 0.4, sin(a) * r), Vector3(sz * 1.4, sz * 0.7, sz * _rng.randf_range(0.9, 1.4)), Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf() * TAU, _rng.randf_range(-0.4, 0.4))), c)

## bolts, nuts, washers and a spanner-ish bar thrown about
static func _bolts(p: Vector3) -> void:
	var cnt := int(_rng.randf_range(3, 6) * (0.7 if Device.phone() else 1.0))
	for i in cnt:
		var a := _rng.randf() * TAU; var r := sqrt(_rng.randf()) * 0.6
		var q := p + Vector3(cos(a) * r, 0, sin(a) * r)
		var pick := _rng.randf()
		var steel := Color(0.5, 0.5, 0.52) * _rng.randf_range(0.6, 1.1); steel.a = 1.0
		if pick < 0.4:
			_scrap("nut", Transform3D(), q + Vector3(0, 0.03, 0), Vector3(0, _rng.randf() * TAU, 0), Vector3(0.13, 0.12, 0.13) * _rng.randf_range(0.8, 1.5), steel)
		elif pick < 0.7:
			_add(_torus(0.02, 0.06), _metal_tint(), _tf(q + Vector3(0, 0.025, 0), Vector3.ONE * _rng.randf_range(0.8, 1.4), Vector3(_rng.randf_range(-0.2, 0.2), 0, 0)), steel)
		elif pick < 0.88:   # a bolt lying down: shaft and head
			var yaw := _rng.randf() * TAU
			var dir := Vector3(cos(yaw), 0, sin(yaw))
			_add(TK.cyl_mesh(6), _metal_tint(), _tf(q + Vector3(0, 0.03, 0), Vector3(0.04, 0.26, 0.04), Vector3(PI / 2, -yaw, 0)), steel)
			_add(TK.cyl_mesh(6), _metal_tint(), _tf(q + dir * 0.14 + Vector3(0, 0.035, 0), Vector3(0.09, 0.05, 0.09), Vector3(PI / 2, -yaw, 0)), steel.darkened(0.1))
		else:   # a lost bar spanner
			var yaw2 := _rng.randf() * TAU
			_add(TK.box_mesh(), _metal_tint(), _tf(q + Vector3(0, 0.02, 0), Vector3(0.5, 0.025, 0.06), Vector3(0, yaw2, 0)), Color(0.62, 0.55, 0.3))
			_add(_torus(0.025, 0.055), _metal_tint(), _tf(q + Vector3(cos(yaw2) * -0.25, 0.02, sin(yaw2) * 0.25), Vector3.ONE, Vector3.ZERO), Color(0.62, 0.55, 0.3))

## darker rust at open pier edges: a rust-stained lip line and sparse loose bolts
static func _edges(edges: Array) -> void:
	var cap := int(edges.size() / 6.0 * _scale)
	var eo := range(edges.size()); eo.shuffle()
	for i in eo:
		if cap <= 0: break
		var e: Dictionary = edges[i]
		var p: Vector3 = e.p; var n: Vector3 = e.n
		if _kept(p) or _by_label(p, 2.0) or _near("edge", p, 2.4): continue
		var T := Transform3D(Basis.looking_at(-n, Vector3.UP), Vector3(p.x, p.y, p.z) - n * 0.2)
		_add(_flat(), _decal("blot"), T * _tf(Vector3(0, 0.052, 0.3), Vector3(_rng.randf_range(1.2, 2.2), 1, 0.5), Vector3.ZERO), Color(0.4, 0.2, 0.1, 0.38))
		if _rng.randf() < 0.35: _bolts(p + n * 0.5)
		cap -= 1; _note("edge", p)

# ---- wall pieces (T: origin on the wall at floor level, +z out of the wall, +y up)
static func _vent(T: Transform3D) -> void:
	var y := 0.9 + _rng.randf() * 0.9
	G961.hold("vent", T, G961.box(0, y, 0.7, 0.45))
	if Yard546.on(): Yard546.vent(_k(), T, y)
	else: _add(TK.box_mesh(), _metal_tint(), T * _tf(Vector3(0, y, 0.14), Vector3(0.75, 0.5, 0.28)), Color(0.34, 0.34, 0.36), true)
	for k in (0 if Yard546.on() else 4): _add(TK.box_mesh(), _tint(), T * _tf(Vector3(0, y - 0.15 + k * 0.1, 0.285), Vector3(0.64, 0.03, 0.02)), Color(0.05, 0.05, 0.06))
	_add(_hang(), _decal("streak"), T * _tf(Vector3(0.1, y - 0.25, 0.012), Vector3(0.6, 1.0, 1)), Color(0.3, 0.18, 0.1, 0.5))

static func _conduit(T: Transform3D, hp: float) -> void:
	var x := _rng.randf_range(-0.5, 0.5)
	G961.hold("conduit", T, [Vector2(x, 1.1), Vector2(x - 0.2, 0.9), Vector2(x + 0.2, 0.9), Vector2(x - 0.12, hp - 0.2), Vector2(x + 1.3, hp - 0.2)])
	if Yard546.on(): Yard546.fuse_box(_k(), T, x)
	else: _add(TK.box_mesh(), _tint(), T * _tf(Vector3(x, 1.1, 0.12), Vector3(0.45, 0.55, 0.2)), Color(0.4, 0.42, 0.36), true)
	_add(TK.sphere_mesh(), _glow(Color(1.0, 0.7, 0.2), 2.0), T * _tf(Vector3(x + 0.12, 1.28, 0.23), Vector3.ONE * 0.06))
	_add(TK.cyl_mesh(6), _tint(), T * _tf(Vector3(x - 0.12, 2.2, 0.06), Vector3(0.05, 2.2, 0.05)), Color(0.12, 0.12, 0.13))
	_add(TK.cyl_mesh(6), _tint(), T * _tf(Vector3(x + 0.7, hp - 0.2, 0.06), Vector3(0.05, 1.3, 0.05), Vector3(0, 0, PI / 2)), Color(0.12, 0.12, 0.13))

## a riveted repair panel in a different colour bolted over the wall (rust at its lower edge)
static func _patch_panel(T: Transform3D, h: float) -> void:
	var w := _rng.randf_range(1.0, 1.9); var ph := _rng.randf_range(0.7, 1.3)
	var y := _rng.randf_range(0.8, maxf(1.0, minf(h - ph, 2.8)))
	var x := _rng.randf_range(-0.5, 0.5)
	var c := _paint()
	if preload("res://scripts/level/g1056/g1056.gd").bare(T.origin): _rng.randf(); return      # not across the ship's door or the shack's window
	G961.hold("patch", T, G961.box(x, y + ph / 2, w * 0.9, ph * 0.9))
	_scrap("plate", T, Vector3(x, y + ph / 2, 0.05), Vector3(PI / 2, 0, _rng.randf_range(-0.05, 0.05)), Vector3(w, 1, ph), c, true)
	for cx in [-1, 1]:
		for cy in [-1, 1]:
			_add(TK.sphere_mesh(), _metal_tint(), T * _tf(Vector3(x + cx * (w / 2 - 0.1), y + ph / 2 + cy * (ph / 2 - 0.1), 0.1), Vector3.ONE * 0.06), Color(0.3, 0.3, 0.32))
	_add(_hang(), _decal("streak"), T * _tf(Vector3(x, y + 0.05, 0.1), Vector3(w * 0.7, 0.9, 1)), Color(0.5, 0.25, 0.1, 0.4))

# ---- scrap formations (T at the wall foot, +z out). Each checks its footprint first and adds a small collider.
static func _clear(wp: Vector3, n: Vector3, depth: float, half_w: float, hgt: float) -> bool:
	return _free(wp + n * (depth * 0.5 + 0.1) + Vector3(0, hgt * 0.5 + 0.1, 0), Vector3(half_w, hgt * 0.5, depth * 0.5), atan2(n.x, n.z)) and _open_out(wp, n)

## one or two flattened car bodies stacked, tyres still on some of them
static func _car_wreck(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	if not _clear(wp, n, 1.7, 1.3, 1.5): return false
	var c := _paint(); var c2 := _paint()
	if Yard546.on(): Yard546.car(_k(), T, c, c2)
	else:
		_scrap("block", T, Vector3(0, 0.38, 1.0), Vector3(0, 0.04, 0), Vector3(2.3, 0.6, 1.25), c, true)
		_scrap("block", T, Vector3(-0.15, 0.82, 1.0), Vector3(0, 0.04, 0.02), Vector3(1.15, 0.4, 1.05), c.darkened(0.1), true)
		_scrap("plate", T, Vector3(-0.15, 1.04, 1.0), Vector3(0.05, 0.04, 0.1), Vector3(1.0, 1, 0.95), c2, true)   # caved roof
		_add(TK.box_mesh(), _tint(), T * _tf(Vector3(0.45, 0.84, 1.0), Vector3(0.04, 0.3, 0.9)), Color(0.06, 0.08, 0.1))   # windscreen
		_scrap("plate", T, Vector3(0.95, 0.74, 1.0), Vector3(0, 0.1, 0.5), Vector3(0.9, 1, 1.0), c2, false)    # bonnet, sprung open
	for s in [-1, 1]:
		for e in [-1, 1]:
			if _rng.randf() < 0.75: _scrap("tire", T, Vector3(e * 0.78, 0.26, 1.0 + s * 0.66), Vector3(PI / 2, 0, 0), Vector3.ONE * 0.95, Color.WHITE)
	if _rng.randf() < 0.6:   # a second, crushed wreck tipped on top
		var tip := Vector3(0, 0.3, _rng.randf_range(0.05, 0.16))
		if Yard546.on(): Yard546.flat_car(_k(), T * _tf(Vector3(0.1, 1.42, 1.05), Vector3.ONE, tip), c2.darkened(0.15), c)
		else: _scrap("block", T, Vector3(0.1, 1.42, 1.05), tip, Vector3(1.9, 0.42, 1.0), c2.darkened(0.15), true)
		_scrap("beam", T, Vector3(-0.5, 1.75, 0.6), Vector3(0.2, 0.5, 0.35), Vector3(1, 1, 2.4), Color(0.35, 0.34, 0.36), false)
	_add(_flat(), _decal("blot"), T * _tf(Vector3(0, 0.05, 1.0), Vector3(3.2, 1, 2.2)), Color(0.07, 0.06, 0.07, 0.4))
	_solid(wp + n * 1.0 + Vector3(0, 0.6, 0), Vector3(2.4, 1.2, 1.3), T.basis)
	_note("f_car", wp)
	return true

static func _tyre_tower(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	if not _clear(wp, n, 1.2, 0.7, 1.9): return false
	# rope606: one stood in the corner of the pile under Dodger, right where a missed hop onto it lands, and shut Vesk in
	# between the stack and the sheer face (as it would against any side of the pile): it stands at the yard wall behind the pile
	if NOOK606.has_point(Vector2(wp.x, wp.z)) and not OS.get_cmdline_user_args().has("--no-rope606"):
		for z in [118.4, 117.6, 116.8, 116.0]:
			var to := Vector3(-17.98, wp.y, z)
			if not _clear(to, Vector3.RIGHT, 1.2, 0.7, 1.9): continue
			wp = to; n = Vector3.RIGHT; T = Transform3D(Basis.looking_at(-n, Vector3.UP), wp); break
	var cnt := _rng.randi_range(4, 7)
	for i in cnt:
		_scrap("tire", T, Vector3(_rng.randf_range(-0.07, 0.07) * (1 + i * 0.3), 0.14 + i * 0.27, 0.75 + _rng.randf_range(-0.05, 0.05) * (1 + i * 0.3)), Vector3(0, _rng.randf() * TAU, 0), Vector3.ONE * 1.1, Color.WHITE)
	_scrap("tire", T, Vector3(0.95, 0.5, 0.95), Vector3(0.2, 0.4, PI / 2 - 0.25), Vector3.ONE * 1.05, Color.WHITE)   # one leaning on the stack
	_scrap("tire", T, Vector3(-0.85, 0.14, 1.15), Vector3(0, 1.0, 0), Vector3.ONE * 1.0, Color.WHITE)
	_solid(wp + n * 0.78 + Vector3(0, 0.5 + cnt * 0.12, 0), Vector3(1.2, 1.0 + cnt * 0.25, 1.2), T.basis)
	_note("f_tyres", wp)
	return true

static func _pipe_rack(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	if not _clear(wp, n, 1.3, 1.5, 1.1): return false
	var len := _rng.randf_range(2.2, 3.0)
	var c := _paint()
	var row := 0
	for layer in 3:
		var cnt := 4 - layer
		for i in cnt:
			var px := (i - (cnt - 1) * 0.5) * 0.3
			var pc := c.lerp(_paint(), 0.5)
			_scrap("pipe", T, Vector3(_rng.randf_range(-0.12, 0.12), 0.13 + layer * 0.25, 0.7 + px), Vector3(PI / 2, 0, PI / 2 + _rng.randf_range(-0.04, 0.04)), Vector3(0.27, len * _rng.randf_range(0.85, 1.0), 0.27), pc, true)
			row += 1
	for k in 2:   # a couple standing in the corner, one bent over
		_scrap("pipe", T, Vector3(-len * 0.5 + 0.2 + k * 0.3, 0.8, 0.3 + k * 0.2), Vector3(0.1 * k, 0, _rng.randf_range(-0.12, 0.12)), Vector3(0.24, 1.6 + k * 0.4, 0.24), _paint(), true)
	for s in [-0.7, 0.7]:   # chocks
		_add(TK.box_mesh(), _tint(), T * _tf(Vector3(s, 0.1, 0.55), Vector3(0.1, 0.2, 0.3)), Color(0.25, 0.18, 0.12))
	_solid(wp + n * 0.8 + Vector3(0, 0.45, 0), Vector3(len, 0.95, 1.2), T.basis)
	_note("f_pipes", wp)
	return true

## plates leaning on the wall like a fan of offcuts (wall-hugging, depth under 0.8 m)
static func _sheet_fan(T: Transform3D, wp: Vector3, n: Vector3, h: float) -> bool:
	if not _clear(wp, n, 1.0, 1.4, 1.4): return false
	var cnt := _rng.randi_range(4, 6)
	for i in cnt:
		var lean := _rng.randf_range(0.18, 0.42)
		var x := (i - (cnt - 1) * 0.5) * 0.55 + _rng.randf_range(-0.12, 0.12)
		var hh := _rng.randf_range(1.5, minf(2.7, h * 0.8))
		_scrap("plate", T, Vector3(x, hh * 0.5 * cos(lean), 0.08 + hh * 0.5 * sin(lean)), Vector3(PI / 2 - lean, _rng.randf_range(-0.12, 0.12), 0), Vector3(_rng.randf_range(0.8, 1.3), 1, hh), _paint(), true)
	for k in 3:
		_add(TK.box_mesh(), _tint(), T * _tf(Vector3(_rng.randf_range(-0.9, 0.9), 0.05, _rng.randf_range(0.7, 1.0)), Vector3(_rng.randf_range(0.3, 0.7), 0.1, 0.3), Vector3(0, _rng.randf() * TAU, 0)), Color(0.3, 0.2, 0.14))
	_solid(wp + n * 0.4 + Vector3(0, 0.7, 0), Vector3(cnt * 0.55 + 0.2, 1.4, 0.7), T.basis)
	_note("f_fan", wp)
	return true

static func _drum_pyramid(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	if not _clear(wp, n, 1.4, 1.2, 1.9): return false
	var layout := [[-0.8, 0.0], [0.0, 0.0], [0.8, 0.0], [-0.4, 0.95], [0.4, 0.95], [0.0, 1.9]]
	var cnt := _rng.randi_range(4, 6)
	for i in cnt:
		var o: Array = layout[i]
		var c := _paint()
		_scrap("drum", T, Vector3(o[0], 0.48 + o[1] * 0.99, 0.6 + (0.1 if i % 2 else 0.0)), Vector3(0, _rng.randf() * TAU, 0), Vector3.ONE * 1.0, c, true)
		_add(TK.cyl_mesh(12), _metal_tint(), T * _tf(Vector3(o[0], 0.48 + o[1] * 0.99 + 0.2, 0.6 + (0.1 if i % 2 else 0.0)), Vector3(0.78, 0.05, 0.78)), c.darkened(0.3))   # band
	_scrap("drum", T, Vector3(1.1, 0.2, 1.1), Vector3(PI / 2, 0.5, 0), Vector3.ONE * 0.95, _paint(), true)   # a fallen one
	_add(_flat(), _decal("blot"), T * _tf(Vector3(1.0, 0.05, 1.5), Vector3(1.3, 1, 0.9)), Color(0.07, 0.06, 0.07, 0.5))
	_solid(wp + n * 0.7 + Vector3(0, 0.9, 0), Vector3(2.5, 1.8, 1.2), T.basis)
	_note("f_drums", wp)
	return true

## engine block, a big half-buried gear and a chain draped over them
static func _gear_heap(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	if not _clear(wp, n, 1.5, 1.2, 1.4): return false
	_scrap("gear", T, Vector3(-0.2, 0.72, 0.5), Vector3(PI / 2 - 0.2, 0.2, 0.0), Vector3.ONE * 2.2, Color(0.7, 0.55, 0.16), true)
	_scrap("block", T, Vector3(0.5, 0.38, 0.95), Vector3(0, 0.2, 0.0), Vector3(0.95, 0.7, 0.8), Color(0.3, 0.3, 0.33), true)
	for k in 3: _scrap("pipe", T, Vector3(0.28 + k * 0.22, 0.85, 0.95), Vector3(0, 0, _rng.randf_range(-0.15, 0.15)), Vector3(0.1, 0.35, 0.1), Color(0.5, 0.35, 0.2), false)
	if G1170.CHAIN: G1170.drape(func(t: Transform3D) -> void: _add(JK.mesh("link"), JK.mat("chain"), T * t))
	for k in 0 if G1170.CHAIN else 7:
		var a := float(k) / 7.0
		_add(JK.mesh("link"), JK.mat("scrap"), T * _tf(Vector3(-0.9 + a * 1.9, 0.18 + sin(a * PI) * 0.2, 1.25 + 0.15 * a), Vector3(1.3, 1.3, 1.3), Vector3(PI / 2 * (k % 2), 0.4, 0)), Color(0.3, 0.3, 0.32))
	for k in 5: _scrap("nut", T, Vector3(_rng.randf_range(-1, 1), 0.07, _rng.randf_range(0.9, 1.4)), Vector3(0, _rng.randf() * TAU, 0), Vector3(0.2, 0.18, 0.2), Color(0.5, 0.5, 0.52), false)
	_solid(wp + n * 0.8 + Vector3(0, 0.6, 0), Vector3(2.0, 1.2, 1.3), T.basis)
	_note("f_gears", wp)
	return true

static func _bale_stack(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	if not _clear(wp, n, 1.5, 1.1, 1.8): return false
	var c := _paint()
	_scrap("bale", T, Vector3(-0.55, 0.45, 0.85), Vector3(0, 0.05, 0), Vector3(1.1, 0.9, 1.1), c, true)
	_scrap("bale", T, Vector3(0.6, 0.45, 0.9), Vector3(0, -0.08, 0), Vector3(1.1, 0.9, 1.1), _paint(), true)
	_scrap("bale", T, Vector3(0.0, 1.32, 0.88), Vector3(0, 0.3, 0.05), Vector3(1.1, 0.85, 1.1), _paint(), true)
	if _rng.randf() < 0.5: _scrap("beam", T, Vector3(0.3, 1.9, 0.9), Vector3(0.1, 0.4, 0.25), Vector3(1, 1, 2.2), Color(0.32, 0.32, 0.35), false)
	_solid(wp + n * 0.88 + Vector3(0, 0.9, 0), Vector3(2.4, 1.8, 1.3), T.basis)
	_note("f_bales", wp)
	return true

# ------------------------------------------------------------------ hero landmarks, tyre tracks, light pools
## striped scrap masts beside the route: drum plinth, tall beam with hazard bands, a crossbar, a hanging tyre and
## a pennant, a blinking amber beacon (emissive; the material is pulsed by look68_blink.gd on PC)
static func _masts(L: Node3D) -> void:
	for m in MASTS:
		var tgt := Vector3(m[0], 0.0, m[1])
		var best := Vector3.INF; var bd := 99.0
		for dx in range(-3, 4):
			for dz in range(-3, 4):
				var q := tgt + Vector3(dx * 0.9, 0.0, dz * 0.9)
				var h := _ray(q + Vector3(0, 6, 0), q + Vector3(0, -2, 0))
				if h.is_empty() or h.normal.y < 0.95 or absf(h.position.y) > 0.4: continue
				var p: Vector3 = h.position
				if _by_label(p, 3.0) or not _free(p + Vector3(0, 1.4, 0), Vector3(1.0, 1.3, 1.0), 0.0) or not _flat_ok(p, 0.9): continue
				var d := q.distance_to(tgt)
				if d < bd: bd = d; best = p
		if best == Vector3.INF: continue
		_mast(best, m[2])
		_masts_done.append(best); _note("mast", best)

static func _mast(p: Vector3, hgt: float) -> void:
	var T := Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4)), p)
	for i in 3: _scrap("drum", T, Vector3(cos(i * 2.1) * 0.5, 0.48, sin(i * 2.1) * 0.5), Vector3(0, _rng.randf() * TAU, 0), Vector3.ONE * 1.05, _paint(), true)
	_scrap("drum", T, Vector3(0, 1.43, 0), Vector3(0, 0.3, 0), Vector3.ONE * 0.95, _paint(), true)
	_scrap("tire", T, Vector3(0.62, 0.2, 0.7), Vector3(0, 0.4, 0), Vector3.ONE * 1.2, Color.WHITE)
	var iron := _metal_tint()
	if Yard546.on(): Yard546.mast(_k(), T, hgt)
	else:
		_add(TK.box_mesh(), iron, T * _tf(Vector3(0, 1.9 + (hgt - 1.9) * 0.5, 0), Vector3(0.26, hgt - 1.9, 0.26)), Color(0.34, 0.34, 0.37), true)
		var y := 2.0
		var k := 0
		while y < hgt - 0.5:   # hazard bands
			_add(TK.box_mesh(), _tint(), T * _tf(Vector3(0, y + 0.2, 0), Vector3(0.3, 0.36, 0.3)), Color(0.95, 0.74, 0.16) if k % 2 == 0 else Color(0.12, 0.12, 0.13))
			y += 0.4; k += 1
		for s in [-0.5, 0.5]: _add(TK.box_mesh(), iron, T * _tf(Vector3(s, hgt * 0.6, 0.1), Vector3(0.1, hgt * 0.5, 0.1), Vector3(0, 0, -s * 0.22)), Color(0.3, 0.3, 0.33))   # splayed braces
		_add(TK.box_mesh(), iron, T * _tf(Vector3(0.7, hgt - 0.5, 0), Vector3(1.6, 0.14, 0.14)), Color(0.34, 0.34, 0.37), true)
		_add(TK.cyl_mesh(5), _tint(), T * _tf(Vector3(1.35, hgt - 1.0, 0), Vector3(0.025, 1.0, 0.025)), Color(0.2, 0.2, 0.2))
	_scrap("tire", T, Vector3(1.35, hgt - 1.35, 0), Vector3(PI / 2, 0, 0.2), Vector3.ONE * 0.9, Color.WHITE)
	if not Yard546.on():
		_add(TK.box_mesh(), _tint(), T * _tf(Vector3(-0.55, hgt - 0.9, 0), Vector3(1.0, 0.5, 0.02), Vector3(0, 0, 0.1)), Color(0.82, 0.3, 0.2))   # pennant
		_add(TK.box_mesh(), _tint(), T * _tf(Vector3(-0.55, hgt - 0.55, 0.01), Vector3(1.0, 0.12, 0.02), Vector3(0, 0, 0.1)), Color(0.95, 0.8, 0.3))
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(1.0, 0.62, 0.15); gm.emission_enabled = true; gm.emission = Color(1.0, 0.55, 0.1)
	gm.emission_energy_multiplier = 3.0; gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blink.append(gm); _blink_pos.append(p + Vector3(0, hgt + 0.15, 0))
	_add(TK.sphere_mesh(), gm, T * _tf(Vector3(0, hgt + 0.15, 0), Vector3(0.42, 0.42, 0.42)))
	_add(TK.cyl_mesh(8), iron, T * _tf(Vector3(0, hgt - 0.1, 0), Vector3(0.36, 0.1, 0.36)), Color(0.25, 0.25, 0.28))
	# a warm pool under it
	_add(_flat(), _decal("pool", true), T * _tf(Vector3(0, 0.07, 0), Vector3(7.0, 1, 7.0)), Color(0.9, 0.5, 0.18, 0.28))
	_solid(p + Vector3(0, 1.0, 0), Vector3(1.5, 2.0, 1.5))
	_solid(p + Vector3(0, hgt * 0.5, 0), Vector3(0.3, hgt, 0.3))

## light pools: warm under the gate beacons (the pillars stand at x -5 and 5 on the arch line z 113.3), a cool
## one by the heap checkpoint and one at the hull dock, all unlit decals (cheap on phones too)
static func _pools(L: Node3D) -> void:
	for s in [-1.0, 1.0]:
		_add(_flat(), _decal("pool", true), _tf(Vector3(s * 5.0, 0.07, 115.4), Vector3(6.5, 1, 6.5)), Color(1.0, 0.62, 0.22, 0.3))
	_add(_flat(), _decal("pool", true), _tf(Vector3(0, 0.07, 125.0), Vector3(9.0, 1, 5.0)), Color(0.9, 0.7, 0.4, 0.12))
	for p in [Vector3(-26.5, 0.07, 124.0), Vector3(26.5, 0.07, 123.0)]:
		var h := _ray(p + Vector3(0, 4, 0), p + Vector3(0, -2, 0))
		if h.is_empty() or absf(h.position.y - 0.0) > 0.4: continue
		_add(_flat(), _decal("pool", true), _tf(h.position + Vector3(0, 0.06, 0), Vector3(8.0, 1, 8.0)), Color(0.25, 0.6, 0.65, 0.22) if p.x < 0 else Color(1.0, 0.7, 0.3, 0.22))

## tyre tracks: chains of paired tread strips running through the yard, wandering a little
static func _tracks() -> void:
	# a trodden path from the porch to the gate, darker in the middle (the way the eye should go)
	var zz := 141.0
	var segs := 0
	while zz > 113.5:
		var q := Vector3(0.0 + sin(zz * 0.21) * 0.6, 0, zz)
		var g := _ray(q + Vector3(0, 3, 0), q + Vector3(0, -2, 0))
		if not g.is_empty() and g.normal.y > 0.95 and absf(g.position.y) < 0.2:
			_add(_flat(), _decal("path"), Transform3D(Basis.from_scale(Vector3(3.6, 1, 4.2)), g.position + Vector3(0, 0.05, 0)), Color(0.16, 0.1, 0.06, 0.42))
			segs += 1
		zz -= 3.4
	_note("path", Vector3(0, 0, 127)); _placed["path"] = [Vector3(segs, 0, 0)]
	var runs := [
		[Vector3(-2.2, 0, 135.0), 0.0, 22.0],       # the yard's lane, porch to gate
		[Vector3(6.0, 0, 150.0), -0.5, 14.0],
		[Vector3(-8.0, 0, 134.0), 0.75, 10.0],
		[Vector3(-3.0, 0, 111.0), 0.0, 17.0],       # out of the gate and on to the halt
	]
	var tw := 1.3
	var max_runs := runs.size() if not Device.phone() else 3
	for ri in max_runs:
		var run: Array = runs[ri]
		var pos: Vector3 = run[0]; var yaw: float = run[1]
		var left: float = run[2]
		var dirv := Vector3(sin(yaw), 0, -cos(yaw))   # heading toward -z by default
		var step := 2.6
		while left > 0.0:
			var hit := _ray(pos + Vector3(0, 4, 0), pos + Vector3(0, -2, 0))
			if hit.is_empty() or hit.normal.y < 0.95 or absf(hit.position.y) > 0.4: break
			if not _by_label(hit.position, 2.0) and not _kept(hit.position) or ri == 0 or ri == 3:
				var side := Vector3(-dirv.z, 0, dirv.x)
				var rot := Vector3(0, atan2(dirv.x, dirv.z), 0)
				for s in [-0.5, 0.5]:
					var q: Vector3 = hit.position + side * s * tw + dirv * step * 0.5
					var g := _ray(q + Vector3(0, 3, 0), q + Vector3(0, -2, 0))
					if g.is_empty() or g.normal.y < 0.95: continue
					var strip := Transform3D(Basis.from_euler(rot) * Basis.from_scale(Vector3(0.62, 1, step * 1.05)), g.position + Vector3(0, 0.054, 0))
					if not G752.lies(strip, hit.position.y, _ray): continue
					_add(_flat(), _decal("track"), strip, Color(0.04, 0.035, 0.035, 0.85))
			_note("track", hit.position)
			yaw += _rng.randf_range(-0.12, 0.12)
			dirv = Vector3(sin(yaw), 0, -cos(yaw))
			pos += dirv * step
			left -= step

static func _sun_shafts(L: Node3D) -> void:
	var sun: DirectionalLight3D = null
	for d: DirectionalLight3D in L.get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		sun = d; break
	if sun == null: return
	var up := (sun.global_transform.basis.z).normalized()
	if up.y < 0.2: return
	var mat := _shaft_mat()
	var cap := 0 if Device.phone() else 2
	var n := 0
	for i in 90:
		if n >= cap: break
		var p := Vector3(_rng.randf_range(-16, 16), 0.0, _rng.randf_range(114, 156))
		if _kept(p) or _near("shaft", p, 11.0) or _by_label(p, 3.0): continue
		var g := _ray(p + Vector3(0, 8, 0), p + Vector3(0, -2, 0))
		if g.is_empty() or g.position.y > 1.0: continue
		var e := p + Vector3(0, 1.6, 0)
		if not _ray(e, e + up * 16.0).is_empty(): continue
		var shade := false
		for o in [Vector3(3, 0, 0), Vector3(-3, 0, 0), Vector3(0, 0, 3), Vector3(0, 0, -3)]:
			if not _ray(e + o, e + o + up * 16.0).is_empty(): shade = true; break
		if not shade: continue
		_note("shaft", p)
		var mid := e + up * 4.5
		for rot in [0.0, PI / 2]:
			var B := Basis(up, rot + 0.3) * _shaft_basis(up)
			_add(_quad(), mat, Transform3D(B * Basis.from_scale(Vector3(2.4, 9.0, 1)), mid), Color(1.0, 0.82, 0.5, 0.09))
		n += 1

static func _shaft_mat() -> Material:
	if _mats.has("shaft"): return _mats["shaft"]
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(0.5, Color(1, 1, 1, 1))
	var t := GradientTexture2D.new(); t.gradient = g; t.width = 32; t.height = 4
	t.fill_from = Vector2(0, 0.5); t.fill_to = Vector2(1, 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = t; m.vertex_color_use_as_albedo = true
	_mats["shaft"] = m
	return m

static func _shaft_basis(up: Vector3) -> Basis:
	var y := up.normalized()
	var x := y.cross(Vector3.BACK).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)

## two warm omni lights on PC (no shadows): at the first two masts, the ones seen from the porch and the lane
static func _lights(L: Node3D) -> void:
	if Device.phone(): return
	for i in mini(2, _masts_done.size()):
		var o := OmniLight3D.new(); o.position = _masts_done[i] + Vector3(0, 3.4, 0); o.light_color = Color(1.0, 0.7, 0.4)
		o.light_energy = 0.8; o.omni_range = 8.0; o.shadow_enabled = false; o.name = "L68Light"
		_root.add_child(o)
