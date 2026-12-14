extends Node
## closeup392 stills (`--closeup392-shots=<dir> --closeup392-spots=x,y,z;x,y,z;... --closeup392-tag=before|after`, xvfb GL with
## --draw309-pc and --fixed-fps 30): for each spot, the person standing nearest to it; Vesk stands 1.6 m in front of them
## with the gameplay camera behind him; after 2 s two frames 0.5 s apart are saved side by side as <dir>/<i>_<tag>.png.
## The probe's measures for that moment are printed with it.
var dir := "/tmp"
var tag := "x"
var spots: Array = []
const P := preload("res://scripts/level/closeup392/closeup392_probe.gd")

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--closeup392-shots="): dir = a.substr(19)
		elif a.begins_with("--closeup392-tag="): tag = a.substr(17)
		elif a.begins_with("--closeup392-spots="):
			for s in a.substr(19).split(";"):
				var v := s.split(",")
				if v.size() == 3: spots.append(Vector3(float(v[0]), float(v[1]), float(v[2])))
	_run.call_deferred()

func _wait(s: float) -> bool:
	var t := 0.0
	while t < s:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return false
		t += get_process_delta_time()
		# this drives Vesk about as a player would: not an idle player (afk301 would hush the crowd's interest after 45 s)
		preload("res://scripts/level/afk301/afk301.gd").last_input = preload("res://scripts/level/afk301/afk301.gd").now()
	return true

func _run() -> void:
	get_viewport().disable_3d = true
	if not await _wait(45.0): return
	get_viewport().disable_3d = false
	var pr = P.new()          # its measuring helpers only (never added to the tree)
	var pl = Game.player
	var i := 0
	for sp in spots:
		i += 1
		# wake the area first (life48 people sleep hidden while Vesk is far)
		pl.global_position = sp + Vector3(2.5, 0.1, 0); pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
		if not await _wait(1.0): return
		var n := _nearest(sp)
		if n == null: print("[closeup392] still %d: nobody near %s" % [i, sp]); continue
		var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
		var b: Dictionary = pr._bones(sk)
		var fw: Vector3 = pr._hip_fwd(sk, b, n)
		# the gameplay camera (the player's "close" distance) looks at their face; Vesk stands 1.5 m off at their front, to the
		# right of the frame, so the still shows the person beside him and whether the head follows him
		var yaw := atan2(-fw.x, -fw.z)                 # the camera's forward() is (sin yaw, 0, cos yaw): looking along -fw
		var right := Vector3(-cos(yaw), 0, sin(yaw))
		var at: Vector3 = n.global_position + fw * 0.9 + right * 1.2
		pl.global_position = at + Vector3(0, 0.1, 0); pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
		Game.cam.user_boom = -0.8
		Game.cam.yaw = yaw
		pl.face_yaw = yaw                              # (with --no-cam-recenter the view stays put)
		if not await _wait(2.0): return
		await RenderingServer.frame_post_draw
		var a := get_viewport().get_texture().get_image()
		if not await _wait(0.5): return
		await RenderingServer.frame_post_draw
		var c := get_viewport().get_texture().get_image()
		var w := a.get_width(); var h := a.get_height()
		var o := Image.create(w * 2, h, false, a.get_format())
		o.blit_rect(a, Rect2i(0, 0, w, h), Vector2i.ZERO); o.blit_rect(c, Rect2i(0, 0, w, h), Vector2i(w, 0))
		o.save_png("%s/%02d_%s.png" % [dir, i, tag])
		var why: Array = pr._why(n) if is_instance_valid(n) else []
		print("[closeup392] still %d %s at %s: gaze %.0f hand %.3f prop %s why %s hips-vs-holder %.0f" % [i, n.name, sp, pr._gaze(sk, b, n), pr._hand(sk, b), pr._prop(n), why, pr._axis_f(pr._hip_fwd(sk, b, n), n)])
	pr.free()
	get_tree().quit()

func _nearest(sp: Vector3) -> Node3D:
	var best := 2.0; var bn: Node3D = null
	var all: Array = []
	var crowd = Game.level.get_node_or_null("Panic/Crowd") if Game.level else null
	if crowd and "people" in crowd:
		for p in crowd.people: all.append(p.node)
	all.append_array(get_tree().get_nodes_in_group("ambient_citizens"))
	for x in all:
		if not is_instance_valid(x) or not (x as Node3D).is_visible_in_tree(): continue
		var d := (x as Node3D).global_position.distance_to(sp)
		if d < best and not (x as Node).find_children("*", "Skeleton3D", true, false).is_empty(): best = d; bn = x
	return bn
