extends Node
## cam331 logger (`--cam331-log[=secs]`, default 90 game seconds, then quits; test-only). Run a live fight with it:
##   godot --headless --path . -- --no-title --no-cutscenes --save=c331 --enemy-test=zone --story-from=<zone> --et-bot --cam331-log=90
##   godot --headless --path . -- --no-title --no-cutscenes --save=c331 --enemy-test=boss --et-bot --cam331-log=90
## (fight zones: junkyard plaza docks terrace gardens mast_pylon yard_row; boss). Headless is fine: movers are meshes, not multimesh.
## Every frame it looks at the MOVING things near the rendered lens (camera.global_position): enemies and anything in "targets"
## (magnet crates, the boss), skinned people (crowd, Dodger, Vesk excluded), AnimatableBody3D / CharacterBody3D (lifts, carts, crates)
## and any mesh whose transform changed since the last scan (knocked props). A frame counts for a mover when
##   INSIDE  the lens is inside one of its meshes (triangles for rigid meshes, a 0.85 box for skinned ones),
##   NEAR    the lens is within 0.2 m of one of its meshes' boxes,
##   COVER   5 of 15 rays through the picture (a third) hit it nearer than Vesk's chest (minus 0.3 m, at most 4.6 m).
## A mesh that is off the render layers, invisible, or faded past half (transparency > 0.5) is not drawn and does not count.
## Prints each event (throttled per mover) and a RESULT per kind at the end.

const SAMPLES: Array[Vector2] = [Vector2(0.5, 0.5), Vector2(0.1, 0.12), Vector2(0.9, 0.12), Vector2(0.1, 0.88), Vector2(0.9, 0.88), Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.3, 0.7), Vector2(0.7, 0.7), Vector2(0.5, 0.15), Vector2(0.5, 0.85), Vector2(0.15, 0.5), Vector2(0.85, 0.5), Vector2(0.3, 0.5), Vector2(0.7, 0.5)]
const SCAN_R := 9.0
const REACH := 4.6

var secs := 90.0
var _movers: Array = []        # { root: Node3D, kind: String, ms: Array[MeshInstance3D] }
var _last_xf: Dictionary = {}  # MeshInstance3D id -> Transform3D at the last scan
var _tris: Dictionary = {}
var frames := 0
var bad_frames := 0
var by_kind: Dictionary = {}   # kind -> { inside, near, cover, frames }
var by_name: Dictionary = {}
var _last_print: Dictionary = {}
var tag := ""
var shots := ""               # --cam331-shots=<dir> (xvfb): a 960x540 still of each printed event
var _shot_name := ""

func _ready() -> void:
	process_priority = 400          # after every hider
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam331-log="): secs = float(a.substr(13))
		if a.begins_with("--cam331-tag="): tag = a.substr(13)
		if a.begins_with("--cam331-shots="): shots = a.substr(15); DirAccess.make_dir_recursive_absolute(shots)
	_run.call_deferred()

func _run() -> void:
	await get_tree().create_timer(4.0).timeout
	var gt := 0.0; var st := 0.0
	_scan()
	while gt < secs:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		gt += dt; st += dt
		if st > 0.4: st = 0.0; _scan()
		_judge(gt)
	_report()
	get_tree().quit()

func _exit_tree() -> void:
	_report()                          # the fight driver may quit first

func _cam() -> Camera3D: return get_viewport().get_camera_3d()

func _kind(n: Node) -> Array:
	# the mover root and its kind for a mesh
	var p: Node = n
	var pl: Node = Game.player
	var top: Node = get_tree().current_scene
	while p != null and p != Game.level and p != top and p != get_tree().root:
		if p == pl or p == Game.cam or String(p.name) == "Dome": return [null, "skip"]    # Vesk, the rig, Vesk's own dome (hero_dome_fx)
		if p.is_in_group("boss") or p.is_in_group("boss_parts"): return [p, "boss"]
		if p.is_in_group("magnet_crate"): return [p, "thrown crate"]
		if p.is_in_group("targets"): return [p, "enemy" if p.has_method("die") or p.get("hp") != null else "target"]
		if String(p.name).to_lower().contains("dodger"): return [p, "dodger"]
		if p is AnimatableBody3D: return [p, "lift/cart/platform"]
		if p is CharacterBody3D: return [p, "character"]
		if p is RigidBody3D: return [p, "loose prop"]
		p = p.get_parent()
	return [null, ""]

func _scan() -> void:
	var cam := _cam()
	if cam == null or Game.level == null: return
	var lens := cam.global_position
	var roots: Dictionary = {}
	var seen: Dictionary = {}
	# enemies, the magnet crates, debris and FX live under Main, not the level: scan the whole scene
	for m in get_tree().current_scene.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null: continue
		var xf := mi.global_transform
		var id := mi.get_instance_id()
		var moved := _last_xf.has(id) and not (_last_xf[id] as Transform3D).is_equal_approx(xf)
		_last_xf[id] = xf
		seen[id] = true
		var box: AABB = xf * mi.get_aabb()
		if box.size.x > 40.0 or box.size.z > 40.0 or box.size.y > 40.0: continue   # backdrops that follow the camera (WorldBeyond)
		if maxf(box.size.x, maxf(box.size.y, box.size.z)) < 0.3: continue           # bolts, sparks, bits: too small to block
		if box.grow(SCAN_R).has_point(lens) == false: continue
		var k := _kind(mi)
		var root: Node = k[0]; var kind: String = k[1]
		if kind == "skip": continue
		if root == null:
			if mi.skin != null:
				if Game.player != null and Game.player.is_ancestor_of(mi): continue
				root = mi.get_parent(); kind = "person"
			elif moved:
				root = mi.get_parent(); kind = "moving prop"
			else: continue
		if not roots.has(root): roots[root] = { root = root, kind = kind, ms = [] }
		roots[root].ms.append(mi)
	_movers = roots.values()
	if _last_xf.size() > 60000:      # keep the cache bounded
		for id in _last_xf.keys(): if not seen.has(id): _last_xf.erase(id)

## see-through looks (FX glows, the rails31 guard shimmer, glass) are not blocks: only opaque surfaces count
func _opaque(mi: MeshInstance3D) -> bool:
	var m: Material = mi.get_active_material(0)
	if m is BaseMaterial3D: return (m as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED or (m as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	return true

func _drawn(mi) -> bool:
	return is_instance_valid(mi) and (mi as MeshInstance3D).mesh != null and _opaque(mi) and mi.layers != 0 and mi.is_visible_in_tree() and mi.transparency <= 0.5 and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

func _tri(mesh: Mesh) -> TriangleMesh:
	if not _tris.has(mesh): _tris[mesh] = mesh.generate_triangle_mesh()
	return _tris[mesh]

func _ray(mi: MeshInstance3D, from: Vector3, d: Vector3, reach: float) -> float:
	var box: AABB = mi.global_transform * mi.get_aabb()
	if mi.skin != null:
		var b := AABB(box.get_center() - box.size * 0.425, box.size * 0.85)
		if b.has_point(from): return 0.0
		var hit = b.intersects_segment(from, from + d * reach)
		return from.distance_to(hit) if hit != null else INF
	if not box.grow(0.05).intersects_segment(from, from + d * reach): return INF
	var tm := _tri(mi.mesh)
	if tm == null: return INF
	var inv := mi.global_transform.affine_inverse()
	var h := tm.intersect_ray(inv * from, inv.basis * d)
	if h.is_empty(): return INF
	return ((mi.global_transform * (h.position as Vector3)) - from).length()

func _inside(mi: MeshInstance3D, p: Vector3) -> bool:
	var box: AABB = mi.global_transform * mi.get_aabb()
	if mi.skin != null: return AABB(box.get_center() - box.size * 0.425, box.size * 0.85).has_point(p)
	if not box.has_point(p): return false
	var tm := _tri(mi.mesh)
	if tm == null: return false
	var inv := mi.global_transform.affine_inverse()
	var cnt := 0
	for ax in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		if not tm.intersect_ray(inv * p, inv.basis * ax).is_empty(): cnt += 1
	return cnt >= 5

## within 0.2 m of the drawn surface (rays both ways along 13 directions; a 0.85 box for skinned meshes)
const NEAR_DIRS: Array[Vector3] = [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK,
	Vector3(1, 1, 1), Vector3(-1, 1, 1), Vector3(1, -1, 1), Vector3(1, 1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, -1), Vector3(1, -1, -1)]
func _near(mi: MeshInstance3D, p: Vector3) -> bool:
	var box: AABB = mi.global_transform * mi.get_aabb()
	if mi.skin != null: return AABB(box.get_center() - box.size * 0.425, box.size * 0.85).grow(0.2).has_point(p)
	for d in NEAR_DIRS:
		var dn := d.normalized()
		if _ray(mi, p, dn, 0.2) < 0.2 or _ray(mi, p, -dn, 0.2) < 0.2: return true
	return false

func _judge(gt: float) -> void:
	var cam := _cam()
	if cam == null or Game.player == null: return
	frames += 1
	var lens := cam.global_position
	var chest: Vector3 = Game.player.global_position + Vector3(0, 1.0, 0)
	var reach := clampf(lens.distance_to(chest) - 0.3, 0.3, REACH)
	var vs := get_viewport().get_visible_rect().size
	var dirs: Array = []
	var any := false
	for mv in _movers:
		if not is_instance_valid(mv.root): continue
		var ms: Array = []
		var near := false; var inside := false
		for m in mv.ms:
			if not _drawn(m): continue
			var mi := m as MeshInstance3D
			var box: AABB = mi.global_transform * mi.get_aabb()
			if not box.grow(REACH).has_point(lens): continue
			ms.append(mi)
			if box.grow(0.2).has_point(lens):
				if _inside(mi, lens): inside = true
				elif _near(mi, lens): near = true
		if ms.is_empty(): continue
		var hits := 0
		if not inside:
			if dirs.is_empty():
				for sp in SAMPLES: dirs.append(cam.project_ray_normal(sp * vs))
			for d in dirs:
				for mi in ms:
					if _ray(mi, lens, d, reach) < reach: hits += 1; break
		var what := "inside" if inside else ("cover" if hits >= 5 else ("near" if near else ""))
		if what == "": continue
		any = true
		var k: String = mv.kind
		if not by_kind.has(k): by_kind[k] = { inside = 0, near = 0, cover = 0 }
		by_kind[k][what] += 1
		var nm := "%s %s" % [k, _label(mv.root)]
		if not by_name.has(nm): by_name[nm] = { inside = 0, near = 0, cover = 0 }
		by_name[nm][what] += 1
		var key := nm + what
		if gt - float(_last_print.get(key, -9.0)) > 1.0:
			_last_print[key] = gt
			print("[cam331-log] t %.1f %s %s rays %d lens %s vesk %s" % [gt + 4.0, what.to_upper(), nm, hits, lens.snapped(Vector3.ONE * 0.1), Game.player.global_position.snapped(Vector3.ONE * 0.1)])
			if shots != "" and _shot_name == "" and what != "near":
				_shot_name = "%s/%s_t%05.1f_%s.png" % [shots, tag, gt + 4.0, what]
				RenderingServer.frame_post_draw.connect(_grab, CONNECT_ONE_SHOT)
	if any: bad_frames += 1

func _grab() -> void:
	var img := get_viewport().get_texture().get_image()
	img.resize(960, 540, Image.INTERPOLATE_BILINEAR); img.save_png(_shot_name)
	_shot_name = ""

func _label(n: Node) -> String:
	var s := String(n.name)
	if n.get_parent() != null and String(n.name).begins_with("@"): s = String(n.get_parent().name) + "/" + s
	var sc = n.get_script()
	if sc is Script and (sc as Script).resource_path != "": s += " (" + (sc as Script).resource_path.get_file() + ")"
	return s.left(60)

var _reported := false
func _report() -> void:
	if _reported: return
	_reported = true
	print("[cam331-log] RESULT %s bad frames %d of %d (inside/near/cover on any mover), boom pulled in %d frames" % [tag, bad_frames, frames, preload("res://scripts/level/cam331/cam331.gd").pulls])
	for k in by_kind: print("[cam331-log]   kind %-20s inside %4d  near %4d  cover %4d" % [k, by_kind[k].inside, by_kind[k].near, by_kind[k].cover])
	var ks := by_name.keys()
	ks.sort_custom(func(a, b): return by_name[a].inside + by_name[a].near + by_name[a].cover > by_name[b].inside + by_name[b].near + by_name[b].cover)
	for k in ks.slice(0, 12): print("[cam331-log]   %-70s inside %4d  near %4d  cover %4d" % [k, by_name[k].inside, by_name[k].near, by_name[k].cover])
