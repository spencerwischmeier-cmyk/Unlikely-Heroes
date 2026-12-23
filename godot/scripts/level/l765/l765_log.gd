extends Node
## l765 loggers (dev only), Dodger in fights with g649's finish and flames. Run beside a fight driver (`--enemy-test=zone --story-from=<zone> --et-bot`).
##   --l765-log=<file>   every fight frame, from the picture's own geometry (headless will do):
##       how much of a 16:9 picture the two flames fill, how tall one stands, and the frames where a flame is over the crosshair, a live
##       bot or a warning; "only" = the flame is and his body is not
##   --l765-look=<dir>   (xvfb, gl_compatibility) every --l765-every=6 s of a fight the game is held and drawn four times: as it is, without
##       Dodger, without his flames, with his old shell. Saves the pictures and poses.jsonl; look.py scores them, l765_bench.gd draws the poses again.
##       --l765-n=<shots> then quits; --l765-worst: only frames with a tall flame
##       Headless it saves the poses alone, in a minute; l765_bench.gd then draws them on Forward+
##   --l765-cut=<file>   with --l765-look: also saves the level round the fight (what is drawn within 75 m) for the bench
const P := preload("res://scripts/level/dodger497/dodger497.gd")
const D483 := preload("res://scripts/level/dodge483/dodge483.gd")
const Flake := preload("res://scripts/level/flake265/flake265.gd")
const HALF := 0.058          # g649's outer plume: half its width, and its length at power 1
const LEN := 0.19
static func arg(k: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return ""

var out := arg("--l765-log")
var look := arg("--l765-look")
var every := float(arg("--l765-every")) if arg("--l765-every") != "" else 6.0
var worst := OS.get_cmdline_user_args().has("--l765-worst")      # look only when a flame stands over 13% of the picture's height
var t := 0.0
var _w := 0.0
var _next := 3.0
var n := 0
var c := {}                  # counts
var area: Array[float] = []  # share of the picture, per frame
var tall: Array[float] = []  # tallest flame, share of the picture's height
var area0: Array[float] = []      # the same without l765
var tall0: Array[float] = []
var shots := 0
var busy := false
var poses: FileAccess

func _ready() -> void:
	process_priority = 1003; process_mode = Node.PROCESS_MODE_ALWAYS
	if look != "":
		DirAccess.make_dir_recursive_absolute(look)
		poses = FileAccess.open(look + "/poses.jsonl", FileAccess.WRITE)
		get_viewport().disable_3d = true

func _add(k: String) -> void: c[k] = int(c.get(k, 0)) + 1

func _process(dt: float) -> void:
	if busy or get_tree().paused: return
	t += dt; _w += dt
	if out != "" and _w > 5.0: _w = 0.0; write()
	var dg: Node = Game.main.get_node_or_null("Dodger") if Game.main else null
	var cam := get_viewport().get_camera_3d()
	if dg == null or cam == null or Game.player == null or dg.life == null or dg.drone == null: return
	if Game.input_locked or not dg.drone.is_visible_in_tree() or float(dg.life.fight_k) < 0.5: return
	if out != "" or worst: _measure(dg, cam)
	if look != "" and t > _next and (not worst or tall.back() > 0.13): _next = t + every; _shoot(dg, cam)

func _measure(dg: Node, cam: Camera3D) -> void:
	n += 1
	var inv := cam.global_transform.affine_inverse()
	var ty := tan(deg_to_rad(cam.fov) * 0.5); var tx := ty * 16.0 / 9.0
	var marks: Array = [["cross", Vector2.ZERO, D483.RET * ty, 1e9]]      # what is behind: kind, tan units, radius, depth
	for b in get_tree().get_nodes_in_group("bots") + get_tree().get_nodes_in_group("boss"):
		if not is_instance_valid(b) or b.get("dead") == true or not (b is Node3D) or not (b as Node3D).is_visible_in_tree(): continue
		var w: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position + Vector3(0, 0.6, 0)
		var l := inv * w
		if l.z > -1.0 or absf(l.x) > tx * -l.z or absf(l.y) > ty * -l.z: continue
		var r := (1.6 if b.is_in_group("boss") else 0.5) / -l.z
		marks.append(["bot", Vector2(l.x, l.y) / -l.z, r, -l.z])
		if Game.hud and Game.hud.has_method("_winding_up") and Game.hud._winding_up(b): marks.append(["tell", Vector2(l.x, l.y) / -l.z, r, -l.z])
	var a := 0.0; var hi := 0.0
	var fl := {}; var bd := {}; var un := {}
	var grow := maxf(1.0, float(dg.drone.jet_pw) / float(dg.drone.jet_max))      # how much longer they would be without l765 in this same frame
	var a0 := 0.0; var hi0 := 0.0
	var bl: Vector3 = inv * (dg.drone as Node3D).global_position
	for i in [0, 2]:
		var f: Node3D = dg.drone.jets[i]
		if not f.visible: continue
		var m := inv * f.global_position; var e := inv * (f.global_transform * Vector3(0, -LEN, 0))
		if m.z > -0.1 or e.z > -0.1: continue
		var q := Vector2(m.x, m.y) / -m.z; var p := Vector2(e.x, e.y) / -e.z
		var h := HALF * f.global_basis.x.length() / -m.z
		if absf(q.x) > tx or absf(q.y) > ty: continue
		a += q.distance_to(p) * h * 1.3 / (4.0 * tx * ty); hi = maxf(hi, q.distance_to(p) / (2.0 * ty))
		var e0 := inv * (f.global_transform * Vector3(0, -LEN * grow, 0))
		var p0 := Vector2(e0.x, e0.y) / maxf(-e0.z, 0.1)
		a0 += q.distance_to(p0) * h * 1.3 / (4.0 * tx * ty); hi0 = maxf(hi0, q.distance_to(p0) / (2.0 * ty))
		for mk in marks:
			if float(mk[3]) < -m.z: continue
			if Geometry2D.get_closest_point_to_segment(mk[1], q, p0).distance_to(mk[1]) < h * 0.6 + float(mk[2]): un[mk[0]] = true
			if Geometry2D.get_closest_point_to_segment(mk[1], q, p).distance_to(mk[1]) < h * 0.6 + float(mk[2]): fl[mk[0]] = true
	for mk in marks:
		if bl.z < -0.1 and float(mk[3]) > -bl.z and (Vector2(bl.x, bl.y) / -bl.z).distance_to(mk[1]) < 0.3 / -bl.z + float(mk[2]): bd[mk[0]] = true
	for k in ["cross", "bot", "tell"]:
		if fl.has(k): _add(k + " flame")
		if bd.has(k): _add(k + " body")
		if un.has(k): _add(k + " uncut flame")
		if un.has(k) and not bd.has(k): _add(k + " uncut flame only")
		if fl.has(k) and not bd.has(k): _add(k + " flame only")
	area.append(a); tall.append(hi); area0.append(a0); tall0.append(hi0)

func _pct(v: Array[float], q: float) -> float:
	if v.is_empty(): return 0.0
	var s := v.duplicate(); s.sort()
	return s[mini(int(q * s.size()), s.size() - 1)]

func write() -> void:
	var h := FileAccess.open(out, FileAccess.WRITE)
	if h: h.store_string(JSON.stringify({ frames = n, count = c, area = [_pct(area, 0.5), _pct(area, 0.95), _pct(area, 1.0)], tall = [_pct(tall, 0.5), _pct(tall, 0.95), _pct(tall, 1.0)],
		area_uncut = [_pct(area0, 0.5), _pct(area0, 0.95), _pct(area0, 1.0)], tall_uncut = [_pct(tall0, 0.5), _pct(tall0, 0.95), _pct(tall0, 1.0)] }))

func _grab(f: String) -> void:
	if DisplayServer.get_name() == "headless": return      # (headless: the poses only, for l765_bench.gd)
	for k in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(f)

func _shoot(dg: Node, cam: Camera3D) -> void:
	busy = true
	var was := get_tree().paused
	get_tree().paused = true
	var d: Node3D = dg.drone
	var ui: Array = get_tree().root.find_children("*", "CanvasLayer", true, false).filter(func(l): return l.visible)
	for l in ui: l.visible = false
	get_viewport().disable_3d = false
	var pre := "%s/%02d" % [look, shots]
	await _grab(pre + "_a.png")
	d.visible = false; await _grab(pre + "_none.png"); d.visible = true
	for h: Node3D in d._jet_holders: h.visible = false
	await _grab(pre + "_nojet.png")
	for h: Node3D in d._jet_holders: h.visible = true
	var ms: Array = d.model.get_node("DodgerBody").find_children("*", "MeshInstance3D", true, false)
	var keep: Array = ms.map(func(m): return m.get_surface_override_material(0))
	for m in ms: m.set_surface_override_material(0, null)
	await _grab(pre + "_old.png")
	for i in ms.size(): ms[i].set_surface_override_material(0, keep[i])
	var sp := cam.unproject_position(d.global_position) / get_viewport().get_visible_rect().size
	poses.store_line(JSON.stringify({ i = shots, t = t, cam = var_to_str(cam.global_transform), fov = cam.fov, d = var_to_str(d.global_transform), model = var_to_str(d.model.transform),
		jets = d.jets.map(func(j): return j.scale.y), vis = d.jets[0].visible, lean = var_to_str(d.jet_lean), face = d.face, at = [sp.x, sp.y], dist = cam.global_position.distance_to(d.global_position), behind = cam.is_position_behind(d.global_position) }))
	poses.flush()
	if shots == 0 and arg("--l765-cut") != "": _cut(Game.player.global_position, arg("--l765-cut"))
	shots += 1; print("[l765] shot ", shots, " at ", sp, " t ", t)
	get_viewport().disable_3d = true
	for l in ui: if is_instance_valid(l): l.visible = true
	get_tree().paused = was
	busy = false
	if shots >= int(arg("--l765-n")) and arg("--l765-n") != "": get_tree().quit()

## what is drawn round a spot, copied into a scene of its own (after the testers' cut3d.gd)
func _cut(at: Vector3, f: String) -> void:
	var w := Node3D.new()
	var own: Array = [Game.player, Game.main.get_node("Dodger").drone]
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not (g is MeshInstance3D or g is MultiMeshInstance3D) or not g.is_visible_in_tree(): continue
		if own.any(func(o): return o.is_ancestor_of(g)): continue
		var b: AABB = g.global_transform * g.get_aabb()
		if b.get_center().distance_to(at) - b.size.length() * 0.5 > 75.0 or b.size.length() > 400.0: continue
		var q: GeometryInstance3D
		if g is MeshInstance3D:
			if g.mesh == null or g.skin != null: continue
			q = MeshInstance3D.new(); q.mesh = g.mesh
			for i in g.get_surface_override_material_count(): if g.get_surface_override_material(i): q.set_surface_override_material(i, g.get_surface_override_material(i))
		else:
			var m: MultiMesh = g.multimesh
			if m == null or m.mesh == null: continue
			var keep: Array = range(m.instance_count).filter(func(i): return (g.global_transform * m.get_instance_transform(i).origin).distance_to(at) < 75.0)
			if keep.is_empty(): continue
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = m.use_colors; mm.use_custom_data = m.use_custom_data; mm.mesh = m.mesh; mm.instance_count = keep.size()
			for i in keep.size():
				mm.set_instance_transform(i, m.get_instance_transform(keep[i]))
				if m.use_colors: mm.set_instance_color(i, m.get_instance_color(keep[i]))
				if m.use_custom_data: mm.set_instance_custom_data(i, m.get_instance_custom_data(keep[i]))
			q = MultiMeshInstance3D.new(); q.multimesh = mm
		q.material_override = g.material_override; q.material_overlay = g.material_overlay; q.cast_shadow = g.cast_shadow
		for u in g.get_property_list(): if (u.name as String).begins_with("instance_shader_parameters/") and g.get(u.name) != null: q.set(u.name, g.get(u.name))
		q.transform = g.global_transform; w.add_child(q); q.owner = w
	for l: Light3D in get_tree().root.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D or not l.is_visible_in_tree() or l.global_position.distance_to(at) > 75.0 or own.any(func(o): return o.is_ancestor_of(l)): continue
		var k := l.duplicate(0) as Light3D
		for ch in k.get_children(): k.remove_child(ch); ch.free()
		k.transform = l.global_transform; w.add_child(k); k.owner = w
	var ps := PackedScene.new(); ps.pack(w)
	print("[l765] cut ", w.get_child_count(), " pieces, saved ", ResourceSaver.save(ps, f, ResourceSaver.FLAG_COMPRESS)); w.free()

func _exit_tree() -> void: if out != "": write()
