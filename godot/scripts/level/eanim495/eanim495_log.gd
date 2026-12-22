extends Node
## eanim495 logger and driver (dev only): how level 1's bots move, read off the drawn model every physics tick.
##   `--eanim495-log=<out.tsv>`   logs in any fight; the summary is rewritten every 5 s and at exit
##   `--eanim495-drive=<kinds>`   roller,plated,crew,hornet (any of them; with --no-title --no-cutscenes --no-bots) a fixed show of every kind in front of Vesk: arrival,
##                                notice, fuse, hits, a held-still spell and kills in mid-air; quits when done
## Rows: kind, metric, value. Metrics:
##   bob_rev     head bob direction changes a second while rolling (over 3 mm a tick each way: a buzz, not a bob)
##   bob_jump    biggest head height change in one tick, m, while rolling
##   scale_snap  one-tick model size change over 4% (ratio), with the state before > after
##   notice_err  how far the head is from facing Vesk when the "noticed you" beat ends, deg
##   lean_cos    a hornet's hit tilt against the way it was pushed (1 = tips away from the blow, -1 = tips into it)
##   arrive_back how far a diving hornet unwinds its own spin, deg
##   held_wing   wing travel a second while the bots are held still (0 = frozen in the air), deg
##   air_hang    a bot killed in mid-air: metres its body moved down in the 0.3 s after, against what a fall gives
##   hammer      arm speed into the strike over arm speed on the lift (over 1 = it strikes)
##   part_snap   one-tick turn of the head or arm over 15 deg, with the state
var out := ""
var drive := false
var parts: PackedStringArray = []
var rows: Array = []
var st := {}
var dying: Array = []
var sum_t := 5.0
var t := 0.0

func _ready() -> void:
	process_physics_priority = 5000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--eanim495-log="): out = a.get_slice("=", 1)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--eanim495-drive="): drive = true; parts = a.get_slice("=", 1).split(",")
	Game.bot_hit.connect(_hit)
	Game.bot_killed.connect(_killed)
	if drive: _drive()

func _row(kind: String, metric: String, v: float, note := "") -> void:
	rows.append([t, kind, metric, v, note])

func _kind(b: Node) -> String:
	var k: String = b.kind()
	return "plated" if k == "roller" and b.plated else k

func _hit(b: Node, _amount: float) -> void:
	if not is_instance_valid(b) or b.get("flier") != true or b.model == null: return
	var s: Dictionary = st.get(b.get_instance_id(), {})
	if not s.is_empty() and int(s.get("hit_n", -1)) < 0: s.hit_n = 0; s.hit_up = (b.model as Node3D).global_basis.y.normalized()

func _killed(b: Node, _p: Vector3, _k: String) -> void:
	if not is_instance_valid(b) or not (b is CharacterBody3D) or b.get("flier") == true or b.get("model") == null: return
	if b.is_on_floor() or b.has_meta(&"self_destruct"): return
	dying.append({ b = b, k = _kind(b), y0 = (b.model as Node3D).global_position.y, vy = float(b.velocity.y), age = 0.0, y = 0.0, floor = _floor(b) })

func _floor(b: Node3D) -> float:
	var q := PhysicsRayQueryParameters3D.create(b.global_position + Vector3(0, 0.3, 0), b.global_position - Vector3(0, 30, 0), 1)
	var h := b.get_world_3d().direct_space_state.intersect_ray(q)
	return b.global_position.y - float(h.position.y) if h else 99.0

func _physics_process(dt: float) -> void:
	t += dt
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead") or b.get("model") == null or not (b.kind() in ["roller", "crew_roller", "hornet"]): continue
		_watch(b, dt)
	for i in range(dying.size() - 1, -1, -1):
		var d: Dictionary = dying[i]
		d.age += dt
		if is_instance_valid(d.b) and (d.b as Node).is_inside_tree(): d.y = float(d.y0) - (d.b.model as Node3D).global_position.y
		if d.age >= 0.3 or not is_instance_valid(d.b):
			var a: float = d.age
			var want: float = minf(float(d.floor), -float(d.vy) * a + 12.5 * a * a)
			_row(d.k, "air_hang", d.y, "a fall gives %.2f in %.2f s, floor %.2f below, %s" % [want, a, d.floor, d.b.get_meta(&"d407_mode", "?") if is_instance_valid(d.b) else "gone"])
			dying.remove_at(i)
	sum_t -= dt
	if sum_t <= 0.0: sum_t = 5.0; _write()

func _watch(b: Node3D, dt: float) -> void:
	var id := b.get_instance_id()
	var k := _kind(b)
	var m: Node3D = b.model
	var cap = b.get("cap")
	var arm = b.get("arm")
	var state := String(b.get("state")) if b.get("state") != null else ("build" if float(b.get("build_t") if b.get("build_t") != null else 0.0) > 0.0 else ("wind" if float(b.get("shoot_t") if b.get("shoot_t") != null else -1.0) >= 0.0 else "move"))
	if k == "hornet": state = "arrive" if b.spawn_t > 0.0 else "fly"
	var held: bool = b.paused()
	var s: Dictionary = st.get(id, {})
	if s.is_empty():
		s = { n = 0, sc = m.scale.x, state = state, cy = 0.0, cd = 0.0, rev = 0, rt = 0.0, jump = 0.0, cr = Quaternion.IDENTITY, ax = 0.0, up = 0.0, dn = 0.0, ph = 0, hit_n = -1, iz = 0.0, back = 0.0, fwd = 0.0, w = 0.0, wz = 0.0, ht = 0.0, ema = 0.0, aema = 0.0 }
		st[id] = s
	s.n += 1
	if s.n > 2:
		var r: float = m.scale.x / maxf(0.01, float(s.sc))
		if absf(r - 1.0) > 0.04: _row(k, "scale_snap", r, "%s>%s variant %d" % [s.state, state, int(b.variant)])
	if cap:
		var c := cap as Node3D
		var dy: float = c.position.y - float(s.cy)
		var sp := Vector2(b.velocity.x, b.velocity.z).length()
		if s.n > 2 and state in ["chase", "move"] and sp > 1.0 and not held:
			s.rt += dt; s.jump = maxf(s.jump, absf(dy))
			if absf(dy) > 0.003:
				if signf(dy) != signf(s.cd) and s.cd != 0.0: s.rev += 1
				s.cd = dy
			if s.rt >= 2.0:
				_row(k, "bob_rev", s.rev / s.rt); _row(k, "bob_jump", s.jump); s.rt = 0.0; s.rev = 0; s.jump = 0.0
		s.cy = c.position.y
		var q := c.basis.get_rotation_quaternion()
		var turn := rad_to_deg(q.angle_to(s.cr)) if s.n > 2 else 0.0
		if turn > 15.0 and turn > 5.0 * float(s.ema): _row(k, "part_snap", turn, "head %s stun %.2f" % [state, b.stun])
		s.ema = lerpf(s.ema, turn, 0.1); s.cr = q
	if arm:
		var ax: float = (arm as Node3D).rotation.x
		var d := ax - float(s.ax)
		if s.n > 2 and absf(rad_to_deg(d)) > 15.0 and absf(rad_to_deg(d)) > 5.0 * float(s.aema): _row(k, "part_snap", rad_to_deg(absf(d)), "arm %s" % state)
		s.aema = lerpf(s.aema, rad_to_deg(absf(d)), 0.1)
		if state == "build": s.dn = maxf(s.dn, d); s.up = maxf(s.up, -d); s.ht += dt
		elif s.ht > 0.4: _row(k, "hammer", s.dn / maxf(0.0001, s.up)); s.ht = 0.0; s.up = 0.0; s.dn = 0.0
		s.ax = ax
	if b.has_meta("f228"):
		var ph: int = (b.get_meta("f228") as Dictionary).ph
		if ph == 2 and s.ph == 1 and cap:
			var to: Vector3 = b.player.global_position - b.global_position
			_row(k, "notice_err", rad_to_deg(absf(angle_difference((cap as Node3D).global_rotation.y, atan2(to.x, to.z)))))
		s.ph = ph
	if k == "hornet":
		if s.hit_n >= 0:
			s.hit_n += 1
			if s.hit_n == 5:
				var up: Vector3 = m.global_basis.y.normalized() - (s.hit_up as Vector3); up.y = 0
				var p: Vector3 = b.last_push
				if up.length() > 0.02: _row(k, "lean_cos", up.normalized().dot(p))
				s.hit_n = -1
		var iz: float = (b.inner as Node3D).rotation.z
		if state == "arrive" and s.n > 2:
			var d := angle_difference(s.iz, iz)
			if d < 0.0: s.back -= d
		elif s.state == "arrive": _row(k, "arrive_back", rad_to_deg(s.back))
		s.iz = iz
		if not b.wings.is_empty():
			var wz: float = (b.wings[0] as Node3D).rotation.z
			if held:
				s.w += absf(wz - s.wz); s.hs = float(s.get("hs", 0.0)) + dt
				if s.hs >= 1.0: _row(k, "held_wing", rad_to_deg(s.w)); s.hs = 0.0; s.w = 0.0
			s.wz = wz
	s.sc = m.scale.x; s.state = state

func _write() -> void:
	if out == "": return
	var f := FileAccess.open(out, FileAccess.WRITE)
	for r in rows: f.store_line("%.2f\t%s\t%s\t%.4f\t%s" % r)

func _exit_tree() -> void:
	_write()
	var E := preload("res://scripts/level/eanim495/eanim495.gd")
	print("[eanim495] late layer %.4f ms a tick over %d ticks" % [E.us / 1000.0 / maxi(1, E.ticks), E.ticks])

# ---- driver
func _wait(s: float) -> void:
	var n := int(s * Engine.physics_ticks_per_second)
	for i in n:
		await get_tree().physics_frame
		if Game.combat: Game.combat.hull = Game.combat.max_hull
		if Game.player: Game.player.velocity.x = 0.0; Game.player.velocity.z = 0.0

func _spawn(kind: String, n: int, dist: float) -> Array:
	var p: Node3D = Game.player
	var cam := get_viewport().get_camera_3d()
	var fwd := -cam.global_basis.z; fwd.y = 0; fwd = fwd.normalized()
	var side := Vector3(fwd.z, 0, -fwd.x)
	var got: Array = []
	for i in n:
		var at := p.global_position + fwd * dist + side * (float(i) - (n - 1) * 0.5) * 2.0
		var b: Node = Game.main.spawn_bot(kind, at, Rect2(at.x - 14, at.z - 14, 28, 28))
		if b and b.get("members") != null: got.append_array(b.get("members"))
		elif b: got.append(b)
	return got

func _smack(b, amt: float, kill := false) -> void:
	if not is_instance_valid(b) or b.dead: return
	if kill:
		if b.get("plated") == true: b.armor = 0.0
		b.hp = amt * 0.5
	Game.combat.src = "blaster"
	b.damage(amt, b.center(), (b.center() - Game.player.global_position).normalized() * Vector3(1, 0, 1))
	Game.combat.src = ""

func _clear(l: Array) -> void:
	for b in l: if is_instance_valid(b) and not b.dead: b.die(true)

func _drive() -> void:
	await _wait(6.0)
	for v in [0, 1]:
		Engine.set_meta("bot_variant", v)
		for kind in parts:
			print("[eanim495-drive] t=%.1f %s variant %d" % [t, kind, v])
			var l := _spawn(kind, 3 if kind != "crew" else 1, 11.0)      # arrives, notices, comes on (and lights its fuse)
			await _wait(4.0 if kind == "hornet" else 5.0)
			if kind != "plated":
				for k in 3:
					for b in l: _smack(b, 0.4)
					await _wait(0.5)
			Game.input_locked = true; await _wait(1.5); Game.input_locked = false
			await _wait(4.0 if kind == "crew" else 1.5)
			_clear(l); await _wait(0.6)
			if kind == "hornet": continue
			if kind == "roller":
				l = _spawn(kind, 2, 4.5)                         # left to light its fuse
				await _wait(6.5)
				_clear(l); await _wait(0.4)
			for r in 2:
				l = _spawn(kind, 3, 9.0)                         # shot down on the way in
				await _wait(0.25 + 0.1 * r)
				for b in l: _smack(b, 1.0, true)
				await _wait(1.2)
				_clear(l); await _wait(0.4)
	Engine.remove_meta("bot_variant")
	print("[eanim495-drive] done t=%.1f" % t)
	get_tree().quit()
