extends Node
## Combat lab (`--combat-lab`, combat24 pass; run with `-- --no-title --no-cutscenes --no-bots --all-weapons`).
## Controlled duels in the Crane Yard arena, Vesk can't be hurt and aims perfectly, one bot at a time:
##   ttk     for each bot type (roller, plated, hornet, welder, hoarder) and each way of fighting it, the mean
##           time from the first hit to the kill (cap 12 s, `--lab-reps=<n>` duels each, default 3):
##             hold     Arc Lancer, fire held the whole time (from 6 m)
##             vent     Arc Lancer, fire let go for a Vent Lance once the heat is past 0.6
##             wrench   wrench combo only (from 2 m)
##             w+bolt   one wrench swing from 2 m, then step back to 5 m and hold fire with the Arc Lancer
##             scatter  Scatter Bloom from 3.5 m
##             lobber   Thump Lobber from 8 m
##             hive     Seeker Hive held (Hive Lock) from 8 m
##   pick    the wrench lunge's target with a bot 2.9 m ahead (stick pushed at it) and one 2.3 m behind
##   draw    swap to the Arc Lancer right after a Thump Lobber shot: time until the first bolt leaves
##   cancel  wrench finisher, dash 0.15 s after the hit lands, press again: time from that press to the swing
##   assist  touch aim assist (systems/touch_controls.gd) with two bots 14 degrees apart: time for a steady drag of
##           0.5 / 1.0 rad/s from bot A to reach bot B, and time for the same drag away from A (to empty space)
##           to leave A's pull; pad (camera_rig.gd): the same with the right stick at 0.6
##   shot    (`--lab-only=shot --lab-out=<png>`, windowed) a still of a rattled bot: wrench a Scrap Hoarder, then a bolt
##   `--lab-only=ttk,pick,...` runs a subset. Prints "[lab]" lines and quits.
## weapons25 additions: `--lab-ways=hold,scatter@6,hive@15,...` picks the ways (a way@metres runs it at another
## range), `--lab-kinds=roller,plated,...` the bot types; each ttk cell also prints the ammo it used ("/a<n>"), and
## `--lab-only=crowd` times three Scrap Rollers at once per way (the crowd case: splash and point-blank shoves).

var on := OS.get_cmdline_user_args().has("--combat-lab")
var reps := 3
var only := []
var arena := Rect2()
var base := Vector3.ZERO
var res := {}
var KINDS := ["plated", "hornet", "welder", "hoarder"]
var WAYS := ["hold", "vent", "w+bolt", "scatter", "lobber", "hive"]

func _ready() -> void:
	if not on: return
	load("res://scripts/level/enemy_roster.gd").force_all = true   # foes41: the lab measures every type as asked
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lab-reps="): reps = int(a.substr(11))
		if a.begins_with("--lab-only="): only = Array(a.substr(11).split(","))
		if a.begins_with("--lab-ways="): WAYS = Array(a.substr(11).split(","))
		if a.begins_with("--lab-kinds="): KINDS = Array(a.substr(12).split(","))
	_run.call_deferred()

func _want(s: String) -> bool:
	return only.is_empty() or only.has(s)

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _god() -> void:
	var c = Game.combat
	c.hull = c.max_hull; c.invuln = 1.0
	for id in c.ORDER: if c.uses_ammo(id): c.wdata[id].ammo = c.max_ammo(id)

func _release() -> void:
	for a in ["fire", "melee", "dash", "jump", "move_forward", "move_back", "move_left", "move_right"]:
		if Input.is_action_pressed(a): Input.action_release(a)

func _aim_at(p: Vector3) -> void:
	var cam = Game.cam
	var to: Vector3 = (p - cam.camera.global_position).normalized()
	cam.yaw = atan2(to.x, to.z); cam.pitch = clampf(asin(clampf(to.y, -1, 1)), -0.7, 0.55)

func _place(p: Vector3, face: Vector3) -> void:
	var pl = Game.player
	pl.global_position = p; pl.velocity = Vector3.ZERO
	pl.face_yaw = atan2(face.x - p.x, face.z - p.z)

func _clear() -> void:
	for b in get_tree().get_nodes_in_group("bots"):
		if not b.dead: b.die(true)
	for x in get_tree().get_nodes_in_group("crews"): x.queue_free()
	var c = Game.combat
	for b in c.bolts: if is_instance_valid(b.node): b.node.queue_free()
	c.bolts.clear()
	for s in c.shots: if is_instance_valid(s.node): s.node.queue_free()
	c.shots.clear()

func _run() -> void:
	await _frames(30)
	Game.input_locked = false
	arena = Game.level.islands.get("arena", Rect2(-18, -112, 36, 30))
	base = Vector3(arena.get_center().x, 0.1, arena.get_center().y + 4.0)
	print("[lab] start, combat24 off=%s" % [load("res://scripts/combat24.gd").off])
	if _want("shot"): await _shot()
	if _want("pick"): await _pick()
	if _want("draw"): await _draw()
	if _want("cancel"): await _cancel()
	if _want("assist"): await _assist()
	if _want("ttk"): await _ttk()
	if _want("crowd"): await _crowd()
	print("[lab] done")
	get_tree().quit()

# ---------------------------------------------------------------- time to kill
func _ttk() -> void:
	for k in KINDS:
		var line := "[lab] ttk %-8s" % k
		for w in WAYS:
			var sum := 0.0
			var got := 0
			var caps := 0
			var used := 0
			for r in reps:
				var t: float = await _duel(k, w)
				used += _used
				if t < 0.0: caps += 1
				else: sum += t; got += 1
			line += " %s %s" % [w, ("%.2f" % (sum / got)) if got > 0 else "  -- "] + ("(%dcap)" % caps if caps > 0 else "") + ("/a%.1f" % (float(used) / reps) if used > 0 else "")
		print(line)

var _used := 0
func _duel(kind: String, way: String, crowd := 1) -> float:
	_clear(); _release(); _god()
	var c = Game.combat
	c.heat = 0.0; c.overheated = false; c.cool = 0.0
	var range_m := -1.0
	if way.contains("@"):
		range_m = float(way.get_slice("@", 1)); way = way.get_slice("@", 0)
	var spot := base + Vector3(0, 0, -7.0)
	_place(base, spot)
	var b: Node3D = Game.main.spawn_bot(kind, Vector3(spot.x, 0, spot.z), arena)
	var pack: Array = [b]
	for i in crowd - 1: pack.append(Game.main.spawn_bot(kind, Vector3(spot.x + (1.6 if i == 0 else -1.6), 0, spot.z - 0.8), arena))
	# let it land and wake up
	for i in 110:
		await get_tree().physics_frame; _god()
		if not is_instance_valid(b): return -1.0
	var first := -1.0
	var t := 0.0
	var hp0: float = b.hp
	var weapon: String = { hold = "arc_lancer", vent = "arc_lancer", wrench = "arc_lancer", "w+bolt" = "arc_lancer", scatter = "scatter_bloom", lobber = "thump_lobber", hive = "seeker_hive" }[way]
	if c.current != weapon: c.equip(weapon)
	c.cool = 0.0
	var ammo0: int = c.ammo(weapon) if c.uses_ammo(weapon) else 0
	var spent := 0
	var swung := false
	var vent_rel := 0
	var clk := { t = 0.0, first = -1.0 }     # (a lambda captures locals by value: share a dictionary)
	var hit_cb := func(bot, _a): if bot in pack and clk.first < 0.0: clk.first = clk.t
	Game.bot_hit.connect(hit_cb)
	while t < 14.0 * crowd:
		await get_tree().physics_frame
		if c.uses_ammo(weapon):
			spent += maxi(0, ammo0 - c.ammo(weapon))
			c.wdata[weapon].ammo = c.max_ammo(weapon); ammo0 = c.ammo(weapon)
		# a crowd: the duel follows the next live bot until the whole pack is down
		if crowd > 1 and (not is_instance_valid(b) or b.dead):
			for x in pack:
				if is_instance_valid(x) and not x.dead: b = x; break
		if not is_instance_valid(b) or b.dead: break
		var dt := get_physics_process_delta_time()
		t += dt; clk.t = t; first = clk.first
		c.hull = c.max_hull; c.invuln = 1.0
		if first >= 0.0 and t - first > 12.0 * crowd: break
		var bc: Vector3 = b.center()
		var flat := Vector3(bc.x, 0, bc.z)
		var pp := Game.player.global_position
		var away := Vector3(pp.x - bc.x, 0, pp.z - bc.z)
		if away.length() < 0.1: away = Vector3(0, 0, 1)
		away = away.normalized()
		var dist := 6.0
		match way:
			"wrench": dist = 2.0
			"w+bolt": dist = 2.0 if not swung else 5.0
			"scatter": dist = 3.5
			"lobber", "hive": dist = 8.0
		if range_m > 0.0 and way != "w+bolt" and way != "wrench": dist = range_m
		# keep Vesk at the duel range (he "walks" there), facing the bot, on the arena floor
		var want := flat + away * dist
		want.x = clampf(want.x, arena.position.x + 1.0, arena.end.x - 1.0); want.z = clampf(want.z, arena.position.y + 1.0, arena.end.y - 1.0)
		want.y = pp.y
		if pp.distance_to(want) > 0.6: Game.player.global_position = pp.move_toward(want, 9.0 * dt)
		Game.player.face_yaw = atan2(bc.x - pp.x, bc.z - pp.z)
		_aim_at(bc)
		match way:
			"wrench", "w+bolt":
				if way == "wrench" or not swung:
					var near: bool = Vector2(bc.x - pp.x, bc.z - pp.z).length() < 2.6
					var press: bool = near and int(t * 60.0) % 16 < 2
					if press != Input.is_action_pressed("melee"):
						if press: Input.action_press("melee")
						else: Input.action_release("melee")
					if way == "w+bolt" and Game.player.melee_hit <= 0.0 and Game.player.melee_t > 0.0 and Game.player.melee_t < 0.25: swung = true
				else:
					if Input.is_action_pressed("melee"): Input.action_release("melee")
					if not Input.is_action_pressed("fire"): Input.action_press("fire")
			"vent":
				if vent_rel > 0:
					vent_rel -= 1
					if Input.is_action_pressed("fire"): Input.action_release("fire")
				elif c.heat >= 0.6 and c.fire_held >= c.VENT_HOLD and not c.overheated:
					vent_rel = 2; Input.action_release("fire")
				elif not Input.is_action_pressed("fire"): Input.action_press("fire")
			_:
				if not Input.is_action_pressed("fire"): Input.action_press("fire")
	Game.bot_hit.disconnect(hit_cb)
	first = clk.first
	_release()
	_used = spent
	var dead: bool = not is_instance_valid(b) or b.dead
	if not dead: _clear()
	await _frames(10)
	return (t - first) if dead and first >= 0.0 else -1.0

# ---------------------------------------------------------------- crowd (weapons25)
## Three Scrap Rollers at once, per way: the time from the first hit until all three are scrap.
func _crowd() -> void:
	var line := "[lab] crowd roller x3"
	for w in WAYS:
		var sum := 0.0
		var got := 0
		var caps := 0
		var used := 0
		for r in reps:
			var t: float = await _duel("roller", w, 3)
			used += _used
			if t < 0.0: caps += 1
			else: sum += t; got += 1
		line += " %s %s" % [w, ("%.2f" % (sum / got)) if got > 0 else "  -- "] + ("(%dcap)" % caps if caps > 0 else "") + ("/a%.1f" % (float(used) / reps) if used > 0 else "")
	print(line)

# ---------------------------------------------------------------- wrench target pick
func _pick() -> void:
	var ahead_n := 0
	var tries := 6
	for i in tries:
		_clear(); _release(); _god()
		await _frames(5)
		var cam = Game.cam
		var fwd := Vector3(sin(cam.yaw), 0, cos(cam.yaw))
		var a: Node3D = Game.main.spawn_bot("plated", base + fwd * 2.9, arena)
		var b: Node3D = Game.main.spawn_bot("plated", base - fwd * 2.3 + Vector3(fwd.z, 0, -fwd.x) * (0.3 * (i - 3)), arena)
		for n in 2: await _frames(40)
		for x in [a, b]:
			x.set_physics_process(false)
		a.global_position = base + fwd * 2.9; b.global_position = base - fwd * 2.3 + Vector3(fwd.z, 0, -fwd.x) * (0.3 * (i - 3))
		a.global_position.y = base.y; b.global_position.y = base.y
		_place(base, base + fwd)
		Game.player.face_yaw = cam.yaw
		await _frames(2)
		Input.action_press("move_forward"); Input.action_press("melee")
		await _frames(2)
		var pl = Game.player
		var to_a: Vector3 = a.global_position - pl.global_position
		var chose_a: bool = absf(angle_difference(pl.face_yaw, atan2(to_a.x, to_a.z))) < 0.6
		if chose_a: ahead_n += 1
		_release()
		for x in [a, b]: x.set_physics_process(true)
		await _frames(30)
	_clear()
	print("[lab] pick: stick toward the bot ahead (2.9 m), another 2.3 m behind: the wrench turned to the one ahead %d/%d" % [ahead_n, tries])

# ---------------------------------------------------------------- quick draw
func _draw() -> void:
	var c = Game.combat
	var sum := 0.0
	for i in 3:
		_clear(); _release(); _god()
		_place(base, base + Vector3(0, 0, -5))
		_aim_at(base + Vector3(0, 0.5, -10))
		c.equip("thump_lobber"); c.cool = 0.0
		await _frames(3)
		Input.action_press("fire"); await _frames(2); Input.action_release("fire")
		await _frames(1)
		c.equip("arc_lancer")
		var n0: int = int(c.fired.get("arc_lancer", 0))
		Input.action_press("fire")
		var t := 0.0
		while int(c.fired.get("arc_lancer", 0)) == n0 and t < 2.0:
			await get_tree().physics_frame; t += get_physics_process_delta_time()
		Input.action_release("fire")
		sum += t
		await _frames(20)
	print("[lab] draw: lob, swap to the Arc Lancer, hold fire: first bolt after %.2f s" % (sum / 3.0))

# ---------------------------------------------------------------- finisher cancel
func _cancel() -> void:
	var sum := 0.0
	var pl = Game.player
	for i in 3:
		_clear(); _release(); _god()
		_place(base, base + Vector3(0, 0, -5))
		await _frames(30)
		pl.melee_cd = 0.0; pl.combo = 2; pl.combo_window = 0.5
		Input.action_press("melee"); await _frames(1); Input.action_release("melee")
		# the hit lands at 0.12 s; dash 0.15 s after that
		await _frames(16)
		Input.action_press("dash"); await _frames(1); Input.action_release("dash")
		await _frames(2)
		Input.action_press("melee")
		var t0 := 0.0
		var prev: float = pl.melee_t
		while t0 < 1.5:
			await get_tree().physics_frame; t0 += get_physics_process_delta_time()
			if pl.melee_t > prev + 0.05: break
			prev = pl.melee_t
			if int(t0 * 60.0) % 10 == 0: Input.action_release("melee"); Input.action_press("melee")
		Input.action_release("melee")
		sum += t0
		await _frames(40)
	print("[lab] cancel: finisher, dash, press again: next swing after %.2f s" % (sum / 3.0))

# ---------------------------------------------------------------- aim assist
func _assist() -> void:
	var tc: Node = null
	for n in Game.main.get_children(): if n.has_method("_aim_assist"): tc = n
	var cam = Game.cam
	_clear(); _release(); _god()
	_place(base, base + Vector3(0, 0, -10))
	cam.yaw = PI
	await _frames(5)
	var from: Vector3 = cam.camera.global_position
	var y0: float = cam.yaw
	var mk := func(ang: float) -> Node3D:
		var d := Vector3(sin(y0 + ang), 0, cos(y0 + ang))
		var p := Vector3(from.x, base.y, from.z) + d * 12.0
		var x: Node3D = Game.main.spawn_bot("plated", p, arena)
		return x
	var a: Node3D = mk.call(0.0)
	var b: Node3D = mk.call(-0.245)     # 14 degrees to the right (a drag to the right lowers yaw)
	await _frames(120)
	for x in [a, b]:
		x.set_physics_process(false)
	a.global_position = Vector3(from.x, base.y, from.z) + Vector3(sin(y0), 0, cos(y0)) * 12.0
	b.global_position = Vector3(from.x, base.y, from.z) + Vector3(sin(y0 - 0.245), 0, cos(y0 - 0.245)) * 12.0
	var line := "[lab] assist touch:"
	for rate in [0.5, 1.0]:
		for target in ["B", "away"]:
			var r: float = await _drag(tc, a, b, rate, target, false)
			line += " %s@%.1f %s" % [target, rate, ("%.2f s" % r) if r >= 0.0 else "never(2 s)"]
	print(line)
	line = "[lab] assist pad:"
	var pl = Game.player
	var was_pad: bool = pl.using_pad
	pl.using_pad = true
	for target in ["B", "away"]:
		var r2: float = await _drag(tc, a, b, 0.6, target, true)
		line += " %s %s" % [target, ("%.2f s" % r2) if r2 >= 0.0 else "never(2 s)"]
	pl.using_pad = was_pad
	print(line)
	for x in [a, b]: x.set_physics_process(true)
	_clear()

## Aim at A, then turn the view steadily toward B (or the other way) and step the assist as the game would.
## Returns when the crosshair is within 0.04 rad of B (target "B") or more than 0.3 rad from A ("away").
func _drag(tc: Node, a: Node3D, b: Node3D, rate: float, target: String, pad: bool) -> float:
	var cam = Game.cam
	_aim_at(a.center())
	await _frames(2)
	var sgn := -1.0 if target == "B" else 1.0      # B sits at lower yaw
	var t := 0.0
	var pl = Game.player
	pl.aim_hold = 1.0
	if pad: Input.action_press("look_right" if sgn < 0.0 else "look_left", 0.6)
	while t < 2.0:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		pl.aim_hold = 1.0
		if not pad:
			# a finger drag: px per frame (the view turns by -px * LOOK_SENS)
			var px: float = -sgn * rate * dt / float(tc.LOOK_SENS)
			tc.drag_acc = Vector2(px, 0) if "drag_acc" in tc else Vector2.ZERO
			cam.yaw -= px * float(tc.LOOK_SENS)
			tc._aim_assist(dt)
		var fwd: Vector3 = cam.aim_dir()
		var from: Vector3 = cam.camera.global_position
		if target == "B" and fwd.angle_to(b.center() - from) < 0.04: break
		if target == "away" and fwd.angle_to(a.center() - from) > 0.3: break
	if pad: Input.action_release("look_right"); Input.action_release("look_left")
	return t if t < 2.0 else -1.0

# ---------------------------------------------------------------- a still of the rattle
func _shot() -> void:
	var out := "/tmp/c24_rattle.png"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--lab-out="): out = a.substr(10)
	_clear(); _release(); _god()
	var cam = Game.cam
	_place(base, base + Vector3(0, 0, -5))
	cam.yaw = PI; cam.pitch = -0.12
	var fwd := Vector3(sin(cam.yaw), 0, cos(cam.yaw))
	var b: Node3D = Game.main.spawn_bot("hornet", base + fwd * 3.5, arena)
	await _frames(240)
	b.set_physics_process(false)
	b.global_position = base + fwd * 2.2 + Vector3(0, 0.6, 0)
	Game.player.face_yaw = cam.yaw
	await _frames(4)
	Game.combat.melee(Game.player.global_position, fwd, 1)
	await _frames(10)
	Game.combat.equip("arc_lancer"); Game.combat.cool = 0.0
	Input.action_press("fire")
	for i in 14:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		_aim_at(b.center())
	Input.action_release("fire")
	await _frames(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("[lab] saved ", out)
	b.set_physics_process(true)
	_clear()
