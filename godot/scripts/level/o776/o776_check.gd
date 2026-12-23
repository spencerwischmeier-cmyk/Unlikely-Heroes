extends Node
## `--o776-check=<game seconds>`: every frame, after the camera has moved, does the camera see anyone on o776's list, in the crowd or in
## Life48 who is still resting? One line at the end, then the game quits. `--o776-spin` turns a camera of its own at Vesk's head, 300
## degrees a second with a stop every second, which is faster than a player turns.
var secs := 0.0
var t := 0.0
var seen := {}
var late := {}
var worst := 0.0
var cam: Camera3D

func _ready() -> void:
	process_priority = 100000
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o776-check="): secs = float(a.get_slice("=", 1))
	if OS.get_cmdline_user_args().has("--o776-spin"):
		cam = Camera3D.new(); cam.fov = 70.0; add_child(cam)
		cam.process_priority = -50000; process_priority = 100000

func _look(kind: String, pos: Vector3, resting: bool, age: float) -> void:
	if not get_viewport().get_camera_3d().is_position_in_frustum(pos + Vector3(0, 0.9, 0)): return
	seen[kind] = seen.get(kind, 0) + 1
	if resting: late[kind] = late.get(kind, 0) + 1; worst = maxf(worst, age)

func _process(dt: float) -> void:
	t += dt
	if t < 14.0 or get_viewport().get_camera_3d() == null: return
	if cam and is_instance_valid(Game.player):
		cam.make_current()
		if fmod(t, 1.0) < 0.6: cam.rotation.y += deg_to_rad(300.0) * dt
		cam.global_position = Game.player.global_position + Vector3.UP * 1.8
	var c := get_parent().get_node_or_null("Panic/Crowd")
	if c: for p in c.people: if p.state != "gone" and p.active and p.node.visible: _look("crowd", p.pos, p.off, p.adt)
	var o := get_parent().get_node_or_null("O776")
	if o: for r in o._list: if is_instance_valid(r[1]) and r[1].is_visible_in_tree(): _look("scenes", r[1].global_position, r[3], r[2])
	var l := get_parent().get_node_or_null("Life48")
	if l: for it in l.items: if it.k == "person" and it.n.is_visible_in_tree(): _look("life48", it.pos, it.get("c498", false), it.adt)
	if t > secs + 14.0:
		print("[o776] CHECK person-frames seen %s, of them resting %s, oldest pose %.3f s" % [seen, late, worst])
		get_tree().quit()
