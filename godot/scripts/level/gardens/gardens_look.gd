extends RefCounted
## Roof Gardens look pass (built by areas/y_gardens_look.gd, in final coordinates, after the layout spread).
## Pushes the gardens toward the high-end look-target renders (art/lookdev/junkyard_look.py and the Gardens
## concept): lush, leafy, sunlit, with the city's panic still in the air.
##   - foliage: every bush, hedge, tree crown and vine (the old smooth leaf balls) becomes a clump of
##     leaf cards (shaders/leaf_clump.gdshader): ragged leafy silhouettes, soft volume shading, translucent
##     leaves glowing in the low sun, wind sway. Leaf size stays about the same at every clump size.
##   - grass: tufts of blades over the lawns (shaders/grass_tuft.gdshader), only where the lawn is open
##   - weathered surfaces (shaders/garden_surface.gdshader): stained planter wood with bevelled edges and
##     moss at the soil line, mossy limestone, furrowed bark; the green ironwork becomes chipped painted
##     steel (shaders/painted_steel.gdshader)
##   - air: waterfall mist, pollen and dust motes hanging in the sun shafts, ash drifting over from the fires
##   - panic: smoke pouring up past the grove's edge from a fire below, a sky car down in the
##     orchard, a hedge on fire at the entrance, picnics dropped mid-run
## The grade (warm golden hour, thicker haze for light shafts) is the "gardens" entry in systems/area_mood.gd.
## Gameplay geometry and colliders are untouched.

const Chaos := preload("res://scripts/level/layout/chaos.gd")
const Scatter := preload("res://scripts/level/layout/scatter.gd")
const JK := preload("res://scripts/level/junkyard/junk_kit.gd")
const G636 := preload("res://scripts/level/g636/g636.gd")   # g636: clipped hedges, stems, turf edges (PC)
const G813 := preload("res://scripts/level/g813/g813.gd")   # g813: clover, grass feet, turf foot, stepping stones (PC)
const G1032 := preload("res://scripts/level/g1032/g1032.gd")   # g1032: rose arches with their feet in the beds (PC)
const LEAF_SHADER := "res://shaders/leaf_clump.gdshader"
const GRASS_SHADER := "res://shaders/grass_tuft.gdshader"
const SURF_SHADER := "res://shaders/garden_surface.gdshader"
const STEEL_SHADER := "res://shaders/painted_steel.gdshader"

## clump tiers: [max radius (m), cards, card size in unit-sphere space, casts shadow]
const TIERS := [
	[0.3, 16, 0.9, false],
	[0.7, 40, 0.72, false],
	[1.3, 96, 0.54, false],
	[2.2, 190, 0.4, true],
	[99.0, 330, 0.32, true],
]
const CELL := 24.0           # foliage is batched per 24 m cell so off-screen cells are culled

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-gardens-look")

static func build(L) -> void:
	var K = L.get_meta("garden_kit") if L.has_meta("garden_kit") else null
	if K == null or K.root == null: return
	var root: Node3D = K.root
	var t0 := Time.get_ticks_msec()
	_beds(K, root)
	var extra := _tree_crowns(root)
	extra.append_array(_sky_tree_canopy())
	extra.append_array(_arch_garlands(root))
	if G1032.on(): extra.append_array(G1032.arch_leaves(root))
	var leaves := _foliage(K, root, extra)
	_koi_pond(K, root)
	var surf := _surfaces(K, root)
	G813.shaders(); G813.stones(root)
	G636.lawns(K, root)
	_grass_seed(L, K, root)
	_mist(L)
	_air(L)
	_panic(L)
	print("[gardens-look] %d leaf clumps, %d surfaces restyled, built in %d ms" % [leaves, surf, Time.get_ticks_msec() - t0])

# ------------------------------------------------------------------ koi pond
## The conservatory pond was a solid stone drum with the water disc hidden just under its top. Turn it into a
## real pond: the drum becomes a dark pebble bed, a rounded stone lip goes round it, and koi circle under the
## water (the collider is untouched, so traversal stays the same).
static func _koi_pond(K, root: Node3D) -> void:
	var rim: MeshInstance3D = null
	for c in root.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is CylinderMesh:
			var cm: CylinderMesh = (c as MeshInstance3D).mesh
			if is_equal_approx(cm.top_radius, 2.0) and is_equal_approx(cm.bottom_radius, 2.05) and (c as MeshInstance3D).material_override == K.stone_mat:
				rim = c; break
	if rim == null: return
	var base_y := rim.position.y - 0.17          # deck level
	var bed := CylinderMesh.new(); bed.top_radius = 1.95; bed.bottom_radius = 2.0; bed.height = 0.06; bed.radial_segments = 28; bed.rings = 1
	rim.mesh = bed; rim.position.y = base_y + 0.03
	var pebble := StandardMaterial3D.new(); pebble.albedo_color = Color(0.16, 0.18, 0.14); pebble.roughness = 0.9
	rim.material_override = pebble
	var lip := TorusMesh.new(); lip.inner_radius = 1.78; lip.outer_radius = 2.12; lip.rings = 40; lip.ring_segments = 10
	var lm: MeshInstance3D = K.mesh(lip, K.stone_mat, Vector3(rim.position.x, base_y + 0.2, rim.position.z))
	lm.scale = Vector3(1, 1.35, 1)
	# koi: a body and a tail fin, circling at different speeds and depths
	var cols := [Color(1.0, 0.42, 0.1), Color(0.98, 0.95, 0.9), Color(1.0, 0.6, 0.15), Color(0.95, 0.3, 0.12), Color(1.0, 0.85, 0.7)]
	var body := CapsuleMesh.new(); body.radius = 0.055; body.height = 0.3; body.radial_segments = 8; body.rings = 2
	var tail := PrismMesh.new(); tail.size = Vector3(0.14, 0.12, 0.012)
	for i in cols.size():
		var dir := 1.0 if i % 2 == 0 else -1.0
		var piv := Swim.new(); piv.speed = TAU * dir / (9.0 + 2.5 * i); piv.position = Vector3(rim.position.x, base_y + 0.12 + 0.03 * (i % 3), rim.position.z)
		piv.rotation.y = TAU * i / cols.size()
		root.add_child(piv)
		var m := StandardMaterial3D.new(); m.albedo_color = cols[i]; m.roughness = 0.35
		var r := 0.75 + 0.18 * (i % 4)
		var f: MeshInstance3D = K.mesh(body, m, Vector3(r, 0, 0), piv)
		f.rotation = Vector3(PI / 2, 0, 0)     # capsule lies along z, the direction of travel
		f.scale = Vector3(1.0, 1.0, 0.7)
		# tail fin trails behind: pivots turning +y carry the fish toward -z, so the tail sits on +z
		var tm: MeshInstance3D = K.mesh(tail, m, Vector3(r, 0, 0.2 * dir), piv)
		tm.basis = Basis(Vector3(0, 1, 0), Vector3(0, 0, -dir), Vector3(-dir, 0, 0))
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

class Swim extends Node3D:
	var speed := 0.5
	func _process(d: float) -> void:
		rotation.y += speed * d

# ------------------------------------------------------------------ foliage
static var _clumps := {}
static var _leaf_mat: ShaderMaterial

static func leaf_mat() -> ShaderMaterial:
	if _leaf_mat == null:
		_leaf_mat = ShaderMaterial.new(); _leaf_mat.shader = load(LEAF_SHADER)
	return _leaf_mat

## A unit-radius clump of leaf cards. Cards sit between 0.45 and 1.08 of the radius facing roughly outward;
## normals are blended toward the clump's centre so it shades as one volume.
static func clump_mesh(tier: int) -> ArrayMesh:
	if _clumps.has(tier): return _clumps[tier]
	var n: int = TIERS[tier][1]
	var size: float = TIERS[tier][2]
	var rng := RandomNumberGenerator.new(); rng.seed = 5150 + tier
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var golden := PI * (3.0 - sqrt(5.0))
	for i in n:
		# fibonacci sphere, a little jittered; fewer cards underneath
		var y := 1.0 - (i + 0.5) / n * 2.0
		y = y * 0.9 + 0.1
		var rr := sqrt(maxf(0.0, 1.0 - y * y))
		var a := golden * i + rng.randf_range(-0.3, 0.3)
		var dir := Vector3(cos(a) * rr, y, sin(a) * rr).normalized()
		var depth := rng.randf_range(0.45, 1.0)
		if i % 4 == 0: depth = rng.randf_range(0.2, 0.55)      # some inner cards fill the core
		var c := dir * depth
		var nrm := (dir + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.3, 0.6), rng.randf_range(-0.6, 0.6))).normalized()
		var ref := Vector3.UP if absf(nrm.y) < 0.9 else Vector3.RIGHT
		var t := ref.cross(nrm).normalized().rotated(nrm, rng.randf() * TAU)
		var b := nrm.cross(t).normalized()
		# leaves grow outward: point the card's "up" (uv.y) away from the clump centre
		if b.dot(dir) < 0.0: b = -b; t = -t
		var s := size * rng.randf_range(0.8, 1.2)
		var base := c - b * s * 0.25
		var corners := [base - t * s * 0.5, base + t * s * 0.5, base + t * s * 0.5 + b * s, base - t * s * 0.5 + b * s]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		var rnd := rng.randf()
		var vs := []
		for k in 4:
			var p: Vector3 = corners[k]
			vs.append([p, uvs[k], (p.normalized() * 0.75 + nrm * 0.25).normalized(), clampf(p.length() / 1.05, 0.0, 1.0)])
		for tri in [[0, 1, 2], [0, 2, 3]]:
			for k in tri:
				var v: Array = vs[k]
				st.set_uv(Vector2(v[1].x, 1.0 - v[1].y)); st.set_uv2(Vector2(v[3], rnd)); st.set_normal(v[2]); st.add_vertex(v[0])
	var m: ArrayMesh = preload("res://scripts/level/g1117/g1117.gd").turn(st.commit(), "leaves")
	_clumps[tier] = m
	return m

static func _tier(r: float) -> int:
	for i in TIERS.size():
		if r <= TIERS[i][0]: return i
	return TIERS.size() - 1

## Replace the kit's leaf-ball MultiMeshes with leaf-card clumps (per tier, per cell). Hedge boxes keep their
## box as a dense core and get a row of clumps along the top and sides.
static func _foliage(K, root: Node3D, extra: Array = []) -> int:
	var groups := {}       # "tier|cx|cz" -> { xf: [], col: [] }
	var add := func(xf: Transform3D, col: Color) -> void:
		var s := xf.basis.get_scale()
		var r := maxf(s.x, maxf(s.y, s.z))
		var tier := _tier(r)
		var key := "%d|%d|%d" % [tier, floori(xf.origin.x / CELL), floori(xf.origin.z / CELL)]
		if not groups.has(key): groups[key] = { tier = tier, xf = [], col = [] }
		groups[key].xf.append(xf); groups[key].col.append(col)
	var count := 0
	for e in extra:
		add.call(e[0], e[1]); count += 1
	for c in root.get_children():
		if not (c is MultiMeshInstance3D): continue
		var mmi := c as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or mmi.material_override != K.foliage_mat: continue
		if mmi.name == "MM_leafhedge":      # g636: the clipped hedges have leaves of their own
			mmi.visible = false; mmi.queue_free()
		elif mm.mesh == K.blob_mesh:
			for i in mm.instance_count:
				var xf := mm.get_instance_transform(i)
				var sc := xf.basis.get_scale()
				# the flattened tufts along lawn borders: the grass tufts take over there
				if sc.y < 0.5 * maxf(sc.x, sc.z) and sc.x < 0.4: continue
				add.call(xf, mm.get_instance_color(i))
				count += 1
			mmi.visible = false
			mmi.queue_free()
		elif mm.mesh == K.box_mesh:
			# hedges: shrink the box into a dark core and cover it with clumps
			# a fresh MultiMesh (every instance is rewritten below): MultiMesh.duplicate() copied the buffer
			# at a different size and printed "Cannot set a buffer on a Multimesh that is a different size"
			var core := MultiMesh.new()
			core.transform_format = MultiMesh.TRANSFORM_3D; core.use_colors = true
			core.mesh = mm.mesh; core.instance_count = mm.instance_count
			for i in mm.instance_count:
				var xf := mm.get_instance_transform(i)
				var col := mm.get_instance_color(i)
				var s := xf.basis.get_scale()
				var bx := xf.basis.orthonormalized()
				var r := clampf(minf(s.x, s.y) * 0.5, 0.3, 0.6)
				var along := s.z
				var nz := maxi(2, int(along / (r * 1.1)))
				for k in nz + 1:
					var lz := lerpf(-along / 2 + r * 0.5, along / 2 - r * 0.5, float(k) / nz)
					for ly in [s.y * 0.32, -s.y * 0.05]:
						for lx in ([0.0] if ly > 0.0 else [-s.x * 0.3, s.x * 0.3]):
							var p: Vector3 = xf.origin + bx * Vector3(lx, ly, lz)
							var one := Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * r * randf_range(0.9, 1.1)), p); var tint := _vary(col)
							if G636.ON: continue      # (the random numbers are drawn all the same)
							add.call(one, tint)
							count += 1
				core.set_instance_transform(i, Transform3D(bx.scaled_local(s * Vector3(0.82, 0.86, 0.96)), xf.origin))
				core.set_instance_color(i, col * Color(0.55, 0.6, 0.55))
				if G636.ON:
					core.set_instance_transform(i, G636.hedge(root, xf, col)); core.set_instance_color(i, col * Color(0.22, 0.24, 0.22))
			mmi.multimesh = core
			if G636.ON: mmi.material_override = G636.inside()
	var mat := leaf_mat()
	var holder := Node3D.new(); holder.name = "LeafClumps"; root.add_child(holder)
	for key in groups:
		var g: Dictionary = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
		mm.mesh = clump_mesh(g.tier)
		mm.instance_count = g.xf.size()
		for i in g.xf.size():
			mm.set_instance_transform(i, g.xf[i]); mm.set_instance_color(i, g.col[i])
		var mi := MultiMeshInstance3D.new(); mi.name = "Clumps_" + key.replace("|", "_")
		mi.multimesh = mm; mi.material_override = mat
		var shadow: bool = TIERS[g.tier][3]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if g.tier <= 1:
			mi.visibility_range_end = 70.0; mi.visibility_range_end_margin = 8.0
		holder.add_child(mi)
	return count

static func _vary(c: Color) -> Color:
	return Color(c.r * randf_range(0.92, 1.08), c.g * randf_range(0.94, 1.06), c.b * randf_range(0.9, 1.1))

# ------------------------------------------------------------------ fuller beds, leafy tree crowns
## The raised beds get packed: low leafy clumps between the flowers, more blooms in drifts of one colour, and
## leaf rosettes at the rims, so every bed reads as overflowing rather than a few flowers on soil.
static func _beds(K, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 4040
	var pal: Array = K.FLOWER_COLS
	var beds := 0
	var soil_area := 0.0
	for c in root.get_children():
		if not (c is MultiMeshInstance3D) or (c as MultiMeshInstance3D).material_override != K.soil_mat: continue
		var mm: MultiMesh = (c as MultiMeshInstance3D).multimesh
		for i in mm.instance_count:
			var xf := mm.get_instance_transform(i)
			var sz := xf.basis.get_scale()
			var top := xf.origin.y + sz.y * 0.5
			var area := sz.x * sz.z
			beds += 1
			soil_area += area
			# leafy fill (becomes leaf clumps in _foliage)
			for k in int(area * 2.2) + 1:
				var p := xf.origin + Vector3(rng.randf_range(-0.42, 0.42) * sz.x, 0, rng.randf_range(-0.42, 0.42) * sz.z)
				var r := rng.randf_range(0.22, 0.34)
				K.add_inst("leaf", K.blob_mesh, K.foliage_mat, K.xf_at(Vector3(p.x, top + r * 0.45, p.z), Vector3(r, r * 0.75, r), rng.randf() * TAU), K._vary(Color(0.24, 0.52, 0.24)))
			# drifts of blooms
			var col: Color = pal[rng.randi() % pal.size()]
			for k in int(area * 9.0):
				if rng.randf() < 0.18: col = pal[rng.randi() % pal.size()]
				var p := xf.origin + Vector3(rng.randf_range(-0.46, 0.46) * sz.x, 0, rng.randf_range(-0.46, 0.46) * sz.z)
				var bloom := Vector3(p.x, top + rng.randf_range(0.3, 0.62), p.z)
				K.flower(bloom, col, rng.randf_range(0.16, 0.28))
				G636.stem(K, bloom, top)
			# rosettes spilling over the rim
			for k in int((sz.x + sz.z) * 1.6):
				var u := rng.randf()
				var edge := Vector3((u - 0.5) * sz.x, 0, (0.5 if rng.randf() < 0.5 else -0.5) * sz.z) if rng.randf() < sz.x / (sz.x + sz.z) else Vector3((0.5 if rng.randf() < 0.5 else -0.5) * sz.x, 0, (u - 0.5) * sz.z)
				var p := xf.origin + edge * 0.92
				K.add_inst("leafy", K.rosette_mesh(), K.rosette_mat(), K.xf_at(Vector3(p.x, top + 0.02, p.z), Vector3.ONE * rng.randf_range(0.8, 1.3), rng.randf() * TAU), K._vary(Color(0.3, 0.62, 0.28)), false)
	K.flush()
	print("[gardens-look] beds filled: %d (%.0f m2 of soil)" % [beds, soil_area])

## The potted Meshy trees' smooth crowns get a shell of leaf clumps (the model stays inside as the dense core).
static func _tree_crowns(root: Node3D) -> Array:
	var out := []
	var rng := RandomNumberGenerator.new(); rng.seed = 6060
	for h in root.get_children():
		# model holders lose their "G_<name>" name to auto-renaming; the model root keeps the glb's name
		if not (h is Node3D) or (h is GeometryInstance3D) or h.get_child_count() == 0: continue
		if not (String(h.name).contains("garden_tree") or String(h.get_child(0).name).begins_with("garden_tree")): continue
		var ab := AABB(); var first := true
		for mi in (h as Node3D).find_children("*", "MeshInstance3D", true, false):
			var a: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			ab = a if first else ab.merge(a); first = false
		if first: continue
		var c := ab.get_center()
		var w := maxf(ab.size.x, ab.size.z)
		# the kit's root sits under the layout spread's offset node: clumps go in its local space
		var crown_c := root.to_local(Vector3(c.x, ab.position.y + ab.size.y * 0.7, c.z))
		if G1032.on(): out.append_array(G1032.crown(root.to_local(Vector3(c.x, ab.position.y, c.z)), ab.size.y, out.size())); continue
		var cr := w * 0.42
		for k in 7:
			var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 0.8), rng.randf_range(-1, 1)).normalized() * cr * 0.55
			if k == 0: d = Vector3(0, cr * 0.35, 0)
			var r := cr * rng.randf_range(0.55, 0.7)
			out.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, r * 0.85, r)), crown_c + d), Color(0.36, 0.64, 0.3) * rng.randf_range(0.9, 1.1)])
		# foliage375: the smooth model crown showed between the 7 clumps; a second ring of smaller clumps sits just
		# outside its surface (own rng, so the first 7 stay where they were)
		if preload("res://scripts/level/foliage375/foliage375.gd").wanted():
			var r2 := RandomNumberGenerator.new(); r2.seed = 375 + out.size()
			for k in 9:
				var a := TAU * k / 9.0 + r2.randf_range(-0.25, 0.25)
				var el := r2.randf_range(-0.15, 0.55) if k < 7 else r2.randf_range(0.7, 0.95)
				var d := Vector3(cos(a) * cos(el), sin(el), sin(a) * cos(el)) * cr * 0.88
				var r := cr * r2.randf_range(0.36, 0.46)
				out.append([Transform3D(Basis(Vector3.UP, r2.randf() * TAU).scaled(Vector3(r, r * 0.85, r)), crown_c + d), Color(0.36, 0.64, 0.3) * r2.randf_range(0.88, 1.08)])
	print("[gardens-look] tree crowns: %d clumps" % out.size())
	return out

## The Sky Tree is the gardens' landmark: a broad canopy spreading past the crown deck, a second tier above it,
## and vines trailing down from the canopy's underside (kept clear of the rope bridge and the zipline).
## Positions are the area file's original coordinates (the kit root's local space).
static func _sky_tree_canopy() -> Array:
	var G = load("res://scripts/level/areas/gardens.gd")
	var T := Vector3(G.TREE.x, G.CROWN_Y, G.TREE.y)
	var rng := RandomNumberGenerator.new(); rng.seed = 7272
	var out := []
	var leaf := Color(0.36, 0.66, 0.32)
	for k in 9:
		var a := k * TAU / 9 + rng.randf_range(-0.15, 0.15)
		var p := T + Vector3(cos(a) * 5.4, 5.2 + rng.randf_range(-0.6, 0.9), sin(a) * 5.4)
		var r := rng.randf_range(1.9, 2.5)
		out.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, r * 0.72, r)), p), leaf * rng.randf_range(0.88, 1.08)])
	for k in 5:
		var a := k * TAU / 5 + 0.4
		var p := T + Vector3(cos(a) * 2.6, 9.0 + rng.randf_range(-0.4, 0.6), sin(a) * 2.6)
		var r := rng.randf_range(1.8, 2.3)
		out.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, r * 0.8, r)), p), Color(0.42, 0.72, 0.34) * rng.randf_range(0.9, 1.05)])
	# trailing vines; skip the bridge (north, -z) and the zipline (south-east)
	var zip_a := atan2(G.ZIP[1].z - T.z, G.ZIP[1].x - T.x)
	for k in 22:
		var a := k * TAU / 22 + rng.randf_range(-0.1, 0.1)
		if absf(angle_difference(a, -PI / 2)) < 0.5 or absf(angle_difference(a, zip_a)) < 0.45: continue
		var rad := rng.randf_range(3.8, 6.2)
		var top := T + Vector3(cos(a) * rad, 3.9 + rng.randf_range(0.0, 0.8), sin(a) * rad)
		var len := rng.randf_range(2.5, 6.0)
		var n := int(len / 0.26)
		for i in n:
			var u := float(i) / n
			var q := top + Vector3(sin(u * 5.0 + k) * 0.08, -u * len, cos(u * 4.0 + k) * 0.08)
			var r := lerpf(0.17, 0.09, u)
			out.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, r * 1.3, r)), q), Color(0.3, 0.58, 0.28) * rng.randf_range(0.9, 1.1)])
	return out

## Leafy garlands over the promenade's vine arches, so they read as overgrown rather than smooth models.
static func _arch_garlands(root: Node3D) -> Array:
	var out := []
	var rng := RandomNumberGenerator.new(); rng.seed = 8383
	for h in root.get_children():
		if not (h is Node3D) or (h is GeometryInstance3D) or h.get_child_count() == 0: continue
		if not String(h.get_child(0).name).begins_with("vine_arch"): continue
		var ab := AABB(); var first := true
		for mi in (h as Node3D).find_children("*", "MeshInstance3D", true, false):
			var a: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			ab = a if first else ab.merge(a); first = false
		if first: continue
		var along_x := ab.size.x >= ab.size.z
		var half := (ab.size.x if along_x else ab.size.z) * 0.45
		var c := ab.get_center()
		for i in 15:
			var t := PI * (i + 0.5) / 15.0
			var off := cos(t) * half
			var y := ab.position.y + 0.25 + sin(t) * (ab.size.y - 0.45)
			var g := Vector3(c.x + (off if along_x else rng.randf_range(-0.15, 0.15)), y, c.z + (rng.randf_range(-0.15, 0.15) if along_x else off))
			var r := rng.randf_range(0.32, 0.46)
			out.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(r, r * 0.85, r)), root.to_local(g)), Color(0.32, 0.6, 0.3) * rng.randf_range(0.9, 1.1)])
			# a few short trailing strands from the top
			if i % 3 == 1 and sin(t) > 0.6:
				for k in 6:
					var q := g + Vector3(0, -0.3 - k * 0.24, 0)
					var rr := lerpf(0.14, 0.08, k / 6.0)
					out.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rr, rr * 1.3, rr)), root.to_local(q)), Color(0.3, 0.58, 0.28)])
	return out

# ------------------------------------------------------------------ surfaces
static func _surf(kind: int, col: Color, moss: float, unit: bool, extra := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = preload("res://scripts/level/compat_slots.gd").shader(SURF_SHADER)
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("base_col", col)
	m.set_shader_parameter("moss", moss)
	m.set_shader_parameter("unit_half", 0.5 if unit else 0.0)
	for k in extra: m.set_shader_parameter(k, extra[k])
	return m

static func _steel(unit: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = preload("res://scripts/level/compat_slots.gd").shader(STEEL_SHADER)
	m.set_shader_parameter("paint", Color(0.11, 0.25, 0.19))
	m.set_shader_parameter("paint_metal", 0.15); m.set_shader_parameter("paint_rough", 0.4)
	m.set_shader_parameter("chip", 0.75); m.set_shader_parameter("rust", 0.35); m.set_shader_parameter("streaks", 0.5)
	m.set_shader_parameter("grime", 0.5)
	m.set_shader_parameter("unit_half", 0.5 if unit else 0.0)
	m.set_shader_parameter("pit_nrm", JK._pit_tex())
	return m

## Swap the kit's flat materials (planks, stone, bark, green ironwork) for the weathered shaders.
static func _surfaces(K, root: Node3D) -> int:
	var table := {}     # kit material -> [plain variant, unit-box variant]
	table[K.plank_mat] = [_surf(0, Color(0.46, 0.28, 0.16), 0.55, false), _surf(0, Color(0.46, 0.28, 0.16), 0.55, true)]
	table[K.stone_mat] = [_surf(1, Color(0.7, 0.64, 0.55), 0.6, false), _surf(1, Color(0.7, 0.64, 0.55), 0.6, true)]
	table[K.bark_mat] = [_surf(2, Color(0.4, 0.28, 0.19), 0.65, false, { bump = 1.4 }), _surf(2, Color(0.4, 0.28, 0.19), 0.65, true, { bump = 1.4 })]
	table[K.frame_mat] = [_steel(false), _steel(true)]
	var limb: Material = preload("res://scripts/level/g1123/g1123.gd").bark(table[K.bark_mat][0])      # g1123: bark on boughs and thin trunks
	var n := 0
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		var m: Material = gi.material_override
		if m == null or not table.has(m): continue
		var pair: Array = table[m]
		if gi is MultiMeshInstance3D:
			var mm: MultiMesh = (gi as MultiMeshInstance3D).multimesh
			var unit := mm != null and mm.mesh is BoxMesh and (mm.mesh as BoxMesh).size.is_equal_approx(Vector3.ONE)
			gi.material_override = pair[1] if unit else pair[0]
		elif gi is MeshInstance3D:
			gi.material_override = pair[0]
			var mesh: Mesh = (gi as MeshInstance3D).mesh
			if mesh is BoxMesh: preload("res://scripts/level/compat_slots.gd").set_box_half(gi, (mesh as BoxMesh).size * 0.5)
		else: continue
		if limb and m == K.bark_mat and (gi is MultiMeshInstance3D or gi.name == &"G874Boughs") and gi.material_override == pair[0]: gi.material_override = limb
		n += 1
	# a richer lawn
	(K.lawn_mat as ShaderMaterial).shader = load("res://shaders/lawn_hd.gdshader")
	# clear water with depth, refraction and foam; glassy falls breaking into white. The kit's flowing
	# channels duplicate water_mat but share its Shader, so swapping the code reaches all of them.
	preload("res://scripts/level/o618/once618.gd").water((K.water_mat as ShaderMaterial).shader, preload("res://scripts/level/i658/i658.gd").extend(preload("res://scripts/level/g749/g749.gd").shader((load("res://shaders/water_hd.gdshader") as Shader).code)))   # o618: the shared wind from the start
	# fall511: the streaks no longer squeeze into grain as the game runs (`--no-fall511` = the old sheet)
	var fall := "fall_hd" if OS.get_cmdline_user_args().has("--no-fall511") else "fall511"
	(K.fall_mat as ShaderMaterial).shader.code = (load("res://shaders/%s.gdshader" % fall) as Shader).code
	# richer, darker soil in the beds
	if K.soil_mat is StandardMaterial3D:
		var s := K.soil_mat as StandardMaterial3D
		s.albedo_color = Color(0.2, 0.13, 0.08); s.roughness = 0.95
	return n

# ------------------------------------------------------------------ grass
## Grass is seeded a few physics frames after load: each tuft is raycast onto the deck and kept only where
## the lawn is open (not under a bed, pond rim, shed or tree, and not on the paving).
static func _grass_seed(L: Node3D, K, root: Node3D) -> void:
	var lawns := []
	for c in root.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override == K.lawn_mat and (c as MeshInstance3D).mesh is PlaneMesh:
			var mi := c as MeshInstance3D
			lawns.append({ pos = mi.global_position, size = (mi.mesh as PlaneMesh).size })
	var pave := []
	for c in root.get_children():
		if c is MultiMeshInstance3D and (c.name == "MM_pave" or c.name == "MM_stone"):
			var mm: MultiMesh = (c as MultiMeshInstance3D).multimesh
			for i in mm.instance_count:
				var xf := mm.get_instance_transform(i)
				var s := xf.basis.get_scale()
				var gp := root.global_transform * xf.origin
				pave.append([Vector2(gp.x, gp.z), maxf(s.x, s.z) * (0.6 if c.name == "MM_stone" else 1.0) + 0.15 + (G813.CLEAR if G813.ON else 0.0)])
	var seeder := GrassSeeder.new(); seeder.name = "GardenGrass"
	seeder.lawns = lawns; seeder.pave = pave
	L.add_child(seeder)            # world space: the tufts are placed at the raycast hits

class GrassSeeder extends Node3D:
	var lawns := []
	var pave := []
	var _frames := 0
	const DENSITY := 11.0

	func _physics_process(_dt: float) -> void:
		_frames += 1
		if _frames < 4: return
		set_physics_process(false)
		var t0 := Time.get_ticks_usec()
		var space := get_world_3d().direct_space_state
		var rng := RandomNumberGenerator.new(); rng.seed = 7171
		var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/grass_tuft.gdshader")
		var mesh := _tuft_mesh()
		var total := 0
		# press561: the paving in 2 m squares, so a tuft only looks at the slabs near it (they were all looked at for each of ~10,000)
		var P561 := preload("res://scripts/level/press561/press561.gd")
		var near := {}
		if P561.ON:
			for pv in pave:
				var r: float = pv[1]; var o: Vector2 = pv[0]
				for gx in range(floori((o.x - r) * 0.5), floori((o.x + r) * 0.5) + 1):
					for gz in range(floori((o.y - r) * 0.5), floori((o.y + r) * 0.5) + 1):
						var k := Vector2i(gx, gz)
						if near.has(k): near[k].append(pv)
						else: near[k] = [pv]
		for lw in lawns:
			var c: Vector3 = lw.pos; var sz: Vector2 = lw.size
			var deck := c.y - 0.025
			var n := int(sz.x * sz.y * DENSITY)
			var xfs := []
			for i in n:
				var p := Vector3(c.x + rng.randf_range(-0.485, 0.485) * sz.x, deck, c.z + rng.randf_range(-0.485, 0.485) * sz.y)
				if G636.ON: p = G636.pull(p, c, sz)
				var q := Vector2(p.x, p.z)
				var blocked := false
				for pv in (near.get(Vector2i(floori(q.x * 0.5), floori(q.y * 0.5)), []) if P561.ON else pave):
					if q.distance_squared_to(pv[0]) < pv[1] * pv[1]: blocked = true; break
				if P561.CHECK and P561.ON:
					var old := false
					for pv in pave: if q.distance_squared_to(pv[0]) < pv[1] * pv[1]: old = true; break
					if old != blocked: print("[press561] grass differs at ", q)
				if blocked: continue
				var ray := PhysicsRayQueryParameters3D.create(p + Vector3(0, 3.0, 0), p - Vector3(0, 0.5, 0))
				var hit := space.intersect_ray(ray)
				if hit.is_empty() or absf(hit.position.y - deck) > 0.06: continue
				var w := rng.randf_range(0.34, 0.52); var h := rng.randf_range(0.24, 0.42)
				xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, h, w)), Vector3(p.x, deck + 0.02, p.z)))
			if xfs.is_empty(): continue
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh
			mm.instance_count = xfs.size()
			for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 45.0; mi.visibility_range_end_margin = 6.0
			add_child(mi)
			total += xfs.size()
		Game.mem_mark("garden grass")
		print("[gardens-look] grass: %d tufts on %d lawns in %.1f ms" % [total, lawns.size(), (Time.get_ticks_usec() - t0) / 1000.0])

	static func _tuft_mesh() -> ArrayMesh:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 3:
			var a := k * PI / 3.0
			var d := Vector3(cos(a), 0, sin(a)) * 0.5
			var v := [-d, d, d + Vector3.UP, -d + Vector3.UP]
			var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			for tri in [[0, 1, 2], [0, 2, 3]]:
				for i in tri:
					st.set_normal(Vector3.UP); st.set_uv(uv[i]); st.add_vertex(v[i])
		return st.commit()

# ------------------------------------------------------------------ waterfall mist
const FALLS := [[Vector3(-70.1, 9.04, 0.8), Vector2(-1, 0)], [Vector3(-76.6, 9.0, -35.85), Vector2(0, 1)], [Vector3(-72.0, 10.2, -70.1), Vector2(0, -1)]]

static func _mist(L: Node3D) -> void:
	var holder := Node3D.new(); holder.name = "GardenMist"; L.add_child(holder)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true; mat.albedo_texture = Chaos._soft_tex()
	mat.albedo_color = Color(1.25, 1.2, 1.12)
	mat.proximity_fade_enabled = true; mat.proximity_fade_distance = 0.8
	for f in FALLS:
		var top: Vector3 = f[0]; var out: Vector2 = f[1]
		var o := Vector3(out.x, 0, out.y)
		for stage in 2:
			var p := GPUParticles3D.new()
			p.amount = 22 if stage == 0 else 30
			p.lifetime = 2.6 if stage == 0 else 5.0
			p.preprocess = 4.0
			var pm := ParticleProcessMaterial.new()
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			pm.emission_box_extents = Vector3(0.8, 0.2, 0.8) if stage == 0 else Vector3(2.0, 3.0, 2.0)
			pm.direction = o + Vector3(0, -0.6, 0); pm.spread = 25.0
			pm.initial_velocity_min = 0.4; pm.initial_velocity_max = 1.2
			pm.gravity = Vector3(0, -1.2, 0) if stage == 0 else Vector3(0, 0.15, 0)
			pm.damping_min = 0.3; pm.damping_max = 0.6
			pm.scale_min = 0.8 if stage == 0 else 2.0; pm.scale_max = 1.6 if stage == 0 else 3.6
			pm.angle_min = 0; pm.angle_max = 360
			var sc := CurveTexture.new(); var cv := Curve.new(); cv.add_point(Vector2(0, 0.4)); cv.add_point(Vector2(1, 1.0)); sc.curve = cv
			pm.scale_curve = sc
			var ramp := GradientTexture1D.new(); var gr := Gradient.new()
			gr.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
			gr.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.22 if stage == 0 else 0.14), Color(1, 1, 1, 0)])
			ramp.gradient = gr; pm.color_ramp = ramp
			p.process_material = pm
			var q := QuadMesh.new(); q.size = Vector2(1.6, 1.6); q.material = mat
			p.draw_pass_1 = q
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.visibility_aabb = AABB(Vector3(-8, -14, -8), Vector3(16, 20, 16))
			p.position = top + o * 0.9 + (Vector3(0, -0.3, 0) if stage == 0 else Vector3(0, -7.0, 0) + o * 1.2)
			holder.add_child(p)

# ------------------------------------------------------------------ air: pollen, dust motes, ash
static func _air(L: Node3D) -> void:
	var holder := Node3D.new(); holder.name = "GardenAir"; L.add_child(holder)
	# warm motes and pollen hanging in the light shafts (additive, tiny)
	var mote := StandardMaterial3D.new()
	mote.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mote.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mote.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mote.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mote.vertex_color_use_as_albedo = true; mote.albedo_texture = Chaos._soft_tex(); mote.albedo_color = Color(2.2, 1.8, 1.1)
	for z in [[Vector3(-62, 12.5, -6), Vector3(14, 4, 12)], [Vector3(-53, 12.5, -27), Vector3(5, 4, 14)],
			[Vector3(-72, 13, -43), Vector3(13, 5, 9)], [Vector3(-68, 14, -63), Vector3(14, 5, 9)], [Vector3(-90, 20, -45), Vector3(8, 7, 10)]]:
		var p := GPUParticles3D.new()
		p.amount = 140; p.lifetime = 9.0; p.preprocess = 9.0
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = z[1]
		pm.direction = Vector3(1, 0.2, 0.3); pm.spread = 180.0
		pm.initial_velocity_min = 0.05; pm.initial_velocity_max = 0.25
		pm.gravity = Vector3(0.05, 0.02, 0.03)
		pm.turbulence_enabled = true; pm.turbulence_noise_strength = 0.6; pm.turbulence_noise_scale = 4.0
		pm.turbulence_influence_min = 0.02; pm.turbulence_influence_max = 0.06
		pm.scale_min = 0.6; pm.scale_max = 1.4
		var ramp := GradientTexture1D.new(); var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
		gr.colors = PackedColorArray([Color(1, 0.9, 0.6, 0), Color(1, 0.9, 0.6, 0.55), Color(1, 0.85, 0.5, 0.5), Color(1, 0.8, 0.5, 0)])
		ramp.gradient = gr; pm.color_ramp = ramp
		p.process_material = pm
		var q := QuadMesh.new(); q.size = Vector2(0.035, 0.035); q.material = mote
		p.draw_pass_1 = q
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(-z[1] * 1.5, z[1] * 3.0)
		p.position = z[0]
		holder.add_child(p)
	# ash flakes blowing in from the burning city: dark, tumbling, slowly falling
	var ash := StandardMaterial3D.new()
	ash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; ash.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	ash.vertex_color_use_as_albedo = true; ash.albedo_texture = Chaos._soft_tex(); ash.roughness = 1.0
	preload("res://scripts/level/true583/true583.gd").std(ash)
	var pa := GPUParticles3D.new()
	pa.amount = 220; pa.lifetime = 12.0; pa.preprocess = 12.0
	var pam := ParticleProcessMaterial.new()
	pam.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pam.emission_box_extents = Vector3(30, 2, 40)
	pam.direction = Vector3(1, -0.3, 0.2); pam.spread = 30.0
	pam.initial_velocity_min = 0.8; pam.initial_velocity_max = 1.6
	pam.gravity = Vector3(0.3, -0.25, 0.1)
	pam.turbulence_enabled = true; pam.turbulence_noise_strength = 1.2; pam.turbulence_noise_scale = 6.0
	pam.angle_min = 0; pam.angle_max = 360; pam.angular_velocity_min = -90; pam.angular_velocity_max = 90
	pam.scale_min = 0.6; pam.scale_max = 1.5
	var ar := GradientTexture1D.new(); var ag := Gradient.new()
	ag.offsets = PackedFloat32Array([0.0, 0.15, 0.85, 1.0])
	ag.colors = PackedColorArray([Color(0.2, 0.18, 0.17, 0), Color(0.22, 0.2, 0.19, 0.8), Color(0.3, 0.28, 0.26, 0.7), Color(0.3, 0.28, 0.26, 0)])
	ar.gradient = ag; pam.color_ramp = ar
	pa.process_material = pam
	var aq := QuadMesh.new(); aq.size = Vector2(0.05, 0.04); aq.material = ash
	pa.draw_pass_1 = aq
	pa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pa.visibility_aabb = AABB(Vector3(-50, -20, -60), Vector3(100, 40, 120))
	pa.position = Vector3(-72, 20, -32)
	holder.add_child(pa)

# ------------------------------------------------------------------ panic
static func _panic(L: Node3D) -> void:
	var C: Node3D = Chaos.make(L, "gardens_panic")
	C.center = Vector3(-68, 10, -32); C.radius = 90.0
	# smoke pouring up past the Hive Grove's east edge from a fire on the deck below (kept narrow: a FogVolume
	# darkens everything seen through it, and the sky behind it is not fogged)
	C.column(Vector3(-54.0, -2.0, -66.0), 0.8, 30.0, 0.24)
	for f in C.fires: (f.light as OmniLight3D).shadow_enabled = false
	# a hedge caught fire by the entrance arch (sparks from a crash on the promenade)
	C.fire(Vector3(-59.0, 9.9, -13.55), 0.6)
	C.smoke(Vector3(-59.0, 10.6, -13.55), 0.8, true)
	C.flush()
	# things dropped where people ran: picnics on the lawn, bags on the promenade, a sky car down in the orchard
	var plan := [
		{ area = "west", c = Vector3(-63.5, 8.8, -6.0), r = 3.5, items = [["luggage", 3], ["sign_bent", 1]] },
		{ area = "west", c = Vector3(-53.0, 8.8, -30.0), r = 2.0, items = [["luggage", 2]] },
		{ area = "west", c = Vector3(-74.0, 8.8, -47.0), r = 2.5, items = [["luggage", 2], ["rubble", 1]] },
		{ area = "west", c = Vector3(-58.5, 10.0, -62.5), r = 2.5, items = [["skycar", 1]] },
	]
	var s: Node3D = Scatter.new()
	s.name = "GardensScatter"
	s.setup(L, plan)
	L.add_child(s)
