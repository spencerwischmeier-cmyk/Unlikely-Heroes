extends Node
## fix142 (beta pass 26): two camera fixes, one small director. Off with `--no-fix142` (`--no-fix142-lens`, `--no-fix142-arena` switch
## the parts off one by one). `--fix142-log` prints what is hidden, `--fix142-dump` lists the Crane Yard arena's solid pieces.
##  LENS   Vesk's own near fade (player.gd `_near_fade`, a pixel dither over 0.45-1.15 m from the lens) drew a big speckled see-through
##         figure over a third of the screen when the boom was pushed in on him. Now, once the lens is within ~0.85 m of his body line
##         he (and the gun he holds) is hidden at once, with no dither (he comes back past ~1.0 m), and the dither band that is
##         left is narrowed to 0.3-0.7 m so a stray arm or pack no longer smears across the view.
##  ARENA  in the Crane Bot fight a crate, block or wall sitting between the lens and Vesk (or the boss) filled half the picture
##         (cam92 only hides SMALL scenery). While the boss is up, 20 times a second the sight lines lens-to-Vesk and lens-to-boss
##         (a centre line and four offset lines, about a metre round it) and a ball at the lens are tested against the arena's solids; a block they touch
##         (never the floor, never what Vesk stands on, never a bot or the boss) is taken off the render layers for at least 0.5 s
##         after the view is clear (at most 6 at once; the geometry itself is not moved or removed).
## Cost: a handful of ray queries at 20 Hz while a boss is up; nothing is allocated per frame. No lights, no instance uniforms.

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-fix142")
static func lens_on() -> bool: return on() and not a("--no-fix142-lens")
static func arena_on() -> bool: return on() and not a("--no-fix142-arena")

const LH := preload("res://scripts/level/cam146/lens_hide.gd")
const C227 := preload("res://scripts/level/canopy227/canopy227.gd")   # canopy227: wider under cloth
const HIDE_R := 0.85             # m, lens to Vesk's body line: he goes
const SHOW_R := 1.0              # m, and comes back past this
const HOLD := 0.5
const MAX_HID := 6

var log_on := a("--fix142-log")
var pl: Node3D
var _vm: Array = []              # Vesk's meshes (and the held gun's) [mesh, layers]
var _vm_n := 0
var vesk_hidden := false
var hid: Dictionary = {}         # collider RID -> { ms, lay, hold }
var _t := 0.0
var _rq := PhysicsRayQueryParameters3D.new()
var _ball := SphereShape3D.new()
var _sq := PhysicsShapeQueryParameters3D.new()
var _ex: Array[RID] = []
var _boss: Node3D
var _boss_t := 0.0
var _arena := Rect2()
var _dumped := false
var stats := {vesk_hides = 0, block_hides = 0, hidden = 0}

var _shot_prefix := ""
var _shot_n := 0
var _shot_f := 0

func _ready() -> void:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--fix142-shots="): _shot_prefix = x.substr(15)
	process_priority = 130          # after cam92 / crowd123 have written this frame
	_rq.collision_mask = 1
	_ball.radius = 0.8
	_sq.shape = _ball; _sq.collision_mask = 1

func _lens() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return Vector3.INF
	if cam.get_parent() is SpringArm3D:
		var arm := cam.get_parent() as SpringArm3D
		return arm.global_transform * Vector3(0, 0, arm.spring_length)
	return cam.global_position

func _process(dt: float) -> void:
	if pl == null:
		pl = Game.player
		if pl == null: return
	if Game.level != null and _arena.size == Vector2.ZERO and Game.level.get("islands") != null and Game.level.islands.has("arena"):
		_arena = (Game.level.islands.arena as Rect2).grow(4.0)
		if a("--fix142-dump"): _dump.call_deferred()
	_boss_t -= dt
	if _boss_t <= 0.0:
		_boss_t = 0.4
		_find_boss()
	if _shot_prefix != "": _shots()
	var lens := _lens()
	if lens == Vector3.INF: return
	if lens_on(): _vesk_step(lens)
	_t -= dt
	if arena_on() and _t <= 0.0:
		_t = 0.05
		_arena_step(lens, 0.05)

# ---------------------------------------------------------------- Vesk at the lens
func _vesk_meshes() -> void:
	_vm.clear()
	var hero: Node = pl.skel.get_parent() if pl.skel != null else null
	while hero != null and hero.get_parent() != pl.body: hero = hero.get_parent()
	if hero == null: return
	for m in hero.find_children("*", "MeshInstance3D", true, false):
		_vm.append([m, (m as VisualInstance3D).layers])
		for i in (m as MeshInstance3D).mesh.get_surface_count() if (m as MeshInstance3D).mesh != null else 0:
			var sm := (m as MeshInstance3D).get_surface_override_material(i)
			if sm is BaseMaterial3D and (sm as BaseMaterial3D).distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER:
				(sm as BaseMaterial3D).distance_fade_min_distance = 0.3
				(sm as BaseMaterial3D).distance_fade_max_distance = 0.7

func _vesk_step(lens: Vector3) -> void:
	if pl.get("skel") == null or pl.get("body") == null: return
	if _vm.is_empty(): _vesk_meshes()
	if _vm.is_empty(): return
	var f: Vector3 = pl.global_position + Vector3(0, 0.3, 0)
	var h: Vector3 = pl.global_position + Vector3(0, 1.75, 0)
	var cp := Geometry3D.get_closest_points_between_segments(f, h, lens, lens)
	var d: float = cp[0].distance_to(lens)
	var want := vesk_hidden
	if not vesk_hidden and d < C227.hide_r(HIDE_R): want = true
	elif vesk_hidden and d > C227.show_r(SHOW_R): want = false
	if want == vesk_hidden: return
	vesk_hidden = want
	if want: stats.vesk_hides += 1
	for e in _vm:
		if is_instance_valid(e[0]): LH.set_layers(e[0] as VisualInstance3D, 0 if want else int(e[1]))
	# the held gun (a top-level node that follows the hand)
	var wm: Dictionary = pl.get("weapon_models") if pl.get("weapon_models") != null else {}
	for k in wm:
		var w: Node = wm[k]
		if w == null or not is_instance_valid(w): continue
		if want:
			w.set_meta("f142", true)
			for m in w.find_children("*", "VisualInstance3D", true, false):
				m.set_meta("f142l", (m as VisualInstance3D).layers); LH.set_layers(m as VisualInstance3D, 0)
		elif w.has_meta("f142"):
			w.remove_meta("f142")
			for m in w.find_children("*", "VisualInstance3D", true, false):
				if m.has_meta("f142l"): LH.set_layers(m as VisualInstance3D, int(m.get_meta("f142l"))); m.remove_meta("f142l")
	if log_on: print("[fix142] vesk ", "hidden" if want else "back", " lens ", snappedf(d, 0.01))

# ---------------------------------------------------------------- the Crane Bot arena
func _find_boss() -> void:
	_boss = null
	for b in get_tree().get_nodes_in_group("boss"):
		if b is Node3D and b.get("dead") == false and str(b.get("state")) != "off" and b.has_method("center"):
			_boss = b; return

func _arena_step(lens: Vector3, dt: float) -> void:
	var live: bool = _boss != null and is_instance_valid(_boss) and _boss.get("dead") == false
	var pp: Vector3 = pl.global_position
	if not live or not _arena.has_point(Vector2(pp.x, pp.z)):
		_release(dt, true)
		return
	var space := get_viewport().get_camera_3d().get_world_3d().direct_space_state
	var vc: Vector3 = pp + Vector3(0, 1.1, 0)
	var bc: Vector3 = _boss.call("center")
	# lines lens -> Vesk and lens -> boss: the centre and four points round it (the picture, not just the exact line)
	var seen := {}
	for to in [vc, bc]:
		var ax: Vector3 = (to - lens)
		var len := ax.length()
		if len < 0.3: continue
		var dir := ax / len
		var rt := dir.cross(Vector3.UP)
		rt = rt.normalized() if rt.length() > 0.05 else Vector3.RIGHT
		var up := rt.cross(dir).normalized()
		for k in 5:
			var off := Vector3.ZERO
			match k:
				1: off = rt * 1.1
				2: off = -rt * 1.1
				3: off = up * 1.1
				4: off = -up * 0.9
			var tgt: Vector3 = to + off
			_ray(space, lens, tgt, seen, pp)
	# a ball at the lens: something right at the lens, off the sight line
	_sq.transform = Transform3D(Basis(), lens)
	_ex.clear(); _ex.append(pl.get_rid())
	_sq.exclude = _ex
	for h in space.intersect_shape(_sq, 6):
		_consider(h.rid, h.collider, seen, pp)
	_release(dt, false, seen)

func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, seen: Dictionary, pp: Vector3) -> void:
	_ex.clear(); _ex.append(pl.get_rid())
	_rq.from = from; _rq.to = to
	for i in 3:
		_rq.exclude = _ex
		var h := space.intersect_ray(_rq)
		if h.is_empty(): return
		var rid: RID = h.rid
		_ex.append(rid)
		_consider(rid, h.collider, seen, pp)

## decide whether a body the view touches is a block to hide; remember it in `seen`
func _consider(rid: RID, node: Object, seen: Dictionary, pp: Vector3) -> void:
	if seen.has(rid): return
	seen[rid] = true
	if hid.has(rid):
		hid[rid].hold = HOLD
		return
	if hid.size() >= MAX_HID or not (node is StaticBody3D): return
	var ms := _meshes(node as Node3D)
	if ms.is_empty(): return
	# the box of what is drawn
	var box := AABB(); var first := true
	for m in ms:
		var g := (m as MeshInstance3D)
		var bx := g.global_transform * g.get_aabb()
		box = bx if first else box.merge(bx); first = false
	if not _arena.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)): return
	if box.end.y < 0.5 or box.size.y < 0.4: return                      # the floor and thin plates
	if box.size.y > 14.0 or maxf(box.size.x, box.size.z) > 50.0: return  # the gantry, the arena frame
	# what Vesk stands on stays
	if pp.y >= box.end.y - 0.35 and box.grow(0.25).has_point(Vector3(pp.x, box.position.y + 0.1, pp.z)): return
	var lay: Array = []
	for m in ms:
		lay.append((m as VisualInstance3D).layers); LH.hide(m as VisualInstance3D)     # cam146: counted hide (shared with cam146)
	hid[rid] = {ms = ms, lay = lay, hold = HOLD}
	stats.block_hides += 1
	if log_on: print("[fix142] hides ", (node as Node).get_path(), " ", box.size.snapped(Vector3(0.1, 0.1, 0.1)))

func _meshes(n: Node3D) -> Array:
	var out: Array = []
	var p := n.get_parent()
	if p is MeshInstance3D and (p as MeshInstance3D).mesh != null: out.append(p)
	elif n is MeshInstance3D: out.append(n)
	else:
		for ch in n.get_children(): if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null: out.append(ch)
		if out.is_empty() and p != null and p.get_child_count() <= 4:
			for ch in p.get_children(): if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null: out.append(ch)
	return out

func _release(dt: float, all: bool, seen: Dictionary = {}) -> void:
	if hid.is_empty(): stats.hidden = 0; return
	var drop: Array = []
	for rid in hid:
		var e: Dictionary = hid[rid]
		if not all and seen.has(rid): continue
		e.hold -= dt
		if e.hold <= 0.0: drop.append(rid)
	for rid in drop:
		var e: Dictionary = hid[rid]
		for i in e.ms.size():
			if is_instance_valid(e.ms[i]): LH.show(e.ms[i] as VisualInstance3D)
		hid.erase(rid)
	stats.hidden = hid.size()

func _dump() -> void:
	if _dumped: return
	_dumped = true
	var n := 0
	for b in get_tree().root.find_children("*", "StaticBody3D", true, false):
		var g := (b as Node3D).global_position
		if not _arena.has_point(Vector2(g.x, g.z)): continue
		var ms := _meshes(b as Node3D)
		var sz := Vector3.ZERO
		for m in ms: sz = sz.max((m as MeshInstance3D).get_aabb().size * (m as Node3D).global_basis.get_scale())
		print("[fix142-dump] ", b.get_path(), " at ", g.snapped(Vector3(0.1, 0.1, 0.1)), " meshes ", ms.size(), " size ", sz.snapped(Vector3(0.1, 0.1, 0.1)))
		n += 1
		if n > 80: break

## dev: `--fix142-shots=<prefix>` (rendering run, with --enemy-test=boss --et-bot): a numbered still every ~1.5 s while the boss is up
func _shots() -> void:
	_shot_f += 1
	if _boss == null or not is_instance_valid(_boss) or _shot_f % 90 != 0: return
	if _shot_n >= 36: get_tree().quit(); return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [_shot_prefix, _shot_n])
	_shot_n += 1
