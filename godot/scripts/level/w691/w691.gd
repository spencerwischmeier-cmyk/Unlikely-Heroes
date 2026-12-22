extends Node
## w691 (2026-12-22): the far districts' rooftops move in the shared wind. The eight floating districts (docks/sky.gd, 110-300 m out)
## had small washing lines and fans on their 16 flat roofs (atmos496); the 39 pitched roofs and all the tall towers stood still.
## PC only, nothing on phones:
##   lines   washing strung from house to house over the lanes between them, just under the eaves,
##           or to a pole on the rim on the side the islands see
##   vents   turbine vents on the pitched roofs' ridges, turning faster as a gust passes
##   flags   plain two-colour flags on the taller towers' spires and on some ridges: they hang in a lull and stand out in a gust
## Everything moves in the shader on wind225's gust band, so a gust is seen to cross a district and then the next one. One
## MultiMesh a kind, one shader, no shadows, colliders or lights, and nothing runs in script once it is built. Seeded (691).
## `--no-w691` = off; `--no-w691-<lines|vents|flags>`; `--w691-log` = census.
const Device := preload("res://scripts/device.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
const W225 := preload("res://scripts/level/wind225/wind225.gd")
const Kit := preload("res://scripts/level/w691/w691_kit.gd")
const MID := Vector3(25, 0, -5)      # the middle of the islands (docks/sky.gd frame)
const SPIRE := Vector3(0.1865, 0.873, 0.2145)      # sky_tower.glb: a point on its spire, in the model's own space
const WASH := [Color(0.96, 0.94, 0.88), Color(0.36, 0.58, 0.82), Color(0.92, 0.42, 0.34), Color(0.97, 0.8, 0.32), Color(0.5, 0.76, 0.6), Color(0.9, 0.6, 0.72)]
const FLAGS := [[Color(0.93, 0.36, 0.26), Color(0.18, 0.44, 0.5)], [Color(0.98, 0.76, 0.24), Color(0.5, 0.26, 0.42)], [Color(0.22, 0.62, 0.62), Color(0.97, 0.88, 0.7)], [Color(0.94, 0.52, 0.2), Color(0.3, 0.3, 0.5)]]      # no country flies these

var L
var log_on := OS.get_cmdline_user_args().has("--w691-log")
var stats := { districts = 0, lines = 0, poles = 0, bays = 0, vents = 0, flags = 0 }
var _sw: Node3D
var _host: Node3D

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-w691") and Device.tier() == "pc"

static func part(p: String) -> bool:
	return on() and not OS.get_cmdline_user_args().has("--no-w691-" + p)

func _ready() -> void:
	if not on():
		queue_free(); return
	W225.ensure()                    # the wind must exist before the shader does, also with --no-wind225
	_build.call_deferred()

## (dev) atmos495_shots.gd's pair
func set_shown(v: bool) -> void:
	if _host: _host.visible = v

func _build() -> void:
	for i in 26:                     # after env402 (the houses)
		if not await F.frame(self, true): return
	_sw = (L as Node).find_child("SkyWorld", false, false) as Node3D
	if _sw == null: return
	var decks: Array = []; var towers: Array = []
	for c in _sw.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is CylinderMesh:
			var cm := (c as MeshInstance3D).mesh as CylinderMesh
			if is_equal_approx(cm.height, 3.0) and cm.radial_segments == 20: decks.append([(c as Node3D).position + Vector3.UP * 1.5, cm.top_radius])
	for c in _sw.get_children():     # the tall towers' holders (only the first keeps its name)
		if c is Node3D and not (c is GeometryInstance3D) and decks.any(func(k): return _on(c.position, k)): towers.append(c)
	var kept := _kept()
	var houses := _houses(kept)
	var bays: Array = []; var vents: Array = []; var flags: Array = []
	var rng := RandomNumberGenerator.new(); rng.seed = 691
	for i in decks.size():
		var k: Array = decks[i]
		var hs := houses.filter(func(h): return _on(h.foot, k))
		var ts := towers.filter(func(t): return _on(t.position, k))
		var blocks: Array = hs.map(func(h): return h.box) + ts.map(func(t): return _tower_box(t)) + _trees(kept, k)
		if part("lines"): _lines(k, hs, blocks, bays, rng)
		var cols: Array = FLAGS[i % FLAGS.size()]      # a district flies its own colours
		_roofs(hs, vents, flags, cols, rng)
		if part("flags"):
			ts.sort_custom(func(a, b): return _tower_box(a)[4] > _tower_box(b)[4])      # the taller half, which stand out against the sky
			for t in (ts.size() + 1) / 2: _spire(ts[t], flags, cols, rng)
	stats.districts = decks.size(); stats.bays = bays.size(); stats.vents = vents.size(); stats.flags = flags.size()
	_host = Node3D.new(); _host.name = "W691"
	_mm(Kit.bay, bays, "W691Lines"); _mm(Kit.vent, vents, "W691Vents"); _mm(Kit.flag, flags, "W691Flags")
	_sw.add_child(_host)
	if log_on:
		var tris := 0
		for g: MultiMeshInstance3D in _host.get_children(): tris += g.multimesh.mesh.get_faces().size() / 3 * g.multimesh.instance_count
		print("[w691] built ", stats, ", ", _host.get_child_count(), " draws, ", tris, " triangles")

static func _on(p: Vector3, deck: Array) -> bool:
	var c: Vector3 = deck[0]
	return absf(p.y - c.y) < 0.6 and Vector2(p.x - c.x, p.z - c.z).length() < float(deck[1])

# ------------------------------------------------------------------ what stands there
## every piece env402 put on the districts, from its batches: [transform in SkyWorld's frame, its size]
func _kept() -> Array:
	var out: Array = []
	var host := _sw.find_child("Env402_sky", false, false) as Node3D
	if host == null: return out
	for c in host.get_children():
		if not (c is MultiMeshInstance3D) or not c.has_meta("xforms"): continue
		for t in (c.get_meta("xforms") as Array):
			var x: Transform3D = host.transform * (t as Transform3D)
			out.append([x, Vector3(x.basis.x.length(), x.basis.y.length(), x.basis.z.length())])
	return out

## the houses: { foot, xf (body box, unscaled axes), s (its size), top, ridge (height of the roof over the top, 0 = flat), box }
static func _houses(kept: Array) -> Array:
	var out: Array = []; var seen := {}
	for e in kept:
		var x: Transform3D = e[0]; var s: Vector3 = e[1]
		if s.x < 4.9 or s.x > 8.6 or s.z < 4.4 or s.z > 7.1 or s.y < 4.4 or s.y > 9.1: continue
		var foot := x.origin - Vector3.UP * s.y * 0.5
		if seen.has(foot.snapped(Vector3.ONE * 0.1)): continue      # its trim has the same size (kit565)
		seen[foot.snapped(Vector3.ONE * 0.1)] = true
		var h := { foot = foot, xf = Transform3D(x.basis.orthonormalized(), x.origin), s = s, top = foot.y + s.y, ridge = 0.0, box = _box(x, s) }
		for r in kept:
			var rs: Vector3 = r[1]; var ro: Vector3 = (r[0] as Transform3D).origin
			if rs.y > 0.8 and absf(rs.x - s.x - 0.5) < 0.02 and absf(rs.z - s.z - 0.4) < 0.02 and Vector2(ro.x - x.origin.x, ro.z - x.origin.z).length() < 0.1: h.ridge = rs.y
		out.append(h)
	out.sort_custom(func(a, b): return a.foot.x * 1000.0 + a.foot.z < b.foot.x * 1000.0 + b.foot.z)
	return out

## seen from above: [middle, unit x axis, half size x, half size z, top]
static func _box(x: Transform3D, s: Vector3) -> Array:
	return [Vector2(x.origin.x, x.origin.z), Vector2(x.basis.x.x, x.basis.x.z).normalized(), s.x * 0.5, s.z * 0.5, x.origin.y + s.y * 0.5]

static func _tower_box(n: Node3D) -> Array:
	var b := AABB(); var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = _to(m as Node3D, n) * (m as MeshInstance3D).get_aabb()
		b = bb if first else b.merge(bb); first = false
	return _box(Transform3D(n.basis.orthonormalized(), n.position + n.basis * b.get_center()), b.size)

static func _trees(kept: Array, deck: Array) -> Array:      # their crowns: as wide as deep, and wide
	return kept.filter(func(e): return absf(e[1].x - e[1].z) < 0.01 and e[1].x >= 3.4 and absf(e[1].y - e[1].x * 0.85) < 0.01 and _on(Vector3(e[0].origin.x, deck[0].y, e[0].origin.z), deck)) \
		.map(func(e): return _box(e[0], e[1]))

static func _to(n: Node3D, root: Node3D) -> Transform3D:
	var x := Transform3D.IDENTITY; var p: Node = n
	while p != root and p is Node3D: x = (p as Node3D).transform * x; p = p.get_parent()
	return x

static func _gap(p: Vector2, b: Array) -> float:      # from p to the box b, 0 inside
	var d: Vector2 = p - (b[0] as Vector2); var ax: Vector2 = b[1]
	return Vector2(maxf(absf(d.dot(ax)) - float(b[2]), 0.0), maxf(absf(d.dot(Vector2(-ax.y, ax.x))) - float(b[3]), 0.0)).length()

# ------------------------------------------------------------------ the pieces: [transform, first colour, second colour + phase]
const CLEAR := 1.3
## washing between neighbours: from wall to wall under the lower eaves, where nothing else stands in the way
func _lines(k: Array, hs: Array, blocks: Array, out: Array, rng: RandomNumberGenerator) -> void:
	var pairs: Array = []
	for i in hs.size():
		for j in range(i + 1, hs.size()):
			var pa := Vector2(hs[i].foot.x, hs[i].foot.z); var pb := Vector2(hs[j].foot.x, hs[j].foot.z)
			pairs.append([pa.distance_to(pb), i, j])
	pairs.sort_custom(func(a, b): return a[0] < b[0])
	var used := {}
	for p in pairs:
		if p[0] > 34.0 or used.get(p[1], 0) >= 2 or used.get(p[2], 0) >= 2: continue
		var a: Dictionary = hs[p[1]]; var b: Dictionary = hs[p[2]]
		var pa := _leave(a.box, b.box[0]); var pb := _leave(b.box, a.box[0])
		var y := minf(a.top, b.top) - 0.55
		var span := pa.distance_to(pb)
		if span < 3.0 or span > 24.0: continue
		if not _free(pa, pb, y, blocks, [a.box, b.box]): continue
		used[p[1]] = int(used.get(p[1], 0)) + 1; used[p[2]] = int(used.get(p[2], 0)) + 1
		_string(pa, pb, y, false, out, rng)
	# a house on the side the islands see that has none gets one to a pole on the rim beside it
	var c: Vector3 = k[0]; var mid := Vector2(MID.x - c.x, MID.z - c.z).normalized()
	for i in hs.size():
		var h: Dictionary = hs[i]; var at := Vector2(h.foot.x - c.x, h.foot.z - c.z)
		if used.has(i) or at.normalized().dot(mid) < 0.1: continue
		for turn in [0.42, -0.42, 0.52, -0.52, 0.32, -0.32]:
			var pole := Vector2(c.x, c.z) + at.normalized().rotated(turn) * (float(k[1]) - 1.8)
			var pa := _leave(h.box, pole)
			if pa.distance_to(pole) < 4.0 or not _free(pa, pole, c.y + Kit.POLE, blocks, [h.box]): continue
			_string(pa, pole, minf(c.y + Kit.POLE, float(h.top) - 0.55), true, out, rng); stats.poles += 1
			break

## nothing stands within CLEAR of the way from a to b at the washing's height
static func _free(a: Vector2, b: Vector2, y: float, blocks: Array, but: Array) -> bool:
	for q in range(0, ceili(a.distance_to(b)) + 1):
		var at := a.move_toward(b, q)
		for k in blocks:
			if not but.has(k) and float(k[4]) > y - Kit.DROP - 0.5 and _gap(at, k) < CLEAR: return false
	return true

func _string(pa: Vector2, pb: Vector2, y: float, pole: bool, out: Array, rng: RandomNumberGenerator) -> void:
	var span := pa.distance_to(pb); var n := maxi(1, roundi(span / Kit.BAY)); var sag := span * 0.035
	var pts: Array = []
	for q in n + 1:
		var f := float(q) / n; var h := pa.lerp(pb, f)
		pts.append(Vector3(h.x, y - sag * 4.0 * f * (1.0 - f), h.y))
	for q in n:
		var d: Vector3 = pts[q + 1] - pts[q]; var z := d.cross(Vector3.UP).normalized(); var ph := rng.randf_range(0.01, 1.0)
		out.append([Transform3D(Basis(d / Kit.BAY, Vector3.UP, z), pts[q]), WASH[rng.randi() % WASH.size()], WASH[rng.randi() % WASH.size()], -ph if pole and q == n - 1 else ph])
	stats.lines += 1

static func _leave(b: Array, to: Vector2) -> Vector2:      # where the way from the box's middle to `to` leaves the box
	var d := (to - (b[0] as Vector2)).normalized(); var ax: Vector2 = b[1]
	var dx := absf(d.dot(ax)); var dz := absf(d.dot(Vector2(-ax.y, ax.x)))
	return (b[0] as Vector2) + d * minf(float(b[2]) / maxf(dx, 0.001), float(b[3]) / maxf(dz, 0.001))

func _roofs(hs: Array, vents: Array, flags: Array, cols: Array, rng: RandomNumberGenerator) -> void:
	for h in hs:
		if float(h.ridge) <= 0.0: continue
		var ridge := Vector3(h.xf.origin.x, float(h.top) + float(h.ridge), h.xf.origin.z); var along: Vector3 = h.xf.basis.z
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var roll := rng.randf()
		if part("vents") and roll < 0.8:
			var grey := rng.randf_range(0.78, 0.92)
			for e in ([side] if roll < 0.5 else [side, -side]):
				vents.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU), ridge + along * float(h.s.z) * 0.24 * e), Color(grey, grey, grey * 0.97), Color(0.3, 0.34, 0.38), rng.randf()])
		if part("flags") and (roll < 0.22 or roll >= 0.85):
			_flag(ridge - along * side * (float(h.s.z) * 0.5 - 0.3) + Vector3.DOWN * 0.1, 0.72, flags, cols, rng)

func _spire(t: Node3D, flags: Array, cols: Array, rng: RandomNumberGenerator) -> void:
	for m: MeshInstance3D in t.find_children("*", "MeshInstance3D", true, false):
		_flag(t.transform * (_to(m, t) * SPIRE), 1.4, flags, cols, rng); return

func _flag(at: Vector3, size: float, flags: Array, cols: Array, rng: RandomNumberGenerator) -> void:
	var w := (_sw.global_transform.basis.inverse() * Vector3(W225.dir().x, 0, W225.dir().y)).normalized()      # +Z flies downwind
	flags.append([Transform3D(Basis(Vector3.UP.cross(w), Vector3.UP, w) * size, at), cols[0], cols[1], rng.randf()])

func _mm(mesh: Callable, items: Array, nm: String) -> void:
	if items.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true
	mm.mesh = mesh.call(); mm.instance_count = items.size()
	var box := AABB((items[0][0] as Transform3D).origin, Vector3.ZERO)
	for i in items.size():
		var c: Color = items[i][2]
		mm.set_instance_transform(i, items[i][0]); mm.set_instance_color(i, items[i][1]); mm.set_instance_custom_data(i, Color(c.r, c.g, c.b, items[i][3]))
		box = box.expand((items[i][0] as Transform3D).origin)
	mm.custom_aabb = box.grow(6.0)      # the shader moves them
	var mi := MultiMeshInstance3D.new(); mi.name = nm; mi.multimesh = mm; mi.material_override = Kit.material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_host.add_child(mi)
