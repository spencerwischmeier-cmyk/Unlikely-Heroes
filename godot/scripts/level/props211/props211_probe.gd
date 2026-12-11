extends Node
## props211 dev probe (`--props211-probe`, with --no-title --no-bots --no-cutscenes --no-capture --save=<x>): every reactive
## prop type on level 1 gets the five things a player does to it, one at a time, on a fresh prop:
##   shoot (a real blaster bolt through combat's bolt list), melee (the wrench swing: melee_t + combat.melee, as player.gd),
##   bump (run through it at RUN speed), dash (dash through it), jump (drop onto it from 3.5 m with real physics).
## Per action it records how many separate reactions the prop had (a cool-down restart = one reaction; a crate-like target:
## a damage call), the furthest it went from where it stood, and where it settled (floor under it, inside a collider).
## Samples: `--p211-n=<per type>` (2), `--p211-only=<sub,...>`, `--p211-log` prints every action.
const RUN := 8.4
var n_per := 2
var only: Array = []
var verbose := false
var rows: Array = []
var L: Node3D
var pl

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--p211-n="): n_per = int(a.get_slice("=", 1))
		if a.begins_with("--p211-only="): only = Array(a.get_slice("=", 1).split(","))
	verbose = OS.get_cmdline_user_args().has("--p211-log")
	L = get_parent()
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

## ---------------------------------------------------------------- what's there
func _samples() -> Array:
	var by := {}
	for sn in ["React44", "React71", "React73"]:
		var R: Node = L.get_node_or_null(sn)
		if R == null: continue
		for it in R.items:
			if not is_instance_valid(it.get("node", null)) and it.kind != "awning" and it.kind != "chime" and it.kind != "bunting": continue
			var key := "%s/%s" % [it.kind, it.sub] if it.has("sub") else String(it.kind)
			if not by.has(key): by[key] = []
			by[key].append({ sys = R, it = it, key = key })
	for t in get_tree().get_nodes_in_group("crate"):
		if not (t is Node3D) or t.get("dead"): continue
		var s: Script = t.get_script()
		var key := "target/" + (s.resource_path.get_file().get_basename() if s else "?") + ":" + String(t.get_class())
		if s and s.resource_path == "":
			var nm := String(t.name).rstrip("0123456789@")
			if nm == "" or nm.begins_with("Node3D") or nm.begins_with("StaticBody3D"): nm = String(t.get_parent().name).rstrip("0123456789@") + "/" + String(t.get_class())
			key = "target/" + nm
		if not by.has(key): by[key] = []
		by[key].append({ sys = null, it = { kind = "target", node = t }, key = key })
	var out: Array = []
	var keys := by.keys(); keys.sort()
	for k in keys:
		if not only.is_empty() and not only.any(func(o): return String(k).contains(o)): continue
		var arr: Array = by[k]
		# spread: take samples far apart
		var pick: Array = []
		for c in arr:
			if pick.size() >= n_per: break
			var p := _home(c)
			var ok := true
			for q in pick: if _home(q).distance_to(p) < 25.0: ok = false
			if ok: pick.append(c)
		for c in arr:
			if pick.size() >= n_per: break
			if not pick.has(c): pick.append(c)
		out.append_array(pick)
	print("[p211] types %d, samples %d" % [by.size(), out.size()])
	for k in keys: print("[p211]   type %-34s %d" % [k, (by[k] as Array).size()])
	return out

func _home(c: Dictionary) -> Vector3:
	var it: Dictionary = c.it
	var n = it.get("node")
	if not is_instance_valid(n): return it.get("home", Vector3.ZERO)   # target already freed (blown up mid-probe)
	if it.kind == "target": return (n as Node3D).global_position
	return it.get("home", (n as Node3D).global_position)

## where a shot / swing aims at it
func _centre(c: Dictionary) -> Vector3:
	var it: Dictionary = c.it
	match String(it.kind):
		"target": return it.node.center() if it.node.has_method("center") else (it.node as Node3D).global_position + Vector3(0, 0.5, 0)
		"knock", "pot": return (it.node as Node3D).global_position + Vector3(0, 0.25, 0)
		"awning": return (it.h as Node3D).global_transform * Vector3(0, -0.3, 0.9)
		"puddle": return it.home
		"swing":
			match String(it.sub):
				"lamp", "bell", "banner": return it.home + Vector3(0, -0.4, 0)
				"drum": return it.home + Vector3(0, 0.5, 0)
				"sheet": return it.home + Vector3(0, 0.55, 0)
				"vend": return it.home + Vector3(0, 1.0, 0)
				"tuft", "shrub": return it.home + Vector3(0, 0.4, 0)
	return it.home

func _floor_y(p: Vector3, from_h := 1.5) -> float:
	var h := get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, from_h, 0), p + Vector3(0, -6, 0), 1))
	return NAN if h.is_empty() else float(h.position.y)

## an approach direction with floor under the run-up and nothing solid between it and the prop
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

## ---------------------------------------------------------------- measuring
var _cd_prev := 0.0
var _ev := 0
var _maxd := 0.0
var _p0 := Vector3.ZERO
var _hp_prev := 0.0
var _vis0 := true
var _sig_prev := {}

func _tsig(t: Node) -> Dictionary:
	var o := {}
	for k in ["hp", "dead", "hits", "wob", "flash", "state", "fuse"]:
		var v = t.get(k)
		if v != null: o[k] = v
	return o

## a new reaction on a crate-like target: hp down, hits up, it died, its state changed, or its wobble / flash restarted
func _tev(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty(): return false
	if b.has("hp") and float(b.hp) < float(a.get("hp", b.hp)) - 0.001: return true
	if b.has("hits") and int(b.hits) > int(a.get("hits", b.hits)): return true
	if b.has("dead") and bool(b.dead) and not bool(a.get("dead", false)): return true
	if b.has("state") and String(b.state) != String(a.get("state", b.state)): return true
	for k in ["wob", "flash"]:
		if b.has(k) and float(b[k]) > float(a.get(k, 0.0)) + 0.3: return true
	return false

func _watch_start(c: Dictionary) -> void:
	var it: Dictionary = c.it
	_ev = 0; _maxd = 0.0
	_cd_prev = float(it.get("cd", 0.0))
	if it.kind == "target":
		_sig_prev = _tsig(it.node)
		_p0 = (it.node as Node3D).global_position
	elif it.get("node") is Node3D: _p0 = (it.node as Node3D).global_position
	if it.kind == "chime" or it.kind == "awning" or it.kind == "bunting": _p0 = it.home

func _watch_step(c: Dictionary) -> void:
	var it: Dictionary = c.it
	if it.kind == "target":
		if not is_instance_valid(it.node): return
		var sg := _tsig(it.node)
		if _tev(_sig_prev, sg): _ev += 1
		_sig_prev = sg
		return
	var cd := float(it.get("cd", 0.0))
	if cd > _cd_prev + 0.05: _ev += 1
	_cd_prev = cd
	if it.get("node") is Node3D and is_instance_valid(it.node):
		_maxd = maxf(_maxd, Vector2((it.node as Node3D).global_position.x - _p0.x, (it.node as Node3D).global_position.z - _p0.z).length())

func _settle(c: Dictionary) -> String:
	var it: Dictionary = c.it
	if it.kind == "target":
		if not is_instance_valid(it.node) or it.node.get("dead"): return "broke"
		return ""
	var R: Node = c.sys
	var t0 := Time.get_ticks_msec()
	var win := 400
	for a_ in OS.get_cmdline_user_args(): if a_.begins_with("--p211-settle="): win = int(float(a_.substr(14)) * 60.0)
	for i in win:
		if not (R.active as Array).has(it): break
		await get_tree().physics_frame
	if verbose or win != 400: print("[p211]     settle %s %.1f s" % [c.key, (Time.get_ticks_msec() - t0) / 1000.0])
	if (R.active as Array).has(it): return "still-moving"
	if it.kind != "knock" or not is_instance_valid(it.node): return ""
	var n: Node3D = it.node
	if not n.visible: return ""
	var p := n.global_position
	var fy := _floor_y(p, 0.6)
	var low: float = float(it.floor_y) + (float(it.half) if it.upright else minf(float(it.half), float(it.rad) * 0.5))
	var issue := ""
	if is_nan(fy): issue += "no-floor "
	elif absf(fy - float(it.floor_y)) > 0.3: issue += "floor-off(%.2f) " % (fy - float(it.floor_y))
	var pq := PhysicsPointQueryParameters3D.new(); pq.position = p + Vector3(0, 0.05, 0); pq.collision_mask = 1
	if not get_viewport().world_3d.direct_space_state.intersect_point(pq, 1).is_empty(): issue += "in-collider "
	if p.distance_to(it.home) > 5.2: issue += "far(%.1f) " % p.distance_to(it.home)
	return issue.strip_edges()

func _reset(c: Dictionary) -> void:
	var it: Dictionary = c.it
	var R: Node = c.sys
	if R == null: return
	if it.kind == "knock" and is_instance_valid(it.node):
		(R.resting as Array).erase(it); (R.active as Array).erase(it)
		var n: Node3D = it.node
		n.global_position = it.home; n.quaternion = it.home_q; n.scale = Vector3.ONE
		n.visible = not it.get("hide_home", false); it.state = 0; it.v = Vector3.ZERO
	if it.kind == "pot" and is_instance_valid(it.node):
		(R.active as Array).erase(it)
		it.state = 0; (it.node as Node3D).visible = true; (it.node as Node3D).scale = Vector3.ONE
	it.cd = 0.0
	if it.has("vend_cd"): it.vend_cd = 0.0

## ---------------------------------------------------------------- actions
func _place(p: Vector3) -> void:
	pl.global_position = p; pl.velocity = Vector3.ZERO
	pl.dash_t = 0.0; pl.since_dash = 9.0; pl.grounded = true

func _act(c: Dictionary, act: String) -> Dictionary:
	var it: Dictionary = c.it
	if it.kind == "target" and not is_instance_valid(it.node): return {}
	if it.kind == "target" and act in ["bump", "dash"]: return {}
	_reset(c)
	var cen := _centre(c)
	var fy: float = float(it.floor_y) if it.has("floor_y") else _floor_y(cen)
	if it.kind == "target": fy = float(it.node.get("floor_y")) if it.node.get("floor_y") != null else (it.node as Node3D).global_position.y
	if is_nan(fy): fy = cen.y - 0.5
	var d := _approach(cen, fy)
	if d == Vector3.ZERO and it.kind == "target": d = _approach(cen, fy, 3.0, 1.2)
	if d == Vector3.ZERO: return { skip = "no approach" }
	var start := Vector3(cen.x, fy, cen.z) - d * 5.0
	pl.set_physics_process(false)
	_place(start + Vector3(0, 0.05, 0))
	await _frames(30)
	if it.kind == "target":
		if it.node.has_method("set_target"): it.node.set_target(true)      # hazards only arm in a fight
		if it.node.get("hp") != null and it.node.hp < 1.5: it.node.hp = 3.0
	_watch_start(c)
	match act:
		"shoot":
			var nd := Node3D.new(); Game.combat.add_child(nd)
			nd.global_position = cen - d * 4.5
			Game.combat.bolts.append({ node = nd, vel = d * 55.0, life = 0.3, dmg = 1.0, wpn = "scatter_bloom", kind = "pellet", pierce = 0, o = nd.global_position })
		"melee":
			_place(Vector3(cen.x, fy, cen.z) - d * 1.3 + Vector3(0, 0.05, 0))
			pl.face_yaw = atan2(d.x, d.z)
			await _frames(3)
			pl.melee_t = 0.32; pl.combo = 1; pl.melee_hit = 0.09
			await _frames(5)
			pl.melee_hit = 0.0          # as player.gd when the swing lands (props211 watches this edge)
			Game.combat.melee(pl.global_position, d, 1)
		"bump", "dash":
			var sp := RUN if act == "bump" else 16.0
			var steps := int(7.0 / (sp / 60.0))
			for i in steps:
				pl.global_position += d * sp / 60.0
				pl.velocity = d * sp; pl.grounded = true; pl.face_yaw = atan2(d.x, d.z)
				if act == "dash": pl.dash_t = 0.1; pl.since_dash = 0.0
				await get_tree().physics_frame
				_watch_step(c)
			pl.velocity = Vector3.ZERO; pl.dash_t = 0.0; pl.since_dash = 9.0
		"jump":
			var top := Vector3(cen.x, fy, cen.z) - d * 0.3 + Vector3(0, 3.5, 0)
			pl.set_physics_process(true)
			pl.global_position = top; pl.velocity = Vector3.ZERO
	for i in 150:
		await get_tree().physics_frame
		_watch_step(c)
	pl.set_physics_process(false)
	var res := { ev = _ev, maxd = _maxd }
	res.issue = await _settle(c)
	return res

func _run() -> void:
	while Game.player == null or Game.combat == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	pl = Game.player
	# wait for the prop passes and calm172's thinning (it removes some props a while after they are placed)
	for i in 4000:
		var cal := L.get_node_or_null("Calm172")
		if (cal == null or bool(cal.get("_done"))) and i > 300: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	await _frames(60)
	Game.input_locked = true
	for t in get_tree().get_nodes_in_group("crate"):
		if t is Node3D and (t as Node3D).global_position.length() < 1.0:
			print("[p211] at the origin: %s visible %s dead %s" % [t.get_path(), (t as Node3D).is_visible_in_tree(), t.get("dead")])
	var samples := _samples()
	var acts := ["shoot", "melee", "bump", "dash", "jump"]
	var summ := {}
	for c in samples:
		var line := ""
		for a in acts:
			var r: Dictionary = await _act(c, a)
			if r.is_empty(): line += " %s:-" % a; continue
			if r.has("skip"): line += " %s:skip" % a; continue
			var k: String = c.key
			if not summ.has(k): summ[k] = {}
			var s: Dictionary = summ[k]
			if not s.has(a): s[a] = { none = 0, twice = 0, far = 0, bad = 0, n = 0 }
			var e: Dictionary = s[a]
			e.n += 1
			if r.ev == 0: e.none += 1
			if r.ev > 1: e.twice += 1
			if r.maxd > 5.0: e.far += 1
			if r.issue != "" and r.issue != "broke": e.bad += 1
			line += " %s:%d%s%s" % [a, r.ev, (" d%.1f" % r.maxd) if r.maxd > 0.05 else "", (" [%s]" % r.issue) if r.issue != "" else ""]
			if c.it.kind == "target" and r.issue == "broke": break
		print("[p211] %-30s %s %s" % [c.key, _home(c).snapped(Vector3(0.1, 0.1, 0.1)), line])
	print("[p211] ---- summary (per type and action: n, no response, more than one, past 5 m, bad rest)")
	var ks := summ.keys(); ks.sort()
	for k in ks:
		var s: Dictionary = summ[k]
		var t := ""
		for a in acts:
			if not s.has(a): t += " %s:-" % a; continue
			var e: Dictionary = s[a]
			t += " %s:%d/%s%s%s%s" % [a, e.n, ("none%d" % e.none) if e.none else "ok", (" x2:%d" % e.twice) if e.twice else "", (" far%d" % e.far) if e.far else "", (" bad%d" % e.bad) if e.bad else ""]
		print("[p211] %-30s%s" % [k, t])
	print("[p211] done")
	get_tree().quit()
