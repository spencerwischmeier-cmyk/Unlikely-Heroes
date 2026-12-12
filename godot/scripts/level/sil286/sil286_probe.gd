extends Node
## sil286 probe (`--sil286-probe=<dir>`): how well each enemy stands out from what is behind it, from the real fight camera.
## Run under xvfb with the compat renderer, with `--enemy-test=zone --story-from=<fight zone> --et-bot --et-fast`
## (`--enemy-test=boss --et-bot` for the Crane Bot), e.g.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 1280x720 -- --no-title --no-cutscenes
##     --no-capture --quality=pc --enemy-test=zone --story-from=plaza --et-bot --et-fast --sil286-probe=/tmp/s/plaza
## Every `--sil286-gap` s of game time (default 3) with an enemy on screen the game is paused and two frames are drawn:
##   A  as played (and O: the same frame with sil286's material values switched back, the "before")
##   B  the same frame with the enemies' meshes moved to a layer the camera does not draw (they still cast their shadows,
##      so the floor under them is the same), i.e. exactly what is behind each enemy
## After `--sil286-n` natural shots (default 6) two staged ones per fight pull the camera straight back 12 m and 25 m
## (mid / far), when the way back is clear. Each shot saves <dir>_NN_a.png / _b.png and a line in <dir>.jsonl: per enemy
## its kind, screen box, distance, what the ray past it meets (sky, or the body's name: crates, water, bunting...) and
## whether it stands in the sun's shadow. tools/sil286_score.py turns the pairs into contrast numbers.
## Ends after `--sil286-secs` (default 90) of game time or when no enemy has been seen for 25 s.
const LensHide := preload("res://scripts/level/cam146/lens_hide.gd")
const HIDE_BIT := 1 << 19
var dir := ""
var gap := 3.0
var n_nat := 6
var secs := 90.0
var shots := 0
var staged := 0
var busy := false
var next_t := 4.0
var seen_t := 0.0
var out: FileAccess

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sil286-probe="): dir = a.get_slice("=", 1)
		if a.begins_with("--sil286-gap="): gap = float(a.get_slice("=", 1))
		if a.begins_with("--sil286-n="): n_nat = int(a.get_slice("=", 1))
		if a.begins_with("--sil286-secs="): secs = float(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(dir.get_base_dir())
	out = FileAccess.open(dir + ".jsonl", FileAccess.WRITE)

func now() -> float:
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)

func _enemies() -> Array:
	var outl := []
	for g in ["bots", "boss"]:
		for b in get_tree().get_nodes_in_group(g):
			if b is Node3D and is_instance_valid(b) and not b.get("dead") and (b as Node3D).is_visible_in_tree() and not outl.has(b): outl.append(b)
	return outl

func _meshes(b: Node) -> Array:
	var ms := []
	for m in b.find_children("*", "MeshInstance3D", true, false):     # (bodies only: smoke and sparks stay in both frames)
		if (m as GeometryInstance3D).is_visible_in_tree() and (m as VisualInstance3D).layers & ~HIDE_BIT != 0: ms.append(m)
	return ms

func _box(cam: Camera3D, b: Node) -> Dictionary:
	var vs := get_viewport().get_visible_rect().size
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF); var any := false
	for m in _meshes(b):
		var ab: AABB = (m as VisualInstance3D).get_aabb()
		if ab.size.length() > 30.0: continue
		var xf: Transform3D = (m as Node3D).global_transform
		for i in 8:
			var p: Vector3 = xf * ab.get_endpoint(i)
			if cam.is_position_behind(p): continue
			var s := cam.unproject_position(p)
			lo = lo.min(s); hi = hi.max(s); any = true
	if not any: return {}
	lo = lo.max(Vector2.ZERO); hi = hi.min(vs)
	if hi.x - lo.x < 2.0 or hi.y - lo.y < 2.0: return {}
	return { x0 = lo.x / vs.x, y0 = lo.y / vs.y, x1 = hi.x / vs.x, y1 = hi.y / vs.y }

func _kind(b: Node) -> String:
	if b.is_in_group("boss"): return "crane_bot"
	var k: String = b.kind() if b.has_method("kind") else ""
	if k == "roller" and b.get("armored") == true: k = "plated"
	if k == "": k = (b.get_script() as Script).resource_path.get_file().get_basename() if b.get_script() else b.name
	return k

## what lies behind the enemy along the camera ray (past it): "sky" or the hit body's path (names the dressing)
func _behind(cam: Camera3D, b: Node3D) -> String:
	var c := b.global_position + Vector3(0, 0.6, 0)
	var dirv := (c - cam.global_position).normalized()
	var ex: Array[RID] = []
	for co in b.find_children("*", "CollisionObject3D", true, false): ex.append((co as CollisionObject3D).get_rid())
	if b is CollisionObject3D: ex.append((b as CollisionObject3D).get_rid())
	if Game.player is CollisionObject3D: ex.append((Game.player as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(c + dirv * 1.5, c + dirv * 250.0); q.exclude = ex; q.collision_mask = 1
	var h := b.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty(): return "sky"
	var n: Node = h.collider; var path := ""
	for i in 3:
		if n == null: break
		path = String(n.name) + ("/" + path if path != "" else ""); n = n.get_parent()
	return "%s @%.0fm" % [path, c.distance_to(h.position)]

func _shade(b: Node3D) -> bool:
	var sun: DirectionalLight3D = Game.main.get("sun") if Game.main else null
	if sun == null: return false
	var to_sun: Vector3 = sun.global_basis.z.normalized()
	var c := b.global_position + Vector3(0, 0.7, 0)
	var ex: Array[RID] = []
	for co in b.find_children("*", "CollisionObject3D", true, false): ex.append((co as CollisionObject3D).get_rid())
	if b is CollisionObject3D: ex.append((b as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(c, c + to_sun * 120.0); q.exclude = ex; q.collision_mask = 1
	return not b.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _physics_process(_dt: float) -> void:
	if busy or dir == "" or Game.player == null or get_tree().paused: return
	var t := now()
	if t > secs or (seen_t > 0.0 and t - seen_t > 25.0 and shots > 0): _finish(); return
	if t < next_t or Game.input_locked: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var es := []
	for b in _enemies():
		var bx := _box(cam, b)
		if not bx.is_empty(): es.append(b)
	if es.is_empty(): return
	seen_t = t
	next_t = t + gap
	if shots < n_nat: _capture(cam, "natural", 0.0)
	elif staged < 2:
		staged += 1
		_capture(cam, "staged", 12.0 if staged == 1 else 25.0)
	else: _finish()

func _capture(cam: Camera3D, how: String, back: float) -> void:
	busy = true
	get_tree().paused = true
	var keep := cam.global_transform
	if back > 0.0:
		var bk := cam.global_basis.z.normalized()
		var q := PhysicsRayQueryParameters3D.create(keep.origin, keep.origin + bk * back); q.collision_mask = 1
		var h := cam.get_world_3d().direct_space_state.intersect_ray(q)
		var d := back
		if h: d = maxf(0.0, keep.origin.distance_to(h.position) - 0.5)
		cam.global_position = keep.origin + bk * d
		how = "staged +%.0fm" % d
	var huds: Array = []     # the HUD off for the stills (a wave counter over a roller is not the scenery)
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if (l as CanvasLayer).visible: huds.append(l); (l as CanvasLayer).visible = false
	for i in 3: await RenderingServer.frame_post_draw
	var rows := []
	var es := _enemies()
	for b in es:
		var bx := _box(cam, b)
		if bx.is_empty(): continue
		rows.append({ kind = _kind(b), box = bx, dist = snappedf(cam.global_position.distance_to((b as Node3D).global_position), 0.1),
			behind = _behind(cam, b), shade = _shade(b), id = b.get_instance_id() })
	var a := get_viewport().get_texture().get_image()
	# the same frame without sil286's edge (before), when it is on
	var S := preload("res://scripts/level/sil286/sil286.gd")
	var o: Image = null
	if not S.off:
		S.set_live(false)
		for i in 3: await RenderingServer.frame_post_draw
		o = get_viewport().get_texture().get_image()
		S.set_live(true)
	var saved := {}
	for b in es:
		for m in _meshes(b):
			saved[m] = (m as VisualInstance3D).layers
			LensHide.set_layers(m, HIDE_BIT)
	var cm := cam.cull_mask
	cam.cull_mask = cm & ~HIDE_BIT
	for i in 3: await RenderingServer.frame_post_draw
	var bimg := get_viewport().get_texture().get_image()
	cam.cull_mask = cm
	for m in saved: if is_instance_valid(m): LensHide.set_layers(m, saved[m])
	var stem := "%s_%02d" % [dir, shots + staged]
	if how == "natural": shots += 1
	a.save_png(stem + "_a.png"); bimg.save_png(stem + "_b.png")
	if o: o.save_png(stem + "_o.png")
	out.store_line(JSON.stringify({ shot = stem.get_file(), how = how, zone = Game.story.current_id() if Game.story and Game.story.has_method("current_id") else "", t = snappedf(now(), 0.1), enemies = rows }))
	out.flush()
	print("[sil286] %s %s: %d enemies" % [stem.get_file(), how, rows.size()])
	cam.global_transform = keep
	for l in huds: if is_instance_valid(l): (l as CanvasLayer).visible = true
	get_tree().paused = false
	busy = false

func _finish() -> void:
	busy = true
	print("[sil286] done: %d natural, %d staged" % [shots, staged])
	out.close()
	get_tree().quit()
