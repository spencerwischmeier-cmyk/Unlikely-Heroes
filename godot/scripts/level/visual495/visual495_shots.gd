extends Node
## visual495 route stills (dev only, changes nothing in the game). Vesk is stood at each waypoint and the real gameplay
## camera (Game.cam, boom, collision and fades included) takes the picture.
##   --visual495-shots=<dir>        where the stills go (<name>.jpg)
##   --visual495-points=<tsv>       lines of name, x, y, z, yaw deg, pitch deg (godot/tools/visual495_points.py makes
##                                  them from reach418's route recordings)
##   --visual495-wait=<s>           game seconds before the first still (default 40: the late look passes are done)
##   --visual495-settle=<s>         game seconds at each waypoint before its still (default 1.6)
##   --visual495-free               the points are camera spots instead: a free camera at x,y,z looking along yaw, pitch
##   --visual495-watch=<n>:<s>      no points: whatever plays (an --enemy-test fight, say) is left alone, and every s game
##                                  seconds one still is saved, n in all (w_NN.jpg, HUD left on)
##   --visual495-gates              opens every story gate first (free roam's state)
##   --visual495-pick               no stills: names what is drawn at a pixel. The points have two more columns, the pixel as
##                                  0..1 of the picture's width and height; prints the nearest 6 pieces on that ray
##                                  (path, distance, hit spot, size, colour). Headless reads multimeshes at the origin
## Run under xvfb with `--rendering-method gl_compatibility --fixed-fps 30` and `--quality=pc --draw309-pc`.
## Prints a line a still: Vesk's spot, the camera's spot and the boom length.
const Flake := preload("res://scripts/level/flake265/flake265.gd")
const Afk := preload("res://scripts/level/afk301/afk301.gd")
var dir := "/tmp"
var pts: Array = []
var wait := 40.0
var settle := 1.6
var free_cam := false
var pick := false
var watch := PackedStringArray()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var file := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--visual495-shots="): dir = a.substr(18)
		elif a.begins_with("--visual495-points="): file = a.substr(19)
		elif a.begins_with("--visual495-wait="): wait = float(a.substr(17))
		elif a.begins_with("--visual495-settle="): settle = float(a.substr(19))
		elif a == "--visual495-free": free_cam = true
		elif a.begins_with("--visual495-watch="): watch = a.substr(18).split(":")
		elif a == "--visual495-pick": pick = true
	DirAccess.make_dir_recursive_absolute(dir)
	if watch.size() == 2: _watch.call_deferred(); return
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null: push_error("[visual495] no points file"); get_tree().quit(1); return
	while not f.eof_reached():
		var c := f.get_line().split("\t")
		if c.size() >= 6: pts.append([c[0], Vector3(float(c[1]), float(c[2]), float(c[3])), deg_to_rad(float(c[4])), deg_to_rad(float(c[5])), Vector2(float(c[6]), float(c[7])) if c.size() >= 8 else Vector2(0.5, 0.5)])
	_run.call_deferred()

func _pass(s: float) -> bool:
	var t := 0.0
	var n := 0
	while t < s:
		if not await Flake.frame(self): return false
		n += 1
		if n % 150 == 0: print("[visual495] waited %.0f s of game time, %d s since launch" % [t, Time.get_ticks_msec() / 1000])
		t += get_process_delta_time()
		Afk.last_input = Afk.now()
	return true

func _run() -> void:
	get_viewport().disable_3d = true
	if not await _pass(wait): return
	if OS.get_cmdline_user_args().has("--visual495-gates"):
		for g in Game.level.gates.keys(): Game.level.open_gate(g)
		if not await _pass(3.0): return
	var fc: Camera3D = null
	if free_cam:
		fc = Camera3D.new(); fc.fov = 65.0; fc.far = 4000.0; add_child(fc)
	for e in pts:
		var pl = Game.player
		var yaw: float = e[2]
		if free_cam:
			fc.global_position = e[1]; fc.rotation = Vector3(e[3], yaw + PI, 0); fc.reset_physics_interpolation(); fc.current = true
			pl.global_position = e[1] + Vector3(0, -3, 0) - Vector3(sin(yaw), 0, cos(yaw)) * 6.0
		else: pl.global_position = e[1] + Vector3(0, 0.1, 0)
		pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
		Game.cam.yaw = yaw; Game.cam.pitch = e[3]; pl.face_yaw = yaw
		Game.cam.snap(pl)
		var t := 0.0
		get_viewport().disable_3d = true
		while t < settle:
			if not await Flake.frame(self): return
			t += get_process_delta_time()
			Afk.last_input = Afk.now()
			Game.cam.yaw = yaw; Game.cam.pitch = e[3]
			if free_cam: pl.velocity = Vector3.ZERO
			if t > settle - 0.05 and not pick: get_viewport().disable_3d = false      # the last few frames are drawn, for fades and reflections
		if pick: _pick(e[0], e[4]); continue
		for l in get_tree().root.find_children("*", "CanvasLayer", true, false): (l as CanvasLayer).visible = false
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, e[0]], 0.9)
		var cam := get_viewport().get_camera_3d()
		print("[visual495] %d s %s vesk %s cam %s boom %.2f moved %.2f" % [Time.get_ticks_msec() / 1000, e[0], pl.global_position.snapped(Vector3.ONE * 0.1), cam.global_position.snapped(Vector3.ONE * 0.1), cam.global_position.distance_to(pl.global_position + Vector3(0, 1.55, 0)), pl.global_position.distance_to(e[1])])
	print("[visual495] done ", pts.size())
	get_tree().quit()

func _watch() -> void:
	get_viewport().disable_3d = true
	if not await _pass(wait): return
	for i in int(watch[0]):
		get_viewport().disable_3d = true
		if not await _pass(float(watch[1])): return
		get_viewport().disable_3d = false
		for k in 2: if not await Flake.frame(self): return
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/w_%02d.jpg" % [dir, i], 0.9)
		var pl = Game.player
		print("[visual495] %d s watch %d vesk %s cam %s" % [Time.get_ticks_msec() / 1000, i, pl.global_position.snapped(Vector3.ONE * 0.1) if is_instance_valid(pl) else Vector3.ZERO, get_viewport().get_camera_3d().global_position.snapped(Vector3.ONE * 0.1)])
	print("[visual495] done ", watch[0]); get_tree().quit()

## the drawn pieces on the ray through a pixel, nearest first
func _pick(nm: String, uv: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	var th := tan(deg_to_rad(cam.fov) * 0.5)
	var o := cam.global_position
	var d := (cam.global_basis * Vector3((uv.x * 2.0 - 1.0) * th * 16.0 / 9.0, (1.0 - uv.y * 2.0) * th, -1.0)).normalized()
	var hits: Array = []
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var n := g as GeometryInstance3D
		if not n.is_visible_in_tree() or n is GPUParticles3D or n is CPUParticles3D: continue
		var parts: Array = []
		if n is MeshInstance3D and n.mesh: parts.append([n.mesh, n.global_transform])
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
			for i in n.multimesh.instance_count: parts.append([n.multimesh.mesh, n.global_transform * n.multimesh.get_instance_transform(i)])
		elif not n is MultiMeshInstance3D:
			var b: AABB = n.global_transform * n.get_aabb()
			var at = b.intersects_ray(o, d)
			if at != null and b.size.length() < 80.0: hits.append([o.distance_to(at), n, at, "box"])
			continue
		for q in parts:
			var xf: Transform3D = q[1]
			if (xf * (q[0] as Mesh).get_aabb()).grow(0.05).intersects_ray(o, d) == null: continue
			var f := (q[0] as Mesh).get_faces()
			var best := INF; var bp := Vector3.ZERO
			for i in range(0, f.size() - 2, 3):
				var h = Geometry3D.ray_intersects_triangle(o, d, xf * f[i], xf * f[i + 1], xf * f[i + 2])
				if h != null and o.distance_to(h) < best: best = o.distance_to(h); bp = h
			if best < INF: hits.append([best, n, bp, (xf * (q[0] as Mesh).get_aabb()).size.snapped(Vector3.ONE * 0.1)])
	hits.sort_custom(func(a, b): return a[0] < b[0])
	print("[pick] %s %s cam %s" % [nm, uv, o.snapped(Vector3.ONE * 0.1)])
	for h in hits.slice(0, 6):
		var n: GeometryInstance3D = h[1]
		var m: Material = n.material_override
		if m == null and n is MeshInstance3D: m = n.get_active_material(0)
		var own := ""
		var p: Node = n
		while p:
			if p.get_script(): own = "%s:%s" % [p.get_script().resource_path.get_file(), p.name]; break
			p = p.get_parent()
		print("[pick]    %.1f m at %s size %s %s %s | %s | %s" % [h[0], (h[2] as Vector3).snapped(Vector3.ONE * 0.1), h[3], n.get_class(), str(n.get_path()).trim_prefix("/root/Main/"), own,
			(m.albedo_color.to_html() + (" " + m.albedo_texture.resource_path.get_file() if m.albedo_texture else "")) if m is BaseMaterial3D else ("shader " + m.shader.resource_path.get_file() if m is ShaderMaterial and m.shader else "-")])
