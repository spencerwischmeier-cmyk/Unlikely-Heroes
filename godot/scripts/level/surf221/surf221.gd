extends RefCounted
## surf221: floor surface map corrections (level 1). `--no-surf221` turns them off; `--surf221-probe` (surf221_probe.gd)
## walks every island and prints the tag before / after with what the floor looks like.
##
## step204 reads the floor's look from the COLLIDER's mesh, and some floors show something else:
##  - lawns: the garden kit's lawn planes lie on the flagstone deck with no collider (hive_grove, gardens, conservatory),
##    so grass stepped and dusted as stone. Now grass, except on the stepping stones laid on them (MM_pave / MM_stone).
##  - copies of the ground shader (the Crane Yard gate/row decks' deck_fill, the arena slab's arenafloor_ground) are
##    concrete (their "layer") but step204 doesn't read them as ground, so they fell to the yard's "metal".
##  - bare colliders (the terrace kit's decks: the mesh is a batched multimesh that the ground pass split per area) take
##    a stranger's look; the tea terrace, lantern loft and chime perch are terracotta tiles but stepped as wood / stone.
##    Now: the slab the ground pass styled right there (Ground.floors).
##  - plain blocks in the level's shared colours (mat_wood boxes are wood, the others painted metal).
## Hook (one line in audio_director.surface(), before step204): Surf221.surface_at(player). Note: headless runs can't
## read multimesh instances back, so the stepping-stone holes in the lawns only exist with a real renderer.

const S := preload("res://scripts/level/step204/step204.gd")

const GP := preload("res://scripts/level/ground/ground.gd")
## copies of the ground shader that step204 doesn't read as ground (their "layer" says which floor they show)
const GROUND_COPIES := ["deck_fill", "arenafloor_ground"]

const A671 := preload("res://scripts/level/a671/a671.gd")
const I695 := preload("res://scripts/level/i695/i695.gd")
const I830 := preload("res://scripts/level/i830/i830.gd")
const I786 := preload("res://scripts/level/i786/i786.gd")
static var enabled := not OS.get_cmdline_user_args().has("--no-surf221")
static var last_why := ""
static var _level: Object = null
static var _cells := {}        # Vector2i (8 m) -> [cover]
static var _slabs := {}        # Vector2i (8 m) -> [[Rect2, top, set]]  the floor slabs the ground pass styled
const CELL := 8.0

## the footstep set for the floor under `pl` when surf221 corrects it, else "" (step204 and the old rules decide)
static func surface_at(pl: Node3D) -> String:
	last_why = ""
	if not enabled or pl == null: return ""
	var from: Vector3 = pl.global_position + Vector3(0, 0.4, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 1.6, 0), 1, [pl.get_rid()])
	var hit := pl.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.collider == null: return ""
	var c := cover_at(hit.position)
	if I830.on_grate(hit.position):      # i830: the arena's floor grates (`--no-i830`)
		last_why = "grate"
		return "metal"
	if not c.is_empty() and c.set != "":
		last_why = "cover " + c.kind
		return c.set
	S.styles()
	var up := slab_at(hit.position) == ""
	var cloth := I786.set_at(hit.position, hit.collider) if up else ""     # i786: awnings, stall roofs, tarps (`--no-i786`)
	if cloth != "":
		last_why = "cloth"
		return _playable(cloth)
	if up:           # a671: up on a prop, not on a floor slab: the prop's own sound
		var prop := A671.prop_at(hit.position)
		if prop != "":
			last_why = "prop"
			return prop
		# the roof gardens' name made every roof up there grass: the greenhouse and pavilion roofs are frames and glass
		if A671.ON and Game.level.heights.get(Snd.director.cur_island, INF) + 2.5 < hit.position.y and _under(hit.collider, "RoofGardens"):
			last_why = "garden roof"
			return "metal"
	var drawn := I695.set_at(hit.position, hit.collider) if up else ""     # i695: what is drawn there, where a671 names nothing (`--no-i695`)
	if drawn != "":
		last_why = "drawn"
		return _playable(drawn)
	var look := S.look_of(hit.collider)
	if S.EXPECT.has(look): return ""          # step204 knows this one
	var set := _ground_copy(hit.collider)
	if set != "":
		last_why = "ground copy " + look
		return set
	if look == "plain":
		set = _level_mat(hit.collider)
		if set != "":
			last_why = "level material"
			return set
	# a bare collider (the terrace kit's decks: the mesh is a batched multimesh elsewhere, so the look is a stranger's):
	# the slab the ground pass styled right here
	set = slab_at(hit.position)
	if set != "":
		last_why = "slab under " + look
		return set
	return ""

static func _under(n: Node, nm: String) -> bool:
	for i in 4:
		if n == null: return false
		if String(n.name) == nm: return true
		n = n.get_parent()
	return false

## a floor drawn with a copy of the ground shader (the yard's deck_fill, the arena's slab): its layer's set
static func _ground_copy(col: Object) -> String:
	var n := col as Node
	if n == null: return ""
	var cands: Array = []
	if n.get_parent() is GeometryInstance3D: cands.append(n.get_parent())
	for c in n.get_children(): if c is GeometryInstance3D: cands.append(c)
	if n.has_meta("mesh") and n.get_meta("mesh") is GeometryInstance3D: cands.push_front(n.get_meta("mesh"))
	for gi in cands:
		var m: Material = S._mat(gi)
		if not (m is ShaderMaterial) or (m as ShaderMaterial).shader == null: continue
		var sn := (m as ShaderMaterial).shader.resource_path.get_file().get_basename()
		if not sn in GROUND_COPIES: continue
		var ly = (m as ShaderMaterial).get_shader_parameter("layer")
		if ly == null or int(ly) < 0 or int(ly) >= GP.STYLE_NAMES.size(): return ""
		return _playable(S.EXPECT.get("ground:" + GP.STYLE_NAMES[int(ly)], ""))
	return ""

## a plain block in one of the level's shared colours: mat_wood is wood (cargo boxes, counters), the others are painted metal
const LEVEL_MATS := { "mat_wood": "wood", "mat_rust": "metal", "mat_dark": "metal", "mat_blue": "metal", "mat_teal": "metal", "mat_white": "metal", "mat_brass": "metal" }
static func _level_mat(col: Object) -> String:
	var n := col as Node
	var L = Game.level
	if n == null or L == null: return ""
	var cands: Array = []
	if n.get_parent() is GeometryInstance3D: cands.append(n.get_parent())
	for c in n.get_children(): if c is GeometryInstance3D: cands.append(c)
	if n.has_meta("mesh") and n.get_meta("mesh") is GeometryInstance3D: cands.push_front(n.get_meta("mesh"))
	for gi in cands:
		var m: Material = S._mat(gi)
		if m == null: continue
		if not (m is BaseMaterial3D): return ""
		for k in LEVEL_MATS:       # the same material, or a copy made with the same colour (M.std makes one per call)
			var lm = L.get(k)
			if lm == m or (lm is BaseMaterial3D and _same(lm as BaseMaterial3D, m as BaseMaterial3D)): return LEVEL_MATS[k]
		return ""
	return ""

static func _same(a: BaseMaterial3D, b: BaseMaterial3D) -> bool:
	var ca := a.albedo_color; var cb := b.albedo_color
	return absf(ca.r - cb.r) < 0.02 and absf(ca.g - cb.g) < 0.02 and absf(ca.b - cb.b) < 0.02 and absf(a.metallic - b.metallic) < 0.05

static func _playable(set: String) -> String:
	if set != "" and not Snd.has_sound("step_" + set): set = "stone" if set in ["tile", "concrete"] else "metal"
	return set

## the set of the ground-pass floor slab whose top is at `p` (within 0.12 m), or ""
static func slab_at(p: Vector3) -> String:
	_index()
	var k := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	for s in _slabs.get(k, []):
		if absf(p.y - float(s[1])) > 0.12 or not (s[0] as Rect2).grow(0.05).has_point(Vector2(p.x, p.z)): continue
		return _playable(s[2])
	return ""

## a collider-less cover lying on the floor at `p` (within 0.2 m above it): { kind, set } or {}
static func cover_at(p: Vector3) -> Dictionary:
	_index()
	var k := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	if not _cells.has(k): return {}
	for c in _cells[k]:
		if p.y < c.y - 0.06 or p.y > c.y + 0.2: continue
		var lp: Vector3 = c.inv * p
		if absf(lp.x) > c.half.x or absf(lp.z) > c.half.y: continue
		var hole := false
		for h in c.holes:
			if Vector2(p.x, p.z).distance_squared_to(h[0]) < h[1] * h[1]: hole = true; break
		if hole: continue
		return c
	return {}

static func _index() -> void:
	var L = Game.level
	if L == null or L == _level: return
	_level = L; _cells.clear(); _slabs.clear()
	var g: Node = L.get_node_or_null("Ground")
	if g and g.get("floors") != null:
		for f in g.floors:
			var r: Rect2 = f.rect
			if r.size == Vector2.ZERO: continue
			var nm: String = GP.STYLE_NAMES[f.style] if int(f.style) < GP.STYLE_NAMES.size() else "curb"
			var e := [r, float(f.top), S.EXPECT.get("ground:" + nm, "")]
			for x in range(floori(r.position.x / CELL), floori(r.end.x / CELL) + 1):
				for z in range(floori(r.position.y / CELL), floori(r.end.y / CELL) + 1):
					var k := Vector2i(x, z)
					if not _slabs.has(k): _slabs[k] = []
					_slabs[k].append(e)
	var K = L.get_meta("garden_kit") if L.has_meta("garden_kit") else null
	if K == null or K.root == null or K.get("lawn_mat") == null: return
	var root: Node3D = K.root
	if not root.is_inside_tree(): _level = null; return
	# stepping stones laid on the lawns (the same rule gardens_look's grass seeder uses to keep tufts off them)
	var holes := []
	for c in root.get_children():
		if c is MultiMeshInstance3D and (c.name == "MM_pave" or c.name == "MM_stone"):
			var mm: MultiMesh = (c as MultiMeshInstance3D).multimesh
			for i in mm.instance_count:
				var xf := mm.get_instance_transform(i)
				var s := xf.basis.get_scale()
				var gp: Vector3 = (c as Node3D).global_transform * xf.origin
				holes.append([Vector2(gp.x, gp.z), maxf(s.x, s.z) * (0.6 if c.name == "MM_stone" else 1.0)])
	for c in root.get_children():
		if not (c is MeshInstance3D and (c as MeshInstance3D).material_override == K.lawn_mat and (c as MeshInstance3D).mesh is PlaneMesh): continue
		var mi := c as MeshInstance3D
		var sz: Vector2 = (mi.mesh as PlaneMesh).size
		var xf := mi.global_transform
		var cov := { kind = "lawn", set = "grass", y = xf.origin.y, inv = xf.affine_inverse(), half = sz * 0.5, holes = [] }
		var r := sz.length() * 0.5
		for h in holes:
			if (h[0] as Vector2).distance_to(Vector2(xf.origin.x, xf.origin.z)) < r + 1.0: cov.holes.append(h)
		var a := Vector2i(floori((xf.origin.x - r) / CELL), floori((xf.origin.z - r) / CELL))
		var b := Vector2i(floori((xf.origin.x + r) / CELL), floori((xf.origin.z + r) / CELL))
		for x in range(a.x, b.x + 1):
			for z in range(a.y, b.y + 1):
				var k := Vector2i(x, z)
				if not _cells.has(k): _cells[k] = []
				_cells[k].append(cov)

## the colour a mesh shows: its material's albedo, else its first surface's average vertex colour; alpha -1 when unknown
static func colour_of(gi: GeometryInstance3D, m: Material) -> Color:
	if m is BaseMaterial3D and not (m as BaseMaterial3D).vertex_color_use_as_albedo: return preload("res://scripts/level/g750/g750.gd").tint(m)
	if m is ShaderMaterial:
		for p in ["albedo", "color", "tint", "base_color", "albedo_color", "col"]:
			var v = (m as ShaderMaterial).get_shader_parameter(p)
			if v is Color: return v
	if gi is MeshInstance3D and (gi as MeshInstance3D).mesh is ArrayMesh and (gi as MeshInstance3D).mesh.get_surface_count() > 0:
		var arr: Array = ((gi as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)
		var cols = arr[Mesh.ARRAY_COLOR]
		if cols is PackedColorArray and cols.size() > 0:
			var acc := Color(0, 0, 0, 0)
			var n := mini(cols.size(), 256)
			for i in n: acc += cols[i * cols.size() / n]
			return Color(acc.r / n, acc.g / n, acc.b / n, 1.0)
	return Color(0, 0, 0, -1)
