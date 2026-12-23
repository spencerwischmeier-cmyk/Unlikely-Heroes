extends RefCounted
## look64 (built by areas/y_zlook64.gd, final coordinates, after life43 and the other look passes): Dock Plaza and the
## Cargo Docks (Piers A-D, the depot and the berth) as a worked, weathered harbour. Nothing the player stands on is
## moved; like look46 the pass reads the finished level with physics rays and drops dressing where it fits:
##   - ground: grime and oil blots, tide-mark salt stains, repaired and worn paving patches, cracks, gutter grates,
##     puddles (glossy, sky-blue) and painted kerb strips along wall feet
##   - plaza: benches, planters, lamp posts, bollards with hazard bands and a few street bins
##   - docks: bollards and mooring cleats on the open pier edges, rope coils, crates stacked with cargo nets,
##     tarp-covered piles, barrels, life rings and rust runs on the railings
##   - facades (shops, the bank, warehouses): rain streaks, foot grime, drainpipes on brackets, window boxes,
##     shutters, vents, conduit with a fuse box, notice boards, wall lamps. Label3D signs are never touched and
##     nothing is placed near them
##   - a few soft sun shafts and two warm lamp lights on PC (none on phones)
## Spots near life43's people and props, react44's clusters and checkpoints are left alone; standing props only go
## where a shape query says the spot is free and two metres of floor remain in front. Small colliders only.
## Everything is batched into a few MultiMeshes with shared materials; the phone tier gets fewer pieces and no
## shadows. No instance uniforms.
##   --no-look64   leave it out        --look64-stats   print counts and timing

const I919 := preload("res://scripts/level/i919/i919.gd")
const G935 := preload("res://scripts/level/g935/g935.gd")   # the notice boards' places (PC)
const G960 := preload("res://scripts/level/g960/g960.gd")   # fittings have their wall behind them (PC)
const G936 := preload("res://scripts/level/g936/g936.gd")
const G990 := preload("res://scripts/level/g990/g990.gd")   # no house parts on containers (PC)
const Air582 := preload("res://scripts/level/air582/air582.gd")      # hang things on what is drawn
const H565 := preload("res://scripts/level/hover565/hover565.gd")
const Vault574 := preload("res://scripts/level/trim530/vault574.gd")
const TK := preload("res://scripts/level/terrace/tkit.gd")
const Trim := preload("res://scripts/level/look_trim.gd")
const Device := preload("res://scripts/device.gd")
const G657 := preload("res://scripts/level/g657/g657.gd")   # g657: soft contact shade on the wall behind flat pieces (PC)
const React := preload("res://scripts/level/areas/x_react44.gd")
const LifeData := preload("res://scripts/level/life/life_data.gd")
const L272 := preload("res://scripts/level/look272/look272.gd")
const Trim530 := preload("res://scripts/level/trim530/trim530.gd")
const Wire606 := preload("res://scripts/level/wire606/wire606.gd")

const PLAZA := Rect2(-22, 14, 44, 32)
const DOCK_ISLANDS := ["pier_a", "pier_b", "pier_c", "pier_d", "depot", "berth"]

static var _mats := {}
static var _meshes := {}
static var _b := {}
static var _n := 0
static var _rng := RandomNumberGenerator.new()
static var _space: PhysicsDirectSpaceState3D
static var _box: BoxShape3D
static var _root: Node3D
static var _keep: Array = []          # [Vector2 centre, radius]
static var _labels: Array = []
const L614 := preload("res://scripts/level/load614/load614.gd")
static var _near614 := L614.Near.new()
static var _placed := {}
static var _scale := 1.0
static var _cat := ""                 # "plaza" or "docks" while dressing

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-look64")

# ------------------------------------------------------------------ materials and meshes
static func _tint() -> Material:
	if not _mats.has("tint"):
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.9
		preload("res://scripts/level/true583/true583.gd").dress(m)      # true601: its colours as written, on PC too
		_mats["tint"] = m
	return _mats["tint"]

static func _metal_tint() -> Material:
	if not _mats.has("mtint"):
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.5; m.metallic = 0.5
		preload("res://scripts/level/true583/true583.gd").dress(m)      # true601: its colours as written, on PC too
		_mats["mtint"] = m
	return _mats["mtint"]

static func _glow(c: Color, e := 3.0) -> Material:
	var k := "glow%s%s" % [c.to_html(), e]
	if not _mats.has(k):
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mats[k] = m
	return _mats[k]

## small cached alpha textures for the floor and wall decals
static func _tex(kind: String) -> Texture2D:
	var k := "tex_" + kind
	if _mats.has(k): return _mats[k]
	var hd = preload("res://scripts/level/stain504/stain504.gd").tex("look64", kind)     # stain504: the same mask, sharp
	if hd != null: _mats[k] = hd; return hd
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new(); nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; nz.seed = 64
	nz.frequency = 0.2 if kind == "streak" else 0.07
	for y in s:
		for x in s:
			var a := 0.0
			match kind:
				"blot":
					var d := Vector2(x - s / 2.0, y - s / 2.0).length() / (s / 2.0)
					a = clampf((1.0 - d) * 2.2 + nz.get_noise_2d(x, y) * 1.1 - 0.25, 0.0, 1.0)
				"puddle":
					var d := Vector2((x - s / 2.0) * 0.8, y - s / 2.0).length() / (s / 2.0)
					a = clampf((1.0 - d) * 4.0 + nz.get_noise_2d(x * 1.5, y * 1.5) * 1.3 - 0.5, 0.0, 1.0)
				"streak":
					var col := 0.55 + 0.45 * nz.get_noise_2d(x * 3.0, 3.0)
					var fade := clampf(1.0 - (y / float(s)) * (0.9 + 0.5 * (1.0 - col)), 0.0, 1.0)
					var edge := clampf(1.0 - absf(x - s / 2.0) / (s / 2.0 * (0.35 + 0.65 * col)), 0.0, 1.0)
					a = fade * fade * edge * (0.7 + 0.3 * nz.get_noise_2d(x, y))
				"slab":   # paving patch: grout lines in a 2x2 slab grid, mottled
					var gx := absf(fposmod(x + 0.5, s / 2.0) - s / 4.0) > s / 4.0 - 2.0
					var gy := absf(fposmod(y + 0.5, s / 2.0) - s / 4.0) > s / 4.0 - 2.0
					a = 0.5 + 0.2 * nz.get_noise_2d(x * 2.0, y * 2.0)
					if gx or gy: a = 0.95
					var e := minf(minf(x, s - 1 - x), minf(y, s - 1 - y))
					a *= clampf(e / 3.0, 0.0, 1.0)
				"crack":
					var v := absf(nz.get_noise_2d(x * 1.6, y * 1.6))
					a = clampf(1.0 - v * 40.0, 0.0, 1.0)
					a *= clampf(1.0 - Vector2(x - s / 2.0, y - s / 2.0).length() / (s / 2.0), 0.0, 1.0) * 1.8
				"grate":   # dark pit with bars
					var bar := fposmod(x + 0.5, 6.0) < 2.5
					a = 0.9 if (bar and x > 4 and x < s - 5 and y > 5 and y < s - 6) else 0.0
					if x > 2 and x < s - 3 and y > 3 and y < s - 4 and a == 0.0: a = 0.8
					if x <= 2 or x >= s - 3 or y <= 3 or y >= s - 4:
						a = 0.0 if (x < 1 or x > s - 2 or y < 2 or y > s - 3) else 0.6
				"tide":   # salt tide-mark: wavering band, fading below
					var edge2 := 0.4 + 0.1 * nz.get_noise_2d(x * 2.0, 8.0)
					var t := y / float(s)
					a = clampf((1.0 - absf(t - edge2) * 4.0), 0.0, 1.0) * (0.6 + 0.4 * nz.get_noise_2d(x * 1.5, y * 3.0))
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_mats[k] = t
	return t

static func _decal(kind: String) -> Material:
	var k := "decal_" + kind
	if _mats.has(k): return _mats[k]
	var g810 := preload("res://scripts/level/g810/g810.gd").mark(kind)      # paving patches and grates (PC)
	if g810: _mats[k] = g810; return g810
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(kind)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	m.render_priority = 2
	if kind == "puddle":
		m.roughness = 0.05; m.metallic = 0.0; m.metallic_specular = 1.0; m.render_priority = 3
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

## a ring lying flat (axis up): life rings, rope coils
static func _torus(inner: float, outer: float) -> Mesh:
	var k := "torus%s_%s" % [inner, outer]
	if not _meshes.has(k):
		var t := TorusMesh.new(); t.inner_radius = inner; t.outer_radius = outer; t.rings = 14; t.ring_segments = 6
		_meshes[k] = t
	return _meshes[k]

static func _add(mesh: Mesh, mat: Material, xf: Transform3D, col := Color.WHITE, shadow := false) -> void:
	if L272.drop: L272.stats.dropped += 1; return      # look272: a buried wall spot gets nothing
	if Vault574.shut(xf.origin): return
	var ball := Trim530.ball(mesh, mat, xf, _tint())
	if ball: mesh = ball[0]; mat = ball[1]; xf = ball[2]
	var key := "%d_%d" % [mesh.get_instance_id(), mat.get_instance_id()] + preload("res://scripts/level/leaf611/leaf611.gd").square(mesh, xf.origin)
	if not _b.has(key): _b[key] = { mesh = mesh, mat = mat, xf = [], col = [], shadow = shadow }
	var d: Dictionary = _b[key]
	d.xf.append(xf); d.col.append(col)
	_n += 1

## trim530: what its finished pieces are drawn with
static func _k() -> Dictionary:
	return { add = _add, ray = _ray, tint = _tint(), metal = _metal_tint() }

static func _flush(parent: Node3D) -> int:
	var batches := 0
	for key in _b:
		var d: Dictionary = _b[key]
		var kind := str(_mats.find_key(d.mat)); I919.floors(kind, d, _ray)      # i919: no stain without floor under it
		if I919.walls(kind, d): batches += 1; continue      # i919: painted on the walls instead
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
		mm.mesh = d.mesh; mm.instance_count = d.xf.size()
		for i in d.xf.size():
			mm.set_instance_transform(i, d.xf[i]); mm.set_instance_color(i, d.col[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = d.mat
		mi.name = "L64_%d" % batches
		mi.set_meta("xforms", d.xf)   # water351 reads the puddles back (the dummy renderer can't)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 120.0; mi.visibility_range_end_margin = 8.0
		Trim.tune(mi, false)
		preload("res://scripts/level/g875/g875.gd").mark(mi, d.mat)
		parent.add_child(mi)
		batches += 1
	_b.clear()
	I919.G752.place(parent)
	return batches

static func _tf(pos: Vector3, size := Vector3.ONE, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos)

static func _solid(pos: Vector3, size: Vector3, basis := Basis()) -> void:
	if L272.drop or Vault574.shut(pos): return
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var sh := BoxShape3D.new()
	sh.size = size; cs.shape = sh; sb.add_child(cs)
	sb.transform = Transform3D(basis, pos)
	_root.add_child(sb)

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

## the floor must carry on for a couple of metres in front, so a prop never narrows a lane to nothing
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
	_box = BoxShape3D.new(); _b.clear(); _n = 0; _placed.clear(); G960.at.clear()
	_scale = 0.6 if Device.phone() else 1.0
	_rng.seed = 6464
	_root = Node3D.new(); _root.name = "Look64"; L.add_child(_root)
	_keep.clear(); _labels.clear()
	var areas: Array = [["plaza", PLAZA]]
	for nm in DOCK_ISLANDS:
		if L.islands.has(nm):
			areas.append(["docks", L.islands[nm]])
			if OS.get_cmdline_user_args().has("--look64-stats"): print("[look64] island ", nm, " ", L.islands[nm])
	var hull := PLAZA
	for a in areas: hull = hull.merge(a[1])
	hull = hull.grow(2.0)
	for l: Label3D in L.find_children("*", "Label3D", true, false):
		if hull.has_point(Vector2(l.global_position.x, l.global_position.z)): _labels.append(l.global_position)
	for cl in React.plan():
		var c: Vector3 = cl[0]
		if hull.has_point(Vector2(c.x, c.z)): _keep.append([Vector2(c.x, c.z), cl[1] * 0.55])
	for cp in L.checkpoints:
		if hull.has_point(Vector2(cp.pos.x, cp.pos.z)): _keep.append([Vector2(cp.pos.x, cp.pos.z), 2.6])
	for s: Dictionary in LifeData.SKYHARBOR:   # life43's people, carts, flags, the crane hoist and the ferry berth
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
	var counts := []
	for a in areas:
		_cat = a[0]
		var sc := _scan(a[1])
		counts.append("%s %d/%d/%d/%d" % [a[0], sc.floors.size(), sc.walls.size(), sc.edges.size(), sc.rails.size()])
		_dress(sc)
	_sun_shafts(L)
	_lights(L)
	var n := _n
	if OS.get_cmdline_user_args().has("--look64-stats"):
		for k in _placed: print("[look64] ", k, " ", _placed[k].size(), " e.g. ", _placed[k][0])
		print("[look272] buried wall spots skipped %d, pieces left out %d" % [L272.stats.buried, L272.stats.dropped])
	var batches := _flush(_root)
	L272.dump(_root); L272.still(_root)
	preload("res://scripts/level/g810/g810.gd").feet(L, areas.filter(func(e): return e[0] == "docks").map(func(e): return e[1]), _space)      # grime at the containers' feet (PC)
	if OS.get_cmdline_user_args().has("--look64-stats"):
		print("[look64] floors/walls/edges/rails ", counts, " | ", n, " pieces in ", batches, " batches, ",
			_root.find_children("*", "StaticBody3D", true, false).size(), " bodies, air582 ", Air582.stats, ", ", Time.get_ticks_msec() - t0, " ms")

# ------------------------------------------------------------------ scan the finished level
## floors: [{p}] level ground on a grid; walls: [{p, n, fy, h}] tall vertical faces; edges: [{p, n}] open pier edges (n
## points back onto the floor); rails: [{p, n, fy}] low walls (railings) at an edge with n facing the floor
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
	# the level ground is the most common floor height
	var hist := {}
	for p: Vector3 in pts:
		var key := roundi(p.y * 10.0)
		hist[key] = hist.get(key, 0) + 1
	var best := 0; var best_n := -1
	for k in hist:
		if hist[k] > best_n: best_n = hist[k]; best = k
	var gy := best / 10.0
	var floors: Array = []; var walls: Array = []; var edges: Array = []; var rails: Array = []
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
				if hgt >= 2.0:
					walls.append({ p = w.position, n = wn, fy = p.y, h = hgt, air = Air582.no_wall(w.collider) or G960.open(w.collider) })
				else:
					var beyond: Vector3 = w.position - wn * 1.6
					if _ray(beyond + Vector3(0, 0.5, 0), beyond + Vector3(0, -1.5, 0)).is_empty():
						rails.append({ p = w.position, n = wn, fy = p.y, thin = Air582.thin(w.collider) })
				continue
			# nothing in the way: is the floor still there 1.1 m on?
			var q := p + d * 1.1
			if _ray(q + Vector3(0, 0.5, 0), q + Vector3(0, -1.5, 0)).is_empty():
				edges.append({ p = p, n = -d })
		if wall_dirs == 0: floors.append({ p = p })
	return { floors = floors, walls = walls, edges = edges, rails = rails }

# ------------------------------------------------------------------ dressing
static func _dress(sc: Dictionary) -> void:
	var plaza := _cat == "plaza"
	var floors: Array = sc.floors; var walls: Array = sc.walls; var edges: Array = sc.edges; var rails: Array = sc.rails
	var S := _scale
	# ---- ground
	var caps := { blot = int((90 if plaza else 70) * S), puddle = int((9 if plaza else 8) * S), slab = int((34 if plaza else 14) * S),
		crack = int((22 if plaza else 16) * S), grate = int((6 if plaza else 5) * S), salt = int((0 if plaza else 28) * S) }
	var tries := 0
	while not floors.is_empty() and tries < floors.size() * 4 and (caps.blot + caps.puddle + caps.slab + caps.crack + caps.grate + caps.salt) > 0:
		tries += 1
		var p: Vector3 = floors[_rng.randi() % floors.size()].p
		if _kept(p) or _by_label(p, 2.0): continue
		var roll := _rng.randf()
		var yaw := _rng.randf() * TAU
		if roll < 0.32 and caps.blot > 0 and not _near("blot", p, 3.3):
			var sz := _rng.randf_range(1.4, 3.4)
			var oil := _rng.randf() < 0.4
			var c := Color(0.1, 0.09, 0.1, 0.5) if oil else (Color(0.3, 0.22, 0.15, 0.4) if _rng.randf() < 0.6 else Color(0.5, 0.3, 0.16, 0.3))
			_add(_flat(), _decal("blot"), _tf(p + Vector3(0, 0.042, 0), Vector3(sz, 1, sz * _rng.randf_range(0.6, 1.0)), Vector3(0, yaw, 0)), c)
			caps.blot -= 1; _note("blot", p)
		elif roll < 0.5 and caps.puddle > 0 and not _near("puddle", p, 7.0) and _flat_ok(p, 1.1):
			var sz2 := _rng.randf_range(1.6, 3.0)
			_add(_flat(), _decal("puddle"), _tf(p + Vector3(0, 0.05, 0), Vector3(sz2, 1, sz2 * _rng.randf_range(0.55, 0.9)), Vector3(0, yaw, 0)), Color(0.34, 0.46, 0.58, 0.85))
			caps.puddle -= 1; _note("puddle", p)
		elif roll < 0.72 and caps.slab > 0 and not _near("slab", p, 3.6):
			var w := _rng.randf_range(2.0, 3.6)
			var tone := _rng.randf()
			var c2 := Color(0.95, 0.9, 0.8, 0.30) if tone < 0.4 else (Color(0.3, 0.28, 0.27, 0.22) if tone < 0.75 else Color(0.7, 0.45, 0.32, 0.2))
			var relaid: bool = not plaza and preload("res://scripts/level/g810/g810.gd").on()
			if relaid: c2 = preload("res://scripts/level/g810/g810.gd").stone(tone)
			_add(_flat(), _decal("slab810" if relaid else "slab"), _tf(p + Vector3(0, 0.036, 0), Vector3(w, 1, w * _rng.randf_range(0.6, 1.0)), Vector3(0, floorf(yaw / (PI / 2)) * PI / 2, 0)), c2)
			caps.slab -= 1; _note("slab", p)
		elif roll < 0.86 and caps.crack > 0 and not _near("crack", p, 3.0):
			_add(_flat(), _decal("crack"), _tf(p + Vector3(0, 0.04, 0), Vector3(2.4, 1, 2.4), Vector3(0, yaw, 0)), Color(0.1, 0.09, 0.09, 0.4))
			caps.crack -= 1; _note("crack", p)
		elif roll < 0.92 and caps.grate > 0 and not _near("grate", p, 6.0):
			_add(_flat(), _decal("grate"), _tf(p + Vector3(0, 0.05, 0), Vector3(0.8, 1, 0.55), Vector3(0, floorf(yaw / (PI / 2)) * PI / 2, 0)), Color.WHITE if preload("res://scripts/level/g810/g810.gd").on() else Color(0.05, 0.05, 0.06, 1.0))
			_add(_flat(), _decal("blot"), _tf(p + Vector3(0, 0.044, 0), Vector3(1.6, 1, 1.2), Vector3(0, yaw, 0)), Color(0.12, 0.14, 0.16, 0.5))
			caps.grate -= 1; _note("grate", p)
		elif caps.salt > 0 and roll >= 0.92 and not _near("saltf", p, 5.0):
			_add(_flat(), _decal("blot"), _tf(p + Vector3(0, 0.043, 0), Vector3(2.6, 1, 1.8), Vector3(0, yaw, 0)), Color(0.9, 0.92, 0.9, 0.22))
			caps.salt -= 1; _note("saltf", p)
	# ---- walls: facades
	var wcaps := { streak = int((46 if plaza else 40) * S), foot = int((40 if plaza else 36) * S), pipe = int(10 * S), sill = int((14 if plaza else 5) * S),
		shutter = int((10 if plaza else 3) * S), vent = int(8 * S), conduit = int(8 * S), notice = int(6 * S), lamp = int(6 * S),
		bench = int((7 if plaza else 0) * S), planter = int((9 if plaza else 3) * S), kerb = int((30 if plaza else 24) * S),
		stack = int((0 if plaza else 11) * S), tarp = int((0 if plaza else 7) * S), barrel = int((3 if plaza else 8) * S), bin = int((4 if plaza else 2) * S) }
	var order := range(walls.size())
	if L272.ON: L272.shuffle(order, 1)      # look272: seeded, the same every launch
	else: order.shuffle()
	var bur := []
	if L272.BURY:     # look272: wall spots whose front is inside another solid (a container face against the next one)
		var ex: Array[RID] = []
		for sb in _root.find_children("*", "StaticBody3D", true, false): ex.append((sb as StaticBody3D).get_rid())
		bur = L272.buried_walls(_space, walls, ex)
	var boards := []      # g935: they are hung last, clear of the rest
	for i in order:
		var w: Dictionary = walls[i]
		L272.drop = (not bur.is_empty() and bool(bur[i])) or bool(w.air)
		if L272.drop: L272.stats.buried += 1
		var drop: bool = L272.drop
		var p: Vector3 = w.p; var n: Vector3 = w.n; var fy: float = w.fy; var h: float = w.h
		if _by_label(p, 2.4) or _kept(p): continue
		var wp := Vector3(p.x, fy, p.z)
		var T := Transform3D(Basis.looking_at(-n, Vector3.UP), wp)
		var roll := _rng.randf()
		var dressed := false
		if wcaps.pipe > 0 and h >= 3.0 and roll < 0.1 and not _near("pipe", wp, 6.0) and not _by_label(wp, 3.4):
			_pipe(T, minf(h - 0.3, 4.4)); wcaps.pipe -= 1; _note("pipe", wp); dressed = true
		elif wcaps.sill > 0 and h >= 2.8 and roll < 0.24 and not _near("sill", wp, 3.4) and not _by_label(wp, 3.6):
			_window_box(T, h); wcaps.sill -= 1; _note("sill", wp); dressed = true
		elif wcaps.shutter > 0 and h >= 3.0 and roll < 0.32 and not _near("shutter", wp, 3.8) and not _by_label(wp, 3.6):
			_shutters(T, h); wcaps.shutter -= 1; _note("shutter", wp); dressed = true
		elif wcaps.lamp > 0 and h >= 2.8 and roll < 0.38 and not _near("lamp", wp, 7.0) and not _by_label(wp, 3.0):
			_wall_lamp(T); wcaps.lamp -= 1; _note("lamp", wp); dressed = true
		elif wcaps.vent > 0 and h >= 2.4 and roll < 0.46 and not _near("vent", wp, 5.0) and not _by_label(wp, 3.0):
			_vent(T); wcaps.vent -= 1; _note("vent", wp); dressed = true
		elif wcaps.conduit > 0 and h >= 2.6 and roll < 0.54 and not _near("conduit", wp, 5.5) and not _by_label(wp, 3.0):
			_conduit(T, minf(h, 3.6)); wcaps.conduit -= 1; _note("conduit", wp); dressed = true
		elif wcaps.notice > 0 and roll < 0.6 and not _near("notice", wp, 6.0) and not _by_label(wp, 3.0):
			_notice(T, boards); wcaps.notice -= 1; _note("notice", wp); dressed = true
		elif roll > 0.62 and roll <= 0.8 and not _near("furn", wp, 3.6) and not _by_label(wp, 3.6):
			var done := false
			if plaza:
				var k := _rng.randi() % 3
				if k == 0 and wcaps.bench > 0: done = _bench(T, wp, n); wcaps.bench -= int(done)
				elif k == 1 and wcaps.planter > 0: done = _planter(T, wp, n); wcaps.planter -= int(done)
				elif wcaps.bin > 0: done = _bin(T, wp, n); wcaps.bin -= int(done)
			else:
				var k2 := _rng.randi() % 4
				if k2 == 0 and wcaps.stack > 0: done = _net_stack(T, wp, n); wcaps.stack -= int(done)
				elif k2 == 1 and wcaps.tarp > 0: done = _tarp_pile(T, wp, n); wcaps.tarp -= int(done)
				elif k2 == 2 and wcaps.barrel > 0: done = _barrels(T, wp, n); wcaps.barrel -= int(done)
				elif wcaps.planter > 0: done = _planter(T, wp, n); wcaps.planter -= int(done)
			if done: _note("furn", wp)
		L272.drop = drop      # g960 may have left a fitting out
		# wear on every wall
		if wcaps.streak > 0 and not dressed and _rng.randf() < 0.5 and not _near("streak", wp, 1.8):
			var len := _rng.randf_range(1.4, minf(h, 3.6))
			var col := Color(0.2, 0.14, 0.1, 0.5)
			if _rng.randf() < 0.3: col = Color(0.42, 0.22, 0.1, 0.45)
			_add(_hang(), _decal("streak"), T * _tf(Vector3(_rng.randf_range(-0.5, 0.5), minf(h, 4.0) - 0.15, 0.016), Vector3(_rng.randf_range(0.5, 1.1), len, 1)), col)
			wcaps.streak -= 1; _note("streak", wp)
		if wcaps.foot > 0 and not _near("foot", wp, 1.5):
			var sw := _rng.randf_range(1.4, 2.6)
			_add(_hang(), _decal("streak"), T * Transform3D(Basis(Vector3(0, 0, 1), PI) * Basis.from_scale(Vector3(sw, _rng.randf_range(0.5, 0.9), 1)), Vector3(0, 0.0, 0.018)), Color(0.08, 0.07, 0.06, 0.5))
			wcaps.foot -= 1; _note("foot", wp)
		if wcaps.kerb > 0 and h >= 2.4 and not _near("kerb", wp, 2.6) and not _by_label(wp, 2.0):
			_kerb(T)
			wcaps.kerb -= 1; _note("kerb", wp)
	for b: Callable in boards: b.call()
	# ---- the floor away from walls: lamp posts, bollards (plaza), nothing in the open (docks keep lanes clear)
	if plaza:
		var lamps := int(5 * S); var bolls := int(12 * S)
		L272.drop = false
		var fl := range(floors.size())
		if L272.ON: L272.shuffle(fl, 2)
		else: fl.shuffle()
		for i in fl:
			if lamps + bolls <= 0: break
			var p: Vector3 = floors[i].p
			if _kept(p) or _by_label(p, 3.0): continue
			if lamps > 0 and not _near("lpost", p, 9.0) and _lamp_post(p): lamps -= 1; _note("lpost", p); continue
			if bolls > 0 and not _near("boll", p, 4.0) and _bollard(p, false): bolls -= 1; _note("boll", p)
	# ---- open pier edges: bollards, cleats, rope coils
	var ecaps := { boll = int((0 if plaza else 14) * S), cleat = int((4 if plaza else 24) * S), coil = int((0 if plaza else 12) * S) }
	L272.drop = false
	var eo := range(edges.size())
	if L272.ON: L272.shuffle(eo, 3)
	else: eo.shuffle()
	for i in eo:
		var e: Dictionary = edges[i]
		var p: Vector3 = e.p; var n: Vector3 = e.n
		if _kept(p) or _by_label(p, 2.0): continue
		var ep := p - n * 0.55
		var T := Transform3D(Basis.looking_at(-n, Vector3.UP), Vector3(ep.x, p.y, ep.z))
		var roll := _rng.randf()
		if roll < 0.3 and ecaps.boll > 0 and not _near("eboll", p, 5.0):
			if _bollard(ep, true): ecaps.boll -= 1; _note("eboll", p)
		elif roll < 0.7 and ecaps.cleat > 0 and not _near("cleat", p, 2.4):
			_cleat(T); ecaps.cleat -= 1; _note("cleat", p)
		elif ecaps.coil > 0 and not _near("coil", p, 4.5):
			_coil(T); ecaps.coil -= 1; _note("coil", p)
	# ---- railings: life rings, rust runs, salt stains
	var rcaps := { ring = int((0 if plaza else 8) * S), rust = int((6 if plaza else 30) * S), post = int((0 if plaza else 14) * S) }
	var ro := range(rails.size())
	if L272.ON: L272.shuffle(ro, 4)
	else: ro.shuffle()
	for i in ro:
		var rl: Dictionary = rails[i]
		var p: Vector3 = rl.p; var n: Vector3 = rl.n; var fy: float = rl.fy
		if _kept(p) or _by_label(p, 2.0): continue
		var T := Transform3D(Basis.looking_at(-n, Vector3.UP), Vector3(p.x, fy, p.z))
		var thin: bool = rl.thin      # air582: a railing, open under its bar
		if thin: T.origin -= n * Air582.IN; Air582.stats.rails += 1
		if rcaps.ring > 0 and _rng.randf() < 0.3 and not _near("ring", p, 8.0):
			_life_ring(T); rcaps.ring -= 1; _note("ring", p)
		elif rcaps.rust > 0 and not _near("rust", p, 1.6):
			L272.drop = thin
			_add(_hang(), _decal("streak"), T * _tf(Vector3(_rng.randf_range(-0.3, 0.3), 0.95, 0.03), Vector3(_rng.randf_range(0.3, 0.6), _rng.randf_range(0.6, 0.95), 1)), Color(0.5, 0.24, 0.1, 0.55))
			_add(_hang(), _decal("tide"), T * _tf(Vector3(0, 0.42, 0.03), Vector3(_rng.randf_range(1.2, 2.0), 0.4, 1)), Color(0.85, 0.88, 0.85, 0.28))
			L272.drop = false
			rcaps.rust -= 1; _note("rust", p)
		elif rcaps.post > 0 and not _near("rpost", p, 3.2):
			_rail_dressing(T, thin); rcaps.post -= 1; _note("rpost", p)

# ---- wall pieces (T: origin on the wall at floor level, +z out of the wall, +y up)
static func _pipe(T: Transform3D, hp: float) -> void:
	T = G960.hold("pipe", T, [Vector2(-0.12, 0.4), Vector2(0.12, 0.4), Vector2(-0.12, hp - 0.1), Vector2(0.12, hp - 0.1)], _space)
	L272.drop = L272.drop or G990.cargo("pipe", T, _space, false)
	var m := TK.mat("iron")
	if Wire606.on(): Wire606.drain(_k(), T, hp)
	else: _add(TK.cyl_mesh(8), m, T * _tf(Vector3(0, hp / 2, 0.14), Vector3(0.13, hp, 0.13)))
	if G657.on() and G657.wall_behind(_ray, T, Vector3(0, hp / 2, 0), 0.13, hp): _add(G657.quad(), G657.mat("panel"), G657.behind(T, Vector3(0, hp / 2, 0), 0.13, hp))
	var y := 0.4
	while y < hp and not Wire606.on():
		_add(TK.box_mesh(), m, T * _tf(Vector3(0, y, 0.07), Vector3(0.07, 0.07, 0.14)))
		_add(TK.cyl_mesh(8), m, T * _tf(Vector3(0, y, 0.14), Vector3(0.17, 0.05, 0.17)))
		y += 1.3
	if not Wire606.on(): _add(TK.cyl_mesh(8), TK.mat("brass"), T * _tf(Vector3(0, 0.18, 0.3), Vector3(0.12, 0.34, 0.12), Vector3(PI / 2, 0, 0)))
	_add(_hang(), _decal("streak"), T * _tf(Vector3(0.0, hp * 0.8, 0.026), Vector3(0.5, hp * 0.8, 1)), Color(0.45, 0.22, 0.08, 0.5))
	_add(_flat(), _decal("blot"), T * _tf(Vector3(0, 0.04, 0.5), Vector3(1.0, 1, 1.0)), Color(0.15, 0.12, 0.1, 0.4))

## a flower box on brackets under a window height, with a painted sill over it
static func _window_box(T: Transform3D, h: float) -> void:
	var y := clampf(1.25 + _rng.randf() * 0.6, 1.2, h - 1.4)
	T = G960.hold("sill", T, [Vector2(-0.52, y), Vector2(0.52, y), Vector2(-0.56, y + 1.03), Vector2(0.56, y + 1.03)], _space)
	L272.drop = L272.drop or G990.cargo("sill", T, _space)
	var cols := [Color(1, 0.45, 0.55), Color(1, 0.82, 0.25), Color(0.8, 0.5, 0.95), Color(0.98, 0.95, 0.9)]
	if Trim530.on(): Trim530.window_box(_k(), T, y)
	else:
		_add(TK.box_mesh(), TK.mat("wood_dark"), T * _tf(Vector3(0, y, 0.2), Vector3(1.1, 0.26, 0.32)), Color.WHITE, true)
		for s in [-1, 1]: _add(TK.box_mesh(), TK.mat("iron"), T * _tf(Vector3(s * 0.45, y - 0.2, 0.12), Vector3(0.05, 0.2, 0.2)))
		_add(TK.box_mesh(), _tint(), T * _tf(Vector3(0, y + 0.1, 0.2), Vector3(1.0, 0.06, 0.26)), Color(0.28, 0.2, 0.13))
	for i in 6:
		var x := -0.45 + i * 0.18
		_add(TK.sphere_mesh(), TK.mat("leaf" if i % 2 else "leaf_dark"), T * _tf(Vector3(x, y + 0.2, 0.2), Vector3(0.24, 0.22, 0.22)))
		if i % 2 == 0: _add(TK.sphere_mesh(), _tint(), T * _tf(Vector3(x + 0.04, y + 0.34, 0.24), Vector3.ONE * 0.1), cols[(i + int(absf(T.origin.x))) % 4])
	if Trim530.on(): Trim530.lintel(_k(), T, y + 1.05)
	else:
		_add(TK.box_mesh(), _tint(), T * _tf(Vector3(0, y + 1.05, 0.04), Vector3(1.2, 0.08, 0.1)), Color(0.9, 0.86, 0.78))   # lintel strip

static func _shutters(T: Transform3D, h: float) -> void:
	var y := clampf(1.9, 1.6, h - 1.1)
	var pts := func(q: float) -> Array: return [Vector2(-0.48, q - 0.6), Vector2(0.48, q - 0.6), Vector2(-0.8, q + 0.72), Vector2(0.8, q + 0.72)]
	y = G960.lower(T, y, 1.5, pts, _space)
	T = G960.hold("shutter", T, pts.call(y), _space)
	if G990.cargo("shutter", T, _space):
		if Trim530.on(): Trim530.vent(_k(), T, G990.VENT_Y)
		return
	var c: Color = [Color(0.2, 0.55, 0.58), Color(0.75, 0.32, 0.25), Color(0.3, 0.4, 0.6), Color(0.85, 0.7, 0.3)][(int(absf(T.origin.x * 2.0 + T.origin.z)) + 1) % 4]
	if Trim530.on(): Trim530.shutters(_k(), T, y, c); return
	for s in [-1, 1]:
		_add(TK.box_mesh(), _tint(), T * _tf(Vector3(s * H565.half(), y, 0.05), Vector3(0.5, 1.3, 0.05), Vector3(0, s * H565.swing(), 0)), c)
		for k in 5: _add(TK.box_mesh(), _tint(), T * _tf(Vector3(s * H565.half(), y - 0.5 + k * 0.25, 0.085), Vector3(0.4, 0.03, 0.02), Vector3(0, s * H565.swing(), 0)), c.darkened(0.3))
	_add(TK.box_mesh(), TK.mat("iron"), T * _tf(Vector3(0, y + 0.72, 0.05), Vector3(1.7, 0.05, 0.06)))

static func _wall_lamp(T: Transform3D) -> void:
	var y := 2.5
	T = G960.hold("lamp", T, [Vector2(0, y - 0.05), Vector2(0, y + 0.2)], _space)
	if Wire606.on(): Wire606.wall_lamp(_k(), T, y)
	else:
		_add(TK.box_mesh(), TK.mat("iron"), T * _tf(Vector3(0, y + 0.1, 0.15), Vector3(0.06, 0.06, 0.3)))
		_add(TK.cyl_mesh(5), TK.mat("rope"), T * _tf(Vector3(0, y, 0.3), Vector3(0.015, 0.2, 0.015)))
		_add(TK.sphere_mesh(), TK.mat("lantern"), T * _tf(Vector3(0, y - 0.22, 0.3), Vector3(0.28, 0.36, 0.28)))
		_add(TK.cyl_mesh(8), TK.mat("brass"), T * _tf(Vector3(0, y - 0.02, 0.3), Vector3(0.18, 0.05, 0.18)))
	_add(_flat(), _decal("blot"), T * _tf(Vector3(0, 0.03, 0.5), Vector3(2.2, 1, 2.2)), Color(1.0, 0.8, 0.45, 0.14))

static func _vent(T: Transform3D) -> void:
	var y := 0.9 + _rng.randf() * 0.8
	T = G960.hold("vent", T, [Vector2(-0.33, y - 0.23), Vector2(0.33, y - 0.23), Vector2(-0.33, y + 0.23), Vector2(0.33, y + 0.23)], _space)
	if Trim530.on(): Trim530.vent(_k(), T, y)
	else:
		_add(TK.box_mesh(), TK.mat("iron"), T * _tf(Vector3(0, y, 0.14), Vector3(0.7, 0.5, 0.28)), Color.WHITE, true)
		for k in 4: _add(TK.box_mesh(), _tint(), T * _tf(Vector3(0, y - 0.15 + k * 0.1, 0.285), Vector3(0.6, 0.03, 0.02)), Color(0.05, 0.05, 0.06))
	_add(_hang(), _decal("streak"), T * _tf(Vector3(0.1, y - 0.25, 0.01), Vector3(0.6, 0.9, 1)), Color(0.25, 0.2, 0.15, 0.5))

static func _conduit(T: Transform3D, hp: float) -> void:
	var x := _rng.randf_range(-0.5, 0.5); T = G936.aside(T, x)
	var pts := func(q: float) -> Array: return [Vector2(x - 0.2, 0.85), Vector2(x + 0.2, 0.85), Vector2(x - 0.12, q - 0.17), Vector2(x + 1.33, q - 0.17)]
	hp = G960.lower(T, hp, 2.3, pts, _space)
	T = G960.hold("conduit", T, pts.call(hp), _space)
	if Trim530.on(): Trim530.fuse_box(_k(), T, x, Color(0.34, 0.4, 0.42))
	else:
		_add(TK.box_mesh(), _tint(), T * _tf(Vector3(x, 1.1, 0.12), Vector3(0.45, 0.55, 0.2)), Color(0.34, 0.4, 0.42), true)
	_add(TK.sphere_mesh(), _glow(Color(1.0, 0.7, 0.2), 2.0), T * _tf(Vector3(x + 0.12, 1.28, 0.23), Vector3.ONE * 0.06))
	if Wire606.on(): Wire606.conduit(_k(), T, x, hp - 0.2); return
	_add(TK.cyl_mesh(6), _tint(), T * _tf(Vector3(x - 0.12, 2.2, 0.06), Vector3(0.05, 2.2, 0.05)), Color(0.12, 0.12, 0.13))
	_add(TK.cyl_mesh(6), _tint(), T * _tf(Vector3(x + 0.7, hp - 0.2, 0.06), Vector3(0.05, 1.3, 0.05), Vector3(0, 0, PI / 2)), Color(0.12, 0.12, 0.13))

static func _notice(T: Transform3D, later: Array) -> void:
	var x := _rng.randf_range(-0.6, 0.6); T = G936.aside(T, x)
	var roll := []      # each note: sideways, turn
	for i in 4: roll.append([_rng.randf_range(-0.05, 0.05), _rng.randf_range(-0.12, 0.12)])
	var hang := _hang_notice.bind(T, x, roll, L272.drop)
	if G935.ON: later.append(hang)
	else: hang.call()

static func _hang_notice(T: Transform3D, x0: float, roll: Array, drop: bool) -> void:
	L272.drop = drop
	var x := x0 if drop else G935.board_x(T, x0, G960.at if G960.ON else _placed, _space)
	if is_nan(x): return
	if Trim530.on(): Trim530.board(_k(), T, x)
	else:
		_add(TK.box_mesh(), TK.mat("wood_dark"), T * _tf(Vector3(x, 1.6, 0.03), Vector3(0.9, 0.7, 0.05)), Color.WHITE, true)
	var cols := [Color(0.96, 0.9, 0.7), Color(0.95, 0.6, 0.45), Color(0.6, 0.82, 0.85)]
	for i in 4:
		var c: Color = cols[(i + int(absf(x0 * 10.0))) % 3]
		var at := _tf(Vector3(x + G935.note_x(i % 2, roll[i][0]), 1.7 - (i / 2) * 0.3, 0.07), Vector3.ONE if Trim530.on() else Vector3(0.24, 0.26, 0.01), Vector3(0, 0, roll[i][1]))
		_add(Trim530.paper() if Trim530.on() else TK.box_mesh(), _tint(), T * at, c)

## a low kerb strip along the wall foot, painted in hazard or soft pastel
static func _kerb(T: Transform3D) -> void:
	var c := Color(0.95, 0.78, 0.2) if _rng.randf() < 0.35 else Color(0.62, 0.6, 0.58)
	if _cat == "plaza" and _rng.randf() < 0.4: c = Color(0.78, 0.55, 0.42)
	if Wire606.on(): Wire606.kerb(_k(), T, c, c.r > 0.9); return
	_add(TK.box_mesh(), _tint(), T * _tf(Vector3(0, 0.05, 0.14), Vector3(1.4, 0.1, 0.28)), c)
	_add(TK.box_mesh(), _tint(), T * _tf(Vector3(0, 0.103, 0.14), Vector3(1.4, 0.012, 0.28)), c.lightened(0.25))
	if c.r > 0.9:
		for k in 3: _add(TK.box_mesh(), _tint(), T * _tf(Vector3(-0.45 + k * 0.45, 0.108, 0.14), Vector3(0.18, 0.01, 0.28), Vector3(0, 0.5, 0)), Color(0.1, 0.1, 0.1))

# ---- furniture and cargo against walls (small colliders, only where the spot is free)
static func _bench(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	if not _free(wp + n * 0.45 + Vector3(0, 0.5, 0), Vector3(0.9, 0.38, 0.32), atan2(n.x, n.z)) or not _open_out(wp, n): return false
	var wood := TK.mat("wood")
	if Trim530.on(): Trim530.bench(_k(), T)
	else:
		for k in 4: _add(TK.box_mesh(), wood, T * _tf(Vector3(0, 0.46, 0.2 + k * 0.1), Vector3(1.7, 0.05, 0.08)), Color.WHITE, true)
		for k in 3: _add(TK.box_mesh(), wood, T * _tf(Vector3(0, 0.72 + k * 0.12, 0.08), Vector3(1.7, 0.08, 0.04), Vector3(-0.12, 0, 0)))
		for s in [-1, 1]:
			_add(TK.box_mesh(), TK.mat("iron"), T * _tf(Vector3(s * 0.78, 0.22, 0.34), Vector3(0.06, 0.44, 0.5)))
			_add(TK.box_mesh(), TK.mat("iron"), T * _tf(Vector3(s * 0.78, 0.6, 0.08), Vector3(0.06, 0.8, 0.06)))
	_solid(wp + n * 0.35 + Vector3(0, 0.45, 0), Vector3(1.8, 0.9, 0.6), T.basis)
	return true

static func _planter(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	if not _free(wp + n * 0.6 + Vector3(0, 0.5, 0), Vector3(0.9, 0.38, 0.5), atan2(n.x, n.z)) or not _open_out(wp, n): return false
	var tcol := Color(0.78, 0.42, 0.3) if _rng.randf() < 0.5 else Color(0.22, 0.52, 0.55)
	if Trim530.on(): Trim530.planter(_k(), T, tcol)
	else:
		_add(TK.box_mesh(), _tint(), T * _tf(Vector3(0, 0.3, 0.5), Vector3(1.7, 0.6, 0.7)), tcol, true)
		_add(TK.box_mesh(), _tint(), T * _tf(Vector3(0, 0.62, 0.5), Vector3(1.8, 0.07, 0.8)), tcol.darkened(0.25))
		_add(TK.box_mesh(), _tint(), T * _tf(Vector3(0, 0.6, 0.5), Vector3(1.6, 0.06, 0.6)), Color(0.28, 0.2, 0.13))
	for i in 7:
		var u := _rng.randf_range(-0.75, 0.75); var v := _rng.randf_range(0.3, 0.7)
		var sz := _rng.randf_range(0.28, 0.5)
		_add(TK.sphere_mesh(), TK.mat("leaf" if i % 2 else "leaf_dark"), T * _tf(Vector3(u, 0.85 + sz * 0.15 + H565.drop(sz), v), Vector3(sz, sz * 0.9, sz)))
		if i % 2 == 0: _add(TK.sphere_mesh(), _tint(), T * _tf(Vector3(u + 0.05, 1.05 + sz * 0.1 + H565.drop(sz), v + 0.05), Vector3.ONE * 0.13), [Color(1, 0.5, 0.6), Color(1, 0.82, 0.25), Color(0.85, 0.5, 0.95)][i % 3])
	_solid(wp + n * 0.5 + Vector3(0, 0.35, 0), Vector3(1.8, 0.7, 0.8), T.basis)
	return true

static func _bin(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	if not _free(wp + n * 0.4 + Vector3(0, 0.55, 0), Vector3(0.3, 0.45, 0.3), 0.0) or not _open_out(wp, n): return false
	if Trim530.on(): Trim530.bin(_k(), T)
	else:
		_add(TK.cyl_mesh(10), _metal_tint(), T * _tf(Vector3(0, 0.45, 0.4), Vector3(0.55, 0.9, 0.55)), Color(0.28, 0.42, 0.4), true)
		_add(TK.cyl_mesh(10), _metal_tint(), T * _tf(Vector3(0, 0.93, 0.4), Vector3(0.6, 0.07, 0.6)), Color(0.2, 0.3, 0.3))
		_add(TK.box_mesh(), _tint(), T * _tf(Vector3(0, 0.6, 0.675), Vector3(0.3, 0.12, 0.02)), Color(0.05, 0.05, 0.05))
	_solid(wp + n * 0.4 + Vector3(0, 0.45, 0), Vector3(0.6, 0.9, 0.6), T.basis)
	return true

## crates stacked against a wall, roped under a cargo net
static func _net_stack(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	if not _free(wp + n * 0.7 + Vector3(0, 0.9, 0), Vector3(0.7, 0.8, 0.6), atan2(n.x, n.z)) or not _open_out(wp, n): return false
	var wood := TK.mat("wood")
	if Trim530.on(): Trim530.net_stack(_k(), T)
	else:
		_add(TK.box_mesh(), wood, T * _tf(Vector3(-0.4, 0.4, 0.55), Vector3(0.8, 0.8, 0.8), Vector3(0, 0.05, 0)), Color.WHITE, true)
		_add(TK.box_mesh(), TK.mat("wood_dark"), T * _tf(Vector3(0.42, 0.4, 0.55), Vector3(0.8, 0.8, 0.8), Vector3(0, -0.04, 0)), Color.WHITE, true)
		_add(TK.box_mesh(), wood, T * _tf(Vector3(0.0, 1.15, 0.55), Vector3(0.9, 0.7, 0.8), Vector3(0, 0.1, 0)), Color.WHITE, true)
		var rope := TK.mat("rope")
		# the net: a lattice of thin ropes laid over the front face and the top
		for i in 6: _add(TK.box_mesh(), rope, T * _tf(Vector3(-0.7 + i * 0.28, 0.75, 0.96), Vector3(0.03, 1.5, 0.03)))
		for j in 5: _add(TK.box_mesh(), rope, T * _tf(Vector3(0, 0.2 + j * 0.28, 0.965), Vector3(1.6, 0.03, 0.03)))
		for i in 5: _add(TK.box_mesh(), rope, T * _tf(Vector3(-0.55 + i * 0.28, 1.515, 0.55), Vector3(0.03, 0.03, 0.8)))
	_add(TK.sphere_mesh(), TK.mat("iron"), T * _tf(Vector3(-0.8, 0.05, 0.97), Vector3.ONE * 0.1))
	_add(TK.sphere_mesh(), TK.mat("iron"), T * _tf(Vector3(0.8, 0.05, 0.97), Vector3.ONE * 0.1))
	_solid(wp + n * 0.55 + Vector3(0, 0.75, 0) + T.basis.x * 0.0, Vector3(1.8, 1.5, 0.95), T.basis)
	return true

## a pile of crates under a sagging tarp, tied down with rope
static func _tarp_pile(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	if not _free(wp + n * 0.7 + Vector3(0, 0.7, 0), Vector3(0.8, 0.6, 0.65), atan2(n.x, n.z)) or not _open_out(wp, n): return false
	var tc: Color = [Color(0.2, 0.5, 0.6), Color(0.75, 0.55, 0.22), Color(0.3, 0.42, 0.28), Color(0.68, 0.3, 0.25)][_rng.randi() % 4]
	if Trim530.on(): Trim530.tarp(_k(), T, tc)
	else:
		_add(TK.box_mesh(), _tint(), T * _tf(Vector3(0, 0.45, 0.62), Vector3(1.5, 0.9, 1.0)), tc, true)
		_add(TK.sphere_mesh(), _tint(), T * _tf(Vector3(0, 0.95, 0.62), Vector3(1.7, 0.55, 1.15)), tc.lightened(0.08), true)
		_add(TK.sphere_mesh(), _tint(), T * _tf(Vector3(-0.35, 0.78, 1.0), Vector3(0.7, 0.7, 0.4)), tc.darkened(0.12))
		for s in [-1, 1]: _add(TK.box_mesh(), TK.mat("rope"), T * _tf(Vector3(s * 0.45, 0.62, 1.13), Vector3(0.04, 1.0, 0.04), Vector3(0, 0, s * 0.1)))
		_add(TK.box_mesh(), TK.mat("rope"), T * _tf(Vector3(0, 0.1, 1.13), Vector3(1.3, 0.04, 0.04)))
	_solid(wp + n * 0.62 + Vector3(0, 0.6, 0), Vector3(1.7, 1.2, 1.1), T.basis)
	return true

static func _barrels(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	if not _free(wp + n * 0.5 + Vector3(0, 0.5, 0), Vector3(0.8, 0.45, 0.5), atan2(n.x, n.z)) or not _open_out(wp, n): return false
	for i in 2:
		var o := Vector3(i * 0.85 - 0.4, 0, 0.45 + 0.1 * i)
		var c := Color(0.22, 0.5, 0.58) if (i + int(absf(wp.x))) % 2 == 0 else Color(0.8, 0.38, 0.22)
		if Trim530.on(): Trim530.barrel(_k(), T * _tf(o), c); continue
		_add(TK.cyl_mesh(12), _metal_tint(), T * _tf(o + Vector3(0, 0.45, 0), Vector3(0.74, 0.9, 0.74)), c, true)
		for y in [0.18, 0.72]: _add(TK.cyl_mesh(12), _metal_tint(), T * _tf(o + Vector3(0, y, 0), Vector3(0.77, 0.07, 0.77)), c.darkened(0.3))
		_add(TK.cyl_mesh(12), TK.mat("iron"), T * _tf(o + Vector3(0, 0.91, 0), Vector3(0.66, 0.03, 0.66)))
	_solid(wp + n * 0.5 + Vector3(0, 0.45, 0), Vector3(1.7, 0.9, 0.9), T.basis)
	return true

# ---- floor furniture
## true when a wall stands within 2.4 m: standing props only line up beside walls, never in the open floor
static func _by_wall(p: Vector3) -> bool:
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var w := _ray(p + Vector3(0, 0.9, 0), p + Vector3(0, 0.9, 0) + d * 2.4)
		if not w.is_empty() and absf(w.normal.y) <= 0.2: return true
	return false

static func _lamp_post(p: Vector3) -> bool:
	if not _by_wall(p): return false
	if not _free(p + Vector3(0, 1.5, 0), Vector3(0.3, 1.4, 0.3), 0.0): return false
	var T := Transform3D(Basis(), p)
	if Trim530.on(): Trim530.lamp_post(_k(), T)
	else:
		_add(TK.cyl_mesh(8), TK.mat("iron"), T * _tf(Vector3(0, 0.15, 0), Vector3(0.4, 0.3, 0.4)), Color.WHITE, true)
		_add(TK.cyl_mesh(8), TK.mat("iron"), T * _tf(Vector3(0, 1.7, 0), Vector3(0.1, 3.0, 0.1)), Color.WHITE, true)
	_add(TK.cyl_mesh(8), TK.mat("brass"), T * _tf(Vector3(0, 0.4, 0), Vector3(0.18, 0.1, 0.18)))
	if not Trim530.on(): _add(TK.box_mesh(), TK.mat("iron"), T * _tf(Vector3(0.2, 3.05, 0), Vector3(0.4, 0.05, 0.05)))
	if Wire606.on(): Wire606.lantern(_k(), T * _tf(Vector3(0.38, 2.88, 0)))
	else: _add(TK.sphere_mesh(), TK.mat("lantern"), T * _tf(Vector3(0.38, 2.88, 0), Vector3(0.3, 0.36, 0.3)))
	if not Trim530.on(): _add(TK.cone_mesh(), TK.mat("iron"), T * _tf(Vector3(0.38, 3.12, 0), Vector3(0.38, 0.16, 0.38)))
	_add(_flat(), _decal("blot"), T * _tf(Vector3(0.3, 0.035, 0), Vector3(3.4, 1, 3.4)), Color(1.0, 0.8, 0.45, 0.16))
	_solid(p + Vector3(0, 1.0, 0), Vector3(0.3, 2.0, 0.3))
	return true

static func _bollard(p: Vector3, tall: bool) -> bool:
	if not tall and not _by_wall(p): return false
	if not _free(p + Vector3(0, 0.55, 0), Vector3(0.22, 0.4, 0.22), 0.0): return false
	var T := Transform3D(Basis(), p)
	var c := Color(0.25, 0.28, 0.32) if _cat == "docks" else Color(0.6, 0.58, 0.55)
	var hh := 0.8 if tall else 0.7
	if Trim530.on(): Trim530.bollard(_k(), T, hh, c, tall)
	else:
		_add(TK.cyl_mesh(10), _metal_tint(), T * _tf(Vector3(0, hh / 2, 0), Vector3(0.28, hh, 0.28)), c, true)
		_add(TK.sphere_mesh(), _metal_tint(), T * _tf(Vector3(0, hh, 0), Vector3(0.3, 0.2, 0.3)), c.lightened(0.1))
		_add(TK.cyl_mesh(10), _tint(), T * _tf(Vector3(0, hh * 0.65, 0), Vector3(0.3, 0.1, 0.3)), Color(0.96, 0.78, 0.18))
		_add(TK.cyl_mesh(10), _tint(), T * _tf(Vector3(0, hh * 0.45, 0), Vector3(0.3, 0.06, 0.3)), Color(0.12, 0.12, 0.12))
		if tall:   # a rope loop thrown over the head
			_add(_torus(0.14, 0.2), TK.mat("rope"), T * _tf(Vector3(0, hh * 0.9, 0), Vector3(1, 1, 1)))
	_solid(p + Vector3(0, 0.4, 0), Vector3(0.3, 0.8, 0.3))
	return true

# ---- pier edge pieces (T at the floor, +z toward the deck)
static func _cleat(T: Transform3D) -> void:
	var m := TK.mat("iron")
	if Trim530.on(): Trim530.cleat(_k(), T)
	else:
		_add(TK.box_mesh(), m, T * _tf(Vector3(0, 0.12, 0), Vector3(0.5, 0.06, 0.18), Vector3(0, 0.3, 0)))
		_add(TK.box_mesh(), m, T * _tf(Vector3(0, 0.05, 0), Vector3(0.16, 0.1, 0.16), Vector3(0, 0.3, 0)))
		_add(TK.sphere_mesh(), m, T * _tf(Vector3(-0.19, 0.14, 0.02), Vector3(0.12, 0.1, 0.12)))
		_add(TK.sphere_mesh(), m, T * _tf(Vector3(0.19, 0.14, -0.04), Vector3(0.12, 0.1, 0.12)))
	if _rng.randf() < 0.4:   # a rope end wound on it
		if Trim530.on(): Trim530.hank(_k(), T * _tf(Vector3(0, 0.16, 0), Vector3(1.5, 1.2, 0.8), Vector3(0, 0.3, 0)))
		else: _add(_torus(0.04, 0.09), TK.mat("rope"), T * _tf(Vector3(0, 0.16, 0), Vector3(1.5, 1.2, 0.8), Vector3(0, 0.3, 0)))

static func _coil(T: Transform3D) -> void:
	var rope := TK.mat("rope")
	var c := Color(0.85, 0.75, 0.6) if _rng.randf() < 0.6 else Color(0.9, 0.55, 0.3)
	if Trim530.on(): Trim530.coil(_k(), T, c); return
	for k in 3: _add(_torus(0.2 - k * 0.02, 0.34 - k * 0.02), _tint(), T * _tf(Vector3(0, 0.05 + k * 0.07, 0.4), Vector3.ONE), c.darkened(k * 0.08))
	_add(_torus(0.04, 0.08), _tint(), T * _tf(Vector3(0.35, 0.05, 0.62), Vector3(1.2, 1, 0.9), Vector3(0, 0.6, 0)), c)
	_add(TK.box_mesh(), rope, T * _tf(Vector3(0.45, 0.04, 0.8), Vector3(0.6, 0.04, 0.04), Vector3(0, 0.5, 0)))

static func _life_ring(T: Transform3D) -> void:
	# fix129: a real node (not batched pieces) so cam92/cam98 can hide it when the lens is on it (name has "lifering")
	if OS.get_cmdline_user_args().has("--no-fix129"): _life_ring_batched(T); return
	var n := Node3D.new(); n.name = "lifering_%d" % _n
	_root.add_child(n)
	n.global_transform = T
	var B := Basis(Vector3.RIGHT, PI / 2)
	_piece(n, TK.box_mesh(), TK.mat("iron"), _tf(Vector3(0, 1.02, 0.03), Vector3(0.12, 0.05, 0.05)))
	if Trim530.on(): _piece(n, Trim530.life_ring(), _tint(), _tf(Vector3(0, 0.82, 0.1)))
	else: _piece(n, _torus(0.12, 0.3), _flat_mat(Color(0.96, 0.94, 0.9)), Transform3D(B, Vector3(0, 0.82, 0.1)))
	for k in (4 if not Trim530.on() else 0):
		var a := k * PI / 2
		_piece(n, TK.box_mesh(), _flat_mat(Color(0.9, 0.2, 0.15)), _tf(Vector3(cos(a) * 0.21, 0.82 + sin(a) * 0.21, 0.1), Vector3(0.1, 0.1, 0.12), Vector3(0, 0, a)))
	_piece(n, TK.cyl_mesh(5), TK.mat("rope"), _tf(Vector3(0, 0.55, 0.1), Vector3(0.015, 0.4, 0.015)))

static func _piece(parent: Node3D, mesh: Mesh, mat: Material, xf: Transform3D) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat; mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

static func _flat_mat(c: Color) -> Material:
	var k := "flat" + c.to_html()
	if not _mats.has(k):
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.9
		_mats[k] = m
	return _mats[k]

static func _life_ring_batched(T: Transform3D) -> void:
	# a ring standing on the rail, face out of the wall plane (torus axis along +z)
	var B := Basis(Vector3.RIGHT, PI / 2)
	_add(TK.box_mesh(), TK.mat("iron"), T * _tf(Vector3(0, 1.02, 0.03), Vector3(0.12, 0.05, 0.05)))
	_add(_torus(0.12, 0.3), _tint(), Transform3D(T.basis * B, T * Vector3(0, 0.82, 0.1)), Color(0.96, 0.94, 0.9))
	for k in 4:
		var a := k * PI / 2
		_add(TK.box_mesh(), _tint(), T * _tf(Vector3(cos(a) * 0.21, 0.82 + sin(a) * 0.21, 0.1), Vector3(0.1, 0.1, 0.12), Vector3(0, 0, a)), Color(0.9, 0.2, 0.15))
	_add(TK.cyl_mesh(5), TK.mat("rope"), T * _tf(Vector3(0, 0.55, 0.1), Vector3(0.015, 0.4, 0.015)))

## salt-white caps on the rail posts and a coil of rope hung over the rail
static func _rail_dressing(T: Transform3D, thin := false) -> void:
	var hung := T * _tf(Vector3(_rng.randf_range(-0.3, 0.3), 0.85 + (Air582.HANK_Y if thin else 0.0), 0.07), Vector3(1.0, 1.0, 1.0), Vector3(PI / 2, 0, 0))
	if Trim530.on(): Trim530.hank(_k(), hung)
	else: _add(_torus(0.04, 0.1), TK.mat("rope"), hung)
	if not thin: _add(_hang(), _decal("tide"), T * _tf(Vector3(0, 0.55, 0.03), Vector3(1.6, 0.5, 1)), Color(0.9, 0.92, 0.9, 0.3))
	if thin: T.origin += T.basis * Vector3(0, Air582.PLATE_Y, -0.03)
	if Wire606.on(): Wire606.plate(_k(), T * _tf(Vector3(0, 0.46, 0.03))); return
	_add(TK.box_mesh(), _tint(), T * _tf(Vector3(0, 0.46, 0.03), Vector3(0.6, 0.18, 0.01)), Color(0.95, 0.78, 0.2))
	for k in 3: _add(TK.box_mesh(), _tint(), T * _tf(Vector3(-0.18 + k * 0.18, 0.46, 0.04), Vector3(0.08, 0.2, 0.01), Vector3(0, 0, 0.5)), Color(0.1, 0.1, 0.1))
	if thin:      # open rail: its back shows too
		for k in 3: _add(TK.box_mesh(), _tint(), T * _tf(Vector3(-0.18 + k * 0.18, 0.46, 0.02), Vector3(0.08, 0.2, 0.01), Vector3(0, 0, 0.5)), Color(0.1, 0.1, 0.1))

# ------------------------------------------------------------------ light
## a few slanting sun shafts where light slips between the buildings (soft additive quads, no lights)
static func _sun_shafts(L: Node3D) -> void:
	var sun: DirectionalLight3D = null
	for d: DirectionalLight3D in L.get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		sun = d; break
	if sun == null: return
	var up := (sun.global_transform.basis.z).normalized()
	if up.y < 0.2: return
	var mat := _shaft_mat()
	var spots := [[PLAZA, 2], [Rect2(58, 12, 110, 38), 3]]
	for sp in spots:
		var r: Rect2 = sp[0]
		var cap := 1 if Device.phone() else int(sp[1])
		var n := 0
		for i in 90:
			if n >= cap: break
			var p := Vector3(_rng.randf_range(r.position.x, r.end.x), 0.0, _rng.randf_range(r.position.y, r.end.y))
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

## two warm omni lights on PC (no shadows): the plaza's west-side lamps and the docks' Pier A corner
static func _lights(L: Node3D) -> void:
	if Device.phone(): return
	for s in [[Vector3(-16, 2.8, 30), Color(1.0, 0.78, 0.5)], [Vector3(64, 2.8, 24), Color(1.0, 0.8, 0.55)]]:
		var o := OmniLight3D.new(); o.position = s[0]; o.light_color = s[1]; o.light_energy = 0.9; o.omni_range = 9.0
		o.shadow_enabled = false; o.name = "L64Light"
		_root.add_child(o)
