extends Node
const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
## water351 (H152, 2026-12-13): water, puddles and wet spots in level 1 look and behave right. `--no-water351` = off.
## The level's water pieces (all existing; nothing new is added):
##   fountain   the Dock Plaza fountain pool (fountain.glb + splash218's wading pool)
##   birdbath   the plaza garden's bird bath (plaza.gd, a 0.62 m disc of plaza "water")
##   gardens    the Roof Gardens' channels and koi pond (garden_kit water, water_hd shader on PC; inter91 wading)
##   react      react44 / react71 puddle and oil discs (splash on runs, ripples under footsteps via react73)
##   look64     glossy puddle decals on the Dock Plaza and Cargo Docks floors (a MultiMesh)
##   look68     oily puddles in the junkyard (two stacked blot decals, a MultiMesh)
##   row52      glossy puddles in Container Row (look52 kit, a MultiMesh)
## (ground.gdshader's procedural wet patches are part of the floor texture, top faces only.)
## See /mnt/project-files/manager/water351/report.md for the audit and what changed.
const Device := preload("res://scripts/device.gd")
const Look64 := preload("res://scripts/level/look64/look64.gd")
const Look68 := preload("res://scripts/level/look68/look68.gd")
const I91 := preload("res://scripts/level/inter91/inter91.gd")
const F506 := preload("res://scripts/level/first506/first506.gd")
const S218 := preload("res://scripts/level/splash218/splash218.gd")

static var ON := not OS.get_cmdline_user_args().has("--no-water351")
static var inst: Node = null
static var spots: Array = []

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)

# ------------------------------------------------------------------ registry
## a spot: { src, kind (pool/puddle/oil), c (surface centre), yaw, hx, hz, round, mi, idx, node }
static func _spot(src: String, kind: String, c: Vector3, yaw: float, hx: float, hz: float, extra := {}) -> Dictionary:
	var d := { src = src, kind = kind, c = c, yaw = yaw, hx = maxf(hx, 0.05), hz = maxf(hz, 0.05), round = true, mi = null, idx = -1, node = null }
	d.merge(extra, true)
	return d

static func _yaw_of(b: Basis) -> float:
	var x := b.x; return atan2(-x.z, x.x)

## the level's water pieces, read back from where they were built (multimesh puddles from their "xforms" meta)
## `found` (first506): the level's candidates, already searched for: { disc, l64, l68, l52 }
static func collect(L: Node3D, found := {}) -> Array:
	var out: Array = []
	if L == null: return out
	# fountain pool (splash218's wading ring) and the bird bath
	out.append(_spot("fountain", "pool", Vector3(S218.C.x, S218.WATER, S218.C.z), 0.0, S218.R_OUT, S218.R_OUT, { r_in = S218.R_IN }))
	var plaza_water = _plaza_water_mat()
	if plaza_water != null:
		for mi in found.disc if not found.is_empty() else L.find_children("*", "MeshInstance3D", true, false):
			if F1167.ON and not is_instance_valid(mi): continue
			var mo := (mi as MeshInstance3D).material_override as StandardMaterial3D
			if mo != null and (mo == plaza_water or (mo.albedo_color.is_equal_approx(plaza_water.albedo_color) and mo.emission_enabled)) and (mi as MeshInstance3D).mesh is CylinderMesh:
				var cm: CylinderMesh = (mi as MeshInstance3D).mesh
				var g: Transform3D = (mi as Node3D).global_transform
				out.append(_spot("birdbath", "pool", g.origin + Vector3(0, cm.height * 0.5, 0), 0.0, cm.top_radius, cm.top_radius, { mi = mi }))
	# Roof Gardens water (inter91's registry)
	for e in I91.water_reg:
		var mi: MeshInstance3D = F1167.here(e.node)
		if not is_instance_valid(mi) or not mi.is_inside_tree(): continue
		var g := mi.global_transform
		out.append(_spot("gardens", "pool", g.origin, _yaw_of(g.basis), float(e.w) * 0.5 * g.basis.x.length(), float(e.d) * 0.5 * g.basis.z.length(),
			{ round = bool(e.round), mi = mi, inv = g.affine_inverse(), w = e.w, d = e.d }))
	# react44 / react71 discs
	for nm in ["React44", "React71"]:
		var r = L.get_node_or_null(nm)
		if r == null: r = L.get_parent().get_node_or_null(nm) if L.get_parent() else null
		if r == null: continue
		for it in r.items:
			if it.kind != "puddle": continue
			var n: Node3D = F1167.here(it.node)
			if not is_instance_valid(n): continue
			var m: Node3D = n.get_child(0) if n.get_child_count() > 0 else n
			var g := m.global_transform
			out.append(_spot("react", "oil" if it.sub == "oil" else "puddle", g.origin + Vector3(0, 0.006, 0), _yaw_of(g.basis), g.basis.x.length(), g.basis.z.length(),
				{ node = n, item = it }))
	# look64 puddle decals
	var t64 = Look64._mats.get("tex_puddle")     # (zfight240 / sort335 hand the decals copies of the material: match the texture)
	if t64 != null:
		for mi in found.l64 if not found.is_empty() else L.find_children("L64_*", "MultiMeshInstance3D", true, false):
			var m64 := (mi as MultiMeshInstance3D).material_override as StandardMaterial3D
			if m64 == null or m64.albedo_texture != t64: continue
			var g: Transform3D = (mi as Node3D).global_transform
			var xfs: Array = mi.get_meta("xforms", [])
			for i in xfs.size():
				var w: Transform3D = g * (xfs[i] as Transform3D)
				out.append(_spot("look64", "puddle", w.origin, _yaw_of(w.basis), 0.48 * w.basis.x.length(), 0.42 * w.basis.z.length(), { mi = mi, idx = i }))
	# look68 oily puddles: the dark blot at each noted puddle spot (and its sheen)
	var p68: Array = Look68._placed.get("puddle", [])
	if not p68.is_empty():
		var cand: Array = []
		for mi in found.l68 if not found.is_empty() else L.find_children("L68_*", "MultiMeshInstance3D", true, false):
			var mm: MultiMesh = (mi as MultiMeshInstance3D).multimesh
			if mm == null or not (mm.mesh is PlaneMesh): continue
			var g: Transform3D = (mi as Node3D).global_transform
			var xfs: Array = mi.get_meta("xforms", [])
			for i in xfs.size(): cand.append([mi, i, g * (xfs[i] as Transform3D)])
		for p: Vector3 in p68:
			var best = null; var sheen = null
			for c in cand:
				var w: Transform3D = c[2]
				var dxz := Vector2(w.origin.x - p.x, w.origin.z - p.z).length()
				if dxz < 0.01 and absf(w.origin.y - p.y) < 0.1: best = c
				elif absf(w.origin.x - p.x - 0.1) < 0.01 and absf(w.origin.z - p.z) < 0.01 and absf(w.origin.y - p.y) < 0.1: sheen = c
			if best == null: continue
			var w2: Transform3D = best[2]
			out.append(_spot("look68", "oil", w2.origin, _yaw_of(w2.basis), 0.42 * w2.basis.x.length(), 0.42 * w2.basis.z.length(),
				{ mi = best[0], idx = best[1], sheen = sheen }))
	# Container Row puddles (look52 kit)
	for mi in found.l52 if not found.is_empty() else L.find_children("L52_puddle*", "MultiMeshInstance3D", true, false):
		var g: Transform3D = (mi as Node3D).global_transform
		var xfs: Array = mi.get_meta("xforms", [])
		for i in xfs.size():
			var w: Transform3D = g * (xfs[i] as Transform3D)
			out.append(_spot("row52", "puddle", w.origin, _yaw_of(w.basis), 1.0 * w.basis.x.length(), 0.7 * w.basis.z.length(), { mi = mi, idx = i }))
	return out

static func _plaza_water_mat():
	var P = load("res://scripts/level/areas/plaza.gd")
	if P == null: return null
	return (P._mats as Dictionary).get("water")

const G662 := preload("res://scripts/level/g662/g662.gd")
## is p inside the spot (grow: metres added to both half extents)
static func inside(s: Dictionary, p: Vector3, grow := 0.0) -> bool:
	var d := p - (s.c as Vector3)
	# g662: the turn was the wrong way round, so a long puddle answered steps beside its ends and not on them. (`at` below has the
	# same slip, but it only samples the floor when the puddles are placed: turning it would move them all)
	var yw := float(s.yaw) if G662.ON else -float(s.yaw)
	var cs := cos(yw); var sn := sin(yw)
	var lx := d.x * cs - d.z * sn; var lz := d.x * sn + d.z * cs
	var hx: float = s.hx + grow; var hz: float = s.hz + grow
	if s.has("r_in") and Vector2(d.x, d.z).length() < float(s.r_in): return false
	if s.round: return (lx * lx) / (hx * hx) + (lz * lz) / (hz * hz) < 1.0
	return absf(lx) < hx and absf(lz) < hz

## world point at local unit coords (u, v in -1..1) of a spot
static func at(s: Dictionary, u: float, v: float) -> Vector3:
	var lx: float = u * float(s.hx); var lz: float = v * float(s.hz)
	var cs := cos(float(s.yaw)); var sn := sin(float(s.yaw))
	return (s.c as Vector3) + Vector3(lx * cs - lz * sn, 0, lx * sn + lz * cs)

# ------------------------------------------------------------------ audit (probe and placement fix)
const SAMPLE := [[0.0, 0.0], [0.5, 0.0], [-0.5, 0.0], [0.0, 0.5], [0.0, -0.5],
	[0.9, 0.0], [-0.9, 0.0], [0.0, 0.9], [0.0, -0.9], [0.64, 0.64], [-0.64, 0.64], [0.64, -0.64], [-0.64, -0.64]]

static func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, mask := 1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask); q.collide_with_areas = false; q.hit_back_faces = false
	return space.intersect_ray(q)

static func _name_of(o: Object) -> String:
	if o == null: return "?"
	var n := o as Node
	if n == null: return o.get_class()
	var s := String(n.name)
	if n.get_parent(): s = String(n.get_parent().name) + "/" + s
	return s

## floor under / walls through / roof over one spot. Returns a dictionary of measures and a list of problems.
static func audit(space: PhysicsDirectSpaceState3D, s: Dictionary) -> Dictionary:
	var c: Vector3 = s.c
	var r := { miss = 0, gap_min = 99.0, gap_max = -99.0, ny_min = 1.0, wall = "", roof = "", roof_all = true, probs = [] }
	var floor_ys: Array = []
	for uv in SAMPLE:
		var p := at(s, uv[0], uv[1])
		var h := _ray(space, p + Vector3(0, 0.6, 0), p + Vector3(0, -0.6, 0))
		if h.is_empty():
			r.miss += 1; continue
		var gap: float = c.y - (h.position as Vector3).y
		r.gap_min = minf(r.gap_min, gap); r.gap_max = maxf(r.gap_max, gap)
		r.ny_min = minf(r.ny_min, (h.normal as Vector3).y)
		floor_ys.append((h.position as Vector3).y)
		# a wall or prop standing through the water: ray from the centre out to this point, low over the floor
		if uv[0] != 0.0 or uv[1] != 0.0:
			for hy in [0.12, 0.5]:
				var w := _ray(space, c + Vector3(0, hy, 0), p + Vector3(0, hy, 0))
				if not w.is_empty() and r.wall == "": r.wall = "%s at %.2f m" % [_name_of(w.collider), (w.position as Vector3).distance_to(c + Vector3(0, hy, 0))]
		# a roof over this point
		var u := _ray(space, p + Vector3(0, 0.3, 0), p + Vector3(0, 14.0, 0))
		if u.is_empty(): r.roof_all = false
		elif r.roof == "" and uv[0] == 0.0 and uv[1] == 0.0: r.roof = "%s %.1f m up" % [_name_of(u.collider), (u.position as Vector3).y - c.y]
	if r.roof == "": r.roof_all = false
	var spread := 0.0
	if floor_ys.size() > 1: spread = floor_ys.max() - floor_ys.min()
	r.spread = spread
	var pool: bool = s.kind == "pool"
	if pool: return r      # (pools are basins: their floor is under the water on purpose)
	if r.miss > 0: r.probs.append("hangs over an edge (%d/%d points over nothing)" % [r.miss, SAMPLE.size()])
	if r.ny_min < 0.985 or spread > 0.06: r.probs.append("on a slope or step (normal y %.3f, floor spread %.2f m)" % [r.ny_min, spread])
	if r.wall != "": r.probs.append("runs under " + r.wall)
	if r.roof_all: r.probs.append("under a roof (" + r.roof + ")")
	if r.gap_max > 0.035: r.probs.append("floats %.0f-%.0f mm over the floor" % [r.gap_min * 1000.0, r.gap_max * 1000.0])
	if r.gap_min < 0.002 and r.miss < SAMPLE.size(): r.probs.append("sinks into the floor (gap %.0f mm)" % (r.gap_min * 1000.0))
	return r

# ------------------------------------------------------------------ placement fix (once, when the level has finished building)
const Ground316 := preload("res://scripts/level/ground316/ground316.gd")
const LIFT := 0.012                 # a flat puddle sits this far over its floor (was 42-50 mm: a visible float at low angles)
var stats := { lowered = 0, moved = 0, shrunk = 0, hidden = 0, kept = 0, steps = 0, lands = 0, dashes = 0, shots = 0, bots = 0, people = 0, place_ms = 0 }
var log_on := a("--water351-log")
var phone := Device.phone()
var L: Node3D
var ready_done := false

func _ready() -> void:
	inst = self
	L = get_parent()
	process_physics_priority = 150      # after the player (grounded / landing known)
	if not phone:      # (phones: the one-off placement fix only; the reactions below are PC only)
		var pre := Pre.new(); pre.w = self; pre.name = "Water351Pre"; pre.process_physics_priority = -149   # after kick216's own tint node
		add_child.call_deferred(pre)
	else: set_physics_process(false)
	_setup.call_deferred()

func _exit_tree() -> void:
	if inst == self: inst = null

func _setup() -> void:
	var F := preload("res://scripts/level/flake265/flake265.gd")
	# wait for the late builders: react44/71 discs, look64 / look68 / look52 batches, ground321's set-down, inter91's registry
	var last := -1; var same := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:
		for i in 15:
			if not await F.frame(self, true): return
		var now: Variant = await F506.water(self, L)
		if now == null: return
		var n: int = now.size()
		same = same + 1 if n == last else 0
		last = n
		if same >= 3 and Time.get_ticks_msec() - t0 > 3000: break
	var all: Variant = await F506.water(self, L)
	if all == null: return
	spots = all
	await _place()
	if _gone: return
	stats.place_ms += int((Time.get_ticks_usec() - _slice) / 1000.0)
	all = await F506.water(self, L)
	if all == null: return
	spots = all.filter(func(s): return not bool(s.get("gone", false)) and not _hidden(s))
	if not phone and not a("--no-water351-wind"): _wind_water()
	ready_done = true
	if log_on: print("[water351] ready: %d spots %s" % [spots.size(), stats])
	if log_on: get_tree().root.tree_exiting.connect(func(): print("[water351] at exit ", stats))

func _hidden(s: Dictionary) -> bool:
	if s.src == "react": return not (s.node as Node3D).visible
	if s.mi is MultiMeshInstance3D and s.idx >= 0:
		var xfs: Array = (s.mi as Node).get_meta("xforms", [])
		return s.idx < xfs.size() and (xfs[s.idx] as Transform3D).basis.x.length() < 0.01
	return false

## lower the floating decals, move puddles off steps / walls / props / roofed floors to a clear spot close by
var _slice := 0
## sliced: at most ~4 ms of placement rays in one frame
var _gone := false      # the level went during a wait (is_inside_tree() still says yes then)
func _breathe() -> bool:
	var us := Time.get_ticks_usec()
	if us - _slice < 4000: return true
	stats.place_ms += int((us - _slice) / 1000.0)
	if not await preload("res://scripts/level/o870/o870.gd").frame(self, true): _gone = true; return false
	_slice = Time.get_ticks_usec()
	return true

func _place() -> void:
	if a("--no-water351-place"): return
	var space := L.get_world_3d().direct_space_state
	var row_marks: Variant = await _row_marks()
	if row_marks == null: return      # o984: the level went meanwhile
	var taken: Array = []
	for s in spots:
		if s.kind != "pool": taken.append(s)
	_slice = Time.get_ticks_usec()
	for s in spots:
		if not await _breathe(): return
		if s.kind == "pool" or s.src == "look68": continue      # (look68's oily puddles were set down by ground321; the one under a scrap pile moves)
		var r := audit(space, s)
		var bad := false
		for pr: String in r.probs:
			if not pr.begins_with("floats") and not pr.begins_with("sinks"): bad = true
		if bad:
			var best: Dictionary = await _find_spot(space, s, taken, (s.c as Vector3).y - r.gap_max)
			if _gone: return
			if best.is_empty():
				_set_spot(s, null, 0.0, row_marks); stats.hidden += 1
				if log_on: print("[water351] hid %s at %s: %s" % [s.src, s.c, r.probs])
			else:
				if log_on: print("[water351] moved %s %s -> %s (x%.2f): %s" % [s.src, s.c, best.c, best.k, r.probs])
				_set_spot(s, best.c, best.k, row_marks)
				if best.k < 1.0: stats.shrunk += 1
				else: stats.moved += 1
			continue
		if s.src in ["look64", "row52"] and r.gap_max > 0.03 and r.miss == 0:
			_set_spot(s, s.c - Vector3(0, r.gap_max - _lift_of(s), 0), 1.0, row_marks)
			stats.lowered += 1
		else: stats.kept += 1
	# the junkyard's oily puddle that runs under a scrap pile
	for s in spots:
		if s.src != "look68": continue
		if not await _breathe(): return
		var r := audit(space, s)
		if r.wall != "" or r.miss > 0 or r.spread > 0.06:
			var best: Dictionary = await _find_spot(space, s, taken, (s.c as Vector3).y - r.gap_max)
			if _gone: return
			if best.is_empty(): _set_spot(s, null, 0.0, row_marks); stats.hidden += 1
			else:
				_set_spot(s, best.c, best.k, row_marks); stats.moved += 1
				if log_on: print("[water351] moved look68 %s -> %s" % [s.c, best.c])

## the nearest clear, flat, open-sky spot (same puddle, maybe a little smaller), not over another puddle or a kept spot
func _find_spot(space: PhysicsDirectSpaceState3D, s: Dictionary, taken: Array, fy0: float) -> Dictionary:
	var c0: Vector3 = s.c
	for k in [1.0, 0.75]:
		var d := 0.6
		while d <= 4.2:
			for i in 16:
				var ang := TAU * i / 16.0 + d
				var p := c0 + Vector3(cos(ang) * d, 0, sin(ang) * d)
				# the floor there (same level, within a few cm)
				var h := _ray(space, p + Vector3(0, 0.6, 0), p + Vector3(0, -0.6, 0))
				if h.is_empty() or absf((h.position as Vector3).y - fy0) > 0.05: continue
				if not await _breathe(): return {}
				var t := s.duplicate(); t.c = Vector3(p.x, (h.position as Vector3).y + _lift_of(s), p.z); t.hx = s.hx * k; t.hz = s.hz * k
				var r := audit(space, t)
				var ok := true
				for pr: String in r.probs:
					if not pr.begins_with("floats") and not pr.begins_with("sinks"): ok = false
				if r.roof != "" : ok = false        # (not even partly roofed)
				if not ok: continue
				if s.src == "look64" and (Look64._kept(t.c) or Look64._by_label(t.c, 2.0)): continue
				var clash := false
				for o in taken:
					if o == s: continue
					var od: Vector3 = o.c
					if absf(od.y - t.c.y) < 1.0 and Vector2(od.x - t.c.x, od.z - t.c.z).length() < maxf(t.hx, t.hz) + maxf(o.hx, o.hz) + 0.4: clash = true; break
				if clash: continue
				return { c = t.c, k = k }
			d += 0.4
	return {}

func _lift_of(s: Dictionary) -> float:
	match s.src:
		"look64": return LIFT
		"row52": return LIFT
		"react": return 0.02
	return 0.013

## Container Row's painted ring and chevrons (the puddles must stay over them, not under)
func _row_marks() -> Variant:
	var out: Array = []
	const O984 := preload("res://scripts/level/o984/o984.gd")
	var gs: Variant = L.find_children("L52_*", "MultiMeshInstance3D", true, false) if not O984.ON else await preload("res://scripts/level/load501/load501.gd").all(L, "MultiMeshInstance3D", self)
	if gs == null: return null
	for mi in gs:
		if not is_instance_valid(mi): continue
		var nm := String(mi.name)
		if not (nm.begins_with("L52_ring") or nm.begins_with("L52_chev")): continue
		var g: Transform3D = (mi as Node3D).global_transform
		for xf in mi.get_meta("xforms", []):
			var w: Transform3D = g * (xf as Transform3D)
			out.append([w.origin, maxf(w.basis.x.length(), w.basis.z.length()) * 0.5, nm.begins_with("L52_ring_a")])
	return out

## move / shrink / hide one puddle (pos null = hide), keeping its yaw
func _set_spot(s: Dictionary, pos, k: float, row_marks: Array) -> void:
	if s.src == "react":
		var n: Node3D = s.node
		if pos == null: n.visible = false; return
		var it: Dictionary = s.item
		var d: Vector3 = (pos as Vector3) - (s.c as Vector3)
		n.global_position += d
		it.home = (it.home as Vector3) + d
		if k < 1.0:
			var m: Node3D = n.get_child(0)
			m.scale = Vector3(m.scale.x * k, m.scale.y, m.scale.z * k)
			it.rad = float(it.rad) * k; it.reach = float(it.rad) + 0.4
		return
	var mi: MultiMeshInstance3D = s.mi
	var xfs: Array = mi.get_meta("xforms", [])
	if s.idx < 0 or s.idx >= xfs.size(): return
	var xf: Transform3D = xfs[s.idx]
	var g := mi.global_transform
	if pos == null:
		xf.basis = xf.basis.scaled(Vector3(0.001, 1, 0.001))     # (a multimesh instance can't be removed: shrink it away)
	else:
		var p: Vector3 = pos
		if s.src == "row52":
			for m in row_marks:       # over a painted ring / chevron: stay just over the paint (34-36 mm)
				var mc: Vector3 = m[0]; var dd := Vector2(mc.x - p.x, mc.z - p.z).length()
				var ext := maxf(float(s.hx), float(s.hz)) * k
				var over: bool = (absf(dd - float(m[1])) < ext + 0.1) if m[2] else (dd < ext + float(m[1]))
				if over: p.y = maxf(p.y, mc.y + 0.003)
		var wp := g.affine_inverse() * p
		xf.origin = wp
		if k < 1.0: xf.basis = xf.basis.scaled_local(Vector3(k, 1, k))
	xfs[s.idx] = xf
	mi.multimesh.set_instance_transform(s.idx, xf)
	if s.src == "look68" and pos != null:      # (collect() finds look68's puddles by their noted spot)
		var pl: Array = Look68._placed.get("puddle", [])
		for i in pl.size():
			var q: Vector3 = pl[i]
			if Vector2(q.x - (s.c as Vector3).x, q.z - (s.c as Vector3).z).length() < 0.01: pl[i] = Vector3((pos as Vector3).x, q.y, (pos as Vector3).z)
	Ground316.sync_batcher(mi)
	if s.has("sheen") and s.sheen != null:     # look68: the oily sheen rides along
		var sh: Array = s.sheen
		var smi: MultiMeshInstance3D = sh[0]
		var sx: Array = smi.get_meta("xforms", [])
		var sxf: Transform3D = sx[sh[1]]
		if pos == null: sxf.basis = sxf.basis.scaled(Vector3(0.001, 1, 0.001))
		else: sxf.origin += smi.global_transform.basis.inverse() * ((pos as Vector3) - (s.c as Vector3))
		sx[sh[1]] = sxf; smi.multimesh.set_instance_transform(sh[1], sxf); Ground316.sync_batcher(smi)

# ------------------------------------------------------------------ Roof Gardens water drifts with the shared wind (PC)
static func _windy(code: String) -> String:
	code = code.replace("varying vec3 wpos;", "varying vec3 wpos;\nglobal uniform vec4 wind225;   // water351: ripples drift downwind")
	return code.replace("TIME * vec2(0.13, 0.07)", "- TIME * wind225.xy * 0.15").replace("TIME * vec2(0.09, 0.17)", "TIME * wind225.xy * 0.22")

func _wind_water() -> void:
	var W225 := preload("res://scripts/level/wind225/wind225.gd")
	if not W225.on(): return
	W225.ensure()
	var done := {}
	for e in I91.water_reg:
		var mi: MeshInstance3D = F1167.here(e.node)
		if not is_instance_valid(mi): continue
		var m := mi.material_override as ShaderMaterial
		if m == null or m.shader == null or done.has(m.shader): continue
		done[m.shader] = true
		var code := m.shader.code
		if not code.contains("float ripple(vec2 p)") or code.contains("water351") and not m.shader.has_meta("o618_wind"): continue
		if not m.shader.has_meta("o618_wind"): m.shader.code = _windy(code)      # (o618: gardens_look made it with the wind in)
		stats["wind"] = int(stats.get("wind", 0)) + 1

# ------------------------------------------------------------------ is Vesk standing in water (kick216 asks)
class Pre extends Node:
	var w: Node
	func _physics_process(_dt: float) -> void:
		if w._wet_now(): FX.dust_tint = SPRAY

const SPRAY := Color(0.82, 0.9, 0.96)

## kick216._surface(): Vesk's feet are in water (no grit / splinters / dust in the floor's colour)
static func wet() -> bool:
	return ON and inst != null and is_instance_valid(inst) and inst._wet_now()

var _wet_f := -1
var _wet_v := false
func _wet_now() -> bool:
	if not ready_done or phone: return false
	var f := Engine.get_physics_frames()
	if f == _wet_f: return _wet_v
	_wet_f = f
	_wet_v = false
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return false
	var pp: Vector3 = pl.global_position
	for s in _near:
		if _in(s, pp): _wet_v = true; break
	return _wet_v

## Vesk / a bot / a person at p is in this water (pools: down to their floor)
func _in(s: Dictionary, p: Vector3) -> bool:
	var c: Vector3 = s.c
	var rr: float = float(s.hx) + float(s.hz)
	if absf(p.x - c.x) > rr or absf(p.z - c.z) > rr: return false
	var dy: float = p.y - c.y
	if s.kind == "pool":
		if dy > 0.35 or dy < -0.8: return false
	elif absf(dy) > 0.3: return false
	return inside(s, p)

# ------------------------------------------------------------------ reactions (PC; phones keep react44/73, inter91 and splash218's own)
var _near: Array = []
var _near_t := 0.0
var _prev_ground := true
var _vy_min := 0.0
var _stride := 0.0
var _last := Vector3.INF
var _was_dash := false
var _in_prev := false
var _snd_cd := 0.0
var _who := {}          # instance id -> [last ripple pos, previous height over the water]
var _who_t := 0.0
var _ppl_t := 0
var _crowd_retry := 0
var _who_ppl := {}
var _crowd: Node = null
var _r73: Node = null

func _physics_process(dt: float) -> void:
	if not ready_done or phone: return
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	var pp: Vector3 = pl.global_position
	_snd_cd = maxf(0.0, _snd_cd - dt)
	_near_t -= dt
	if _near_t <= 0.0:
		_near_t = 0.25
		_near = spots.filter(func(s): return (s.c as Vector3).distance_squared_to(pp) < 900.0)
	if _near.is_empty(): _last = pp; _prev_ground = pl.grounded; return
	_vesk(pl, pp, dt)
	_who_t -= dt
	if _who_t <= 0.0:
		_who_t = 0.1
		_actors(pp)

## Vesk on the puddles nothing answered before (look64 / look68 / row52); the others have their own (react44/73, inter91, splash218)
func _vesk(pl, pp: Vector3, dt: float) -> void:
	var g: bool = pl.grounded
	var vel: Vector3 = pl.velocity
	var hs := Vector2(vel.x, vel.z).length()
	var impact := 0.0
	if not g: _vy_min = minf(_vy_min, vel.y)
	elif not _prev_ground:
		impact = -_vy_min; _vy_min = 0.0
	_prev_ground = g
	var dashing: bool = float(pl.dash_t) > 0.0
	var dash_start := dashing and not _was_dash
	_was_dash = dashing
	var s := _spot_at(pp, true)
	if s.is_empty() or not g or bool(pl.get("riding")):
		_stride = 0.0; _last = pp; _in_prev = false; return
	var entered := not _in_prev
	_in_prev = true
	var foot := Vector3(pp.x, float((s.c as Vector3).y) + 0.02, pp.z)
	if impact > 4.0:
		stats.lands += 1
		_ring(s, foot, clampf(0.8 + impact / 12.0, 0.8, 1.7), true)
		if I91.inst != null and is_instance_valid(I91.inst) and impact > 8.0: I91.inst._burst("spray", foot + Vector3(0, 0.05, 0), clampf(impact / 16.0, 0.5, 1.0))
	elif dash_start:
		stats.dashes += 1
		_ring(s, foot, 1.1, true)
	elif entered and hs > 2.0:      # the first foot down in the water
		_stride = 0.0
		stats.steps += 1
		_ring(s, foot, 0.6 + 0.5 * minf(hs / 12.0, 1.0), true)
	elif hs > 2.0 and _last != Vector3.INF:
		_stride += Vector2(pp.x - _last.x, pp.z - _last.z).length()
		if _stride >= (1.9 if hs > 7.0 else 1.2):
			_stride = 0.0
			stats.steps += 1
			var fwd := Vector3(vel.x, 0, vel.z) / hs
			_ring(s, foot - fwd * 0.3, 0.6 + 0.5 * minf(hs / 12.0, 1.0), true)
	_last = pp

## the spot under p; only_new: only the puddles without their own Vesk reactions
func _spot_at(p: Vector3, only_new := false) -> Dictionary:
	for s in _near:
		if only_new and not (s.src in ["look64", "look68", "row52"]): continue
		if _in(s, p): return s
	return {}

## bots and people walking / rolling / landing in any water near Vesk
func _actors(pp: Vector3) -> void:
	var seen := {}
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or not (b is Node3D): continue
		var bp: Vector3 = (b as Node3D).global_position
		if absf(bp.x - pp.x) > 30.0 or absf(bp.z - pp.z) > 30.0: continue
		_actor(b, bp, pp, seen, true)
	_ppl_t -= 1
	if _ppl_t <= 0:         # (people walk slowly: every third pass is enough)
		_ppl_t = 3
		if (_crowd == null or not is_instance_valid(_crowd)) and Time.get_ticks_msec() > _crowd_retry:
			_crowd_retry = Time.get_ticks_msec() + 10000      # (a whole-tree search: not every pass)
			_crowd = _find_crowd()
	else:
		for id in _who.keys():
			if not seen.has(id) and _who_ppl.has(id): seen[id] = true
	if _crowd != null and _ppl_t == 3:
		for q in _crowd.people:
			if not bool(q.get("near", true)): continue
			var n = q.get("node")
			if n == null or not is_instance_valid(n) or not (n as Node3D).visible: continue
			var p: Vector3 = (n as Node3D).global_position
			if p.distance_squared_to(pp) > 900.0: continue
			_actor(n, p, pp, seen, false)
			if seen.has(n.get_instance_id()): _who_ppl[n.get_instance_id()] = true
	for id in _who.keys():
		if not seen.has(id): _who.erase(id); _who_ppl.erase(id)

func _actor(n: Object, p: Vector3, pp: Vector3, seen: Dictionary, bot: bool) -> void:
	if p.distance_squared_to(pp) > 900.0: return
	var s := {}
	for t in _near:
		var tc: Vector3 = t.c
		var rr: float = float(t.hx) + float(t.hz)
		if absf(p.x - tc.x) > rr or absf(p.z - tc.z) > rr: continue     # (quick reject)
		if t.src == "fountain" and bot: continue      # (splash218 answers bots landing in the fountain)
		var dy: float = p.y - tc.y
		if dy < 6.0 and dy > -0.8 and inside(t, p): s = t; break
	if s.is_empty(): return
	var id := n.get_instance_id()
	seen[id] = true
	var h: float = p.y - float((s.c as Vector3).y)
	var foot := Vector3(p.x, float((s.c as Vector3).y) + 0.02, p.z)
	if not _who.has(id):
		_who[id] = [p, h]
		if h < 0.4: return
	var w: Array = _who[id]
	if float(w[1]) > 0.5 and h <= 0.4:          # came down into it
		if bot: stats.bots += 1
		else: stats.people += 1
		_ring(s, foot, 1.2, bot)
		w[0] = p
	elif h <= 0.4 and Vector2(p.x - (w[0] as Vector3).x, p.z - (w[0] as Vector3).z).length() > (1.0 if bot else 0.9):
		if bot: stats.bots += 1
		else: stats.people += 1
		_ring(s, foot, 0.7 if bot else 0.5, false)
		w[0] = p
	w[1] = h

func _find_crowd() -> Node:
	if L != null and is_instance_valid(L):     # spike532
		var c: Node = preload("res://scripts/level/spike532/spike532.gd").named(L, "Crowd")
		if c != null and c.get_script() != null and String(c.get_script().resource_path).ends_with("panic/crowd.gd"): return c
	for n in get_tree().root.find_children("Crowd", "Node", true, false):
		if n.get_script() != null and String(n.get_script().resource_path).ends_with("panic/crowd.gd"): return n
	return null

## a ring on the water (react73's ring + splash sound for Vesk; inter91's ring and a quieter splash for the rest)
func _ring(s: Dictionary, pos: Vector3, size: float, loud: bool) -> void:
	if _r73 == null or not is_instance_valid(_r73): _r73 = preload("res://scripts/level/spike532/spike532.gd").named(L, "React73")     # spike532
	var oil: bool = s.kind == "oil"
	if s.kind == "pool" and I91.inst != null and is_instance_valid(I91.inst) and I91.inst.stats.ready:
		if loud: I91.inst._splash(pos, size, size > 1.1)
		else:
			I91.inst._ripple(pos, size)
			if _snd_cd <= 0.0: _snd_cd = 0.25; AE.play3("s50_splash", pos, -22.0, 1.15, 0.12, 0.12)
		return
	if _r73 != null and (loud or _snd_cd <= 0.0):
		if not loud: _snd_cd = 0.25
		_r73._ripple(pos, preload("res://scripts/level/g654/g654.gd").fit(s, pos, size), not oil)
		return
	if I91.inst != null and is_instance_valid(I91.inst): I91.inst._ripple(pos, size)

const AE := preload("res://scripts/systems/ambient_emitters.gd")

# ------------------------------------------------------------------ shots (impactfx336.water() asks first)
## a shot came down on water: a splash, and no floor dust / sparks / scorch mark under it
static func shot(pos: Vector3, n: Vector3) -> bool:
	if not ON or inst == null or not is_instance_valid(inst) or not inst.ready_done or inst.phone or n.y < 0.5: return false
	return inst._shot(pos)

func _shot(pos: Vector3) -> bool:
	for s in spots:
		if s.src == "fountain": continue       # (splash218's own)
		var c: Vector3 = s.c
		if absf(c.x - pos.x) > 6.5 or absf(c.z - pos.z) > 6.5: continue
		var dy: float = pos.y - c.y
		if s.kind == "pool":
			if dy > 0.06 or dy < -0.8: continue
		elif dy > 0.06 or dy < -0.08: continue
		if not inside(s, pos): continue
		stats.shots += 1
		var at := Vector3(pos.x, c.y + 0.02, pos.z)
		if s.kind == "pool" and I91.inst != null and is_instance_valid(I91.inst) and I91.inst.stats.ready: I91.inst._splash(at, 0.7, false)
		else: _ring(s, at, 0.55, true)
		return true
	return false
