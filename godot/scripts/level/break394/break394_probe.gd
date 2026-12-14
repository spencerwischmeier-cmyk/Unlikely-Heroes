extends Node
## break394 dev probe (`--break394-probe`, with --no-title --no-bots --no-cutscenes --no-capture --save=<x>):
##   A  census: every small breakable-looking prop on the route (react44 / react71 litter, react73 pots, bottles and
##      pumpkins, lamps) gets five things done to it on a fresh prop: shoot (a real bolt in combat's list), wrench (the
##      melee_hit edge + combat.melee, as player.gd), dash through, run into (8.4 m/s), land 1 m away from 3.5 m.
##      Answer per action: breaks / tumbles / swings / nothing. Per type: is the answer the same everywhere?
##   B  regrow (`--b394-regrow`): break 4 pots and 2 litter bottles, then hold a camera on them from 15 m, from 5 m looking
##      away, and from 15 m looking away; record when they come back, whether the camera saw it, how far Vesk was.
##      Respawn timers are cut to 4 s (both systems) so the 3x / 4x give-ups fit in the run.
##   C  look-alikes (`--b394-static`): scenery meshes that look like a pot or a bottle but are not part of any system.
## Options: `--b394-only=<sub,...>`, `--b394-n=<per type>` (default all), `--b394-acts=shoot,wrench,...`.
const RUN := 8.4
const SUBS := ["bottle", "pot", "pumpkin", "crate_g", "can_red", "can_blue", "bucket", "bucket_o", "lamp", "cone", "scrap"]
var n_per := 999
var only: Array = []
var acts := ["shoot", "wrench", "dash", "run", "land"]
var L: Node3D
var pl
var B: Node

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--b394-n="): n_per = int(a.get_slice("=", 1))
		if a.begins_with("--b394-only="): only = Array(a.get_slice("=", 1).split(","))
		if a.begins_with("--b394-acts="): acts = Array(a.get_slice("=", 1).split(","))
	L = get_parent()
	_run.call_deferred()

func _frames(n: int, physics := true) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, physics): return

func _area(p: Vector3) -> String:
	var best := "-"; var ba := INF
	for k in L.islands:
		var r: Rect2 = L.islands[k]
		if r.grow(1.0).has_point(Vector2(p.x, p.z)) and r.get_area() < ba: best = k; ba = r.get_area()
	return best

# ---------------------------------------------------------------- A: census
func _samples() -> Array:
	var out: Array = []
	var per := {}
	for sn in ["React44", "React71", "React73"]:
		var R: Node = L.get_node_or_null(sn)
		if R == null: continue
		for it in R.items:
			if not (String(it.kind) in ["knock", "pot", "swing"]): continue
			var sub := String(it.get("sub", ""))
			if not sub in SUBS: continue
			if not only.is_empty() and not sub in only: continue
			if not is_instance_valid(it.get("node", null)) and it.kind != "swing": continue
			var key := "%s:%s" % [sn, sub]
			per[key] = int(per.get(key, 0)) + 1
			if int(per[key]) > n_per: continue
			out.append({ sys = R, it = it, key = key })
	print("[b394] samples %d %s" % [out.size(), per])
	return out

func _centre(it: Dictionary) -> Vector3:
	match String(it.kind):
		"knock", "pot": return (it.node as Node3D).global_position + Vector3(0, 0.25, 0)
		"swing": return it.home + Vector3(0, -0.4, 0)
	return it.home

func _floor_y(p: Vector3, from_h := 1.5) -> float:
	var h := get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, from_h, 0), p + Vector3(0, -6, 0), 1))
	return NAN if h.is_empty() else float(h.position.y)

func _approach(c: Vector3, fy: float, back := 5.0, tol := 0.6) -> Vector3:
	var ss := get_viewport().world_3d.direct_space_state
	for k in 16:
		var a := k * TAU / 16.0
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(c.x, fy, c.z) - d * back
		var g := _floor_y(s)
		if is_nan(g) or absf(g - fy) > tol: continue
		var q := PhysicsRayQueryParameters3D.create(s + Vector3(0, 0.9, 0), Vector3(c.x, fy + 0.9, c.z) - d * 0.6, 1)
		if ss.intersect_ray(q).is_empty(): return d
	return Vector3.ZERO

func _reset(c: Dictionary) -> void:
	if B != null: B.restore_all()
	var it: Dictionary = c.it
	var R: Node = c.sys
	if it.kind == "knock" and is_instance_valid(it.node):
		(R.resting as Array).erase(it); (R.active as Array).erase(it)
		if not (R.items as Array).has(it): (R.items as Array).append(it)
		var n: Node3D = it.node
		n.global_position = it.home; n.quaternion = it.home_q; n.scale = Vector3.ONE
		n.visible = not it.get("hide_home", false); it.state = 0; it.v = Vector3.ZERO
	if it.kind == "pot" and is_instance_valid(it.node):
		(R.active as Array).erase(it)
		it.state = 0; it.t = 0.0; (it.node as Node3D).visible = true; (it.node as Node3D).scale = Vector3.ONE
	it.cd = 0.0

func _place(p: Vector3) -> void:
	pl.global_position = p; pl.velocity = Vector3.ZERO
	pl.dash_t = 0.0; pl.since_dash = 9.0; pl.grounded = true

## breaks / tumbles / swings / nothing
func _outcome(c: Dictionary, p0: Vector3, cd_ev: int) -> String:
	var it: Dictionary = c.it
	var R: Node = c.sys
	match String(it.kind):
		"pot": return "breaks" if int(it.state) != 0 or not (it.node as Node3D).visible else "nothing"
		"knock":
			if not (R.items as Array).has(it) or not (it.node as Node3D).visible: return "breaks"
			var n: Node3D = it.node
			if int(it.state) != 0 or n.global_position.distance_to(p0) > 0.05 or (R.active as Array).has(it) or (R.resting as Array).has(it): return "tumbles"
			return "nothing"
		"swing": return "swings" if cd_ev > 0 else "nothing"
	return "?"

func _act(c: Dictionary, act: String) -> String:
	var it: Dictionary = c.it
	_reset(c)
	var cen := _centre(it)
	var fy: float = float(it.floor_y) if it.has("floor_y") else _floor_y(cen)
	if is_nan(fy): fy = cen.y - 0.5
	var d := _approach(cen, fy)
	if d == Vector3.ZERO: return "skip"
	var start := Vector3(cen.x, fy, cen.z) - d * 5.0
	pl.set_physics_process(false)
	_place(start + Vector3(0, 0.05, 0))
	await _frames(50)          # the systems rebuild their near lists every 0.3 s
	var p0: Vector3 = (it.node as Node3D).global_position if it.get("node") is Node3D else it.home
	var cd0 := float(it.get("cd", 0.0))
	var ev := 0
	match act:
		"shoot":
			var nd := Node3D.new(); Game.combat.add_child(nd)
			nd.global_position = cen - d * 4.5
			Game.combat.bolts.append({ node = nd, vel = d * 55.0, life = 0.3, dmg = 1.0, wpn = "scatter_bloom", kind = "pellet", pierce = 0, o = nd.global_position })
		"wrench":
			_place(Vector3(cen.x, fy, cen.z) - d * 1.3 + Vector3(0, 0.05, 0))
			pl.face_yaw = atan2(d.x, d.z)
			await _frames(3)
			pl.melee_t = 0.32; pl.combo = 1; pl.melee_hit = 0.09
			await _frames(5, false)
			pl.melee_hit = 0.0
			Game.combat.melee(pl.global_position, d, 1)
		"run", "dash":
			var sp := RUN if act == "run" else 16.0
			var steps := int(7.0 / (sp / 60.0))
			for i in steps:
				pl.global_position += d * sp / 60.0
				pl.velocity = d * sp; pl.grounded = true; pl.face_yaw = atan2(d.x, d.z)
				if act == "dash": pl.dash_t = 0.1; pl.since_dash = 0.0
				await get_tree().physics_frame
				var cd := float(it.get("cd", 0.0))
				if cd > cd0 + 0.05: ev += 1
				cd0 = cd
			pl.velocity = Vector3.ZERO; pl.dash_t = 0.0; pl.since_dash = 9.0
		"land":
			var side := Vector3(-d.z, 0, d.x)
			var spot := Vector3(cen.x, fy, cen.z) - d * 1.0
			if absf(_floor_y(spot) - fy) > 0.3: spot = Vector3(cen.x, fy, cen.z) + side * 1.0
			pl.set_physics_process(true)
			pl.global_position = spot + Vector3(0, 3.5, 0); pl.velocity = Vector3.ZERO
	for i in 90:
		await get_tree().physics_frame
		var cd := float(it.get("cd", 0.0))
		if cd > cd0 + 0.05: ev += 1
		cd0 = cd
	pl.set_physics_process(false)
	return _outcome(c, p0, ev)

func _census() -> void:
	var samples := _samples()
	var summ := {}
	for c in samples:
		var line := ""
		var row := {}
		for a in acts:
			var r: String = await _act(c, a)
			row[a] = r
			line += " %s:%s" % [a, r]
		_reset(c)
		var home: Vector3 = c.it.home
		print("[b394] %-18s %-14s %s %s" % [c.key, _area(home), home.snapped(Vector3(0.1, 0.1, 0.1)), line])
		var k: String = c.key
		if not summ.has(k): summ[k] = {}
		for a in acts:
			if not summ[k].has(a): summ[k][a] = {}
			summ[k][a][row[a]] = int(summ[k][a].get(row[a], 0)) + 1
	print("[b394] ---- summary (type: per action, answer counts)")
	var ks := summ.keys(); ks.sort()
	for k in ks:
		var t := ""
		for a in acts:
			var parts: Array = []
			for o in summ[k][a]: parts.append("%s %d" % [o, summ[k][a][o]])
			t += "  %s[%s]" % [a, ", ".join(parts)]
		print("[b394] %-18s%s" % [k, t])

# ---------------------------------------------------------------- B: regrow
func _regrow() -> void:
	var R73: Node = L.get_node_or_null("React73")
	var bot: Array = []
	for sn in ["React44", "React71"]:
		var R: Node = L.get_node_or_null(sn)
		if R == null: continue
		for it in R.items:
			if it.kind == "knock" and it.sub == "bottle" and is_instance_valid(it.node) and bot.size() < 2: bot.append({ sys = R, it = it })
	var pots: Array = []
	var got := {}
	for it in R73.items:
		if it.kind == "pot" and int(got.get(it.sub, 0)) < (2 if it.sub == "pot" else 1):
			got[it.sub] = int(got.get(it.sub, 0)) + 1
			pots.append({ sys = R73, it = it })
	R73.respawn_after = 4.0
	if B != null: B.RESPAWN = 4.0
	var cam := Camera3D.new(); add_child(cam)
	for scen in ["watch15", "away5", "away15"]:
		for c in pots + bot:
			var it: Dictionary = c.it
			_reset(c)
			var h: Vector3 = it.home
			var fy: float = float(it.floor_y)
			var dist := 5.0 if scen == "away5" else 15.0
			var d := _approach(h, fy, dist, 1.5)
			if d == Vector3.ZERO: d = Vector3(1, 0, 0)
			var stand := Vector3(h.x, fy, h.z) - d * dist
			pl.set_physics_process(false)
			_place(stand + Vector3(0, 0.05, 0))
			cam.global_position = stand + Vector3(0, 1.8, 0)
			var look := h if scen == "watch15" else stand - d * 10.0 + Vector3(0, 1.8, 0)
			cam.look_at(look + Vector3(0, 0.2, 0), Vector3.UP)
			cam.current = true
			await _frames(50)          # the near lists rebuild every 0.3 s
			# break it (a shot from the camera side)
			var nd := Node3D.new(); Game.combat.add_child(nd)
			nd.global_position = h + Vector3(0, 0.25, 0) - d * 3.0
			Game.combat.bolts.append({ node = nd, vel = d * 55.0, life = 0.2, dmg = 1.0, wpn = "scatter_bloom", kind = "pellet", pierce = 0, o = nd.global_position })
			var broke := false; var back := -1.0; var seen_at := false; var t := 0.0
			for i in 120 * 25:
				await get_tree().physics_frame
				t += 1.0 / 120.0
				var vis: bool = (it.node as Node3D).visible
				if not broke:
					if not vis: broke = true; t = 0.0
					elif t > 1.0: break
					continue
				if vis:
					back = t
					seen_at = cam.is_position_in_frustum(h) or cam.is_position_in_frustum(h + Vector3(0, 0.3, 0))
					break
			print("[b394] regrow %-8s %-18s %-12s broke %s back %s seen %s" % [scen, "%s:%s" % [c.sys.name, it.sub], _area(h), broke,
				("%.1f s" % back) if back >= 0.0 else "no (25 s)", seen_at])
	cam.current = false
	cam.queue_free()

# ---------------------------------------------------------------- C: look-alikes in the scenery
func _static() -> void:
	var counts := {}
	var stack: Array = [L]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if String(n.name).begins_with("React"): continue
		for ch in n.get_children(): stack.append(ch)
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).is_visible_in_tree() and (n as MultiMeshInstance3D).multimesh != null:
			var mm := (n as MultiMeshInstance3D).multimesh
			if mm.mesh == null or mm.instance_count == 0 or mm.instance_count > 4000: continue
			var mmat: Material = (n as MultiMeshInstance3D).material_override if (n as MultiMeshInstance3D).material_override else mm.mesh.surface_get_material(0)
			if not (mmat is BaseMaterial3D): continue
			var mc: Color = (mmat as BaseMaterial3D).albedo_color
			if not (mm.mesh is CylinderMesh and mc.h >= 0.02 and mc.h <= 0.09 and mc.s > 0.4 and mc.v > 0.5): continue
			for i in mm.instance_count:
				var xb: AABB = (n as MultiMeshInstance3D).global_transform * mm.get_instance_transform(i) * mm.mesh.get_aabb()
				if xb.size.length() > 1.1 or xb.size.y < 0.15: continue
				var k2 := "pot-like/multimesh %s" % _area(xb.get_center())
				counts[k2] = int(counts.get(k2, 0)) + 1
			continue
		if not (n is MeshInstance3D) or not (n as MeshInstance3D).is_visible_in_tree(): continue
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		var bb: AABB = mi.global_transform * mi.get_aabb()
		if bb.size.length() > 1.1 or bb.size.y < 0.15: continue
		var m: Material = mi.material_override if mi.material_override else mi.get_active_material(0)
		if not (m is BaseMaterial3D): continue
		var c: Color = (m as BaseMaterial3D).albedo_color
		var kind := ""
		if c.h >= 0.02 and c.h <= 0.09 and c.s > 0.4 and c.v > 0.5: kind = "pot-like"
		elif c.h > 0.25 and c.h < 0.45 and (m as BaseMaterial3D).roughness < 0.35 and bb.size.y > 0.2 and bb.size.x < 0.25: kind = "bottle-like"
		if kind == "": continue
		var shape := "cyl" if mi.mesh is CylinderMesh else ("sphere" if mi.mesh is SphereMesh else mi.mesh.get_class())
		var k := "%s/%s %s" % [kind, shape, _area(bb.get_center())]
		counts[k] = int(counts.get(k, 0)) + 1
	print("[b394] static look-alikes (separate MeshInstance3D, not in a react system): %s" % counts)

# ---------------------------------------------------------------- D: stills (xvfb): a pot, a react73 bottle, a litter bottle shot
func _stills(prefix: String) -> void:
	var picks: Array = []
	var want := [["React73", "pot"], ["React73", "bottle"], ["React71", "bottle"], ["React44", "bottle"], ["React73", "pumpkin"]]
	for w in want:
		var R: Node = L.get_node_or_null(w[0])
		if R == null: continue
		for it in R.items:
			if String(it.get("sub", "")) == w[1] and String(it.kind) in ["pot", "knock"] and is_instance_valid(it.node):
				var fy: float = float(it.floor_y)
				if _approach(it.home, fy, 2.6, 0.4) != Vector3.ZERO: picks.append({ sys = R, it = it, key = "%s_%s" % [w[0], w[1]] }); break
	var cam := Camera3D.new(); cam.fov = 50.0; add_child(cam)
	for c in picks:
		var it: Dictionary = c.it
		_reset(c)
		var h: Vector3 = it.home
		var fy: float = float(it.floor_y)
		var d := _approach(h, fy, 2.6, 0.4)
		var side := Vector3(-d.z, 0, d.x)
		_place(Vector3(h.x, fy, h.z) - d * 6.0 - side * 1.5 + Vector3(0, 0.05, 0))
		cam.global_position = Vector3(h.x, fy, h.z) - d * 2.4 + side * 0.6 + Vector3(0, 1.0, 0)
		cam.look_at(Vector3(h.x, fy + 0.3, h.z), Vector3.UP)
		cam.current = true
		await _frames(60, false)
		await _shot("%s%s_0.png" % [prefix, c.key])
		var nd := Node3D.new(); Game.combat.add_child(nd)
		nd.global_position = h + Vector3(0, 0.25, 0) - d * 3.0
		Game.combat.bolts.append({ node = nd, vel = d * 55.0, life = 0.2, dmg = 1.0, wpn = "scatter_bloom", kind = "pellet", pierce = 0, o = nd.global_position })
		var t0 := Engine.get_physics_frames()
		var k := 1
		for ms in [0.07, 0.2, 0.45]:
			while Engine.get_physics_frames() - t0 < int(ms * 120.0) + 7:
				await get_tree().process_frame
			await _shot("%s%s_%d.png" % [prefix, c.key, k]); k += 1
	cam.current = false

func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[b394] still ", path)

func _run() -> void:
	while Game.player == null or Game.combat == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	pl = Game.player
	for i in 4000:
		var cal := L.get_node_or_null("Calm172")
		if (cal == null or bool(cal.get("_done"))) and i > 300: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	await _frames(60)
	B = L.get_node_or_null("Break394")
	Game.input_locked = true
	print("[b394] break394 %s" % ("on" if B != null and B.ON else "OFF"))
	var a := OS.get_cmdline_user_args()
	if a.has("--b394-static"): _static()
	for x in a:
		if x.begins_with("--b394-stills="):
			await _stills(x.substr(14))
			print("[b394] done"); get_tree().quit(); return
	if not a.has("--b394-no-census"): await _census()
	if a.has("--b394-regrow"): await _regrow()
	if B != null: print("[b394] stats ", B.stats)
	print("[b394] done")
	get_tree().quit()
