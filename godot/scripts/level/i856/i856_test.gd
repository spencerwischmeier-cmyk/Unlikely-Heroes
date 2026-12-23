extends Node
## i856 dev test (`--i856-test`, a real renderer: headless can't read batches back; `--i856-step=<m>`): on a grid over the level, the
## dust and the landing step a bot would get against the triangles drawn there; then rollers dropped on one place of each kind.
const I856 := preload("res://scripts/level/i856/i856.gd")
const I657 := preload("res://scripts/level/i657/i657.gd")
const I695 := preload("res://scripts/level/i695/i695.gd")
const D := preload("res://scripts/level/i657/i657_drawn.gd")
const F := preload("res://scripts/level/surf221/surf221.gd")
const S := preload("res://scripts/level/step204/step204.gd")
const F265 := preload("res://scripts/level/flake265/flake265.gd")
var tab := {}        # drawn kind -> [places, dust right, dust unknown, step right, step unknown]
var spots := {}      # drawn kind -> [places]

func _ready() -> void:
	if DisplayServer.get_name() != "headless": RenderingServer.viewport_set_disable_3d(get_viewport().get_viewport_rid(), true)
	_run.call_deferred()

func _step() -> float:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--i856-step="): return float(a.get_slice("=", 1))
	return 4.0

func _run() -> void:
	for i in 700: if not await F265.frame(self): return
	var L: Node = Game.level
	while I657.inst == null or not I657.inst.ready_ or not F.A671.ready_for(L): if not await F265.frame(self): return
	var d := D.new()
	for gi in L.find_children("*", "GeometryInstance3D", true, false): d.add(gi)
	Game.input_locked = true
	var bot := CharacterBody3D.new(); L.add_child(bot)
	var sp := bot.get_world_3d().direct_space_state
	var step := _step(); var bad := {}
	for k: String in L.islands:
		var r: Rect2 = L.islands[k]; var top := float(L.heights.get(k, 0.0)) + 2.5
		var x := r.position.x + 0.63
		while x < r.end.x:
			var z := r.position.y + 0.67
			while z < r.end.y:
				var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, top - 5.0, z), 1))
				z += step
				if h.is_empty() or (h.normal as Vector3).y < 0.7: continue
				var p: Vector3 = h.position; var u := d.feet(p)
				var kd := "" if u.is_empty() else String(u.kind)
				if kd == "": continue
				if I856.I830.on_grate(p): kd = "metal"
				bot.global_position = p + Vector3(0, 0.02, 0)
				var look := I856.look(p + Vector3(0, 0.1, 0)); var set := I856.step_of(bot)
				var t: Array = tab.get_or_add(kd, [0, 0, 0, 0, 0]); var want := "gravel" if kd == "gravel" else String(I695.SET.get(kd, ""))
				t[0] += 1; t[1] += int(look == kd); t[2] += int(look == ""); t[3] += int(want == "" or set == want); t[4] += int(set == "")
				if look != kd or want != "" and set != want: bad["%s: dust %s, step %s, %s" % [kd, look, set, k]] = int(bad.get("%s: dust %s, step %s, %s" % [kd, look, set, k], 0)) + 1
				if look != kd and k == "arena": print("[i856]   arena %s drawn %s (%s) dust %s, on %s" % [p.snappedf(0.01), kd, u.node.get_path(), look, h.collider.get_path()])
				if look == kd: (spots.get_or_add(kd, []) as Array).append([p, r])
			x += step
		if not await F265.frame(self): return
	bot.queue_free()
	var ks := tab.keys(); ks.sort()
	for k in ks: print("[i856] drawn %-9s places %4d | dust right %4d, unknown %3d | landing step right %4d, unknown %3d" % ([k] + tab[k]))
	ks = bad.keys(); ks.sort_custom(func(a, b): return bad[a] > bad[b])
	for k in ks.slice(0, 25): print("[i856]   %3d x %s" % [bad[k], k])
	print("[i856] look-ups: %d, %.0f us each, worst %d" % [I856.stats.asked, float(I856.stats.us) / maxi(1, I856.stats.asked), I856.stats.worst])
	Game.input_locked = false
	for k in spots:
		var s: Array = spots[k][spots[k].size() / 2]; var was: int = I856.stats.lands
		var b: Node3D = Game.main.spawn_bot("roller", s[0] + Vector3(0, 4, 0), s[1])
		for i in 120: if not await F265.frame(self, true): return
		if is_instance_valid(b):
			print("[i856] a roller dropped on %s at %s: %d landings heard on the floor, dust %s" % [k, (s[0] as Vector3).snappedf(0.1), I856.stats.lands - was, I856.look(b.global_position)])
			b.queue_free()
	print("[i856] DONE"); get_tree().quit()
