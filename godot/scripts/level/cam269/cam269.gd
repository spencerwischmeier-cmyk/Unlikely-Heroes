extends Node
## cam269 (`--no-cam269` = off; `--cam269-log` prints what it does; all tiers, a few boxes and rays a frame). Beta pass 42, fight camera:
##  - Crane Bot fight: the boss's own magnet (the orange gear block, a top-level child of the boss) swings and slams around Vesk, and the lens
##    (boom excludes every "targets" body by design, so a boss part never pushes it) ended up beside or inside it: a block across two thirds of the
##    picture for a second, its hit flash a solid white shape, and a dark band when the lens sat inside the jib. cam146 / cam187 never look at
##    the boss (it is a target). Here the boss's drawn parts are UNITS (one per child of the boss: the magnet, the cab, the boom ...): a unit is taken
##    off the render layers AT ONCE (lens_hide.gd, counted, so fix142 / cam146 can hold the same mesh) when the lens is inside it, when two of five
##    short rays (1.1 m) hit it, or when 4 of 9 rays through the picture (3.2 m) hit it. It stays off for 0.35 s after the view is clear, and while the lens
##    is within 1.6 m of its box (no pop at the lens). Colliders, targeting and the red slam ring are untouched.
##  - Dust on the lens (docks, ~11 s): FX's pooled puffs, kick216's dust and the level's see-through emitters fade out as they come within 1.2 m of
##    the lens. vfx255 does that on Forward+ only (proximity and near fade); `soft_near` gives the near fade (a plain material setting, no instance
##    uniform, no new shader unless the look is see-through) to every tier. Set before vfx255 looks, so it leaves the same numbers alone.
##    The finale kit's pieces (yard magnet posts, the overhead counterweight) are units too.
## Cost: boxes for ~30 boss meshes a frame, rays only when the lens is within ~3 m of a part, nothing allocated per frame after a mesh's first use.
## Dev tool: cam269_probe.gd (`--cam269-probe`).

const LH := preload("res://scripts/level/cam146/lens_hide.gd")
const F495 := preload("res://scripts/level/fix495/fix495.gd")   # fix495: a landed arena drop covering Vesk
const C325 := preload("res://scripts/level/cam325/cam325.gd")   # cam325: drops listed within 0.25 s, hides kept over a relist
const O702 := preload("res://scripts/level/o702/o702.gd")
const HOLD := 0.35
const NEAR := 1.1
const REACH := 3.2
const KEEP := 1.6
const SAMPLES: Array[Vector2] = [Vector2(0.5, 0.5), Vector2(0.1, 0.12), Vector2(0.9, 0.12), Vector2(0.1, 0.88), Vector2(0.9, 0.88),
	Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.3, 0.7), Vector2(0.7, 0.7)]

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-cam269")

## near-lens fade for a see-through particle / flash material (no change when it already has a distance fade of its own)
static func soft_near(m: Material, add := false) -> void:
	if not on() or not (m is BaseMaterial3D): return
	var b := m as BaseMaterial3D
	if b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED or b.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED: return
	b.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	b.distance_fade_min_distance = 0.15 if add else 0.3
	b.distance_fade_max_distance = 0.7 if add else 1.2

var log_on := a("--cam269-log")
var stats := {hides = 0, inside = 0, near = 0, cover = 0, emitters = 0}
var _boss: Node3D = null
var _units: Array = []              # { k: Node3D, ms: Array, hid: bool, hold: float }
var _rt := 0.0
var _sig := -1
var _tris: Dictionary = {}

func _ready() -> void:
	if not on(): set_process(false); return
	process_priority = 136          # after cam146 / cam149 / cam160 / cam187
	_scan_emitters.call_deferred()

## the level's own see-through emitters (smoke, steam, dust columns): the same near fade
func _scan_emitters() -> void:
	var L = Game.level
	if L == null or not is_inside_tree(): return
	for n in L.find_children("*", "GPUParticles3D", true, false): _emitter(n)
	for n in L.find_children("*", "CPUParticles3D", true, false): _emitter(n)
	if log_on: print("[cam269] near fade on ", stats.emitters, " level emitters")

func _emitter(g: Node) -> void:
	var m: Material = (g as GeometryInstance3D).material_override
	if m == null:
		var mesh: Mesh = (g as CPUParticles3D).mesh if g is CPUParticles3D else (g as GPUParticles3D).draw_pass_1
		if mesh != null and mesh.get_surface_count() > 0: m = mesh.surface_get_material(0)
	if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and (m as BaseMaterial3D).distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED:
		soft_near(m, (m as BaseMaterial3D).blend_mode == BaseMaterial3D.BLEND_MODE_ADD)
		stats.emitters += 1

# ---------------------------------------------------------------- the boss's parts
func _find_boss() -> void:
	var nb: Node3D = null
	for n in get_tree().get_nodes_in_group("boss"):
		if n is Node3D and n.has_method("center") and not bool(n.get("dead")) and (n as Node3D).is_visible_in_tree():
			nb = n; break
	var fin = nb.get("fin") if nb != null else null
	var yl: Node = Game.level.get_node_or_null("Spread_yard/YardLife") if Game.level != null else null
	var sig := (nb.get_instance_id() if nb != null else 0) + (int((fin as Node3D).get_child_count()) * 7919 if fin is Node3D else 0) + (yl.get_child_count() * 104729 if yl != null else 0)
	if C325.ON and yl != null:                 # cam325: which children, not how many (a drop freed + a new one kept the count)
		for ch in yl.get_children(): sig = hash([sig, ch.get_instance_id()])
	if sig == _sig: return                     # nothing new: the hides in hand stay as they are
	_sig = sig
	_boss = nb
	var keep: Dictionary = {}                  # cam325: units hidden now stay hidden over the relist (no one-frame show)
	if C325.ON:
		for u in _units: if u.hid and is_instance_valid(u.k): keep[u.k] = u.hold
	_release_all()
	_units.clear()
	var by: Dictionary = {}
	# the yard's hauled crates and forklift (life70: no body; they roam far from where cam220 boxed them, so its units miss them)
	if yl != null:
		for ch in yl.get_children():
			if not (ch is Node3D): continue
			var ms: Array = []
			for m in (ch as Node3D).find_children("*", "MeshInstance3D", true, false):
				var mi := m as MeshInstance3D
				if mi.mesh != null and mi.layers != 0 and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: ms.append(mi)
			if not ms.is_empty(): by[ch] = ms
	if _boss != null: _boss_units(by, fin)
	for k in by:
		var u := { k = k, ms = by[k], hid = false, hold = 0.0, box = AABB() }
		if keep.has(k):
			for m in u.ms: LH.hide(m)
			u.hid = true; u.hold = keep[k]
		_units.append(u)

func _boss_units(by: Dictionary, fin) -> void:
	for m in _boss.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.skin != null or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var mt = mi.get_active_material(0)
		if mt is BaseMaterial3D and (mt as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue   # glows, rings, the cable's sparks
		var k: Node = mi
		while k.get_parent() != _boss and k.get_parent() != null: k = k.get_parent()
		if k == mi: k = _boss
		if not by.has(k): by[k] = []
		by[k].append(mi)
	# the finale kit's pieces (yard magnet posts, the counterweight) are units too: solid, drawn, and targets, so cam146 / cam187 skip them
	if fin is Node3D:
		for ch in (fin as Node3D).get_children():
			if not (ch is Node3D): continue
			var ms: Array = []
			for m in (ch as Node3D).find_children("*", "MeshInstance3D", true, false):
				var mi := m as MeshInstance3D
				if mi.mesh == null or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
				var mt = mi.get_active_material(0)
				if mt is BaseMaterial3D and (mt as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
				ms.append(mi)
			if not ms.is_empty(): by[ch] = ms

func _release_all() -> void:
	for u in _units:
		if u.hid:
			for m in u.ms: if is_instance_valid(m): LH.show(m)
			u.hid = false

func _tri(mesh: Mesh) -> TriangleMesh:
	if not _tris.has(mesh): _tris[mesh] = preload("res://scripts/level/spike500/spike500.gd").tri(mesh)     # spike500: made ahead by a worker thread
	return _tris[mesh]

func _lens(cam: Camera3D) -> Vector3:
	return cam.get_global_transform_interpolated().origin if cam.is_inside_tree() else cam.global_position

func _process(dt: float) -> void:
	var gc = Game.cam
	if gc == null or Game.level == null: return
	var cam: Camera3D = gc.camera
	if cam == null or not cam.current: return
	_rt -= dt
	if _rt <= 0.0 or (_boss != null and (not is_instance_valid(_boss) or bool(_boss.get("dead")))):
		_rt = 0.25 if C325.ON else 2.0
		_find_boss()
	if _units.is_empty(): return
	var lens := _lens(cam)
	var vs := get_viewport().get_visible_rect().size
	for u in _units:
		if O702.ON and not u.hid:     # o702: only its pieces near the lens; the rest of the loop is for one that is or gets hidden
			var nu = O702.near(u, lens, REACH, dt)
			if (nu == null or not _blocked(nu, lens, cam, vs)) and not (is_instance_valid(u.k) and F495.covers(u.k, u.ms, lens)): continue
		var box := AABB(); var first := true
		for m in u.ms:
			if not is_instance_valid(m): continue
			var mi := m as MeshInstance3D
			if mi.layers == 0 and not u.hid: continue
			var bx: AABB = mi.global_transform * mi.get_aabb()
			box = bx if first else box.merge(bx); first = false
		if first: continue
		u.box = box
		var bad: bool = (box.grow(REACH).has_point(lens) and _blocked(u, lens, cam, vs)) or F495.covers(u.k, u.ms, lens)
		if u.hid:
			if bad or box.grow(KEEP).has_point(lens): u.hold = HOLD
			else:
				u.hold -= dt
				if u.hold <= 0.0:
					for m in u.ms: if is_instance_valid(m): LH.show(m)
					u.hid = false
					u.o702_t = 0.0          # o717: its list is as old as the hide
		elif bad:
			for m in u.ms: if is_instance_valid(m): LH.hide(m)
			u.hid = true; u.hold = HOLD
			stats.hides += 1
			if log_on: print("[cam269] hides boss part ", u.k.name, " box ", box.size.snapped(Vector3(.1, .1, .1)))

## true when the lens is in the unit, a short ray hits it twice, or the picture is a third taken (4 of 9 rays)
func _blocked(u: Dictionary, lens: Vector3, cam: Camera3D, vs: Vector2) -> bool:
	var cover := 0; var near := 0
	var tms: Array = []
	for m in u.ms:
		if not is_instance_valid(m) or ((m as MeshInstance3D).layers == 0 and not u.hid): continue
		var mi := m as MeshInstance3D
		var bx: AABB = (mi.global_transform * mi.get_aabb()).grow(0.1)
		if bx.has_point(lens) or bx.grow(REACH).has_point(lens): tms.append(mi)
	if tms.is_empty(): return false
	for mi in tms:
		var bx: AABB = ((mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb())
		if bx.has_point(lens) and _inside(mi as MeshInstance3D, lens):
			stats.inside += 1; return true
	for i in SAMPLES.size():
		var d := cam.project_ray_normal(SAMPLES[i] * vs)
		var best := REACH
		for mi in tms:
			var m3 := mi as MeshInstance3D
			var bx: AABB = (m3.global_transform * m3.get_aabb()).grow(0.1)
			if not bx.intersects_segment(lens, lens + d * REACH): continue
			var tm := _tri(m3.mesh)
			if tm == null: continue
			var inv := m3.global_transform.affine_inverse()
			var h := tm.intersect_ray(inv * lens, inv.basis * d)
			if h.is_empty(): continue
			best = minf(best, ((m3.global_transform * (h.position as Vector3)) - lens).length())
		if best < REACH:
			cover += 1
			if i < 5 and best < NEAR: near += 1
	if near >= 2: stats.near += 1; return true
	if cover >= 4: stats.cover += 1; return true
	return false

func _inside(mi: MeshInstance3D, lens: Vector3) -> bool:
	var tm := _tri(mi.mesh)
	if tm == null: return false
	var inv := mi.global_transform.affine_inverse()
	var cnt := 0
	for ax in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		if not tm.intersect_ray(inv * lens, inv.basis * ax).is_empty(): cnt += 1
	return cnt >= 5

func _exit_tree() -> void:
	if log_on: print("[cam269] stats ", stats)
