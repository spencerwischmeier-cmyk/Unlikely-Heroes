extends RefCounted
## look46 (built by areas/y_zlook46.gd, final coordinates, after the terrace and gardens look passes): the Market
## Terrace and the Roof Gardens as a lived-in district. Nothing the player stands on is moved; the pass looks at the
## finished level with physics rays and drops dressing where it fits:
##   - bare walls: rain streaks, grime at the wall foot, drainpipes with rust runs, patched posters, ivy,
##     hanging flower pots and wall lanterns
##   - floors: oil and soot blots on the market paving, moss and soil blots in the gardens
##   - clutter against walls (only where a shape query says the spot is free): crates, barrels and sacks in the
##     market, pot towers, soil sacks, a barrow and a watering can in the gardens, vents, a tank, a chimney and an
##     aerial on the shop-house roofs (small colliders, wall-hugging)
##   - every stall's awning strung with goods (chillies, garlic, dried fish, copper pans, herbs) and a chalk slate
##   - a few soft sun shafts slanting into the lane
## Spots under react44's clusters, near Label3D signs and near doors are left alone. Everything is batched into a few
## MultiMeshes with shared materials; the phone tier gets fewer pieces and no shadows. No instance uniforms.
##   --no-look46   leave it out

const I919 := preload("res://scripts/level/i919/i919.gd")
const TK := preload("res://scripts/level/terrace/tkit.gd")
const W516 := preload("res://scripts/level/wall516/wall516.gd")   # wall516: brick chimneys (PC)
const Leaf := preload("res://scripts/level/leaf502/leaf502.gd")   # leaf502: real leaves in place of the green balls (PC)
const G657 := preload("res://scripts/level/g657/g657.gd")   # g657: soft contact shade on the wall behind flat pieces (PC)
const Trim := preload("res://scripts/level/look_trim.gd")
const Device := preload("res://scripts/device.gd")
const React := preload("res://scripts/level/areas/x_react44.gd")
const Market547 := preload("res://scripts/level/trim530/market547.gd")
const Fix161 := preload("res://scripts/level/look46/fix161.gd")

## [name, player position, look-at point, camera pitch]; a 5th element = a free camera at that position
const SPOTS := [
	["stalls", Vector3(-62.0, 0.1, 36.5), Vector3(-66, 2.0, 30), 0.05],
	["houses", Vector3(-70.5, 0.1, 34.0), Vector3(-74, 3.0, 24), 0.12],
	["bazaar", Vector3(-82.0, 0.1, 40.0), Vector3(-100, 1.0, 46), -0.08],
	["cliff", Vector3(-100.0, 0.1, 38.0), Vector3(-106, 3.0, 24), 0.1],
	["roofs", Vector3(-64.0, 7.3, 22.5), Vector3(-72, 7.5, 21.5), 0.0, Vector3(-52.0, 12.0, 34.0)],
	["lawn", Vector3(-52.5, 8.9, -3.5), Vector3(-68, 9.5, -1), -0.12],
	["dome", Vector3(-58.5, 8.9, -37.5), Vector3(-71.5, 10, -43), -0.08],
]
const TERRACE := Rect2(-113, 17, 60, 42)
const GARDENS := Rect2(-99, -77, 58, 86)
const STEP := 1.4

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
const G990 := preload("res://scripts/level/g990/g990.gd")      # g990: no pots and posters on stairs and machines
const G904 := preload("res://scripts/level/g904/g904.gd")
const L614 := preload("res://scripts/level/load614/load614.gd")
static var _near614 := L614.Near.new()
static var _placed := {}              # kind -> [Vector3]
static var _scale := 1.0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-look46")

# ------------------------------------------------------------------ materials and meshes
static func _tint() -> Material:
	if not _mats.has("tint"):
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.9
		preload("res://scripts/level/g704/g704.gd").std(m)      # g704: its colours as written, on PC too
		_mats["tint"] = m
	return _mats["tint"]

## wet, shiny dark: oil, tar, water
static func _gloss() -> Material:
	if not _mats.has("gloss"):
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.35; m.metallic = 0.1
		preload("res://scripts/level/g704/g704.gd").std(m)      # g704: its colours as written, on PC too
		_mats["gloss"] = m
	return _mats["gloss"]

static func _stain(kind: String) -> Material:
	if _mats.has(kind): return _mats[kind]
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new(); nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; nz.frequency = 0.06 if kind == "blot" else 0.2
	nz.seed = 46 if kind == "blot" else 47
	for y in s:
		for x in s:
			var a := 0.0
			if kind == "blot":
				var d := Vector2(x - s / 2.0, y - s / 2.0).length() / (s / 2.0)
				a = clampf((1.0 - d) * 2.2 + nz.get_noise_2d(x, y) * 1.1 - 0.25, 0.0, 1.0)
			else:
				# a rain streak: runs from the top edge, dripping down in uneven fingers, darkest at the top
				var col := 0.55 + 0.45 * nz.get_noise_2d(x * 3.0, 3.0)
				var fade := clampf(1.0 - (y / float(s)) * (0.9 + 0.5 * (1.0 - col)), 0.0, 1.0)
				var edge := clampf(1.0 - absf(x - s / 2.0) / (s / 2.0 * (0.35 + 0.65 * col)), 0.0, 1.0)
				a = fade * fade * edge * (0.7 + 0.3 * nz.get_noise_2d(x, y))
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	var hd = preload("res://scripts/level/stain504/stain504.gd").tex("look46", kind)     # stain504: the same mask, sharp
	m.albedo_texture = hd if hd != null else ImageTexture.create_from_image(img)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	m.render_priority = 2
	_mats[kind] = m
	return m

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
	m.albedo_texture = preload("res://scripts/level/g964/g964.gd").ray(t); m.vertex_color_use_as_albedo = true      # g964: soft ends too (PC)
	_mats["shaft"] = m
	return m

## a unit quad whose top edge sits at the origin (hangs down), facing +z
static func _hang() -> Mesh:
	if not _meshes.has("hang"):
		var q := QuadMesh.new(); q.size = Vector2(1, 1); q.center_offset = Vector3(0, -0.5, 0); _meshes["hang"] = q
	return _meshes["hang"]

static func _quad() -> Mesh:
	if not _meshes.has("quad"):
		var q := QuadMesh.new(); q.size = Vector2(1, 1); _meshes["quad"] = q
	return _meshes["quad"]

static func _flat() -> Mesh:
	if not _meshes.has("flat"):
		var q := PlaneMesh.new(); q.size = Vector2(1, 1); _meshes["flat"] = q
	return _meshes["flat"]

## a chilli / garlic tail: a cone hanging point-down
static func _drop() -> Mesh:
	if not _meshes.has("drop"):
		var c := CylinderMesh.new(); c.top_radius = 0.5; c.bottom_radius = 0.0; c.height = 1.0; c.radial_segments = 6; c.rings = 1
		_meshes["drop"] = c
	return _meshes["drop"]

# ------------------------------------------------------------------ batching
static func _add(mesh: Mesh, mat: Material, xf: Transform3D, col := Color.WHITE, shadow := false) -> void:
	if Market547.take(mesh, mat, xf, col, shadow): return      # market547: put up once its wall is found
	if G904.on_steps(xf.origin): return      # g904: nothing grows out of a stair
	var key := "%d_%d" % [mesh.get_instance_id(), mat.get_instance_id()]
	if not _b.has(key): _b[key] = { mesh = mesh, mat = mat, xf = [], col = [], shadow = shadow }
	var d: Dictionary = _b[key]
	d.xf.append(xf); d.col.append(col)
	_n += 1

## market547: what its finished pieces are drawn with
static func _k() -> Dictionary:
	return { add = _add, tint = _tint() }

static func _flush(parent: Node3D) -> int:
	var batches := 0
	for key in _b:
		var d: Dictionary = _b[key]
		var kind := str(_mats.find_key(d.mat)); I919.floors(kind, d, _ray)      # i919: no stain without floor under it
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
		mm.mesh = d.mesh; mm.instance_count = d.xf.size()
		for i in d.xf.size():
			mm.set_instance_transform(i, d.xf[i]); mm.set_instance_color(i, d.col[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = d.mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 110.0; mi.visibility_range_end_margin = 8.0
		Trim.tune(mi, false)
		parent.add_child(mi)
		batches += 1
	_b.clear()
	return batches

static func _tf(pos: Vector3, size := Vector3.ONE, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos)

static func _solid(pos: Vector3, size: Vector3, basis := Basis()) -> void:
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

static func _hash(p: Vector3) -> float:
	return fposmod(sin(p.dot(Vector3(12.9898, 78.233, 37.719))) * 43758.5453, 1.0)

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

# ------------------------------------------------------------------ build
static func build(L: Node3D) -> void:
	if L.get_world_3d() == null: return
	_space = L.get_world_3d().direct_space_state
	var t0 := Time.get_ticks_msec()
	_box = BoxShape3D.new(); _b.clear(); _n = 0; _placed.clear()
	_scale = 0.6 if Device.phone() else 1.0
	_rng.seed = 4646
	_root = Node3D.new(); _root.name = "Look46"; L.add_child(_root)
	# no-go spots: react44's clusters (their knockable props own those spots) and the shop signs
	_keep.clear(); _labels.clear()
	for cl in React.plan():
		var c: Vector3 = cl[0]
		if TERRACE.has_point(Vector2(c.x, c.z)) or GARDENS.has_point(Vector2(c.x, c.z)): _keep.append([Vector2(c.x, c.z), cl[1] * 0.55])
	_keep.append_array(preload("res://scripts/level/look46/fix157.gd").keep())   # fix157: the Rooftop Run's ledge stays clear
	var stalls: Array = []
	for l: Label3D in L.find_children("*", "Label3D", true, false):
		_labels.append(l.global_position)
		if l.font_size == 56 and absf(l.pixel_size - 0.005) < 0.0001 and TERRACE.has_point(Vector2(l.global_position.x, l.global_position.z)):
			stalls.append(l)
	var terrace := _scan(TERRACE, -1.0, 16.0)
	var gardens := _scan(GARDENS, 6.0, 26.0)
	Market547.begin()
	_dress(terrace, true)
	_dress(gardens, false)
	for l: Label3D in stalls: _stall_goods(l)
	_sun_shafts(L)
	var n := _n
	if OS.get_cmdline_user_args().has("--look46-dump"): Fix161.dump(_root, _placed)
	var batches := _flush(_root)
	Market547.end(L, _root, [TERRACE, GARDENS])
	if OS.get_cmdline_user_args().has("--look46-stats"):
		print("[look46] terrace %d floor pts %d walls, gardens %d floor pts %d walls, %d stalls, %d pieces in %d batches, %d bodies, %d ms" % [
			terrace.floors.size(), terrace.walls.size(), gardens.floors.size(), gardens.walls.size(), stalls.size(), n, batches,
			_root.find_children("*", "StaticBody3D", true, false).size(), Time.get_ticks_msec() - t0])

# ------------------------------------------------------------------ scan the finished level
## floors: [{p, n}] up-facing surfaces on a grid (several per column); walls: [{p, n, fy, h}] vertical faces next
## to a floor point, h = how tall the face is
static func _scan(r: Rect2, y0: float, y1: float) -> Dictionary:
	var floors: Array = []; var walls: Array = []
	var dirs := [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]
	var x := r.position.x
	while x < r.end.x:
		var z := r.position.y
		while z < r.end.y:
			var from := Vector3(x, y1, z)
			var ex: Array = []
			for k in 4:
				var h := _ray(from, Vector3(x, y0, z), ex)
				if h.is_empty(): break
				ex.append(h.rid)
				from = Vector3(x, h.position.y - 0.05, z)
				var n: Vector3 = h.normal
				if n.y < 0.85: continue
				var p: Vector3 = h.position
				floors.append({p = p, n = n})
				for d: Vector3 in dirs:
					var w := _ray(p + Vector3(0, 1.0, 0), p + Vector3(0, 1.0, 0) + d * 0.8)
					if w.is_empty() or absf(w.normal.y) > 0.2: continue
					var wn: Vector3 = Vector3(w.normal.x, 0, w.normal.z).normalized()
					var hgt := 1.0
					while hgt < 7.0:
						var hh := _ray(Vector3(w.position.x, p.y + hgt + 0.5, w.position.z) + wn * 0.3, Vector3(w.position.x, p.y + hgt + 0.5, w.position.z) - wn * 0.3)
						if hh.is_empty(): break
						hgt += 1.0
					walls.append({p = w.position, n = wn, fy = p.y, h = hgt})
			z += STEP
		x += STEP
	return { floors = floors, walls = walls }

# ------------------------------------------------------------------ dressing
static func _dress(sc: Dictionary, market: bool) -> void:
	var walls: Array = sc.walls
	var floors: Array = sc.floors
	# floor blots
	var want := int((70 if market else 55) * _scale)
	var tries := 0
	while want > 0 and tries < floors.size() * 3 and not floors.is_empty():
		tries += 1
		var f: Dictionary = floors[_rng.randi() % floors.size()]
		var p: Vector3 = f.p
		if _by_label(p, 2.0) or _kept(p) or _near("blot", p, 4.0): continue
		if not _flat_ok(p): continue
		_note("blot", p)
		var sz := _rng.randf_range(1.4, 3.4)
		var oil := market and _rng.randf() < 0.45
		var c: Color
		if market: c = Color(0.1, 0.09, 0.09, 0.5) if oil else Color(0.32, 0.22, 0.14, 0.4)
		else: c = Color(0.2, 0.34, 0.14, 0.5) if _rng.randf() < 0.5 else Color(0.26, 0.18, 0.1, 0.45)
		_add(_flat(), _stain("blot"), Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3(sz, 1, sz * _rng.randf_range(0.6, 1.0))), p + Vector3(0, 0.045, 0)), c)
		want -= 1
	# walls
	var order := range(walls.size())
	if Fix161.on():
		Fix161.shuffle(order, _rng)   # fix161: the old shuffle() used the global RNG, so every run dressed different walls
	else:
		order.shuffle()
	var caps := { pipe = int(14 * _scale), ivy = int((12 if market else 26) * _scale), poster = int((16 if market else 0) * _scale),
		planter = int((10 if market else 8) * _scale), lamp = int((8 if market else 0) * _scale), crate = int((12 if market else 0) * _scale),
		barrel = int((8 if market else 0) * _scale), sack = int(10 * _scale), roof = int((14 if market else 0) * _scale),
		garden = int((0 if market else 16) * _scale), streak = int(70 * _scale), foot = int(55 * _scale) }
	for i in order:
		var w: Dictionary = walls[i]
		var p: Vector3 = w.p; var n: Vector3 = w.n; var fy: float = w.fy; var h: float = w.h
		if h < 1.9 or _by_label(p, 2.2) or _kept(p): continue
		var wp := Vector3(p.x, fy, p.z)
		var T := Transform3D(Basis.looking_at(-n, Vector3.UP), wp)
		var roll := _rng.randf()
		var roof := market and fy > 4.6
		if roof and caps.roof > 0 and roll < 0.35 and not _near("roof", wp, 3.4):
			if _roof_clutter(T, wp, n): caps.roof -= 1; _note("roof", wp); continue
		if caps.pipe > 0 and h >= 3.0 and roll < 0.12 and not _near("pipe", wp, 7.0):
			_pipe(T, minf(h - 0.3, 4.6), market); Market547.let_go(); caps.pipe -= 1; _note("pipe", wp); continue
		if caps.ivy > 0 and roll < (0.3 if market else 0.4) and not _near("ivy", wp, 3.5):
			_ivy(T, minf(h, 4.5), market); caps.ivy -= 1; _note("ivy", wp)
		elif caps.planter > 0 and h >= 2.6 and roll > 0.88 and not _near("planter", wp, 4.5):
			_hang_pot(T); if G990.odd("pot", T, _space): Market547.drop()
			Market547.let_go(); caps.planter -= 1; _note("planter", wp)
		elif caps.lamp > 0 and h >= 2.6 and roll > 0.8 and roll <= 0.88 and not _near("lamp", wp, 5.5):
			_wall_lamp(T); Market547.let_go(); caps.lamp -= 1; _note("lamp", wp)
		elif caps.poster > 0 and roll > 0.5 and roll <= 0.6 and not _near("poster", wp, 3.0):
			_poster(T); if G990.odd("poster", T, _space): Market547.drop()
			Market547.let_go(); caps.poster -= 1; _note("poster", wp)
		elif roll > 0.62 and roll <= 0.8 and not _near("clutter", wp, 3.2) and not _by_label(wp, 3.5):
			var done := false
			if market:
				var k := _rng.randi() % 3
				if k == 0 and caps.crate > 0: done = _crates(T, wp, n); caps.crate -= int(done)
				elif k == 1 and caps.barrel > 0: done = _barrel(T, wp, n); caps.barrel -= int(done)
				elif caps.sack > 0: done = _sacks(T, wp, n); caps.sack -= int(done)
			elif caps.garden > 0:
				done = _garden_clutter(T, wp, n); caps.garden -= int(done)
			if done: _note("clutter", wp)
		# worn paint and stains on any wall that got nothing tall
		if caps.streak > 0 and _rng.randf() < 0.5 and not _near("streak", wp, 1.8):
			var len := _rng.randf_range(1.4, minf(h, 3.6))
			var col := Color(0.2, 0.14, 0.1, 0.5) if market else Color(0.18, 0.26, 0.14, 0.5)
			if _rng.randf() < 0.3: col = Color(0.42, 0.22, 0.1, 0.45)
			Market547.hold(T, [])
			_add(_hang(), _stain("streak"), T * _tf(Vector3(_rng.randf_range(-0.5, 0.5), minf(h, 4.0) - 0.15, 0.016), Vector3(_rng.randf_range(0.5, 1.1), len, 1)), col)
			Market547.let_go()
			caps.streak -= 1; _note("streak", wp)
		if caps.foot > 0 and not _near("foot", wp, 1.5):
			var sw := _rng.randf_range(1.4, 2.6)
			Market547.hold(T, [])
			_add(_hang(), _stain("streak"), T * Transform3D(Basis(Vector3(0, 0, 1), PI) * Basis.from_scale(Vector3(sw, _rng.randf_range(0.6, 1.0), 1)), Vector3(0, 0.0, 0.018)), Color(0.08, 0.07, 0.06, 0.5))
			Market547.let_go()
			caps.foot -= 1; _note("foot", wp)

## true when the floor round p is level (so a blot lies flat and doesn't hang over an edge)
static func _flat_ok(p: Vector3) -> bool:
	for d in [Vector2(1.3, 0), Vector2(-1.3, 0), Vector2(0, 1.3), Vector2(0, -1.3), Vector2(0.9, 0.9), Vector2(-0.9, -0.9)]:
		var h := _ray(Vector3(p.x + d.x, p.y + 0.6, p.z + d.y), Vector3(p.x + d.x, p.y - 0.5, p.z + d.y))
		if h.is_empty() or absf(h.position.y - p.y) > 0.08: return false
	return true

# ---- wall pieces (T: origin on the wall at floor level, +z out of the wall, +y up)
static func _pipe(T: Transform3D, hp: float, market: bool) -> void:
	Market547.hold(T, [Vector2(0, 0.4), Vector2(0, hp * 0.5), Vector2(0, hp - 0.2)])      # market547: laid onto the wall you can see
	var m := TK.mat("iron") if market else TK.mat("brass")
	_add(TK.cyl_mesh(8), m, T * _tf(Vector3(0, hp / 2, 0.14), Vector3(0.13, hp, 0.13)))
	if G657.on() and G657.wall_behind(_ray, T, Vector3(0, hp / 2, 0), 0.13, hp): _add(G657.quad(), G657.mat("panel"), G657.behind(T, Vector3(0, hp / 2, 0), 0.13, hp))
	var y := 0.4
	while y < hp:
		_add(TK.box_mesh(), TK.mat("iron"), T * _tf(Vector3(0, y, 0.07), Vector3(0.07, 0.07, 0.14)))
		_add(TK.cyl_mesh(8), TK.mat("iron"), T * _tf(Vector3(0, y, 0.14), Vector3(0.17, 0.05, 0.17)))
		y += 1.3
	_add(TK.cyl_mesh(8), m, T * _tf(Vector3(0, 0.18, 0.3), Vector3(0.12, 0.34, 0.12), Vector3(PI / 2, 0, 0)))
	_add(_hang(), _stain("streak"), T * _tf(Vector3(0.0, hp * 0.8, 0.026), Vector3(0.5, hp * 0.8, 1)), Color(0.45, 0.22, 0.08, 0.5))
	_add(_flat(), _stain("blot"), T * _tf(Vector3(0, 0.04, 0.5), Vector3(1.0, 1, 1.0)), Color(0.15, 0.12, 0.1, 0.4))

static func _ivy(T: Transform3D, hi: float, market: bool) -> void:
	Leaf.note("house_ivy", T * Vector3(0, 1.2, 0), T.basis.z)
	var lf := Leaf.on()
	var nlf := _rng.randi_range(8, 13)
	var top := _rng.randf_range(1.4, minf(hi, 3.8))
	var cx := _rng.randf_range(-0.4, 0.4)
	for i in nlf:
		var u := _rng.randf()
		var y := 0.1 + u * u * top
		var x := cx + _rng.randf_range(-0.55, 0.55) * (1.1 - u * 0.6)
		var s := _rng.randf_range(0.28, 0.5) * (1.0 - u * 0.3)
		var m := TK.mat(["leaf", "leaf_dark", "moss"][_rng.randi() % 3])
		var roll := _rng.randf() * 3.0
		var bloom_col: Color = [Color(1, 0.8, 0.3), Color(1, 0.5, 0.6), Color(0.98, 0.95, 0.9)][_rng.randi() % 3] if i % 5 == 0 else Color.WHITE
		if not lf:
			_add(TK.sphere_mesh(), m, T * _tf(Vector3(x, y, 0.1 + s * 0.2), Vector3(s * 1.3, s, s * 0.5), Vector3(0, 0, roll)))
			if i % 5 == 0: _add(TK.sphere_mesh(), _tint(), T * _tf(Vector3(x + 0.1, y + 0.05, 0.2 + s * 0.2), Vector3.ONE * 0.1), bloom_col)
			continue
		# leaf502: a clump past the wall's edge hung in the air: pull it in towards the stem until there is wall behind it
		var z := _wall_z(T, x, y)
		if is_nan(z): x = (x + cx) * 0.5; z = _wall_z(T, x, y)
		if is_nan(z): x = cx; z = _wall_z(T, x, y)
		if is_nan(z): x = 0.0; z = _wall_z(T, x, y)
		if is_nan(z): continue
		_add(Leaf.pad(i), Leaf.shaded(m), T * _tf(Vector3(x, y, z + 0.02 + s * 0.2), Vector3(s * 1.3, s, s * 0.5), Vector3(0, 0, roll * 0.3 - 0.45)))
		if G657.on() and G657.wall_behind(_ray, T, Vector3(x, y, z), s * 1.3, s): _add(G657.quad(), G657.mat("leaf"), G657.behind(T, Vector3(x, y, z), s * 1.3, s, roll * 0.3 - 0.45))
		if i % 5 == 0: _add(Leaf.bloom(), _tint(), T * _tf(Vector3(x + 0.1, y + 0.05, z + 0.12 + s * 0.2), Vector3.ONE * 0.13), bloom_col)
	# a vine line up the wall under the leaves
	var lean := _rng.randf_range(-0.12, 0.12)
	var sz := 0.0
	if lf:
		sz = _wall_z(T, cx, top * 0.5)
		if is_nan(sz): cx = 0.0; sz = _wall_z(T, cx, top * 0.5)
		if is_nan(sz) or is_nan(_wall_z(T, cx, top * 0.95)): return
	_add(TK.cyl_mesh(5), TK.mat("wood_dark"), T * _tf(Vector3(cx, top * 0.5, sz + (0.02 if lf else 0.05)), Vector3(0.03, top, 0.03), Vector3(0, 0, lean)))

## leaf502: how far out the wall's face is at (x, y) of the frame T, NAN where there is no wall to grow on
static func _wall_z(T: Transform3D, x: float, y: float) -> float:
	var hit := _ray(T * Vector3(x, y, 0.5), T * Vector3(x, y, -0.45))
	if hit.is_empty(): return NAN
	return (T.affine_inverse() * (hit.position as Vector3)).z

static func _poster(T: Transform3D) -> void:
	var y := _rng.randf_range(1.35, 2.1); var x := _rng.randf_range(-0.7, 0.7)
	var w := _rng.randf_range(0.4, 0.7); var h := _rng.randf_range(0.55, 0.95)
	var rz := _rng.randf_range(-0.12, 0.12)
	var cols := [Color(0.96, 0.9, 0.7), Color(0.95, 0.55, 0.4), Color(0.5, 0.78, 0.8), Color(0.98, 0.84, 0.4)]
	var c: Color = cols[_rng.randi() % cols.size()]
	var c2: Color = cols[(_rng.randi() + 1) % cols.size()]
	Market547.hold(T, [Vector2(x, y), Vector2(x - w * 0.45, y + h * 0.45), Vector2(x + w * 0.45, y + h * 0.45), Vector2(x - w * 0.45, y - h * 0.45), Vector2(x + w * 0.45, y - h * 0.45)], true)
	var paper := Market547.on()
	_add(Market547.bill() if paper else TK.box_mesh(), _tint(), T * _tf(Vector3(x, y, 0.012), Vector3(w, h, 1.0 if paper else 0.012), Vector3(0, 0, rz)), c)
	# a printed band, a torn patch and tape
	_add(TK.box_mesh(), _tint(), T * _tf(Vector3(x, y + h * 0.28, 0.02), Vector3(w * 0.8, h * 0.18, 0.01), Vector3(0, 0, rz)), c.darkened(0.45))
	_add(Market547.scrap() if paper else TK.box_mesh(), _tint(), T * _tf(Vector3(x + w * (0.05 if paper else 0.2), y - h * (0.1 if paper else 0.28), 0.022), Vector3(w * 0.4, h * 0.3, 1.0 if paper else 0.01), Vector3(0, 0, rz + 0.3)), c2)
	for s in [-1, 1]:
		_add(TK.box_mesh(), _tint(), T * _tf(Vector3(x + s * w * 0.45, y + h * 0.5, 0.02), Vector3(0.1, 0.05, 0.01), Vector3(0, 0, rz + 0.7 * s)), Color(0.9, 0.85, 0.6))

static func _hang_pot(T: Transform3D) -> void:
	Leaf.note("pot", T * Vector3(0, 1.9, 0.46), T.basis.z)
	var y := 2.35
	Market547.hold(T, [Vector2(0, y), Vector2(0, y - 0.3)])
	_add(TK.box_mesh(), TK.mat("iron"), T * _tf(Vector3(0, y, 0.25), Vector3(0.05, 0.05, 0.5)))
	_add(TK.box_mesh(), TK.mat("iron"), T * _tf(Vector3(0, y - 0.2, 0.08), Vector3(0.04, 0.4, 0.04), Vector3(0.0, 0, 0)))
	_add(TK.cyl_mesh(5), TK.mat("rope"), T * _tf(Vector3(0, y - 0.18, 0.46), Vector3(0.02, 0.36, 0.02)))
	_add(TK.cyl_mesh(10), TK.mat("pot"), T * _tf(Vector3(0, y - 0.46, 0.46), Vector3(0.36, 0.26, 0.36)))
	_add(TK.cyl_mesh(10), TK.mat("terracotta"), T * _tf(Vector3(0, y - 0.32, 0.46), Vector3(0.4, 0.05, 0.4)))
	for i in 5:
		var a := i * TAU / 5.0
		var lm := TK.mat("leaf" if i % 2 else "leaf_dark")
		_add(Leaf.dome(i) if Leaf.on() else TK.sphere_mesh(), Leaf.shaded(lm) if Leaf.on() else lm, T * _tf(Vector3(cos(a) * 0.12, y - 0.28, 0.46 + sin(a) * 0.12), Vector3.ONE * 0.22), Color.WHITE)
		_add(Leaf.bloom() if Leaf.on() else TK.sphere_mesh(), _tint(), T * _tf(Vector3(cos(a + 0.5) * 0.14, y - 0.18, 0.46 + sin(a + 0.5) * 0.14), Vector3.ONE * 0.11), [Color(1, 0.45, 0.55), Color(1, 0.82, 0.25), Color(0.75, 0.45, 0.95)][i % 3])
	for i in 3:   # trailing leaves
		_add(Leaf.pad(i) if Leaf.on() else TK.sphere_mesh(), Leaf.shaded(TK.mat("leaf")) if Leaf.on() else TK.mat("leaf"), T * _tf(Vector3((i - 1) * 0.16, y - 0.62 - i % 2 * 0.12, 0.62), Vector3(0.1, 0.2, 0.08)))

static func _wall_lamp(T: Transform3D) -> void:
	var y := 2.55
	Market547.hold(T, [Vector2(0, y + 0.12)])
	_add(TK.box_mesh(), TK.mat("iron"), T * _tf(Vector3(0, y + 0.12, 0.15), Vector3(0.06, 0.06, 0.3)))
	_add(TK.cyl_mesh(5), TK.mat("rope"), T * _tf(Vector3(0, y, 0.3), Vector3(0.015, 0.2, 0.015)))
	_add(TK.sphere_mesh(), TK.mat("lantern"), T * _tf(Vector3(0, y - 0.22, 0.3), Vector3(0.3, 0.38, 0.3)))
	_add(TK.cyl_mesh(8), TK.mat("brass"), T * _tf(Vector3(0, y - 0.02, 0.3), Vector3(0.18, 0.05, 0.18)))

## crates stacked against a wall (small colliders, only where the spot is free)
static func _crates(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	var c := wp + n * 0.55
	var yaw := atan2(n.x, n.z)
	if not _free(c + Vector3(0, 0.45, 0), Vector3(0.65, 0.4, 0.65), yaw) or not _open_out(wp, n): return false
	_add(TK.box_mesh(), TK.mat("wood"), T * _tf(Vector3(0, 0.3, 0.52), Vector3(0.8, 0.6, 0.8), Vector3(0, _rng.randf_range(-0.15, 0.15), 0)), Color.WHITE, true)
	_add(TK.box_mesh(), TK.mat("wood_dark"), T * _tf(Vector3(0.75, 0.25, 0.5), Vector3(0.6, 0.5, 0.65), Vector3(0, 0.25, 0)), Color.WHITE, true)
	_add(TK.box_mesh(), TK.mat("wood_dark"), T * _tf(Vector3(0.05, 0.85, 0.5), Vector3(0.55, 0.5, 0.55), Vector3(0, 0.5, 0)), Color.WHITE, true)
	for i in 3: _add(TK.sphere_mesh(), _tint(), T * _tf(Vector3(0.65 + i * 0.1 - 0.1, 0.55, 0.42 + i * 0.1), Vector3.ONE * 0.2), [Color(0.95, 0.5, 0.15), Color(0.5, 0.65, 0.2), Color(0.85, 0.25, 0.15)][i])
	_solid(wp + n * 0.52 + Vector3(0.0, 0.5, 0.0) + T.basis.x * 0.35, Vector3(1.5, 1.0, 0.9), T.basis)
	return true

static func _barrel(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	if not _free(wp + n * 0.5 + Vector3(0, 0.5, 0), Vector3(0.5, 0.45, 0.5), 0.0) or not _open_out(wp, n): return false
	for i in 2:
		var o := Vector3(i * 0.85 - 0.2, 0, 0.45 + 0.1 * i)
		if Market547.on(): Market547.later(Market547.barrel.bind(_k(), T * _tf(o))); continue
		_add(TK.cyl_mesh(12), TK.mat("wood_dark"), T * _tf(o + Vector3(0, 0.45, 0), Vector3(0.78, 0.9, 0.78)), Color.WHITE, true)
		for y in [0.2, 0.7]: _add(TK.cyl_mesh(12), TK.mat("iron"), T * _tf(o + Vector3(0, y, 0), Vector3(0.82, 0.07, 0.82)))
		_add(TK.cyl_mesh(12), TK.mat("wood"), T * _tf(o + Vector3(0, 0.91, 0), Vector3(0.7, 0.04, 0.7)))
	_solid(wp + n * 0.5 + Vector3(0, 0.45, 0) + T.basis.x * 0.4, Vector3(1.7, 0.9, 0.9), T.basis)
	return true

static func _sacks(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	if not _free(wp + n * 0.5 + Vector3(0, 0.4, 0), Vector3(0.5, 0.3, 0.5), 0.0) or not _open_out(wp, n): return false
	var cols := [Color(0.9, 0.82, 0.62), Color(0.75, 0.62, 0.42), Color(0.88, 0.8, 0.7)]
	for i in 3:
		var o := Vector3(i * 0.62 - 0.55 + (0.2 if i == 2 else 0.0), 0.0, 0.4 + (0.3 if i == 2 else 0.0))
		if Market547.on(): Market547.later(Market547.sack.bind(_k(), T * _tf(o + Vector3(0, 0.3 if i < 2 else 0.78, 0 if i < 2 else -0.15), Vector3.ONE, Vector3(0, i * 0.7, 0.1 * i)), cols[i % 3])); continue
		_add(TK.sphere_mesh(), _tint(), T * _tf(o + Vector3(0, 0.3 if i < 2 else 0.78, 0 if i < 2 else -0.15), Vector3(0.62, 0.62, 0.5), Vector3(0, i * 0.7, 0.1 * i)), cols[i % 3])
		_add(TK.sphere_mesh(), _tint(), T * _tf(o + Vector3(0, 0.62 if i < 2 else 1.08, 0), Vector3(0.2, 0.18, 0.2)), cols[i % 3].darkened(0.2))
	_solid(wp + n * 0.55 + Vector3(0, 0.4, 0), Vector3(1.8, 0.8, 0.9), T.basis)
	return true

## the floor must carry on for a couple of metres in front, so the clutter never narrows a lane to nothing
static func _open_out(wp: Vector3, n: Vector3) -> bool:
	for d: float in [1.6, 2.6]:
		var q := wp + n * d
		var h := _ray(q + Vector3(0, 0.6, 0), q + Vector3(0, -0.5, 0))
		if h.is_empty() or absf(h.position.y - wp.y) > 0.12: return false
	return true

# ---- gardens clutter
static func _garden_clutter(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	if not _free(wp + n * 0.55 + Vector3(0, 0.45, 0), Vector3(0.55, 0.4, 0.55), 0.0) or not _open_out(wp, n): return false
	match _rng.randi() % 4:
		0:   # a tower of clay pots and a couple on the ground
			for i in 3:
				_add(TK.cyl_mesh(10), TK.mat("pot"), T * _tf(Vector3(0.0, 0.2 + i * 0.26, 0.45), Vector3(0.5 - i * 0.02, 0.4, 0.5 - i * 0.02)))
				_add(TK.cyl_mesh(10), TK.mat("terracotta"), T * _tf(Vector3(0.0, 0.4 + i * 0.26, 0.45), Vector3(0.56, 0.05, 0.56)), Color.WHITE)
			_add(TK.cyl_mesh(10), TK.mat("pot"), T * _tf(Vector3(0.6, 0.15, 0.5), Vector3(0.36, 0.3, 0.36), Vector3(0.0, 0, 1.4)))
			_add(TK.cyl_mesh(10), TK.mat("pot"), T * _tf(Vector3(-0.55, 0.15, 0.55), Vector3(0.4, 0.3, 0.4)))
			_solid(wp + n * 0.45 + Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 0.6), T.basis)
		1:   # sacks of potting soil
			for i in 2:
				_add(TK.sphere_mesh(), _tint(), T * _tf(Vector3(i * 0.6 - 0.3, 0.28, 0.42), Vector3(0.58, 0.55, 0.42), Vector3(0, i * 0.6, 0)), Color(0.5, 0.36, 0.24))
				_add(TK.sphere_mesh(), _tint(), T * _tf(Vector3(i * 0.6 - 0.3, 0.56, 0.42), Vector3(0.2, 0.14, 0.2)), Color(0.4, 0.28, 0.18))
			_solid(wp + n * 0.45 + Vector3(0, 0.3, 0), Vector3(1.3, 0.6, 0.7), T.basis)
		2:   # a wheelbarrow with a heap of soil and a spade
			_add(TK.box_mesh(), TK.mat("teal"), T * _tf(Vector3(0, 0.45, 0.6), Vector3(0.7, 0.28, 0.9), Vector3(-0.15, 0, 0)))
			_add(TK.sphere_mesh(), _tint(), T * _tf(Vector3(0, 0.62, 0.6), Vector3(0.6, 0.22, 0.8)), Color(0.38, 0.27, 0.18))
			_add(TK.cyl_mesh(12), TK.mat("wood_dark"), T * _tf(Vector3(0, 0.22, 1.1), Vector3(0.44, 0.08, 0.44), Vector3(0, 0, PI / 2)))
			for s in [-1, 1]: _add(TK.box_mesh(), TK.mat("wood"), T * _tf(Vector3(s * 0.28, 0.5, 0.0), Vector3(0.05, 0.05, 1.0), Vector3(0.2, 0, 0)))
			_add(TK.cyl_mesh(6), TK.mat("wood"), T * _tf(Vector3(0.45, 0.7, 0.2), Vector3(0.04, 1.3, 0.04), Vector3(0.0, 0, -0.3)))
			_solid(wp + n * 0.6 + Vector3(0, 0.4, 0), Vector3(0.9, 0.8, 1.4), T.basis)
		_:   # a watering can by a compost crate
			_add(TK.box_mesh(), TK.mat("wood"), T * _tf(Vector3(-0.35, 0.3, 0.5), Vector3(0.7, 0.6, 0.7)), Color.WHITE, true)
			_add(TK.sphere_mesh(), _tint(), T * _tf(Vector3(-0.35, 0.62, 0.5), Vector3(0.55, 0.14, 0.55)), Color(0.28, 0.2, 0.12))
			_add(TK.cyl_mesh(10), TK.mat("teal"), T * _tf(Vector3(0.5, 0.2, 0.55), Vector3(0.3, 0.38, 0.3)))
			_add(TK.cyl_mesh(6), TK.mat("teal"), T * _tf(Vector3(0.72, 0.3, 0.55), Vector3(0.06, 0.5, 0.06), Vector3(0, 0, -1.0)))
			_add(TK.box_mesh(), TK.mat("teal"), T * _tf(Vector3(0.5, 0.42, 0.55), Vector3(0.28, 0.05, 0.05), Vector3(0, 0, 0.3)))
			_solid(wp + n * 0.5 + Vector3(0, 0.3, 0), Vector3(1.5, 0.6, 0.8), T.basis)
	return true

# ---- shop-house rooftops
static func _roof_clutter(T: Transform3D, wp: Vector3, n: Vector3) -> bool:
	if not _free(wp + n * 0.7 + Vector3(0, 0.9, 0), Vector3(0.6, 0.8, 0.6), 0.0) or not _open_out(wp, n): return false
	match _rng.randi() % 4:
		0:   # a vent stack with a hat
			_add(TK.cyl_mesh(10), TK.mat("iron"), T * _tf(Vector3(0, 0.55, 0.5), Vector3(0.5, 1.1, 0.5)), Color.WHITE, true)
			_add(TK.cone_mesh(), TK.mat("iron"), T * _tf(Vector3(0, 1.3, 0.5), Vector3(0.85, 0.4, 0.85)))
			_add(TK.cyl_mesh(10), TK.mat("brass"), T * _tf(Vector3(0, 0.3, 0.5), Vector3(0.56, 0.06, 0.56)))
			_solid(wp + n * 0.5 + Vector3(0, 0.6, 0), Vector3(0.55, 1.2, 0.55), T.basis)
		1:   # a rain tank on legs
			for p in [Vector2(-0.4, 0.2), Vector2(0.4, 0.2), Vector2(-0.4, 0.9), Vector2(0.4, 0.9)]:
				_add(TK.cyl_mesh(6), TK.mat("wood_dark"), T * _tf(Vector3(p.x, 0.35, p.y), Vector3(0.1, 0.7, 0.1)))
			_add(TK.cyl_mesh(14), TK.mat("wood"), T * _tf(Vector3(0, 1.2, 0.55), Vector3(1.2, 1.1, 1.2)), Color.WHITE, true)
			for y in [0.85, 1.55]: _add(TK.cyl_mesh(14), TK.mat("iron"), T * _tf(Vector3(0, y, 0.55), Vector3(1.25, 0.07, 1.25)))
			_add(TK.cone_mesh(), TK.mat("iron"), T * _tf(Vector3(0, 1.9, 0.55), Vector3(1.3, 0.3, 1.3)))
			_solid(wp + n * 0.55 + Vector3(0, 0.8, 0), Vector3(1.3, 1.6, 1.3), T.basis)
		2:   # a chimney with clay pots
			_add(TK.box_mesh(), W516.brick(Color(0.6, 0.38, 0.3)) if W516.on() else TK.mat("rock_dark"), T * _tf(Vector3(0, 0.9, 0.45), Vector3(0.75, 1.8, 0.75)), Color.WHITE, true)
			_add(TK.box_mesh(), TK.mat("rock"), T * _tf(Vector3(0, 1.85, 0.45), Vector3(0.9, 0.12, 0.9)))
			for s in [-1, 1]: _add(TK.cyl_mesh(8), TK.mat("pot"), T * _tf(Vector3(s * 0.18, 2.1, 0.45), Vector3(0.24, 0.42, 0.24)))
			_solid(wp + n * 0.45 + Vector3(0, 0.9, 0), Vector3(0.8, 1.8, 0.8), T.basis)
		_:   # an aerial: pole, cross bars and a guy wire to the wall
			_add(TK.cyl_mesh(6), TK.mat("iron"), T * _tf(Vector3(0, 1.6, 0.4), Vector3(0.05, 3.2, 0.05)))
			for i in 3:
				_add(TK.box_mesh(), TK.mat("iron"), T * _tf(Vector3(0, 1.8 + i * 0.5, 0.4), Vector3(1.1 - i * 0.3, 0.03, 0.03)))
			_add(TK.cyl_mesh(5), TK.mat("rope"), T * _tf(Vector3(0, 1.4, 0.2), Vector3(0.012, 2.1, 0.012), Vector3(-1.1, 0, 0)))
			_add(TK.cyl_mesh(8), TK.mat("iron"), T * _tf(Vector3(0, 0.07, 0.4), Vector3(0.4, 0.14, 0.4)))
	return true

# ------------------------------------------------------------------ stalls: goods under the awnings
static func _stall_goods(l: Label3D) -> void:
	var yaw := l.global_rotation.y
	var B := Basis(Vector3.UP, yaw)
	var pos := l.global_position - B * Vector3(0, 3.35, 1.05)
	var T := Transform3D(B, pos)
	var k := int(absf(pos.x * 3.0 + pos.z)) % 4
	var y := 2.5
	# a sagging rope along the awning front
	var segs := 8
	var prev := Vector3(-1.35, y, 1.12)
	if Market547.on(): Market547.later(Market547.strings.bind(_k(), T, k, y))
	for i in (0 if Market547.on() else segs + 1):
		var u := i / float(segs)
		var cur := Vector3(-1.35 + 2.7 * u, y - 0.16 * 4.0 * u * (1.0 - u), 1.12)
		if i > 0:
			var mid := (prev + cur) / 2.0
			var dir := cur - prev
			_add(TK.cyl_mesh(5), TK.mat("rope"), T * _tf(mid, Vector3(0.025, dir.length(), 0.025), Vector3(0, 0, atan2(-dir.x, dir.y))))
		if i > 0 and i < segs:
			var drop := 0.24 + 0.12 * ((i * 7 + k) % 3)
			var hp := cur - Vector3(0, 0.0, 0.0)
			_add(TK.cyl_mesh(5), TK.mat("rope"), T * _tf(hp - Vector3(0, drop / 2, 0), Vector3(0.012, drop, 0.012)))
			var e := hp - Vector3(0, drop, 0)
			match (i + k) % 4:
				0: _add(_drop(), _tint(), T * _tf(e - Vector3(0, 0.15, 0), Vector3(0.1, 0.32, 0.1), Vector3(0, 0, 0.1)), Color(0.85, 0.12, 0.08))   # chilli
				1:
					_add(TK.sphere_mesh(), _tint(), T * _tf(e - Vector3(0, 0.08, 0), Vector3(0.2, 0.2, 0.2)), Color(0.96, 0.93, 0.84))   # garlic
					_add(_drop(), _tint(), T * _tf(e + Vector3(0, 0.05, 0), Vector3(0.08, 0.1, 0.08), Vector3(PI, 0, 0)), Color(0.8, 0.75, 0.6))
				2: _add(TK.sphere_mesh(), _tint(), T * _tf(e - Vector3(0, 0.18, 0), Vector3(0.07, 0.36, 0.2)), Color(0.72, 0.78, 0.82))   # dried fish
				_:
					_add(TK.cyl_mesh(10), TK.mat("brass"), T * _tf(e - Vector3(0, 0.12, 0), Vector3(0.3, 0.05, 0.3), Vector3(PI / 2, 0, 0)))   # copper pan
					_add(TK.cyl_mesh(5), TK.mat("brass"), T * _tf(e - Vector3(0, 0.35, 0), Vector3(0.04, 0.2, 0.04)))
			if (i + k) % 3 == 0:   # a bunch of herbs
				_add(_drop(), _tint(), T * _tf(cur + Vector3(0.12, -0.2, 0.0), Vector3(0.14, 0.34, 0.14)), Color(0.35, 0.6, 0.25))
		prev = cur
	# a chalk slate leaning on the counter, scribbled prices
	var sp := Vector3(1.15 if k % 2 == 0 else -1.15, 1.32, 0.78)
	if Market547.on(): Market547.later(Market547.slate.bind(_k(), T * _tf(sp, Vector3.ONE, Vector3(-0.3, 0, 0))))
	else: _add(TK.box_mesh(), TK.mat("wood_dark"), T * _tf(sp, Vector3(0.5, 0.36, 0.03), Vector3(-0.3, 0, 0)))
	_add(TK.box_mesh(), _tint(), T * _tf(sp + Vector3(0, 0, 0.018), Vector3(0.44, 0.3, 0.012), Vector3(-0.3, 0, 0)), Color(0.14, 0.17, 0.16))
	for i in 3:
		_add(TK.box_mesh(), _tint(), T * _tf(sp + Vector3(-0.06 + (i % 2) * 0.05, 0.08 - i * 0.08, 0.03 - i * 0.02), Vector3(0.24 - i * 0.04, 0.018, 0.008), Vector3(-0.3, 0, 0.04 * i)), Color(0.92, 0.92, 0.85))
	# wear: a dark drip stain down the counter front and the shelf wall
	_add(_hang(), _stain("streak"), T * _tf(Vector3(_rng.randf_range(-0.8, 0.8), 1.02, 0.762), Vector3(0.6, 0.7, 1)), Color(0.15, 0.1, 0.07, 0.5))

# ------------------------------------------------------------------ light
## a few slanting sun shafts where light comes in over the roofs into the lane (soft additive quads, no lights)
static func _sun_shafts(L: Node3D) -> void:
	var sun: DirectionalLight3D = null
	for d: DirectionalLight3D in L.get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		sun = d; break
	if sun == null: return
	var up := (sun.global_transform.basis.z).normalized()   # towards the sun
	if up.y < 0.2: return
	var n := 0
	var cap := 2 if Device.phone() else 5
	for i in 80:
		if n >= cap: break
		var p := Vector3(_rng.randf_range(-104, -58), 0.0, _rng.randf_range(24, 52))
		if _kept(p) or _near("shaft", p, 9.0): continue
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
			_add(_quad(), _shaft_mat(), Transform3D(B * Basis.from_scale(Vector3(2.4, 9.0, 1)), mid), Color(1.0, 0.82, 0.5, 0.09))
		n += 1

## a basis whose y axis runs along the shaft and whose z axis faces sideways
static func _shaft_basis(up: Vector3) -> Basis:
	var y := up.normalized()
	var x := y.cross(Vector3.BACK).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)
