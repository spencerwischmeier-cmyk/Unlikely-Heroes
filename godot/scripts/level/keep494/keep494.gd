extends RefCounted
## keep494 (H294): particle keep-scale on (Spencer's pick). `--no-keep494` = off (everything as before).
##
## Level billboard particles never drew their scale: Godot's BILLBOARD_PARTICLES material builds the sprite from the
## camera's axes and the instance's origin, and reads the instance's scale only with billboard_keep_scale on, which
## was off on every level material but a few (vfx76, inter91, chaos, gardens_look, card94, tkit). So every
## scale_amount range and scale curve authored since did nothing. Now every billboard-particle material in the game
## that draws a CPUParticles3D or GPUParticles3D keeps the scale: level emitters (built in code or in scenes, met as
## they are added) and FX's pooled bursts (fx.gd _emit calls fx() below for every burst).
##
## Sizes (the survey: keep494_survey.gd, `--keep494-survey=<tsv>`):
##   - the scale CURVE shows as authored (puffs grow, sparks and FX's fading bursts shrink away);
##   - where the scale RANGE was never meant, its mean far from 1 (outside RANGE_OK), the quad / mesh is retuned by
##     1 / mean so the average size at birth stays what it was drawn at, and the range's spread and the curve show.
##     A range smoke383 has sized (meta s383_l0: its puffs kept under a lid, its radius model already counts the
##     scale) is meant, so it shows: those puffs draw smaller than before, as smoke383 sized them.
##     A mean under TINY is meant (fx_prewarm's hidden 0.02 copies; fix399's lens cap) and left alone.
##     The mesh is resized, not the range, because smoke383 and vfx255 read and scale the range later (their own
##     sizing keeps working on top). Meshes are copied per factor (shared by every emitter with that mesh and factor).
##   - FX's bursts pass their size as the range (explosion fire 1.2-2.6 x the blast's scale ...): it was never drawn,
##     so it is retuned the same way per burst; the curve (FX's 1 -> 0 fade) shows.
## Protection: with keep-scale on, a slot that is not alive (zero basis) collapses to nothing, so black481's unborn
## black sprites and fx482's dead full-size slots can't be drawn at all. black481 / fx482 still treat a material this
## turned on as theirs (META), so they keep doing what they did (whole-lifetime preprocess, bursts born at once,
## hidden on the frame they die) and nothing about those paths changes with the flag.
static var ON := not OS.get_cmdline_user_args().has("--no-keep494")
const META := &"keep494"
const RANGE_OK := Vector2(0.7, 1.4)
const TINY := 0.05
static var stats := { mats = 0, emitters = 0, retuned = 0, fx = 0 }
static var _meshes := {}      # "mesh instance id|factor" -> resized copy
static var log_on := OS.get_cmdline_user_args().has("--keep494-log")

## the material that draws an emitter's particles
static func mat_of(n: GeometryInstance3D) -> Material:
	if n.material_override: return n.material_override
	var mesh: Mesh = (n as CPUParticles3D).mesh if n is CPUParticles3D else (n as GPUParticles3D).draw_pass_1
	if mesh and mesh.get_surface_count() > 0: return mesh.surface_get_material(0)
	return null

## black481 / fx482: a billboard-particle material whose keep-scale is off, or was turned on here
static func plain_billboard(m: Material) -> bool:
	return m is BaseMaterial3D and (m as BaseMaterial3D).billboard_mode == BaseMaterial3D.BILLBOARD_PARTICLES \
		and (not (m as BaseMaterial3D).billboard_keep_scale or m.has_meta(META))

static func info(n: Node) -> Dictionary:
	var d := { amount = 0, life = 0.0, one_shot = false, smin = 1.0, smax = 1.0, curve = null, mesh = null, mat = "-" }
	var m: Material = mat_of(n)
	if n is CPUParticles3D:
		var c := n as CPUParticles3D
		d.amount = c.amount; d.life = c.lifetime; d.one_shot = c.one_shot; d.mesh = c.mesh
		d.smin = c.scale_amount_min; d.smax = c.scale_amount_max
		d.curve = c.scale_amount_curve if not c.split_scale else c.scale_curve_x
	elif n is GPUParticles3D:
		var g := n as GPUParticles3D
		d.amount = g.amount; d.life = g.lifetime; d.one_shot = g.one_shot; d.mesh = g.draw_pass_1
		var pm := g.process_material as ParticleProcessMaterial
		if pm:
			d.smin = pm.scale_min; d.smax = pm.scale_max
			if pm.scale_curve is CurveTexture: d.curve = (pm.scale_curve as CurveTexture).curve
	if m == null: d.mat = "none"
	elif m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		d.mat = ("billboard" if b.billboard_mode == BaseMaterial3D.BILLBOARD_PARTICLES else "mode%d" % b.billboard_mode) + ("+keep" if b.billboard_keep_scale else "")
	else: d.mat = m.get_class()
	return d

## what this does to an emitter (survey text)
static func plan(n: Node) -> String:
	var m: Material = mat_of(n)
	if not (m is BaseMaterial3D) or (m as BaseMaterial3D).billboard_mode != BaseMaterial3D.BILLBOARD_PARTICLES: return "not a billboard"
	if (m as BaseMaterial3D).billboard_keep_scale and not m.has_meta(META): return "keep-scale already on"
	var d := info(n)
	var k := _ns_factor(n) if n.has_meta(&"s383_l0") else _factor(float(d.smin), float(d.smax), _ns(n))
	return ("keep on (smoke383-sized)" if n.has_meta(&"s383_l0") else "keep on") + (", mesh x%.2f" % k if k != 1.0 else "")

## the range's mean times the emitter's own scale when that is drawn (local coords only; see _ns)
static func _factor(smin: float, smax: float, ns := 1.0) -> float:
	var rm := (smin + smax) * 0.5
	var k := 1.0
	# a range far from 1 was never drawn; one under TINY is meant (fx_prewarm's hidden 0.02 copies inside Vesk)
	if rm >= TINY and (rm < RANGE_OK.x or rm > RANGE_OK.y): k /= rm
	if ns > 0.0001 and (ns < RANGE_OK.x or ns > RANGE_OK.y): k /= ns
	return k

## a level emitter (black481-style pass: at the level's first frame and as emitters are added)
static func apply(n: GeometryInstance3D) -> void:
	if not ON or not is_instance_valid(n) or n.has_meta(META): return
	n.set_meta(META, true)
	var m: Material = mat_of(n)
	if not (m is BaseMaterial3D) or (m as BaseMaterial3D).billboard_mode != BaseMaterial3D.BILLBOARD_PARTICLES: return
	if (m as BaseMaterial3D).billboard_keep_scale and not m.has_meta(META): return     # (already authored with it)
	_keep(m)
	stats.emitters += 1
	var d := info(n)
	# smoke383 sized this one's range to keep its puffs under a lid (its puff radius is mesh x range x curve, i.e. it
	# assumed the scale was drawn): that range is meant, so only a drawn node scale is retuned
	var k := _ns_factor(n) if n.has_meta(&"s383_l0") else _factor(float(d.smin), float(d.smax), _ns(n))
	if k != 1.0: _resize(n, k); stats.retuned += 1
	if log_on: print("[keep494] %s  scale %.2f-%.2f%s" % [n.get_path(), d.smin, d.smax, "  mesh x%.2f" % k if k != 1.0 else ""])

## FX's pooled bursts, after _emit sets the mesh, material and range of this burst
static func fx(p: CPUParticles3D) -> void:
	if not ON: return
	var m: Material = mat_of(p)
	if not (m is BaseMaterial3D) or (m as BaseMaterial3D).billboard_mode != BaseMaterial3D.BILLBOARD_PARTICLES: return
	_keep(m)
	stats.fx += 1
	var k := _factor(p.scale_amount_min, p.scale_amount_max, _ns(p))
	if k != 1.0: _resize(p, k)

static func _ns_factor(n: Node) -> float:
	var ns := _ns(n)
	return 1.0 / ns if ns > 0.0001 and (ns < RANGE_OK.x or ns > RANGE_OK.y) else 1.0

static func _ns(n: Node) -> float:
	# only a local-coords emitter draws with its node's scale; a world-space one's buffer undoes the node's transform
	# (CPUParticles3D stores inverse(global) * particle and draws it under global), so its sprites never see it
	if not bool(n.get("local_coords")): return 1.0
	var n3 := n as Node3D
	var sc := (n3.global_transform if n3.is_inside_tree() else n3.transform).basis.get_scale()   # (FX's pooled bursts are set up before they enter the tree)
	return (absf(sc.x) + absf(sc.y)) * 0.5

static func _keep(m: Material) -> void:
	if m.has_meta(META): return
	(m as BaseMaterial3D).billboard_keep_scale = true
	m.set_meta(META, true)
	stats.mats += 1

static func _resize(n: GeometryInstance3D, k: float) -> void:
	var mesh: Mesh = (n as CPUParticles3D).mesh if n is CPUParticles3D else (n as GPUParticles3D).draw_pass_1
	if mesh == null: return
	var key := "%d|%.3f" % [mesh.get_instance_id(), k]
	var copy: Mesh = _meshes.get(key)
	if copy == null:
		copy = _scaled(mesh, k)
		if copy == null: return
		copy.set_meta(META, true)
		_meshes[key] = copy
	if n is CPUParticles3D: (n as CPUParticles3D).mesh = copy
	else: (n as GPUParticles3D).draw_pass_1 = copy

static func _scaled(mesh: Mesh, k: float) -> Mesh:
	if mesh is QuadMesh:
		var q := mesh.duplicate() as QuadMesh; q.size *= k; q.center_offset *= k; return q
	if mesh is PlaneMesh:
		var pl := mesh.duplicate() as PlaneMesh; pl.size *= k; pl.center_offset *= k; return pl
	if mesh is SphereMesh:
		var s := mesh.duplicate() as SphereMesh; s.radius *= k; s.height *= k; return s
	if mesh is BoxMesh:
		var b := mesh.duplicate() as BoxMesh; b.size *= k; return b
	if mesh is ArrayMesh or mesh is PrimitiveMesh:
		var src: ArrayMesh
		if mesh is ArrayMesh: src = mesh
		else:
			src = ArrayMesh.new(); src.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (mesh as PrimitiveMesh).get_mesh_arrays())
			src.surface_set_material(0, (mesh as PrimitiveMesh).material)
		var out := ArrayMesh.new()
		for i in src.get_surface_count():
			var arr := src.surface_get_arrays(i)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for j in v.size(): v[j] *= k
			arr[Mesh.ARRAY_VERTEX] = v
			out.add_surface_from_arrays(src.surface_get_primitive_type(i), arr)
			out.surface_set_material(i, src.surface_get_material(i))
		return out
	return null
