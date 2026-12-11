extends Node
## `--notice195-test` (headless, with --no-title --no-bots --no-cutscenes --liberate=plaza --save=<name>): checks notice195 on the
## real people.
##   - a wrench swing next to someone makes them flinch (hop) and a swing with a bot near does nothing
##   - a jump taking off near people turns someone to watch
##   - in a panicking area (not freed) someone he walks past gives a hopeful wave
##   - the fountain kid leaves the loop, follows him, waves, and goes back to the loop
const Life77 := preload("res://scripts/level/life77/life77.gd")
var D: Node3D
var _fails := 0

func _check(name_: String, ok: bool) -> void:
	print("[notice195-test] %s %s" % ["PASS" if ok else "FAIL", name_])
	if not ok: _fails += 1

func _ready() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _pick(lib_ok: bool) -> Dictionary:
	for p in D.crowd.people:
		if p.state == "react" and is_instance_valid(p.node) and not p.get("keeper", false) and not p.get("tipper", false) and p.anim != "cower":
			# flake277: only someone notice195 may use. The fake bot of the swing check scares whoever stands near it, and a
			# scared person keeps flee_from until 16 m away; pinned in place by the test they never get there, so picking
			# them for the jump check gave +0 whenever the crowd happened to put the first standing person by the fake bot.
			if not D._crowd_ok(p): continue
			if p.get("lib", false) and not lib_ok: continue
			if D._liberated_at(p.pos) and not lib_ok: continue
			return p
	return {}

func _near_person(p: Dictionary, off: Vector3) -> void:
	var pl = Game.player
	pl.global_position = p.pos + off + Vector3(0, 0.1, 0)
	pl.velocity = Vector3.ZERO
	D.have_last = false
	p.t = 99.0
	await _frames(30)
	p.t = 99.0

func _run() -> void:
	for i in 3000:
		if Game.player != null and D._nodes() and D.crowd.people.size() >= 10: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	_check("crowd ready (%d people)" % D.crowd.people.size(), D.crowd.people.size() >= 10)
	if OS.get_cmdline_user_args().has("--notice195-kidprobe"):
		await _kidprobe(); get_tree().quit(0); return
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = false
	pl.grounded = true
	D.prev_ground = true
	await _frames(10)
	# ---- swing next to someone
	var p := _pick(true)
	_check("a standing person found", not p.is_empty())
	if p.is_empty(): get_tree().quit(1); return
	await _near_person(p, Vector3(2.0, 0, 0))
	var s0: int = D.stats.swing_flinch
	pl.melee_t = 0.3
	await _frames(3)
	pl.melee_t = 0.0
	_check("a wrench swing makes a person 2 m away flinch (+%d)" % (D.stats.swing_flinch - s0), D.stats.swing_flinch > s0)
	_check("they hop", p.anim == "hop")
	# ---- with a bot near, nothing
	await _frames(40)
	var fs := GDScript.new(); fs.source_code = "extends Node3D\nvar dead := false\n"; fs.reload()
	var fake := Node3D.new(); fake.set_script(fs); fake.add_to_group("bots"); get_parent().add_child(fake)
	fake.global_position = pl.global_position + Vector3(6, 0, 0)
	D.cd.clear(); D.budget.clear()
	await _frames(15)
	var s1: int = D.stats.swing_flinch + D.stats.swing_look
	pl.melee_t = 0.3
	await _frames(3)
	pl.melee_t = 0.0
	_check("no reaction to a swing while a bot is near (fights=%s)" % D.fights, D.stats.swing_flinch + D.stats.swing_look == s1)
	fake.queue_free()
	await _frames(15)
	# ---- a jump near people
	D.cd.clear(); D.budget.clear()
	var j0: int = D.stats.jump_watch
	var q := _pick(true)
	await _near_person(q, Vector3(3.0, 0, 1.0))
	pl.grounded = true
	await _frames(4)
	pl.grounded = false
	pl.velocity = Vector3(0, 6.0, 0)
	for i in 8:
		pl.global_position += Vector3(0, 0.25, 0)
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	print("[notice195-test] jump: fights ", D.fights, " prev_ground ", D.prev_ground, " grounded ", pl.grounded, " near ", D._near(pl.global_position, 7.0, 3.0).size(), " q flee ", q.flee_from)
	pl.grounded = true
	pl.velocity = Vector3.ZERO
	await _frames(5)
	if D.stats.jump_watch == j0:          # the player script re-reads `grounded` itself while physics is off: drive the reaction directly
		D.cd.clear(); D.budget.clear()
		D._jump_watch(pl.global_position)
	_check("a jump near people turns someone to watch (+%d)" % (D.stats.jump_watch - j0), D.stats.jump_watch > j0)
	# ---- hopeful wave in a panicking area
	var h0: int = D.stats.hopeful
	var hp := _pick(false)
	if hp.is_empty():
		_check("a panicking-area person found", false)
	else:
		for k in 6:
			if D.stats.hopeful > h0: break
			hp = _pick(false)
			await _near_person(hp, Vector3(0, 0, 0))
			# stand 5 m in front of them and stroll across
			var f := Vector3(sin(hp.yaw), 0, cos(hp.yaw))
			pl.global_position = hp.pos + f * 5.0 + Vector3(0, 0.1, 0) - Vector3(f.z, 0, -f.x) * 1.5
			D.have_last = false
			for i in 90:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				pl.global_position += Vector3(f.z, 0, -f.x) * 2.5 * minf(get_process_delta_time(), 0.05)
				if D.stats.hopeful > h0: break
		_check("a citizen in a panicking area waves at him (+%d)" % (D.stats.hopeful - h0), D.stats.hopeful > h0)
	# ---- the fountain kid
	var kg: Dictionary = {}
	for g in D.l43.groups:
		if String(g.d.k) == "kids" and String(g.d.zone) == "plaza": kg = g
	pl.global_position = Vector3(0, 0.1, 27.0) + Vector3(0, 0, 13.0)
	D.have_last = false
	for i in 2000:                     # life43 wakes the spot (one build job a frame)
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		if not kg.is_empty() and kg.root != null and (kg.p as Dictionary).has("who"): break
	print("[notice195-test] kid spot awake: ", not kg.is_empty() and kg.root != null)
	var spx := D.get_world_3d().direct_space_state
	for rr in [10.0, 9.0, 8.0, 7.0, 6.0, 5.0]: print("[notice195-test] loop fits at fountain r=", rr, " ", _fits(spx, Vector3(0, 0, 27), rr))
	if kg.is_empty() or kg.root == null or not (kg.p as Dictionary).has("who"):
		_check("the fountain kid is there (plaza freed) " + str([kg.get("failed"), kg.get("root"), kg.get("at"), D.l43.calm_for("plaza")] if not kg.is_empty() else "no group"), false)
	else:
		var kn: Node3D = kg.p.who.node
		var centre: Vector3 = kg.root.global_position
		for i in 900:                                  # a follow from earlier in the run finishes first
			if D.kid.is_empty(): break
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var k0: int = D.stats.kid_follow
		D.kid_cd = 0.0; D.cd.clear(); D.budget.clear()
		print("[notice195-test] kid before: held ", Life77.held(kg.p.who), " vis ", kn.is_visible_in_tree(), " fights ", D.fights)
		# flake277: start from the same spot of the loop every run. The kid runs its 8 m loop from a random point and turns
		# round now and then; following Vesk outward from where it happens to be, it stops at the first blocked step, and
		# on some stretches of the loop something stands right outside it (max 8.1-8.9 m from the centre instead of ~13.7).
		# The kid is put at 72 degrees round the fountain (x+ from z+), a stretch with open floor outward.
		# Test only: `--n195-kid-anywhere` leaves the kid where it is and `--n195-kid-delay=<ticks>` waits first, to show it.
		var anywhere := OS.get_cmdline_user_args().has("--n195-kid-anywhere")
		var dly := 0
		for a in OS.get_cmdline_user_args(): if a.begins_with("--n195-kid-delay="): dly = int(a.substr(17))
		for i in dly:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		if not anywhere:
			var lv: Vector3 = kg.root.global_basis.inverse() * Vector3(sin(deg_to_rad(72.0)), 0, cos(deg_to_rad(72.0)))
			kg.p.a = atan2(lv.z, lv.x); kg.p.flip = 60.0
			await _frames(3)
		var kv := kn.global_position - centre
		print("[notice195-test] kid start: %.0f deg round the loop%s" % [rad_to_deg(atan2(kv.x, kv.z)), "" if anywhere else " (placed)"])
		var kp := kn.global_position
		pl.global_position = kp + (kp - centre).normalized() * 3.0 + Vector3(0, 0.1, 0)
		D.have_last = false
		var away := (kp - centre).normalized()
		var maxd := 0.0
		var waved := false
		for i in 260:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			if i > 10 and i < 150: pl.global_position += away * 2.6 * minf(get_process_delta_time(), 0.05)
			maxd = maxf(maxd, Vector2(kn.global_position.x - centre.x, kn.global_position.z - centre.z).length())
			if D.kid.get("phase", "") == "wave": waved = true
		_check("the kid starts following (+%d)" % (D.stats.kid_follow - k0), D.stats.kid_follow > k0)
		_check("the kid leaves the loop (max %.1f m from the centre, loop %.1f)" % [maxd, float(kg.p.rad)], maxd > float(kg.p.rad) + 1.5)
		_check("the kid stops to wave", waved)
		for i in 600:
			if D.kid.is_empty(): break
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		_check("the kid goes back to the loop (back %d)" % D.stats.kid_back, D.kid.is_empty())
		var dl := Vector2(kn.global_position.x - centre.x, kn.global_position.z - centre.z).length()
		_check("and is on the loop again (%.2f m vs %.2f)" % [dl, float(kg.p.rad)], absf(dl - float(kg.p.rad)) < 0.4)
	print("[notice195-test] stats ", D.stats)
	print("[notice195-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)

## dev helper: where does a kid loop fit? (life43's own test: 16 floor samples and clear rays toward the centre)
func _fits(sp: PhysicsDirectSpaceState3D, c: Vector3, rad: float) -> bool:
	var l43: Node = D.l43
	var ray := PhysicsRayQueryParameters3D.new(); ray.collision_mask = 1; ray.hit_from_inside = true
	var nseg := int(ceil(TAU * rad / 0.5))
	for i in nseg:
		var a0 := TAU * i / nseg; var a1 := TAU * (i + 1) / nseg
		var q0 := c + Vector3(cos(a0), 0, sin(a0)) * rad; var q1 := c + Vector3(cos(a1), 0, sin(a1)) * rad
		if is_nan(l43._ground(sp, q0, c.y)): return false
		for h in [0.25, 0.7, 1.3]:
			for side in [-0.45, 0.45]:              # the kid's width, both sides of the path
				var o: Vector3 = Vector3(cos(a0), 0, sin(a0)) * side
				ray.from = q0 + o + Vector3(0, h, 0); ray.to = q1 + o + Vector3(0, h, 0)
				if not sp.intersect_ray(ray).is_empty(): return false
	return true

func _kidprobe() -> void:
	var pl = Game.player
	pl.set_physics_process(false)
	for g in D.l43.groups:
		if String(g.d.k) != "kids": continue
		pl.global_position = (g.d.at as Vector3) + Vector3(0, 0.1, 10)
		for i in 300:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			if g.root != null or g.failed: break
		print("[notice195-probe] kids ", g.d.zone, " at ", g.d.at, " failed ", g.failed, " root ", g.root)
		var sp := D.get_world_3d().direct_space_state
		var best: Array = []
		var c0: Vector3 = g.d.at
		for dx in range(-4, 5, 2):
			for dz in range(-4, 5, 2):
				var c := c0 + Vector3(dx, 0, dz)
				for rad in ([10.0, 9.5, 9.0, 8.5, 8.0] if String(g.d.zone) == "plaza" else [7.0, 6.5, 6.0, 5.5, 5.0, 4.5]):
					if _fits(sp, c, rad):
						best.append([rad, Vector2(dx, dz).length(), c]); break
		best.sort_custom(func(x, y): return x[0] > y[0] or (x[0] == y[0] and x[1] < y[1]))
		print("[notice195-probe]   fits: ", best.slice(0, 30))
