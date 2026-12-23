extends Node
## `--water351-test` (headless, --no-title --no-bots --no-cutscenes --no-capture): puddles sit on clear flat floor, and the water
## answers Vesk's steps / landings / dashes, shots, bots and people; dry floor next to it stays dry.
const W := preload("res://scripts/level/water351/water351.gd")
var _fails := 0

func _check(n: String, ok: bool) -> void:
	print("[water351-test] %s %s" % ["PASS" if ok else "FAIL", n])
	if not ok: _fails += 1

func _ready() -> void: _run.call_deferred()
func _f(n := 1) -> bool:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return false
	return true

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 90000:
		if W.inst != null and W.inst.ready_done and Game.player != null: break
		if not await _f(): return
	var w = W.inst
	_check("water351 ready", w != null and w.ready_done)
	if w == null: get_tree().quit(1); return
	var space: PhysicsDirectSpaceState3D = Game.level.get_world_3d().direct_space_state
	# 1. placement
	var bad := 0; var n := 0
	for s in W.spots:
		if s.kind == "pool": continue
		n += 1
		var r := W.audit(space, s)
		for pr: String in r.probs:
			var paint: bool = s.src == "row52" and pr.begins_with("floats") and r.gap_max < 0.04
			if not paint: bad += 1; print("[water351-test]   ", s.src, " ", s.c, " ", pr)
	_check("%d puddles on clear flat open floor, none floating (%d problems)" % [n, bad], n > 60 and bad == 0)
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	var st: Dictionary = w.stats
	var pud: Dictionary = {}
	for s in W.spots:
		if s.src == "look64" and s.hx > 0.9 and s.hz > 0.6: pud = s; break
	_check("a plaza / docks puddle to test on", not pud.is_empty())
	var c: Vector3 = pud.c
	var fl: float = c.y - 0.012
	# 2. Vesk running through it
	pl.global_position = c + Vector3(0, 0, 40); pl.grounded = true; pl.velocity = Vector3.ZERO
	await _f(10)
	var s0: int = st.steps
	# the puddle's long way as it is drawn (g662; without it W.inside is mirrored, and so is W.at)
	var ax: Vector3 = _drawn(pud).x * float(pud.hx) if W.G662.ON else W.at(pud, 1.0, 0.0) - c
	if W.G662.ON: _turns()
	pl.global_position = Vector3(c.x, fl, c.z) - ax * 2.0; w._near_t = 0.0
	await _f(2)
	for i in 24:
		pl.global_position = Vector3(c.x, fl, c.z) + ax * (-0.95 + i * 0.08); pl.velocity = ax.normalized() * 7.0; pl.grounded = true; pl.dash_t = 0.0
		if not await _f(): return
	_check("running through a puddle ripples and splashes (%d steps)" % (st.steps - s0), st.steps > s0)
	_check("kick216 reads the puddle as water (no grit / floor dust)", W.wet())
	# 3. landing in it
	var l0: int = st.lands
	pl.global_position = Vector3(c.x, fl + 2.0, c.z); pl.grounded = false; pl.velocity = Vector3(0, -12, 0)
	await _f(3)
	pl.global_position = Vector3(c.x, fl, c.z); pl.grounded = true; pl.velocity = Vector3.ZERO
	await _f(3)
	_check("landing in a puddle splashes", st.lands > l0)
	# 4. a dash from inside it
	var d0: int = st.dashes
	pl.dash_t = 0.2; await _f(2); pl.dash_t = 0.0; await _f(2)
	_check("a dash out of a puddle splashes", st.dashes > d0)
	# 5. dry floor beside it
	var dry: Vector3 = Vector3(c.x, fl, c.z) + ax.normalized() * (float(pud.hx) + 1.5)
	var s1: int = st.steps + st.lands + st.dashes
	for i in 16:
		pl.global_position = dry + Vector3(0, 0, 0.1 * i); pl.velocity = Vector3(0, 0, 7); pl.grounded = true
		if not await _f(): return
	_check("dry floor next to it stays dry", st.steps + st.lands + st.dashes == s1 and not W.wet())
	# 6. shots
	var h0: int = st.shots
	_check("a shot on the puddle splashes (no floor dust / scorch)", W.shot(Vector3(c.x, fl, c.z), Vector3.UP) and st.shots == h0 + 1)
	_check("a shot on dry floor does not", not W.shot(dry, Vector3.UP))
	_check("a shot on a wall at the puddle does not", not W.shot(Vector3(c.x, fl + 1.0, c.z), Vector3(1, 0, 0)))
	var gw: Dictionary = {}
	for s in W.spots:
		if s.src == "gardens" and s.hx > 0.3 and s.hz > 0.3: gw = s; break
	if not gw.is_empty():
		var gc: Vector3 = gw.c
		pl.global_position = gc + Vector3(0, 0.2, 3.0)
		await _f(8)
		_check("a shot into the garden water (hits its floor under the water) splashes", W.shot(gc - Vector3(0, 0.2, 0), Vector3.UP))
	pl.global_position = Vector3(c.x, fl, c.z) + Vector3(0, 0, 3.0); await _f(8)
	# 7. a bot rolling through, a bot dropping in, a person walking through
	var like := GDScript.new(); like.source_code = "extends Node3D\nvar dead := false\n"; like.reload()      # ears326 asks every bot if it is dead
	var fake := Node3D.new(); fake.set_script(like); fake.add_to_group("bots"); Game.level.add_child(fake)
	var b0: int = st.bots
	for i in 20:
		fake.global_position = Vector3(c.x, fl + 0.3, c.z) + ax * (-0.9 + i * 0.09)
		w._who_t = 0.0
		if not await _f(): return
	_check("a bot rolling through a puddle ripples (%d)" % (st.bots - b0), st.bots > b0)
	var b1: int = st.bots
	fake.global_position = Vector3(c.x, fl + 3.0, c.z); w._who_t = 0.0; await _f(2)
	fake.global_position = Vector3(c.x, fl + 0.2, c.z); w._who_t = 0.0; await _f(2)
	_check("a bot dropping into a puddle splashes", st.bots > b1)
	fake.queue_free()
	var guy := Node3D.new(); Game.level.add_child(guy)
	var p0: int = st.people
	var seen := {}
	for i in 20:
		var p := Vector3(c.x, fl, c.z) + ax * (-0.9 + i * 0.09)
		guy.global_position = p
		w._actor(guy, p, pl.global_position, seen, false)
	_check("a person walking through a puddle ripples (%d)" % (st.people - p0), st.people > p0)
	guy.queue_free()
	# 8. garden water drifts with the shared wind (PC)
	var patched := false
	for e in preload("res://scripts/level/inter91/inter91.gd").water_reg:
		var m = (e.node as MeshInstance3D).material_override
		if m is ShaderMaterial and (m as ShaderMaterial).shader.code.contains("water351"): patched = true
	_check("garden water ripples drift with wind225", patched or not preload("res://scripts/level/wind225/wind225.gd").on())
	print("[water351-test] ", st, " ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)

## g662: W.inside against the way each piece is DRAWN, for every kind of water: 0.9 of the way out along its own two axes (and into
## the corners of a square one) is water, 1.1 of the way isn't
func _turns() -> void:
	var n := {}
	for s in W.spots:
		if not n.has(s.src): n[s.src] = [0, 0, 0, 0]      # points, wrong, wrong with the old turn, pieces turned and longer one way
		var q: Array = n[s.src]; var b := _drawn(s)
		if absf(sin(2.0 * float(s.yaw))) > 0.05 and absf(float(s.hx) - float(s.hz)) > 0.05: q[3] += 1
		var pts := [Vector2(0.9, 0), Vector2(-0.9, 0), Vector2(0, 0.9), Vector2(0, -0.9), Vector2(1.1, 0), Vector2(-1.1, 0), Vector2(0, 1.1), Vector2(0, -1.1)]
		if not s.round: pts += [Vector2(0.9, 0.9), Vector2(-0.9, 0.9), Vector2(0.9, -0.9), Vector2(-0.9, -0.9)]
		if s.has("r_in"): pts = pts.slice(4)              # the fountain is a ring
		for u: Vector2 in pts:
			var p: Vector3 = (s.c as Vector3) + b.x * u.x * float(s.hx) + b.z * u.y * float(s.hz)
			var want := maxf(absf(u.x), absf(u.y)) < 1.0
			q[0] += 1
			if W.inside(s, p) != want: q[1] += 1
			W.G662.ON = false
			if W.inside(s, p) != want: q[2] += 1
			W.G662.ON = true
	for k in n: _check("%s: water where it is drawn (%d of %d points wrong, %d with the old turn; %d long turned pieces)" % [k, n[k][1], n[k][0], n[k][2], n[k][3]], n[k][1] == 0)

## the axes a piece of water is drawn along, read from its node or its place in the MultiMesh (the round basins are not turned)
static func _drawn(s: Dictionary) -> Basis:
	match s.src:
		"look64", "look68", "row52": return (s.mi.global_transform * (s.mi.get_meta("xforms")[s.idx] as Transform3D)).basis.orthonormalized()
		"react": return ((s.node.get_child(0) if s.node.get_child_count() > 0 else s.node) as Node3D).global_transform.basis.orthonormalized()
		"gardens": return (s.mi as Node3D).global_transform.basis.orthonormalized()
	return Basis()
