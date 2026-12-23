extends Node
## cam187 (`--no-cam187` = off; `--cam187-log` prints what it hides; PC / web only, the phone build is not touched): the fight camera never
## has a big near prop across the picture. Beta pass 39: in the docks fight a teal container covered the left half of the view while Vesk
## hugged it (and one frame was solid dark brown, the lens inside a prop), and in the plaza fight a striped stall awning filled a third of the
## screen. cam146 clears what touches the lens or blocks the line to Vesk, cam160 the loose props; neither looks at how much of the PICTURE
## a near prop takes, and the stall awnings (thin cloth slats, merged into the static batches) were not hideable at all. This adds:
##  - UNITS    cam146's recorded blocks (containers, stacks, crates: all the meshes of one body) and the stall / shop awnings (the thin overhead
##             cloth slats and their valances, one unit per stall; found by their cloth material, given a note so the static batcher leaves
##             them separate; at most 120 pieces).
##  - COVER    every frame the units whose box (grown 5 m) holds the lens are tested with 15 rays through the picture (centre, corners, edges,
##             4.6 m, against their real triangles). Four or more rays that hit a unit nearer than Vesk, or the lens inside one, take it off
##             the render layers AT ONCE (lens_hide.gd, counted, so cam146 / cam149 / cam160 / fix142 can hold the same mesh) and it stays off
##             for 0.6 s after the view is clear, and while the lens is within 1.2 m of its box (no pop at the lens).
##  - NEVER    what Vesk stands on, and at most 10 units at a time. Colliders and physics are untouched.
## cam188 (`--no-cam188` = off) extends the same director: the plaza's two fingerposts (a tall dark post, six arrow boards, their lettering) are
## multimesh instances plus Label3D, so they get a unit of their own (`_register_posts`; hidden by zeroing their instances and a layer hide on
## the lettering, three rays are enough because they are thin), and an overhead cloth unit whose canopy fills the top third of the picture
## (3+ of the 5 upper rays) is hidden too, not only one that fills the picture.
## cam188 also keeps the lens out of the plaza fountain's bowl and water (cam188/lens_guard.gd).
## The low camera behind a flying enemy is camera_rig.gd's `_lift187` (the pivot rises as the view pitches up, so the lens stays about 0.9 m
## above his feet instead of sitting on the floor under the flyer). Cost: a box test per unit per frame, rays only for the few units near
## the lens; nothing allocated per frame after a mesh's first use. Dev tools: scripts/level/cam187/cam187_probe.gd.

const D506 := preload("res://scripts/level/draw506/draw506.gd")   # its put() moves an instance and its shadow
const Device := preload("res://scripts/device.gd")
const LH := preload("res://scripts/level/cam146/lens_hide.gd")
const Guard := preload("res://scripts/level/cam188/lens_guard.gd")
const P193 := preload("res://scripts/level/perf193/perf193.gd")
const C220 := preload("res://scripts/level/cam220/cam220.gd")   # cam220: the later fights' props as units too
const P238 := preload("res://scripts/level/perf238/perf238.gd")   # perf238: box test before the triangle test
const C227 := preload("res://scripts/level/canopy227/canopy227.gd")   # canopy227: cloth over the lens is cast to full reach
const C331 := preload("res://scripts/level/cam331/cam331.gd")   # cam331: Gizmart actors, breakable crates
const C325 := preload("res://scripts/level/cam325/cam325.gd")   # cam325: more units (beta pass 46)
const F343 := preload("res://scripts/level/fix343/fix343.gd")   # fix343: far stacks (beta pass 47)
const P500 := preload("res://scripts/level/phase500/phase500.gd")   # phase500: the list is made a slice a frame
const C495U := preload("res://scripts/level/cam495/cam495_units.gd")   # cam495
const O636 := preload("res://scripts/level/o636/o636.gd")   # o636: units out of reach rest, rays per piece
const MAX_HID := 10
const HOLD := 0.6
const REACH := 4.6
const NEAR := 5.0
const COVER_N := 4
const POST_N := 3                   # cam188: rays that hide a thin tall post / board unit
const TOP_N := 3                    # cam188: upper-picture rays (SAMPLES 1, 2, 9, 5, 6) that hide an overhead cloth unit
const TOP_RAYS := [1, 2, 9, 5, 6]
const ZERO := Vector3(0.0001, 0.0001, 0.0001)

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-cam187") and not Device.phone()
const O898 := preload("res://scripts/level/o898/o898.gd")
static var _on188 := not a("--no-cam188")
static func on188() -> bool: return _on188 if O898.ON else not a("--no-cam188")      # o898: asked for every prop, every frame

var log_on := a("--cam187-log")
var awnings: Array = []             # { ms: Array, box: AABB, name: String }
var hid: Dictionary = {}            # key -> { u, hold }
var stats := {awnings = 0, hides = 0, cover_hides = 0, inside_hides = 0}
var _tris: Dictionary = {}
var _pl: Node3D
var _rt := 0.0
var _job: P500.Units                # phase500: the next list, in the making
var _units: Array = []              # awnings + cam146 blocks, rebuilt every 2 s
var _dirs: Array[Vector3] = []
var _hit := {}
const SAMPLES: Array[Vector2] = [Vector2(0.5, 0.5), Vector2(0.1, 0.12), Vector2(0.9, 0.12), Vector2(0.1, 0.88), Vector2(0.9, 0.88),
	Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.3, 0.7), Vector2(0.7, 0.7), Vector2(0.5, 0.15), Vector2(0.5, 0.85),
	Vector2(0.15, 0.5), Vector2(0.85, 0.5), Vector2(0.3, 0.5), Vector2(0.7, 0.5)]
const AXES := [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]

const F713 := preload("res://scripts/level/f713/f713.gd")     # f713: a hidden crate or shop still answers the rays
func _ready() -> void:
	if a("--f713-probe"): add_child(load("res://scripts/level/f713/f713_probe.gd").new())
	if not on(): set_process(false); return
	process_priority = 135            # after cam146 / cam149 / cam160
	_register.call_deferred()
	if S500.ON:
		_tris500 = S500.Tris.new(); S500.tris = _tris500
		Snd._load_script()

var _tris500: S500.Tris
func _exit_tree() -> void:
	if _tris500 == null: return
	if S500.tris == _tris500: S500.tris = null
	if S500.CHECK: print("[spike500-check] triangles made ahead: ", _tris500.stats)
	_tris500.close(); _tris500 = null

## the thin cloth pieces overhead (stall roofs, shop canopies, their valances): one unit per parent
func _register() -> void:
	var L = Game.level
	if L == null: return
	if on188():
		Guard.setup(L)
		var tf := preload("res://scripts/level/cam188/tram_fix.gd").apply(L)
		if log_on: print("[cam188] tram chassis materials lifted: %d" % tf)
	var groups: Dictionary = {}
	var n_all := 0
	for n in L.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null or m.skin != null or m.layers == 0 or n_all >= 120: continue
		var top := String(L.get_path_to(m).get_name(0))
		if top.begins_with("StaticBatches") or top.begins_with("WorldBeyond") or top.begins_with("SkyWorld"): continue
		var mat := m.get_active_material(0)
		if not (mat is BaseMaterial3D): continue
		var tex := (mat as BaseMaterial3D).albedo_texture
		if tex == null or not String(tex.resource_path).ends_with("cloth_albedo.png"): continue
		var bx: AABB = m.global_transform * m.get_aabb()
		var s := bx.size
		if bx.position.y < 1.6 or maxf(s.x, maxf(s.y, s.z)) > 12.0 or minf(s.x, minf(s.y, s.z)) > 0.8: continue          # (overhead and thin: a roof slat, a valance, a banner)
		var p := m.get_parent()
		if p == null: continue
		var key := m.get_instance_id() if (p == L or p.get_child_count() > 40) else p.get_instance_id()          # (a piece merged straight under the level is a unit of its own)
		if not groups.has(key): groups[key] = { ms = [], box = bx, name = String(m.name if p == L else p.name) }
		groups[key].ms.append(m)
		groups[key].box = (groups[key].box as AABB).merge(bx)
		n_all += 1
		if not m.has_meta(&"cam187"): m.set_meta(&"cam187", true)       # a note, so the static batcher leaves it alone
	for k in groups: awnings.append(groups[k])
	if on188(): _register_posts(L)
	stats.awnings = awnings.size()
	if log_on:
		print("[cam187] %d awning units, %d pieces kept out of the batcher" % [awnings.size(), n_all])
		if a("--cam188-units"):
			for u in awnings: print("[cam188-unit] ", u.name, " box ", (u.box as AABB).position.snapped(Vector3(.1, .1, .1)), (u.box as AABB).size.snapped(Vector3(.1, .1, .1)), " pieces ", u.ms.size())

## cam188: the plaza hub fingerposts (plaza_hub.gd): per post one unit of its multimesh instances (post + arrow boards) and its Label3D lettering
func _register_posts(L: Node) -> void:
	var hub := L.get_node_or_null("PlazaHub")
	if hub == null: return
	var HUB := preload("res://scripts/level/plaza/plaza_hub.gd")
	for p in HUB.POSTS:
		var u := { ms = [], mm = [], lb = [], box = AABB(), name = "hubpost", thin = true }
		var first := true
		for c in hub.get_children():
			if c is MultiMeshInstance3D:
				var mmi := c as MultiMeshInstance3D
				var mm := mmi.multimesh
				if mm == null or mm.mesh == null: continue
				for i in mm.instance_count:
					var xf: Transform3D = mm.get_instance_transform(i)
					if Vector2(xf.origin.x - p.x, xf.origin.z - p.z).length() > 0.25: continue
					var g: Transform3D = mmi.global_transform * xf
					var bx: AABB = g * mm.mesh.get_aabb()
					u.mm.append({ n = mmi, i = i, xf = xf, g = g })
					u.box = bx if first else (u.box as AABB).merge(bx)
					first = false
			elif c is Label3D and Vector2(c.position.x - p.x, c.position.z - p.z).length() < 2.4:
				u.lb.append(c)
				u.box = (u.box as AABB).merge(AABB(c.global_position - Vector3(0.1, 0.1, 0.1), Vector3(0.2, 0.2, 0.2)))
		if not u.mm.is_empty():
			u.key = hash(u.mm[0].n) + int(p.x * 100.0) + int(p.z * 7.0)
			awnings.append(u)
			if log_on: print("[cam188] hub post unit at ", p, ": %d instances, %d labels, box %s" % [u.mm.size(), u.lb.size(), (u.box as AABB).size.snapped(Vector3(.1, .1, .1))])

func _hide_unit(u: Dictionary) -> void:
	for m in u.ms: if is_instance_valid(m): LH.hide(m)
	if u.has("mm"):
		for e in u.mm:
			if is_instance_valid(e.n): D506.put(e.n.multimesh, e.i, Transform3D(Basis.from_scale(ZERO), e.xf.origin))
		for l in u.lb: if is_instance_valid(l): LH.hide(l)

func _show_unit(u: Dictionary) -> void:
	for m in u.ms: if is_instance_valid(m): LH.show(m)
	if u.has("mm"):
		for e in u.mm:
			if is_instance_valid(e.n): D506.put(e.n.multimesh, e.i, e.xf)
		for l in u.lb: if is_instance_valid(l): LH.show(l)

## the box and hash key of a unit (the hub posts have no MeshInstance3D to hash)
func _key(u: Dictionary) -> int:
	if u.has("key"): return u.key
	return hash(u.ms[0]) if is_instance_valid(u.ms[0]) else 0

const P420 := preload("res://scripts/level/perf420/perf420.gd")
var _blk := {}        # perf420: cam146 block rid -> its unit
## the whole list at once (phase500: the pieces below, which it otherwise takes a slice a frame)
func _refresh() -> void:
	var l := P500.Units.new()
	while not l.step(self): pass
	_units.assign(l.out)

func add_static(to: Array, part: int) -> void:
	if part == 2: add_static(to, 4)
	match part:
		0:
			if C220.ON: to.append_array(C220.units(Game.level))
			to.append_array(preload("res://scripts/level/cam293/cam293.gd").units(Game.level))     # cam293: hint signs (no collider) as units
		1: to.append_array(C325.units(Game.level))     # cam325: plaza shop awnings, arena back stacks
		4:
			to.append_array(preload("res://scripts/level/swing380/swing380.gd").units(Game.level))     # swing380: the docks cargo lift beside the hook 6 swing
			to.append_array(preload("res://scripts/level/body414/body414.gd").units(Game.level))     # body414: gadget lock padlocks (beta 55 vault board)
		2: to.append_array(C495U.units(Game.level))     # cam495: loose props outside the later fights
		3:
			F343.tune(to)     # fix343: bale stacks are seen from further off
			preload("res://scripts/level/fix371/fix371_lip.gd").tune(to, hid)     # fix371: a baled cover block's glowing lip hides with its stack

func block_ids() -> Array:
	var d := get_parent().get_node_or_null("Cam146") if get_parent() else null
	return (d.blocks as Dictionary).keys() if d != null and d.get("blocks") != null else []

func add_block(rid, to: Array) -> void:
	var d := get_parent().get_node_or_null("Cam146") if get_parent() else null
	if d == null or not d.blocks.has(rid): return
	var e: Dictionary = d.blocks[rid]
	var ms: Array = e.ms
	if ms.is_empty() or not is_instance_valid(e.n): return
	if P420.ON:      # perf420: one unit per block, kept between refreshes (and its cached box with it)
		var c: Dictionary = _blk.get(rid, {})
		if c.is_empty() or not is_same(c.ms, ms):
			c = { ms = ms, box = AABB(), name = String((e.n as Node).name), blk = true }
			_blk[rid] = c
		to.append(c)
		return
	to.append({ ms = ms, box = AABB(), name = String((e.n as Node).name), blk = true })

const S500 := preload("res://scripts/level/spike500/spike500.gd")
var _next500: Array = []        # spike500: a list that is whole, not in use yet
var _near500 := S500.Near.new()
var _near2: S500.Near           # and what is near the lens in it

func _lens(cam: Camera3D) -> Vector3:
	if cam.get_parent() is SpringArm3D:
		var arm := cam.get_parent() as SpringArm3D
		return arm.global_transform * Vector3(0, 0, arm.spring_length)
	return cam.global_position

func _box(u: Dictionary) -> AABB:
	if u.has("mm"): return u.box
	var first := true
	var box := AABB()
	for m in u.ms:
		if not is_instance_valid(m): continue
		var g := m as MeshInstance3D
		var bx: AABB = g.global_transform * g.get_aabb()
		box = bx if first else box.merge(bx)
		first = false
	return box

func _process(dt: float) -> void:
	dt = preload("res://scripts/level/beat505/beat505.gd").step(0, dt)     # beat505: every other frame above ~100 fps
	if dt < 0.0: return
	if _pl == null:
		_pl = Game.player
		if _pl == null: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	_rt -= dt
	if _rt <= 0.0:
		_rt = (O636.EVERY187 if O636.ON else P500.EVERY187) if P500.ON else 2.0
		if P500.ON and not _units.is_empty(): _job = P500.Units.new()
		else: _refresh(); _near500 = S500.Near.new()
	if _job != null and _job.step(self):
		if P500.CHECK: P500.check_units(self, _job)
		if S500.ON: _next500 = _job.out; _near2 = S500.Near.new()     # spike500: its boxes and near list first
		else: _units.assign(_job.out)
		_job = null
	preload("res://scripts/level/fix371/fix371_lip.gd").more()     # spike498: its search a slice a frame
	var lens := _lens(cam)
	var vc := _pl.global_position + Vector3(0, 1.0, 0)
	var dv := lens.distance_to(vc)
	var o6: bool = O636.ON and P193.ON
	if o6: O636.tick(lens, vc, dt)
	_hit.clear()
	var dirs_ready := false
	var near: Array
	if _near2 != null and _near2.ahead(_next500, lens, NEAR):
		_units.assign(_next500); _near500 = _near2; _near2 = null; _next500 = []
	if S500.ON and P193.ON: near = _near500.pick(_units, lens, NEAR)     # spike500: picked a slice a frame
	else: near = P193.near_units(P238.coarse(_units, lens) if P238.ON else _units, lens, NEAR) if P193.ON else _units     # perf193: only the units near the lens
	if S500.CHECK: S500.check_near(near, _units, lens, NEAR)
	if S500.tris != null: S500.tris.step(); S500.tris.tidy(_units, lens, NEAR, dt)     # o718: far ones are let go
	if _chk != null: _chk.before(self)
	if o6: near = O636.awake(near)
	var o8 := O898.ON      # o898: what is the same for all of them, once
	var py := _pl.global_position.y
	var head := O898.line(lens, _pl.global_position, 1.55); var chest := O898.line(lens, _pl.global_position, 1.0)
	for u in near:
		if o6 and float(u.get("_o6", 0.0)) > O636.way: continue
		if u.has("c495"):      # cam495: its props only matter between the lens and him, or right at the lens
			if o6 and float(u.get("_o6p", 0.0)) > O636.path: continue
			if not (u.box as AABB).intersects_segment(lens, vc) and not (u.box as AABB).grow(0.6).has_point(lens):
				if o6: O636.rest495(u, u.box)
				continue
		var bx: AABB = P193.unit_box(u) if P193.ON else _box(u)
		if o6 and not (o8 and u.get("box") == bx): O636.moved(u, bx)
		u.box = bx
		if S500.tris != null and not u.has("_q500") and bx.size != Vector3.ZERO and bx.grow(float(u.get("near", NEAR)) + S500.Tris.AHEAD).has_point(lens): S500.tris.want(u)
		if bx.size == Vector3.ZERO or not bx.grow(u.get("near", NEAR)).has_point(lens):
			if o6 and bx.size != Vector3.ZERO and (hid.is_empty() or not hid.has(_key(u))): O636.rest(u, bx, _far(u), lens)
			continue
		var key := _key(u)
		var held: bool = hid.has(key)
		if not held and not (o8 and py < bx.end.y - 0.35) and _stands_on(bx): continue
		if not dirs_ready:
			dirs_ready = true
			_dirs.clear()
			var vs := get_viewport().get_visible_rect().size
			for sp in SAMPLES: _dirs.append(cam.project_ray_normal(sp * vs))
		var hits := 0
		var top := 0
		var inside := false
		if bx.has_point(lens): inside = _inside(u, lens)
		if not inside:
			var reach := maxf(minf(u.get("reach", REACH), maxf(dv - 0.3, 0.5)), u.get("rmin", 0.0))
			if C227.ON: reach = C227.reach(u, lens, reach, REACH)
			if o6:
				var r6 := O636.rays(self, u, bx, lens, _dirs, reach)
				hits = r6.x; top = r6.y
			else:
				for di in _dirs.size():
					if (not P238.ON or P238.seg(bx, lens, _dirs[di], reach)) and _ray_unit(u, lens, _dirs[di], reach):
						hits += 1
						if TOP_RAYS.has(di): top += 1
		var need: int = u.get("need", POST_N if u.has("thin") else COVER_N)
		var canopy: bool = top >= TOP_N and on188() and not u.has("blk") and not u.has("thin") and bx.position.y > lens.y - 0.3
		var want: bool = inside or hits >= need or canopy
		if not want and not (o8 and (head == lens or bx.intersects_segment(lens, head) == null or bx.intersects_segment(lens, chest) == null)):
			want = C495U.covers(self, u, key, bx, lens, held)
		if _chk != null: _chk.look(self, u, bx, lens, dv, [key, inside, hits, top, want])
		if want:     # cam495: or it hides Vesk altogether
			_hit[key] = true
			if held: hid[key].hold = HOLD
			elif hid.size() < MAX_HID:
				_hide_unit(u)
				hid[key] = { u = u, hold = HOLD }
				stats.hides += 1
				if inside: stats.inside_hides += 1
				else: stats.cover_hides += 1
				if log_on: print("[cam187] hides ", u.name, " rays %d inside %s box %s" % [hits, inside, bx.size.snapped(Vector3(.1, .1, .1))])
	if _chk != null: _chk.frame(self, lens, vc, dv, dt)
	if hid.is_empty():
		if _chk != null: _chk.done(self)
		return
	var drop: Array = []
	for key in hid:
		if _hit.has(key): continue
		var e: Dictionary = hid[key]
		if (e.u.box as AABB).grow(1.2).has_point(lens):
			e.hold = maxf(e.hold, 0.1)
			continue
		e.hold -= dt
		if e.hold <= 0.0: drop.append(key)
	for key in drop:
		_show_unit(hid[key].u)
		hid.erase(key)
	if _chk != null: _chk.done(self)

var _chk = preload("res://scripts/level/o636/o636_check.gd").new() if O636.CHECK else null

## o636: how near the lens must come before anything is done with the unit (spike500 makes its triangles a little earlier)
func _far(u: Dictionary) -> float:
	return float(u.get("near", NEAR)) + (S500.Tris.AHEAD if S500.tris != null and not u.has("_q500") else 0.0)

## what Vesk stands on is never taken away
func _stands_on(bx: AABB) -> bool:
	if on188() and bx.size.y > 4.0 and bx.size.x < 5.0 and bx.size.z < 5.0 and bx.position.y < 0.5: return false          # (a tall post is never a floor)
	var p := _pl.global_position
	return p.y >= bx.end.y - 0.35 and bx.grow(0.3).has_point(Vector3(p.x, bx.position.y + 0.1, p.z))

func _tri(mesh: Mesh) -> TriangleMesh:
	if mesh == null: return null          # (f667: the batcher took this piece's drawing after the list was made; the callers skip it)
	if _tris.has(mesh): return _tris[mesh]
	var tm: TriangleMesh = S500.tri(mesh)     # spike500: made ahead by a worker thread
	_tris[mesh] = tm
	return tm

## does the ray from the lens hit one of the unit's pieces within `reach`?
func _ray_unit(u: Dictionary, lens: Vector3, d: Vector3, reach: float) -> bool:
	if u.has("mm"):
		for e in u.mm:
			if not is_instance_valid(e.n): continue
			var mm := (e.n as MultiMeshInstance3D).multimesh
			var inv: Transform3D = (e.g as Transform3D).affine_inverse()
			var lo: Vector3 = inv * lens
			var h := _tri(mm.mesh).intersect_ray(lo, inv.basis * d)
			if h.is_empty(): continue
			if ((e.g as Transform3D) * (h.position as Vector3)).distance_to(lens) <= reach: return true
		return false
	var keyed: bool = F713.keyed(self, u)
	for mo in u.ms:
		if not is_instance_valid(mo): continue
		var m := mo as MeshInstance3D
		if m.layers == 0 and not F713.answers(m, hid.has(hash(u.ms[0])), keyed): continue
		var tm := _tri(m.mesh)
		if tm == null: continue
		var inv := m.global_transform.affine_inverse()
		var h := tm.intersect_ray(inv * lens, inv.basis * d)
		if h.is_empty(): continue
		if (m.global_transform * (h.position as Vector3)).distance_to(lens) <= reach: return true
	return false

## the lens is inside a closed piece of the unit (rays out in 5+ of 6 directions hit its faces)
func _inside(u: Dictionary, lens: Vector3) -> bool:
	if u.has("mm"):
		for e in u.mm:
			if not is_instance_valid(e.n): continue
			var mm := (e.n as MultiMeshInstance3D).multimesh
			if not ((e.g as Transform3D) * mm.mesh.get_aabb()).has_point(lens): continue
			var inv: Transform3D = (e.g as Transform3D).affine_inverse()
			var cnt := 0
			for ax in AXES:
				if not _tri(mm.mesh).intersect_ray(inv * lens, inv.basis * (ax as Vector3)).is_empty(): cnt += 1
			if cnt >= 5: return true
		return false
	for mo in u.ms:
		if not is_instance_valid(mo): continue
		var m := mo as MeshInstance3D
		var bx: AABB = m.global_transform * m.get_aabb()
		if not bx.has_point(lens): continue
		var tm := _tri(m.mesh)
		if tm == null: continue
		var inv := m.global_transform.affine_inverse()
		var cnt := 0
		for ax in AXES:
			if not tm.intersect_ray(inv * lens, inv.basis * (ax as Vector3)).is_empty(): cnt += 1
		if cnt >= 5: return true
	return false
