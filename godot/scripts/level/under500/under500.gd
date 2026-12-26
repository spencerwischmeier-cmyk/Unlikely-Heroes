extends Node3D
## under500: what shows below the decks when Vesk looks over a railing. PC tier, `--no-under500`
## (`-nozzles`, `-feet`: one part). Nothing collides, nothing runs per frame, no lights touched.
##   keels    vis190 hid the rock under nearly every main island by mistake; it keeps them now (vis190.gd, `-keels`)
##   nozzles  every floating deck had a flat mint disc for an engine. Where the rock under the deck was swapped or hidden by
##            a later pass, that disc floated on its own: those are hidden. The rest become a flared steel nozzle on the
##            rock's tip with a lit throat (same colour, no brighter than the disc)
##   feet     piers, truss towers and trunks ended in a flat cut in mid-air. A few soft cloud puffs sit round each foot, so
##            they go down into the cloud (one multimesh for all of them)

const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
const NOZZLE := preload("res://shaders/under500_nozzle.gdshader")
const PUFF := preload("res://shaders/under500_puff.gdshader")
const PER_FOOT := 8

var _a := OS.get_cmdline_user_args()
var _log := _a.has("--under500-log")
var _rng := RandomNumberGenerator.new()

func build(L: Node3D) -> void:
	_rng.seed = 5005
	L_glow = L.glow_cyan
	if not _a.has("--no-under500-feet"): _feet(await _collect(L))
	if _a.has("--no-under500-nozzles"): return
	# vis190 still hides the small rocks under walkways 13 frames in: look at the engines after that (still behind the load screen)
	while Game.level == null or Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 16:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	_deep.clear()
	var c: Array = await _collect(L, preload("res://scripts/level/o801/o801.gd").ON)
	if c.is_empty(): return      # (the level went meanwhile)
	_nozzles(c[0], c[1])
	_deep.clear()

func _collect(L: Node3D, sliced := false) -> Array:
	var discs: Array = []      # [MeshInstance3D, place, radius]
	var rocks: Array = []      # world AABB of everything that could carry an engine
	var feet: Array = []       # [foot centre, half width, height]
	var st: Array = L.get_children()
	var t0 := Time.get_ticks_usec()
	while not st.is_empty():
		if sliced and Time.get_ticks_usec() - t0 > preload("res://scripts/level/o801/o801.gd").SLICE_US:      # o801
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return []
			t0 = Time.get_ticks_usec()
		var x: Variant = st.pop_back()
		if not is_instance_valid(x) or not (x as Node).is_inside_tree() and sliced: continue
		var n: Node = x
		if n == self or n.name == "SkyWorld" or n.name == "Below84" or n.name == "WorldBeyond" or n is CharacterBody3D: continue
		if n is Node3D and not (n as Node3D).visible: continue
		st.append_array(n.get_children())
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var mi := n as MeshInstance3D
			var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
			if ab.position.y > (-6.0 if _a.has("--no-tip553") else 0.0): continue
			if _is_disc(mi, L): discs.append([mi, mi.global_position, (mi.mesh as CylinderMesh).bottom_radius]); continue
			if ab.position.y > -6.0 and (mi.mesh is QuadMesh or ab.size.y < 4.0 or minf(ab.size.x, ab.size.z) < 3.0): continue
			_sort_in(ab, mi.mesh, rocks, feet, mi.global_transform, mi)
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh and (n as MultiMeshInstance3D).multimesh.mesh:
			var g := n as MultiMeshInstance3D
			if g.multimesh.instance_count > 200: continue
			var lab := g.multimesh.mesh.get_aabb()
			for i in g.multimesh.instance_count:
				var ab: AABB = g.global_transform * g.multimesh.get_instance_transform(i) * lab
				if ab.position.y < -6.0: _sort_in(ab, g.multimesh.mesh, rocks, feet, g.global_transform * g.multimesh.get_instance_transform(i))
	return [discs, rocks, feet]

func _is_disc(mi: MeshInstance3D, L) -> bool:
	return mi.mesh is CylinderMesh and is_equal_approx((mi.mesh as CylinderMesh).height, 0.6) and mi.material_override == L.glow_cyan \
		or (mi.mesh is CylinderMesh and is_equal_approx((mi.mesh as CylinderMesh).height, 0.6) and mi.get_active_material(0) == L.glow_cyan)

var _deep: Array = []       # [world AABB, mesh, transform] of the same rocks

func _sort_in(ab: AABB, mesh: Mesh, rocks: Array, feet: Array, xf: Transform3D, node: Node3D = null) -> void:
	if mesh is QuadMesh or mesh is PlaneMesh: return
	var w := minf(ab.size.x, ab.size.z)
	if ab.size.y > 4.0 and w > 3.0: rocks.append(ab); _deep.append([ab, mesh, xf, node])
	if ab.position.y < -13.0 and ab.size.y > 13.0 and w > 1.2 and maxf(ab.size.x, ab.size.z) < 18.0 and ab.size.y > w * 1.7:
		feet.append([Vector3(ab.get_center().x, ab.position.y, ab.get_center().z), ab.size * 0.5])

# ---------------------------------------------------------------- engines
func _nozzles(discs: Array, rocks: Array) -> void:
	var shell_m := StandardMaterial3D.new(); shell_m.albedo_color = Color(0.2, 0.23, 0.28); shell_m.metallic = 0.6; shell_m.roughness = 0.5
	var glow_m := ShaderMaterial.new(); glow_m.shader = NOZZLE
	var shell := _lathe([Vector2(0.0, 1.22), Vector2(0.62, 1.15), Vector2(0.8, 1.1), Vector2(0.8, 0.72), Vector2(0.7, 0.66), Vector2(0.74, 0.3), Vector2(0.98, -0.34), Vector2(1.0, -0.5), Vector2(0.92, -0.5), Vector2(0.66, 0.2)], 28)
	var throat := PlaneMesh.new(); throat.size = Vector2.ONE * 1.88
	var xs: Array = []
	var lone := 0
	for e: Array in discs:
		var d: MeshInstance3D = F1167.here(e[0])
		var p: Vector3 = d.global_position if d else e[1]
		var r: float = (d.mesh as CylinderMesh).bottom_radius if d else e[2]
		var held := false
		for ab: AABB in rocks:
			if absf(ab.position.y - p.y) < 1.6 and ab.grow(0.5).has_point(Vector3(p.x, ab.position.y + 0.3, p.z)): held = true; break
		if _log: print("[under500] disc at %s r %.1f %s" % [p.snapped(Vector3.ONE * 0.1), r, "" if held else "alone: hidden"])
		if d: d.visible = false
		if held: p = _tip(p, r)
		if held: xs.append(Transform3D(Basis.from_scale(Vector3(r, r * 0.8, r)), p + Vector3(0, r * 0.3, 0)))      # pushed up onto the rock's tip
		else: lone += 1
	if _a.has("--no-isle515") == false: xs.append_array(_far())
	_mm("Nozzles", shell, shell_m, xs)
	var ts: Array = []
	for x: Transform3D in xs: ts.append(x * Transform3D(Basis(), Vector3(0, -0.42, 0)))      # just below the rock's tip
	_mm("Throats", throat, glow_m, ts)
	# a thin lit seam round the collar, so the engine still reads from above
	var tm := TorusMesh.new(); tm.inner_radius = 0.77; tm.outer_radius = 0.83; tm.rings = 28; tm.ring_segments = 6
	for i in ts.size(): ts[i] = (xs[i] as Transform3D) * Transform3D(Basis(), Vector3(0, 0.9, 0))
	_mm("Seams", tm, L_glow, ts)
	print("[under500] engines %d, lone discs hidden %d" % [xs.size(), lone])

## tip553: engines sat where the old discs had been, but many of these rocks lean, so their tip is off to one side, and some
## (the Market Terrace's) go on a few metres below their engine and poked out through it. An engine belongs on the lowest
## tip within reach. `--no-tip553` = where the old disc was
func _tip(p: Vector3, r: float) -> Vector3:
	if _a.has("--no-tip553"): return p
	var at := p; var deepest := INF; var on: Array = []; var old: Array = []
	for d: Array in _deep:
		var ab: AABB = d[0]
		if _is_sky(d[3]) and absf(ab.position.y - p.y) < 1.6 and ab.grow(0.5).has_point(Vector3(p.x, ab.position.y + 0.3, p.z)): old = d
		if ab.position.y > p.y + 1.6 or ab.position.y < p.y - 9.0 or ab.position.y > deepest or not ab.grow(0.5).has_point(Vector3(p.x, ab.position.y + 0.3, p.z)): continue
		var vs := PackedVector3Array()
		for s in (d[1] as Mesh).get_surface_count(): vs.append_array((d[2] as Transform3D) * ((d[1] as Mesh).surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		var low := INF
		for v in vs: low = minf(low, v.y)
		var m := _slice(d, vs, low + 0.05).lerp(_slice(d, vs, low + r * 0.95), 0.75)      # these rocks lean: centred nearer the collar's height than the very end, or the rock leaves the collar on one side
		if Vector2(m.x - p.x, m.z - p.z).length() > r * 2.6: continue
		deepest = low; on = d; at = Vector3(m.x, p.y if absf(low - p.y) < 1.6 else low, m.z)
		if _wide > r * 0.85: at.y -= r * 0.45      # a rock as wide as the collar would hide the engine: a little lower
	# solid559: at the Market Terrace the island's first grey rock still stood inside the brown one that came later, and its front poked through
	if S171.SOLID and not old.is_empty() and not on.is_empty() and not _is_sky(on[3]):
		(old[3] as Node3D).visible = false
		if _log: print("[under500] grey rock at %s hidden: inside another rock" % (old[0] as AABB).get_center().snapped(Vector3.ONE * 0.1))
	if _log: print("[under500] engine at %s goes to %s" % [p.snapped(Vector3.ONE * 0.1), at.snapped(Vector3.ONE * 0.1)])
	return at

const S171 := preload("res://scripts/level/sky171/sky171.gd")
func _is_sky(n) -> bool:
	return F1167.here(n) is MeshInstance3D and n.material_override is ShaderMaterial and str(n.material_override.shader.resource_path).ends_with("sky171_rock.gdshader")

var _wide := 0.0      # and half its width there
## the middle of the rock where a level plane at height y cuts it
func _slice(d: Array, vs: PackedVector3Array, y: float) -> Vector3:
	var box := AABB(); var first := true
	var at := 0
	for s in (d[1] as Mesh).get_surface_count():
		var arr := (d[1] as Mesh).surface_get_arrays(s)
		var n: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(n))
		for k in ix.size():
			var a := vs[at + ix[k]]; var b := vs[at + ix[k - k % 3 + (k + 1) % 3]]
			if (a.y < y) == (b.y < y): continue
			var c := a.lerp(b, (y - a.y) / (b.y - a.y))
			box = AABB(c, Vector3.ZERO) if first else box.expand(c); first = false
		at += n
	_wide = minf(box.size.x, box.size.z) * 0.5
	return box.get_center()

var L_glow: Material

## a turned profile (radius, height) round y, smooth sides
func _lathe(prof: Array, seg: int) -> ArrayMesh:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in prof.size() - 1:
		var a: Vector2 = prof[i]; var b: Vector2 = prof[i + 1]
		var t := (b - a).normalized(); var n2 := Vector2(-t.y, t.x)      # outside of a profile drawn top to bottom
		for k in seg:
			var c0 := Vector2.from_angle(TAU * k / seg); var c1 := Vector2.from_angle(TAU * (k + 1) / seg)
			var q := [[a, c0], [b, c0], [b, c1], [a, c0], [b, c1], [a, c1]]
			for v in q:
				s.set_normal(Vector3(-n2.x * v[1].x, -n2.y, -n2.x * v[1].y) * -1.0)
				s.add_vertex(Vector3(v[0].x * v[1].x, v[0].y, v[0].x * v[1].y))
	return s.commit()

func _mm(nm: String, mesh: Mesh, mat: Material, xs: Array) -> void:
	if xs.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xs.size()
	for i in xs.size(): mm.set_instance_transform(i, xs[i])
	var mi := MultiMeshInstance3D.new(); mi.name = "Under500" + nm; mi.multimesh = mm; mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## isle515: the far floating districts (docks/sky.gd _districts) had a plain glowing ball stuck to the rock's tip. Same engine
## there, a touch wider than the ball
func _far() -> Array:
	var out: Array = []
	_deep.clear()
	var sw := Game.level.get_node_or_null("SkyWorld") if Game.level else null
	if sw == null: return out
	for c in sw.get_children():
		if c is MeshInstance3D and c.mesh and c.visible and c.mesh.get_aabb().size.y > 20.0: _deep.append([c.global_transform * c.mesh.get_aabb(), c.mesh, c.global_transform, c])
	for c in sw.get_children():
		if not (c is MeshInstance3D and c.mesh is SphereMesh and c.mesh.radius > 2.5 and c.mesh.radius < 5.0): continue
		var mt := c.material_override as StandardMaterial3D
		if mt == null or not mt.emission_enabled or c.position.y > -25.0: continue
		var r: float = c.mesh.radius * 1.15
		c.visible = false
		out.append(Transform3D(Basis.from_scale(Vector3(r, r * 0.8, r)), _tip(c.global_position, r) + Vector3(0, r * 0.3, 0)))
	print("[under500] far districts' engines %d" % out.size())
	return out

# ---------------------------------------------------------------- feet
## isle515: a piece whose end is wrapped inside a longer one (a trunk's roots, a pier's upper section) is no foot: cloud there
## hid the middle of the trunk and left its lower end hanging on its own
func _engine_at(f: Array, discs: Array) -> bool:      # a narrow rock with an engine on its tip is no pier either
	for e: Array in discs:
		var d: MeshInstance3D = F1167.here(e[0])
		if (d.global_position if d else e[1] as Vector3).distance_to(f[0]) < 5.0: return true
	return false

func _goes_on(f: Array, feet: Array) -> bool:
	var c: Vector3 = f[0]
	for o in feet:
		var d: Vector3 = o[0]; var h: Vector3 = o[1]
		if d.y < c.y - 3.0 and d.y + h.y * 2.0 > c.y - 2.0 and absf(d.x - c.x) < h.x + 1.5 and absf(d.z - c.z) < h.z + 1.5: return true
	return false

func _feet(got: Array) -> void:
	var feet: Array = got[2]
	if feet.is_empty(): return
	var xs: Array = []
	if not _a.has("--no-isle515"): feet = feet.filter(func(f) -> bool: return not _goes_on(f, feet) and not _engine_at(f, got[0]) and f[0].y < -18.0)      # an end higher up than that has no cloud near it to sink into
	set_meta("feet", feet)      # g664 stands its cloud there
	var lift := 0.0 if _a.has("--no-isle515") else 0.18          # isle515: a little up the pier, so the cut end itself is covered
	for f in feet:
		var c: Vector3 = f[0]; var h: Vector3 = f[1]
		if _log: print("[under500] foot at %s half %s" % [c.snapped(Vector3.ONE * 0.1), h.snapped(Vector3.ONE * 0.1)])
		var r := maxf(h.x, h.z)
		for k in PER_FOOT:
			var a := TAU * (k + _rng.randf() * 0.5) / PER_FOOT
			var sz := clampf(r * 2.2, 8.0, 18.0) * _rng.randf_range(0.85, 1.2)
			var p := c + Vector3(cos(a) * (h.x + 0.8), (_rng.randf_range(-0.2, 0.2) + lift) * sz, sin(a) * (h.z + 0.8))
			xs.append(Transform3D(Basis.from_scale(Vector3.ONE * sz), p))
	var q := QuadMesh.new(); q.size = Vector2.ONE * 1.6
	var m := ShaderMaterial.new(); m.shader = PUFF; m.set_shader_parameter("puff", _puff_tex())
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i]); mm.set_instance_custom_data(i, Color(_rng.randf(), 0, 0, 0))
	var mi := MultiMeshInstance3D.new(); mi.name = "Under500Puffs"; mi.multimesh = mm; mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.extra_cull_margin = 20.0
	add_child(mi)
	print("[under500] feet %d, puffs %d" % [feet.size(), xs.size()])

func _puff_tex() -> ImageTexture:
	const N := 96
	var nz := FastNoiseLite.new(); nz.seed = 7; nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; nz.frequency = 0.03; nz.fractal_octaves = 4
	var im := Image.create(N, N, false, Image.FORMAT_R8)
	for y in N:
		for x in N:
			var r := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(N, N) * 0.5) / (N * 0.5)
			var v := (1.0 - smoothstep(0.25, 0.95, r)) * (0.75 + 0.55 * nz.get_noise_2d(x, y))
			im.set_pixel(x, y, Color(clampf(v, 0.0, 1.0), 0, 0))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)
