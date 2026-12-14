extends Node
## sitlean373 stills: `--sitlean373-shots=<dir>` (with xvfb + gl_compatibility) waits for people sitting / leaning /
## sitting down, frames each one from the front three-quarters and from the side with its own camera and saves PNGs,
## then quits. `--sitlean373-shots-n=N` (default 12).
const SL := preload("res://scripts/level/sitlean373/sitlean373.gd")
var out := ""
var n_max := 12
var cam: Camera3D
var done := {}
var queue: Array = []        # [person, view, tag]
var wait := 0
var t := 0.0
var shots := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sitlean373-shots="): out = a.substr(19)
		if a.begins_with("--sitlean373-shots-n="): n_max = int(a.substr(21))
	DirAccess.make_dir_recursive_absolute(out)
	cam = Camera3D.new(); cam.fov = 45.0; cam.near = 0.05
	add_child(cam)

func _process(dt: float) -> void:
	t += dt
	if int(t / 10.0) != int((t - dt) / 10.0):
		print("[sitlean373-shots] t %.0f fps %.1f active %d queue %d" % [t, Engine.get_frames_per_second(), SL.inst.active.size() if SL.inst else -1, queue.size()])
	if t > 900.0 or shots >= n_max: get_tree().quit(); return
	if SL.inst == null: return
	# llvmpipe draws the level at a frame or two a second: run the clock fast while nobody is ready to shoot
	Engine.time_scale = 1.0 if (wait > 0 or not queue.is_empty()) else 5.0
	if wait > 0:
		wait -= 1
		if wait == 0:
			var q: Array = queue.pop_front()
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/%02d_%s.png" % [out, shots, q[2]])
			print("[sitlean373-shots] %02d %s" % [shots, q[2]])
			shots += 1
			cam.current = false
		return
	if not queue.is_empty():
		var q: Array = queue[0]
		var p: Dictionary = q[0]
		if not p.has("sl"): queue.pop_front(); return
		var node: Node3D = p.node
		var fwd: Vector3 = node.global_basis.z.normalized()
		var side: Vector3 = node.global_basis.x.normalized()
		var m: Node3D = p.sl.m
		var c: Vector3 = m.global_position + Vector3(0, 0.6 * node.scale.y, 0)
		var eye: Vector3 = c + fwd * 2.0 + side * 1.1 + Vector3(0, 0.5, 0) if q[1] == "q" else c + side * 2.3 + Vector3(0, 0.15, 0)
		cam.look_at_from_position(eye, c)
		cam.current = true
		wait = 4
		return
	# pick the next subjects: settled sitters / leaners, and one caught sitting down
	for p in SL.inst.active:
		var id: int = p.node.get_instance_id()
		var sl: Dictionary = p.sl
		var key := "%d_%s_%s" % [id, sl.ph, sl.mode]
		if done.has(key): continue
		var ok: bool = (sl.ph == "on" and float(sl.pt) > 1.5) or (sl.ph == "in" and sl.mode == "sit" and absf(float(sl.pt) - 1.3) < 0.1)
		if not ok: continue
		done[key] = true
		var tag := "%s_%s_%s_%s" % [sl.mode, sl.ph, String(p.species).trim_prefix("cit_"), String(sl.clip).trim_prefix("sl/")]
		queue.append([p, "q", tag + "_q"])
		queue.append([p, "s", tag + "_side"])
		return
