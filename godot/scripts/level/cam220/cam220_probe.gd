extends Node
## cam220 dev probe (off unless asked). `--cam220-sweep` with --cam187-probe=x --story-from=<zone> --no-bots --no-title --no-cutscenes
## --save=<name>: cam187's area sweep for any story zone (cam187's own sweep knows only docks / canyon / plaza). Vesk (physics off,
## input locked) is stood on a 2.5 m grid of free floor inside the zone's fight rect (floors within 6 m of his start height, so the dish
## deck and the yard levels work), the rig is settled at 12 yaws x 2 pitches, and cam187's probe measures each picture (blocked: 5+ of
## 15 picture rays hit a drawn piece nearer than Vesk, or the lens inside one; low: the lens under 0.55 m above his feet).
## Prints the worst spots and the pieces that block most (with what each is). `--cam220-step=<m>` grid step,
## `--cam220-who=<path>;<path>` only describes those level nodes and quits.
var zone := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--story-from="): zone = a.substr(13)
	if OS.get_cmdline_user_args().has("--cam220-sweep"): _go.call_deferred()

func _go() -> void:
	for i in 240:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam220-who="):
			for pth in a.substr(13).split(";"): _who(pth)
			get_tree().quit(); return
	var pr: Node = Game.level.get_node_or_null("Cam187Probe") if Game.level else null
	if pr == null: print("[cam220-sweep] needs --cam187-probe=x"); get_tree().quit(); return
	var pl = Game.player; var cam = Game.cam
	var s = Game.story
	var r: Rect2
	var zy := NAN
	if Game.level != null:
		for z in Game.level.zones:
			if z.get("id", "") == zone and z.get("rect") is Rect2:
				r = z.rect
				if z.has("y"): zy = float(z.y)
	if r.size == Vector2.ZERO:
		print("[cam220-sweep] no rect for ", zone); get_tree().quit(); return
	var y0: float = pl.global_position.y if is_nan(zy) else zy
	pl.set_physics_process(false); Game.input_locked = true
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var space: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var step := 2.5
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam220-step="): step = float(a.substr(14))
	var spots: Array = []
	var x := r.position.x + 1.0
	while x < r.end.x - 1.0:
		var z := r.position.y + 1.0
		while z < r.end.y - 1.0:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, y0 + 6.0, z), Vector3(x, y0 - 6.0, z)); q.collision_mask = 1
			var h := space.intersect_ray(q)
			if h and h.normal.y > 0.9:
				# headroom: a spot under a low roof is no place to stand
				var up := PhysicsRayQueryParameters3D.create(h.position + Vector3(0, 0.2, 0), h.position + Vector3(0, 2.0, 0)); up.collision_mask = 1
				if space.intersect_ray(up).is_empty(): spots.append(h.position + Vector3(0, 0.05, 0))
			z += step
		x += step
	pr._refresh()
	var total := 0; var bl := 0; var in_n := 0; var lowc := 0
	var tops := {}
	var worst: Array = []
	for pos in spots:
		for k in 12:
			for pk in 2:
				var yaw := k * TAU / 12.0
				cam.yaw = yaw; cam.pitch = -0.08 if pk == 0 else 0.5; cam.look_idle = 0.0
				cam._boom_len = 4.3; cam._boom_v = 0.0; cam._occl_t = 0.0; cam._clear_t = 0.0; cam._ex_n = -1
				pl.global_position = pos; pl.velocity = Vector3.ZERO; pl.grounded = true
				cam.snap(pl)
				for i in 30: cam.update(1.0 / 60.0, pl)
				cam.camera.global_position = cam.pitch_node.global_transform * Vector3(0, 0, cam.arm.spring_length)
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				var m: Dictionary = pr._measure(cam, pl)
				total += 1
				if m.lens.y < pos.y + 0.55 and cam.arm.spring_length > 1.5: lowc += 1
				if m.hits >= 5 or m.inside != "":
					bl += 1
					if m.inside != "": in_n += 1
					var key: String = ("inside " + m.inside) if m.inside != "" else str((m.names as Dictionary).keys()[0] if not (m.names as Dictionary).is_empty() else "?")
					tops[key] = int(tops.get(key, 0)) + 1
					if worst.size() < 14: worst.append("%s yaw %.2f pitch %.2f hits %d %s" % [pos.snapped(Vector3(.1, .1, .1)), yaw, cam.pitch, m.hits, ("inside " + m.inside) if m.inside != "" else str(m.names)])
	print("[cam220-sweep] RESULT %s: %d spots, %d placements, blocked %d (inside %d), low camera %d" % [zone, spots.size(), total, bl, in_n, lowc])
	var ks := tops.keys(); ks.sort_custom(func(a, b): return tops[a] > tops[b])
	for kk in ks.slice(0, 10): print("[cam220-sweep]   ", tops[kk], "  ", kk)
	for w in worst: print("[cam220-sweep]   e.g. ", w)
	for kk in ks.slice(0, 10): _who(String(kk).trim_prefix("inside "))
	get_tree().quit()

## what a piece is: its mesh, size, material, the first ancestor with a script, and whether it has a body
func _who(path: String) -> void:
	var m := Game.level.get_node_or_null(NodePath(path)) as MeshInstance3D
	if m == null: return
	var bx: AABB = m.global_transform * m.get_aabb()
	var own := ""
	var p: Node = m
	while p != null and p != Game.level:
		if p.get_script() != null: own = String(p.get_script().resource_path).get_file() + ":" + String(p.name); break
		p = p.get_parent()
	var body := false
	for c in m.get_parent().get_children(): if c is CollisionObject3D: body = true
	var mat := m.get_active_material(0)
	var tex := ""
	if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture: tex = String((mat as BaseMaterial3D).albedo_texture.resource_path).get_file()
	print("[cam220-who] %s mesh %s box %s size %s tex %s owner %s body %s meta %s" % [path, String(m.mesh.resource_path).get_file() if m.mesh.resource_path != "" else m.mesh.get_class(), bx.position.snapped(Vector3(.1, .1, .1)), bx.size.snapped(Vector3(.1, .1, .1)), tex, own, body, m.get_meta_list()])

## `--cam220-low` (live, with --enemy-test=zone --et-bot): 4 times a second, when the lens sits under 0.7 m above Vesk's feet with the view
## pitched up, prints the rig numbers (pivot height, boom, lift, pitch, the nearest flyer / boss height) and a tally at exit
var _lt := 0.0
var low_n := 0; var low_s := 0
func _process(dt: float) -> void:
	if not OS.get_cmdline_user_args().has("--cam220-low"): return
	var pl = Game.player; var cam = Game.cam
	if pl == null or cam == null or not cam.camera.current: return
	if get_tree().get_nodes_in_group("targets").is_empty(): return
	_lt -= dt
	if _lt > 0.0: return
	_lt = 0.25
	low_s += 1
	var lens: Vector3 = cam.camera.global_position
	var p: Vector3 = pl.global_position
	if cam.pitch_node.rotation.x > 0.2 and lens.y < p.y + 0.7:
		low_n += 1
		var hi := -1e9; var hn := ""
		for b in get_tree().get_nodes_in_group("bots"):
			if b is Node3D and (b as Node3D).global_position.distance_to(p) < 25.0 and (b as Node3D).global_position.y - p.y > hi:
				hi = (b as Node3D).global_position.y - p.y; hn = String(b.name)
		if low_n <= 25: print("[cam220-low] lens rel %.2f pivot rel %.2f rotx %.2f pitch %.2f boom %.2f/%.2f lift %.2f | highest bot %s +%.1f m | vesk y %.1f grounded %s" % [lens.y - p.y, cam.pitch_node.global_position.y - p.y, cam.pitch_node.rotation.x, cam.pitch, cam.arm.spring_length, cam._boom_len, cam._lift187, hn, hi, p.y, pl.grounded])

func _exit_tree() -> void:
	if OS.get_cmdline_user_args().has("--cam220-low"): print("[cam220-low] RESULT %d of %d samples low" % [low_n, low_s])
