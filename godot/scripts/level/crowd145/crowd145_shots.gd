extends Node
## `--crowd145-shots=<prefix>` (xvfb, gl_compatibility): <prefix>_path.png (top-down: the path the crowd made in red, the path after
## corner cutting in green, the trail one person really walked in white) and <prefix>_walk1..3.png (a walker seen from the side,
## close, feet and ground in frame), then quits.
var D: Node
var prefix := ""
var _running := false
var cam: Camera3D

func _ready() -> void: process_priority = 900

func _process(_dt: float) -> void:
	if _running or prefix == "": return
	if Engine.get_physics_frames() % 300 == 0: print("[crowd145-shots] wait pl %s ready %s paths %d" % [Game.player != null, D.crowd != null and D.crowd.get("ready_"), D.stats.paths])
	if Game.player == null or Engine.get_physics_frames() < 200 or D.crowd == null or D.crowd.get("ready_") != true or D.stats.paths < 6: return
	_running = true
	print("[crowd145-shots] start")
	_run()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _snap(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, nm])
	print("[crowd145-shots] ", nm)

func _run() -> void:
	var pl: Node3D = Game.player
	pl.set_physics_process(false)
	Game.input_locked = false
	cam = Camera3D.new(); get_parent().add_child(cam)
	for h in get_tree().get_nodes_in_group("hud"): if h is CanvasItem: h.visible = false
	# pick a walker with several corners ahead
	var who: Dictionary = {}
	for tries in 3000:
		for p in D.crowd.people:
			if p.state == "walk" and p.has("c145o") and p.c145 == p.path and p.c145o.size() >= 4 and p.pi <= 1 and p.path.size() >= 5:
				who = p; break
		if not who.is_empty(): break
		if tries % 60 == 0:
			var pk: Array = []
			for p in D.crowd.people:
				if p.state == "walk": pk.append(p)
			if pk.is_empty(): pk = D.crowd.people
			pl.global_position = (pk[randi() % pk.size()].node as Node3D).global_position + Vector3(0, 0.1, 9.0)
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if who.is_empty():
		var c := [0, 0, 0, 0]
		for p in D.crowd.people:
			if p.state == "walk": c[0] += 1
			if p.has("c145o"): c[1] += 1
			if p.has("c145") and p.c145 == p.path: c[2] += 1
			if p.has("c145o") and p.c145o.size() >= 4: c[3] += 1
		print("[crowd145-shots] no walker ", c); get_tree().quit(1); return
	var orig: PackedVector3Array = who.c145o
	var cut: PackedVector3Array = who.path
	var trail: Array = []
	var shots_done := 0
	var el := 0.0
	var side := 1.0
	while el < 9.0 and who.state == "walk" and who.path == cut:
		var dt := 0.0
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		dt = minf(get_process_delta_time(), 0.05)
		el += dt
		var n: Node3D = who.node
		trail.append(n.global_position)
		pl.global_position = n.global_position + Vector3(0, 0.1, 9.0)
		var fwd := Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))
		var right := Vector3(fwd.z, 0, -fwd.x)
		if shots_done < 3 and el > 1.2 + shots_done * 2.3:
			cam.fov = 40; cam.current = true
			cam.global_position = n.global_position + right * 4.2 * side + fwd * 1.0 + Vector3(0, 1.0, 0)
			cam.look_at(n.global_position + Vector3(0, 0.75, 0) + fwd * 0.4)
			shots_done += 1
			await _snap("walk%d" % shots_done)
	# the plot
	var W := 1280; var H := 720
	var img := Image.create(W, H, false, Image.FORMAT_RGB8)
	img.fill(Color(0.1, 0.12, 0.16))
	var mn := Vector2(1e9, 1e9); var mx := Vector2(-1e9, -1e9)
	for v in orig: mn = mn.min(Vector2(v.x, v.z)); mx = mx.max(Vector2(v.x, v.z))
	for v in trail: mn = mn.min(Vector2(v.x, v.z)); mx = mx.max(Vector2(v.x, v.z))
	mn -= Vector2(1.5, 1.5); mx += Vector2(1.5, 1.5)
	var sc: float = minf((W - 40) / (mx.x - mn.x), (H - 40) / (mx.y - mn.y))
	var tp := func(v: Vector3) -> Vector2: return Vector2(20 + (v.x - mn.x) * sc, 20 + (v.z - mn.y) * sc)
	_poly(img, orig, tp, Color(0.95, 0.35, 0.3), 2)
	_poly(img, cut, tp, Color(0.35, 0.9, 0.45), 2)
	var tr := PackedVector3Array()
	for v in trail: tr.append(v)
	_poly(img, tr, tp, Color(1, 1, 1), 1)
	img.save_png("%s_path.png" % prefix)
	print("[crowd145-shots] path")
	get_tree().quit(0)

func _poly(img: Image, pts: PackedVector3Array, tp: Callable, c: Color, w: int) -> void:
	for i in range(pts.size() - 1):
		var a: Vector2 = tp.call(pts[i]); var b: Vector2 = tp.call(pts[i + 1])
		var n := int(a.distance_to(b)) + 1
		for k in n + 1:
			var q := a.lerp(b, float(k) / n)
			for dx in range(-w / 2, w / 2 + 1):
				for dy in range(-w / 2, w / 2 + 1):
					var x := int(q.x) + dx; var y := int(q.y) + dy
					if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height(): img.set_pixel(x, y, c)
	for v in pts:
		var q: Vector2 = tp.call(v)
		for dx in range(-3, 4):
			for dy in range(-3, 4):
				var x := int(q.x) + dx; var y := int(q.y) + dy
				if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height(): img.set_pixel(x, y, c)
