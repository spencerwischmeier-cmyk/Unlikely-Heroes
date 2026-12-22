extends Node
## Headless weapon test (`--weapon-test`, with --no-title --no-cutscenes --no-capture): fires every weapon and
## every secondary at test bots through combat.try_fire and checks the damage paths, then each weapon at
## each V-level. Prints "[wpn-test] PASS/FAIL <case> ..." lines and a summary, then quits.
##   godot --headless --path . -- --no-title --no-cutscenes --no-capture --weapon-test
## With --no-weapon-secondaries (or one secondary's flag) the secondary cases expect the move NOT to happen.
## Vesk's own physics is paused so his frame-by-frame fire input doesn't fight the test's.

var on := OS.get_cmdline_user_args().has("--weapon-test")
var t := 0.0
var step := -1
var step_t := 0.0
var bots: Array = []
var dmg := 0.0
var dmg_max := 0.0
var hits := 0
var hit_bots := {}
var results: Array = []
var fails := 0
var c: Node
var p: Node3D
var sec_off := {}
var base := {}
var lv_case := 0
var cyc_set := false

const SETTLE := 1.2
const SLOT := 2.6
const CASES := ["lancer", "vent", "scatter", "punch", "lobber", "airburst", "seeker", "seeker_cycling", "hive_lock", "levels"]

func _ready() -> void:
	if not on: return
	Game.bot_hit.connect(func(b, amount):
		dmg += amount; dmg_max = maxf(dmg_max, amount); hits += 1; hit_bots[b.get_instance_id()] = true)

func _physics_process(dt: float) -> void:
	if not on: return
	t += dt
	if c == null:
		if t < 1.5 or Game.combat == null or Game.player == null: return
		c = Game.combat; p = Game.player
		sec_off = c.sec_off
		for id in c.ORDER: Game.data.unlocked[id] = true
		c._load_weapons()
		p.set_physics_process(false)
		_quiet_world()
		print("[wpn-test] start feel=%s secondaries off=%s" % [c.feel != null, sec_off.keys()])
		if OS.get_cmdline_user_args().has("--wt-tree"):
			for root in [Game.level, Game.main, get_tree().root]:
				var rows := []
				for ch in root.get_children():
					var n: int = ch.find_children("*", "", true, false).size()
					rows.append("%s(%s,%d)" % [ch.name, ch.get_class(), n])
				print("[wpn-test] tree ", root.name, ": ", " ".join(rows.slice(0, 400)))
		_next()
		return
	c.invuln = 99.0; c.hull = c.max_hull
	for b in bots: if is_instance_valid(b) and not b.dead: b.set("stun", 0.5)
	step_t += dt
	if CASES[step] != "levels" and step_t < SETTLE: return    # let the bots land (some arrive on a cable)
	var st := step_t - SETTLE
	if OS.get_cmdline_user_args().has("--wt-debug") and st >= 0.0 and st < dt * 1.01 and bots.size() > 0 and is_instance_valid(bots[0]):
		var m: Vector3 = _muzzle()
		var q := PhysicsRayQueryParameters3D.create(m, bots[0].center(), 1 | 4, [p.get_rid()])
		var h := p.get_world_3d().direct_space_state.intersect_ray(q)
		print("[wpn-test] dbg player %s muzzle %s bot %s center %s ray hit %s" % [p.global_position, m, bots[0].global_position, bots[0].center(), h.get("collider")])
	match CASES[step]:
		"lancer": _hold(dt, 0)
		"vent":
			# hold until hot, then let go: one piercing lance through both bots
			if c.heat < 0.6 and st < 4.0: _hold(dt, 1)
			else: _release(dt, 1)
		"scatter": _hold(dt, 0)
		"punch": _hold(dt, 0)
		"lobber": _hold(dt, 0)
		"airburst":
			# one bomb, a gap, then a fresh press while it flies
			if st < 0.1: _fire(dt, true, 0)
			elif st < 0.26: _fire(dt, false, 0)
			else: _fire(dt, st < 0.36, 0)
		"seeker":
			_seek_seed()
			_fire(dt, st < 0.1, 0)      # a tap: the plain volley
			if OS.get_cmdline_user_args().has("--wt-debug") and st < dt * 3.0:
				print("[wpn-test] dbg seeker st %.3f locked %s wheel %s cool %.2f ammo %d bolts %s" % [st, Game.input_locked, c.wheel_open, c.cool,
					c.wdata["seeker_hive"].ammo, c.bolts.map(func(b): return [b.get("kind"), str(b.get("target").name) if b.get("target") else "none"])])
		"seeker_cycling":
			# (foes41) a 0.05 s tap while the Hive is still cycling (0.25 s left, as after a volley or a swap):
			# the tap buffer fires it once the Hive is ready (`--no-tap-buffer`: the tap is lost, as before)
			if not cyc_set: cyc_set = true; c.cool = 0.25
			_seek_seed()
			_fire(dt, st < 0.05, 0)
		"hive_lock":
			# sweep across three bots while holding, then let go
			var k := clampi(int((st - 0.3) / 0.35), 0, 2)
			_fire(dt, st < 1.6, k)
		"levels": _levels(dt)
	if step_t >= _dur(CASES[step]) + (SETTLE if CASES[step] != "levels" else 0.0): _check(CASES[step]); _next()

## The level's own life (crowds, gulls, props, ambient actors) is not under test, but it is most of each tick, and the test
## is bounded by physics ticks (about 90 s of them), so on a loaded machine it ran past its timeout. Switch the level's
## per-frame scripts off for the run (`--wt-full` keeps them): colliders stay in the physics space (a PROCESS_MODE_DISABLED
## subtree would drop them, and bolts would hit nothing), and the bots, Vesk, combat and the weapons live under Main untouched.
## seek466: each Hive drone flies with a random wobble (combat.gd `wob = randf() * TAU`), and the two drones of a level-1
## plain volley at a standing roller 9 m off both miss it in about 2 % of volleys (they pass ~1 m wide and dive into the
## floor; one or the other misses in about a third). Alone, the run drew the same numbers every time and they hit; under
## load the global RNG had been drawn a different number of times by then (process frames per physics tick vary with
## the frame rate), so now and then a whiffing pair came up: "volleys 1, damage 0.0 over 0 hits". These cases test the
## volley and the tap buffer, not the wobble's luck: the RNG is set to the same state on every tick until the volley is
## out, so the drones fly the same way whatever the machine is doing (`SEEK466_SEED=n` in the environment tries another).
const SEEK_SEED := 466
func _seek_seed() -> void:
	if int(c.fired.get("seeker_hive", 0)) == int(base.seeker): seed(int(OS.get_environment("SEEK466_SEED")) if OS.get_environment("SEEK466_SEED") != "" else SEEK_SEED)   # (env: try another draw)

func _quiet_world() -> void:
	if OS.get_cmdline_user_args().has("--wt-full") or Game.level == null: return
	var n := 0
	for nd in Game.level.find_children("*", "", true, false):
		if nd is CollisionObject3D: continue
		if nd.is_processing() or nd.is_physics_processing(): n += 1
		nd.set_process(false); nd.set_physics_process(false)
	Game.level.set_process(false); Game.level.set_physics_process(false)
	print("[wpn-test] level scripts quiet for the run (%d nodes)" % n)

func _dur(cs: String) -> float:
	return { lancer = 1.6, vent = 5.0, scatter = 1.6, punch = 1.0, lobber = 3.0, airburst = 2.5, seeker = 3.0, seeker_cycling = 3.0, hive_lock = 4.2, levels = 52.0 }.get(cs, 2.0)

func _fwd() -> Vector3:
	return Vector3(sin(p.face_yaw), 0, cos(p.face_yaw))

func _spawn(kind: String, d: float, side := 0.0) -> void:
	var f := _fwd()
	var pos := p.global_position + f * d + Vector3(-f.z, 0, f.x) * side + Vector3(0, 0.3, 0)
	var b: Node3D = Game.main.spawn_bot(kind, pos)
	if b:
		bots.append(b)
		b.set("hp", 60.0); b.set("max_hp", 60.0)    # tough test bots: no kills, so no level-ups mid-case

func _clear() -> void:
	for b in bots:
		if is_instance_valid(b):
			b.remove_from_group("targets"); b.remove_from_group("bots"); b.queue_free()
	bots.clear()
	for bo in c.bolts: if is_instance_valid(bo.node): bo.node.queue_free()
	c.bolts.clear()
	c.locks.clear()

func _next() -> void:
	_clear()
	step += 1
	step_t = 0.0
	if step >= CASES.size(): _finish(); return
	dmg = 0.0; dmg_max = 0.0; hits = 0; hit_bots.clear(); cyc_set = false
	base = { vents = c.vents, punches = c.punches, airbursts = c.airbursts, locked = c.locked_volleys,
		seeker = int(c.fired.get("seeker_hive", 0)), buffered = c.tap_buffered }
	c.heat = 0.0; c.overheated = false; c.cool = 0.0; c.fire_prev = false; c.fire_held = 0.0; c.tap_buf = 0.0
	var cs: String = CASES[step]
	var wpn: String = { lancer = "arc_lancer", vent = "arc_lancer", scatter = "scatter_bloom", punch = "scatter_bloom",
		lobber = "thump_lobber", airburst = "thump_lobber", seeker = "seeker_hive", seeker_cycling = "seeker_hive", hive_lock = "seeker_hive", levels = "arc_lancer" }[cs]
	_set_level(1)
	c.equip(wpn); c.cool = 0.0
	for id in c.ORDER: if c.uses_ammo(id): c.wdata[id].ammo = c.max_ammo(id)
	match cs:
		"lancer", "seeker", "seeker_cycling": _spawn("roller", 9.0)
		"vent": _spawn("roller", 7.0); _spawn("roller", 9.5)
		"scatter": _spawn("roller", 7.0)
		"punch": _spawn("roller", 2.6)
		"lobber": _spawn("roller", 9.0)
		"airburst": _spawn("roller", 10.0)
		"hive_lock": _spawn("roller", 12.0, -2.2); _spawn("roller", 12.0, 0.0); _spawn("roller", 12.0, 2.2)
		"levels": lv_case = -1
	print("[wpn-test] case %s weapon %s bots %d (wall %.1f s, physics %.1f s)" % [cs, c.current, bots.size(), Time.get_ticks_msec() / 1000.0, t])

func _set_level(lv: int) -> void:
	for id in c.ORDER:
		c.wdata[id].xp = 0 if lv <= 1 else c.XP_STEPS[lv - 2]
		if c.uses_ammo(id): c.wdata[id].ammo = c.max_ammo(id)

func _aim(k: int) -> Vector3:
	var alive := bots.filter(func(b): return is_instance_valid(b) and not b.dead)
	if alive.is_empty(): return p.global_position + _fwd() * 10.0 + Vector3(0, 1, 0)
	var b: Node3D = alive[clampi(k, 0, alive.size() - 1)] if k < bots.size() and is_instance_valid(bots[k]) and not bots[k].dead else alive[0]
	return b.center()

## a muzzle at shoulder height (Vesk's skeleton isn't posed while his physics is paused)
func _muzzle() -> Vector3:
	return p.global_position + Vector3(0, 1.35, 0) + _fwd() * 0.6

func _fire(dt: float, want: bool, k: int) -> void:
	var m: Vector3 = _muzzle()
	var ap := _aim(k)
	c.try_fire(dt, want, m, ap, (ap - m).normalized())

func _hold(dt: float, k: int) -> void: _fire(dt, true, k)
func _release(dt: float, k: int) -> void: _fire(dt, false, k)

## every weapon at every level: about a second of fire at a fresh roller each, any damage counts
var lv_dmg := {}
func _levels(dt: float) -> void:
	var i := int(step_t / SLOT)       # 20 slots: 4 weapons x 5 levels
	if i != lv_case and i < 20:
		lv_case = i
		_clear()
		var id: String = c.ORDER[i / 5]
		_set_level(i % 5 + 1)
		c.equip(id); c.heat = 0.0; c.overheated = false; c.cool = 0.0
		_spawn("roller", 8.0)
		lv_dmg["%s_V%d" % [id, i % 5 + 1]] = 0.0
		dmg = 0.0
	if lv_case >= 0 and lv_case < 20:
		var id: String = c.ORDER[lv_case / 5]
		var k := "%s_V%d" % [id, lv_case % 5 + 1]
		var ph := fmod(step_t, SLOT) - SETTLE * 0.6
		if ph > 0.0: _fire(dt, ph < 0.9, 0)
		lv_dmg[k] = dmg

func _check(cs: String) -> void:
	var ok := false
	var why := ""
	var off := func(id): return sec_off.has(id)
	match cs:
		"lancer", "scatter", "lobber":
			ok = dmg > 0.0; why = "damage %.1f over %d hits" % [dmg, hits]
		"seeker":
			var v: int = int(c.fired.get("seeker_hive", 0)) - int(base.seeker)
			ok = v == 1 and dmg > 0.0; why = "volleys %d, damage %.1f over %d hits" % [v, dmg, hits]
		"seeker_cycling":
			var v: int = int(c.fired.get("seeker_hive", 0)) - int(base.seeker)
			if c.no_tap_buffer: ok = v == 0; why = "tap buffer off: volleys %d (the tap is lost while cycling)" % v
			else: ok = v == 1 and dmg > 0.0; why = "volleys %d (buffered %d), damage %.1f over %d hits" % [v, c.tap_buffered - int(base.buffered), dmg, hits]
		"vent":
			var n: int = c.vents - base.vents
			if off.call("arc_lancer"): ok = n == 0; why = "vent off: vents %d" % n
			else: ok = n == 1 and dmg_max >= 3.0 and hit_bots.size() >= 2; why = "vents %d, biggest hit %.1f, bots hit %d (pierce)" % [n, dmg_max, hit_bots.size()]
		"punch":
			var n: int = c.punches - base.punches
			var moved := 0.0
			if bots.size() > 0 and is_instance_valid(bots[0]): moved = (bots[0].global_position - p.global_position).length()
			if off.call("scatter_bloom"): ok = n == 0; why = "punch off: punches %d" % n
			else: ok = n >= 1 and dmg_max >= 1.5; why = "punches %d, biggest hit %.1f, bot now %.1f m away (started 2.6)" % [n, dmg_max, moved]
		"airburst":
			var n: int = c.airbursts - base.airbursts
			if off.call("thump_lobber"): ok = n == 0; why = "airburst off: airbursts %d" % n
			else: ok = n == 1 and dmg > 0.0; why = "airbursts %d, damage %.1f" % [n, dmg]
		"hive_lock":
			var n: int = c.locked_volleys - base.locked
			if off.call("seeker_hive"): ok = n == 0 and dmg > 0.0; why = "lock off: locked volleys %d, damage %.1f (plain volleys)" % [n, dmg]
			else: ok = n >= 1 and hit_bots.size() >= 2; why = "locked volleys %d, bots hit %d, damage %.1f" % [n, hit_bots.size(), dmg]
		"levels":
			var bad := []
			for k in lv_dmg: if float(lv_dmg[k]) <= 0.0: bad.append(k)
			ok = bad.is_empty() and lv_dmg.size() == 20; why = "%d/20 weapon levels did damage %s" % [lv_dmg.size() - bad.size(), bad]
	if not ok: fails += 1
	results.append(cs)
	print("[wpn-test] %s %s: %s" % ["PASS" if ok else "FAIL", cs, why])

func _finish() -> void:
	on = false
	var f = c.feel
	if f: print("[wpn-test] feel: flashes %d, trails %d, impacts %s, scorch pool %d" % [f.flashes_shown, f.trails_made, f.impacts, f.marks.size()])
	print("[wpn-test] DONE %d/%d passed" % [results.size() - fails, results.size()])
	p.set_physics_process(true)
	get_tree().quit(1 if fails > 0 else 0)   # flake499: a FAIL sets the exit code
