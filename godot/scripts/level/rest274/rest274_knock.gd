extends Node
## rest274 return-pop check (`--rest274-knock`; with `--no-title --no-cutscenes --no-bots`; quits at the end).
## For up to CLUSTERS spots per area: Vesk stands by a group of react44 knock props / react73 pots, knocks or breaks all of
## them within 6 m, then backs off 16 m and the camera is held looking at the spot for HOLD s, then turned away for 15 s. Every return (react44's
## pop-in at home, react73's regrow) is counted, and whether it happened in the picture within 40 m of the lens.

const Spread := preload("res://scripts/level/layout/spread.gd")
const R274 := preload("res://scripts/level/rest274/rest274.gd")
const CLUSTERS := 2
const HOLD := 40.0

var r44: Node
var r73: Node
var spots: Array = []      # [area, centre, [react44 items], [react73 items]]
var si := -1
var t := 0.0
var phase := ""
var back := Vector3.ZERO
var watch: Array = []      # [item, kind, last state]
var res := {}              # area -> { knocked, returns, in_view }

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	await get_tree().create_timer(20.0).timeout
	for c in Game.level.get_children():
		var s: Script = c.get_script()
		if s == null: continue
		if s.resource_path.ends_with("react44.gd"): r44 = c
		if s.resource_path.ends_with("react73.gd"): r73 = c
	var per := {}
	var used := []
	for it in (r44.items if r44 else []):
		if it.kind != "knock" or not (it.node as Node3D).visible: continue
		var h: Vector3 = it.home
		if used.any(func(u): return (u as Vector3).distance_to(h) < 12.0): continue
		var ar := Spread.group_at(h)
		if int(per.get(ar, 0)) >= CLUSTERS: continue
		var a44 := (r44.items as Array).filter(func(o): return o.kind == "knock" and (o.home as Vector3).distance_to(h) < 6.0 and (o.node as Node3D).visible)
		var a73 := (r73.items as Array).filter(func(o): return o.kind == "pot" and (o.home as Vector3).distance_to(h) < 6.0) if r73 else []
		per[ar] = int(per.get(ar, 0)) + 1
		used.append(h)
		spots.append([ar, h, a44, a73])
	for it in (r73.items if r73 else []):
		if it.kind != "pot": continue
		var h: Vector3 = it.home
		if used.any(func(u): return (u as Vector3).distance_to(h) < 12.0): continue
		var ar := Spread.group_at(h)
		if int(per.get(ar, 0)) >= CLUSTERS: continue
		var a73 := (r73.items as Array).filter(func(o): return o.kind == "pot" and (o.home as Vector3).distance_to(h) < 6.0)
		per[ar] = int(per.get(ar, 0)) + 1
		used.append(h)
		spots.append([ar, h, [], a73])
	print("[rest274k] %d spots (react44 %s, react73 %s)" % [spots.size(), r44 != null, r73 != null])
	_next()

func _next() -> void:
	si += 1; t = 0.0
	if si >= spots.size(): _finish(); return
	var s: Array = spots[si]
	Game.player.global_position = (s[1] as Vector3) + Vector3(1.5, 0.3, 0)
	phase = "knock"

func _process(dt: float) -> void:
	if si < 0 or si >= spots.size(): return
	t += dt
	var s: Array = spots[si]
	var c: Vector3 = s[1]
	if Game.player: Game.player.velocity = Vector3.ZERO
	match phase:
		"knock":
			if t < 0.5: return
			watch.clear()
			var e: Dictionary = res.get(s[0], { knocked = 0, returns = 0, in_view = 0 })
			for it in s[2]:
				var d: Vector3 = ((it.node as Node3D).global_position - Game.player.global_position)
				d.y = 0.0
				r44.kick(it, d.normalized() if d.length() > 0.1 else Vector3.FORWARD, 1.0, true)
				watch.append([it, "k44", it.state]); e.knocked += 1
			for it in s[3]:
				if it.state != 0: continue
				r73._pop(it, Vector3.FORWARD)
				watch.append([it, "p73", it.state]); e.knocked += 1
			res[s[0]] = e
			phase = "settle"; t = 0.0
		"settle":
			if t < 3.0: return
			# back off 16 m to whichever side has floor under it
			back = Vector3.INF
			for k in 8:
				var a := TAU * k / 8.0
				var p := c + Vector3(sin(a), 0, cos(a)) * 16.0
				var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 3, 0), p + Vector3(0, -4, 0))
				var h := Game.level.get_world_3d().direct_space_state.intersect_ray(q)
				if h: back = (h.position as Vector3) + Vector3(0, 0.3, 0); break
			if back == Vector3.INF: back = c + Vector3(16, 0.3, 0)
			Game.player.global_position = back
			phase = "watch"; t = 0.0
		"watch", "away":
			if Game.player.global_position.distance_to(back) > 2.0: Game.player.global_position = back
			var cam = Game.cam
			if cam and cam.get("yaw") != null:
				var d := c - (cam.get_viewport().get_camera_3d().global_position if cam.get_viewport().get_camera_3d() else back)
				cam.yaw = atan2(d.x, d.z) + (PI if phase == "away" else 0.0); cam.pitch = -0.12
			for w in watch:
				var it: Dictionary = w[0]
				var st: int = it.state
				var ret := false
				if w[1] == "k44" and st == 3 and w[2] != 3: ret = true
				if w[1] == "p73" and st == 2 and w[2] != 2: ret = true
				w[2] = st
				if ret:
					var e: Dictionary = res[s[0]]
					e.returns += 1
					var vc := get_viewport().get_camera_3d()
					var hp: Vector3 = it.home
					if vc and vc.global_position.distance_to(hp) < R274.SEEN_R and (vc.is_position_in_frustum(hp) or vc.is_position_in_frustum(hp + Vector3(0, 0.6, 0))): e.in_view += 1
			if phase == "watch" and t > HOLD: phase = "away"; t = 0.0
			elif phase == "away" and t > 15.0:
				print("[rest274k] spot %d %s: %s" % [si, s[0], res[s[0]]])
				_next()

func _finish() -> void:
	var tk := 0; var tr := 0; var tv := 0
	for a in res:
		var e: Dictionary = res[a]
		print("[rest274k] AREA %s: knocked / broken %d, went home / grew back %d, of those in the picture %d" % [a, e.knocked, e.returns, e.in_view])
		tk += e.knocked; tr += e.returns; tv += e.in_view
	print("[rest274k] TOTAL knocked %d, returned %d, in the picture %d, held off-screen checks %d" % [tk, tr, tv, R274.held])
	get_tree().quit()
