extends "res://scripts/level/rail496/rail496_probe.gd"
## rail500 probe (`--rail500-probe[=out.tsv]`, run it like rail496_probe.gd): does an edge guard (rails31, late197 and the ones
## handed to them) trap Vesk after he leaves a rail? He leaves every rail, both ways, at every `--rail500-step=` m (default 4)
## and at its ends, with the stick at rest / held on / to the left / to the right, wherever a guard is within REACH of the rail.
## `--rails31-fight` keeps the fight-only guards up too. `--rail496-only=<rails>`, `--rail500-at=<m>` (one jump point).
##   fine     he comes down on the deck side of every guard, or there is no guard by him
##   helped   rail500.gd took him off a guard he was stuck on
##   got in   he came down outside a guard, and walking (then jumping) at it took him in
##   TRAPPED  he came down outside a guard and could not get in, or hung in the air against one
##   FELL     into the clouds; "off a guard" when a guard's outside pushed him away on the way down

const R500 := preload("res://scripts/level/rail500/rail500.gd")
const REACH := 14.0
const STICKS := ["rest", "on", "left", "right"]
var step := 4.0
var at := -1.0
var one := ""        # --rail500-stick=left
var inward := {}      # guard -> inward (in its basis)
var tally := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rail500-step="): step = float(a.substr(15))
		elif a.begins_with("--rail500-stick="): one = a.substr(16)
		elif a.begins_with("--rail500-at="): at = float(a.substr(13))
	super._ready()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rail500-probe="): out = a.substr(16)

func _run() -> void:
	while Game.player == null or Game.level == null or Game.main == null: await get_tree().physics_frame
	await _frames(240)
	L = Game.level; P = Game.player
	Game.complete("dodger_launch"); Game.complete("junkyard")
	Game.player_fell.connect(func(): fell = true)
	Game.input_locked = false
	for i in L.rails.size(): L.set_rail_locked(i, false)
	for g in L.gates.keys(): L.open_gate(g)
	await _frames(30)
	var r31: Node = Game.main.get_node_or_null("Rails31")
	for id in r31.edges:
		var g = instance_from_id(id)
		if is_instance_valid(g) and g is StaticBody3D and (g as StaticBody3D).has_meta("rails31_guard"): inward[g] = r31.edges[id]
	print("[rail500] guards %d" % inward.size())
	for i in L.rails.size():
		if not only.is_empty() and not only.has(str(i)): continue
		var r: Dictionary = L.rails[i]
		for d in [1.0, -1.0]:
			await _profile(i, d)
			var us: Array = []
			var u := 3.0
			while u < r.length - 1.0: us.append(u); u += step
			if at >= 0.0: us = [at if d > 0.0 else r.length - at]
			us.append(r.length)     # the end
			for k in us:
				var pt: float = k if d > 0.0 else r.length - k
				if not _guard_near(_q(r, pt)): continue
				for st in (STICKS if one == "" else [one]):
					var u0 := clampf(pt - d * 3.0, 0.5, r.length - 0.5)
					if not await _on(r, u0, d, prof["%d:%d" % [i, int(d)]][int(u0)]): continue
					var s := await _off(r, pt, d, st, k < r.length)
					var w := s.get_slice(" ", 0)
					tally[w] = tally.get(w, 0) + 1
					if w != "fine": _row("%d\t%s\t%s\t%s\t%s" % [i, "fwd" if d > 0 else "back", st, "end" if k == r.length else "jump %.0f m" % pt, s])
					await _home()
	_row("total %s" % tally)
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")
	print("[rail500] done")
	get_tree().quit()

func _guard_near(p: Vector3) -> bool:
	if inward.is_empty(): return true      # (guards switched off, to compare)
	for g in inward:
		if is_instance_valid(g) and absf(g.global_position.y - p.y) < 10.0 and _to(g, p).length() < REACH: return true
	return false

## from the nearest point of the guard's box to p, level
func _to(g: StaticBody3D, p: Vector3) -> Vector3:
	var cs := _shape(g)
	if cs == null: return Vector3.INF
	var h: Vector3 = (cs.shape as BoxShape3D).size * 0.5
	var l: Vector3 = cs.global_transform.affine_inverse() * p
	var v: Vector3 = p - cs.global_transform * Vector3(clampf(l.x, -h.x, h.x), clampf(l.y, -h.y, h.y), clampf(l.z, -h.z, h.z))
	v.y = 0.0
	return v

func _shape(g: Node) -> CollisionShape3D:
	for c in g.get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D: return c
	return null

func _in(g: StaticBody3D) -> Vector3:
	var v: Vector3 = g.global_basis * (inward[g] as Vector3); v.y = 0.0
	return v.normalized()

## the guard he stands just outside of (within 2.5 m, at its height), or null
func _outside() -> StaticBody3D:
	for g in inward:
		if not is_instance_valid(g): continue
		var cs := _shape(g)
		if cs == null or cs.disabled or absf(cs.global_position.y - P.global_position.y) > (cs.shape as BoxShape3D).size.y * 0.5 + 1.0: continue
		var v := _to(g, P.global_position)
		if v.length() < 2.5 and (P.global_position - cs.global_position).dot(_in(g)) < 0.0 and absf(v.normalized().dot(_in(g))) > 0.7: return g
	return null

func _off(r: Dictionary, u: float, d: float, st: String, jump: bool) -> String:
	var n0: int = R500.saves
	var t := 0.0; var left := Vector3.INF; var held := 0; var fl := 0; var push := 0; var by := ""; var still := 0; var dir := Vector3.ZERO
	while t < 9.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if held > 0:
			held -= 1
			if held == 0: Input.action_release("jump")
		if P.riding and left == Vector3.INF:
			if jump and held == 0 and P.rail_off * d >= u * d: held = 12; Input.action_press("jump")
			continue
		if left == Vector3.INF:
			left = P.global_position
			var f := _flat(P.velocity)
			dir = {"rest": Vector3.ZERO, "on": f, "left": Vector3(f.z, 0, -f.x), "right": Vector3(-f.z, 0, f.x)}[st]
		if fell or P.global_position.y < left.y - 25.0: return "FELL from %s%s" % [_v(left), ", off a guard (%s, %d ticks)" % [by, push] if push > 0 else ""]
		if P.riding: return "fine (rail again)"
		_stick(dir)
		if trace and int(t * 120.0) % 12 == 0:
			var hits: Array = []
			for k in P.get_slide_collision_count():
				var sc0 := P.get_slide_collision(k); var c0: Node = sc0.get_collider()
				hits.append("%s %s%s" % [str(L.get_path_to(c0)).right(40) if c0 and L.is_ancestor_of(c0) else str(c0), sc0.get_normal().snapped(Vector3.ONE * 0.1), " GUARD" if inward.has(c0) else ""])
			print("   t=%.2f %s v %s floor %s hits %s" % [t, _v(P.global_position), P.velocity.snapped(Vector3.ONE * 0.1), P.is_on_floor(), hits])
		for k in P.get_slide_collision_count():
			var sc := P.get_slide_collision(k)
			var c: Object = sc.get_collider()
			if inward.has(c) and sc.get_normal().dot(_in(c)) < -0.3: push += 1; by = str(c.name)
		still = still + 1 if P.velocity.length() < 1.0 and not P.is_on_floor() else 0
		if still > 60: return "TRAPPED in the air at %s" % _v(P.global_position)
		fl = fl + 1 if P.is_on_floor() else 0
		if fl >= 3: break
	if fl < 3 and trace:      # what stands round him
		var sh := SphereShape3D.new(); sh.radius = 2.5
		var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = sh; sq.collision_mask = P.collision_mask; sq.exclude = [P.get_rid()]; sq.transform = Transform3D(Basis(), P.global_position)
		for h in P.get_world_3d().direct_space_state.intersect_shape(sq, 24):
			var cs := _shape(h.collider)
			print("   near %s layer %d box %s at %s" % [L.get_path_to(h.collider), h.collider.collision_layer, (cs.global_basis * (cs.shape as BoxShape3D).size).abs().snapped(Vector3.ONE * 0.1) if cs else "-", cs.global_position.snapped(Vector3.ONE * 0.1) if cs else "-"])
	if fl < 3: return "TRAPPED never came down, at %s" % _v(P.global_position)
	var land := P.global_position
	_rel()
	await _frames(int(120 * 0.5))
	if fell: return "FELL after landing at %s%s" % [_v(land), ", off a guard (%s)" % by if push > 0 else ""]
	var g := _outside()
	if g == null: return "fine" if R500.saves == n0 else "helped to %s" % _v(P.global_position)
	var from := P.global_position
	for tryit in ["walking", "jumping"]:
		if tryit == "jumping": Input.action_press("jump")
		for k in 240:
			_stick(_in(g))
			await get_tree().physics_frame
			if k == 20: Input.action_release("jump")
			if fell: return "TRAPPED at %s outside %s, fell %s in" % [_v(from), g.name, tryit]
			if _outside() == null and P.is_on_floor(): return "got in %s, from %s outside %s" % [tryit, _v(from), g.name]
	_rel()
	return "TRAPPED at %s outside %s (now %s)" % [_v(from), g.name, _v(P.global_position)]
