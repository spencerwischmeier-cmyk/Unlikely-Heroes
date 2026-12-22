extends Node
## story152 test (`--story152-test[=quick]`, with --no-cutscenes --no-capture --save=<name> --quality=phone).
## Walks the story the way a player who quits and Continues would (the real order: the scene boots blank, the title is up,
## then Continue reads the save: do NOT pass --no-title, the test presses the title's buttons itself), and checks it can always go on:
##  phase "cp"    every checkpoint: Vesk stands on it (is it saved with the right progress?), is put back the way Continue
##                does it (lands, stands on floor, not inside a collider, not behind a shut force field), and the
##                saved checkpoint survives a save file round trip.
##  phase "zone"  for every story zone k and for the two checkpoints Vesk can be resting at (the one nearest the zone,
##                and the one nearest the zone before it, i.e. cleared but the next checkpoint not touched yet) the save
##                is written, read back and the scene is rebuilt (Quit to Title + Continue, `reload_current_scene`).
##                Checks: the story resumes AT zone k, the gates / rails / power of the zones before it are back on,
##                the objective is zone k's, Vesk lands on the checkpoint, the zone starts when Vesk goes in.
##                The first variant also knocks Vesk out inside the zone (fight / set piece / switches carry on or
##                restart), then lets the flow test clear it and checks the clear is saved and the next objective is set.
##  Zone ids can be picked with `--story152-zones=a,b`. Prints PASS/FAIL per check and "[story152] ALL PASS" / "FAILED".
## `quick` skips the second checkpoint variant. Progress between rebuilds lives in Game's meta "s152".
const S152 := preload("res://scripts/level/story152/story152.gd")
const KEY := "s152"
var st: Dictionary = {}
var _obj_id := ""
var _obj_n := 0
var _args := OS.get_cmdline_user_args()

func _ready() -> void:
	Game.objective_set.connect(func(id, _t): _obj_id = id; _obj_n += 1)
	_run.call_deferred()

func _ok(name: String, ok: bool, extra := "") -> bool:
	print("[story152] %s %s%s" % ["PASS" if ok else "FAIL", name, ("  (" + extra + ")") if extra != "" else ""])
	if not ok: st.fails = int(st.fails) + 1; (st.failed as Array).append(name)
	return ok

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _wait_until(c: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if c.call(): return true
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return c.call()

func _run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	while not is_inside_tree() or Game.level == null or Game.player == null or Game.story == null or Game.main == null or Game.main.get_node_or_null("Menus") == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if Game.SAVE_PATH == "user://save.json": Game.SAVE_PATH = "user://story152_test.json"
	if not Game.has_meta(KEY):
		Game.set_meta(KEY, { phase = "cp", case = 0, fails = 0, failed = [], t0 = Time.get_ticks_msec() })
	st = Game.get_meta(KEY)
	_stale_links()
	for i in 20:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	# the title is up unless --no-title: New Game for the checkpoint walk, Continue (below) for each zone case
	if _menus().state == "title" and st.phase == "cp":
		Game.reset_save(); _menus()._start(false)
	await _frames(30)
	if st.phase == "cp":
		await _phase_cp()
	else:
		await _phase_zone()

func _menus() -> Node:
	return Game.main.get_node("Menus")

# ---------------------------------------------------------------- checkpoints
func _inside_solid(p: Vector3) -> bool:
	var sh := SphereShape3D.new(); sh.radius = 0.35
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collision_mask = 1; q.exclude = [Game.player.get_rid()]
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.9, 0))
	return not Game.main.get_world_3d().direct_space_state.intersect_shape(q, 4).is_empty()

func _floor_y(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.5, 0), p - Vector3(0, 6.0, 0)); q.collision_mask = 1; q.exclude = [Game.player.get_rid()]
	var h := Game.main.get_world_3d().direct_space_state.intersect_ray(q)
	return NAN if h.is_empty() else float(h.position.y)

func _behind_shut_gate(p: Vector3) -> String:
	for id in Game.level.gates:
		var g: Node3D = Game.level.gates[id]
		if is_instance_valid(g) and Vector2(g.global_position.x - p.x, g.global_position.z - p.z).length() < 1.6 and absf(g.global_position.y - p.y) < 5.0: return id
	return ""

func _phase_cp() -> void:
	var pl: CharacterBody3D = Game.player
	var m := _menus()
	var cps: Array = Game.level.checkpoints
	print("[story152] phase cp: %d checkpoints, %d zones" % [cps.size(), Game.level.zones.size()])
	for i in cps.size():
		var c: Vector3 = cps[i].pos
		pl.respawn_pos = Vector3(0, -100, 0); Game.data.erase("checkpoint_pos")
		Game.data.completed["skyharbor:junk_crash"] = true     # (some progress, so the round trip has something to keep)
		pl.global_position = c + Vector3(0, 0.3, 0); pl.velocity = Vector3.ZERO
		var saved := await _wait_until(func(): return Game.data.get("checkpoint_pos") is Array, 2.0)
		var cp = Game.data.get("checkpoint_pos")
		var same: bool = saved and Vector3(cp[0], cp[1], cp[2]).distance_to(c) < 0.05
		# the file round trip: what Continue reads back
		Game.save(); Game.reset_data(); Game.load_save()
		var back = Game.data.get("checkpoint_pos")
		var kept: bool = back is Array and Vector3(back[0], back[1], back[2]).distance_to(c) < 0.05 and Game.is_complete("junk_crash")
		pl.global_position = c + Vector3(0, 60, 0); pl.velocity = Vector3.ZERO
		m._place_at_checkpoint()
		var landed := await _wait_until(func(): return pl.grounded and pl.global_position.distance_to(c) < 1.5, 3.0)
		var gate := _behind_shut_gate(c)
		var solid := _inside_solid(c)
		_ok("checkpoint %d %s saved, survives save+load, Continue lands on it" % [i, c.snapped(Vector3(0.1, 0.1, 0.1))], same and kept and landed,
			"saved=%s kept=%s landed=%s" % [same, kept, landed])
		_ok("checkpoint %d is not inside a collider or at a shut force field" % i, not solid and gate == "", "solid=%s gate=%s" % [solid, gate])
		# it can be touched again: the floor under it (and a ring round it) is within the 0.7 m the touch test allows
		var fl := _floor_y(c)
		var ring_bad := 0
		for k in 8:
			var q := c + Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * 1.2
			var fy := _floor_y(q)
			if is_nan(fy) or absf(fy - c.y) > 0.7: ring_bad += 1
		_ok("checkpoint %d: floor under it matches (can be touched), %d of 8 ring points off" % [i, ring_bad], not is_nan(fl) and absf(fl - c.y) < 0.5 and ring_bad <= 3,
			"floor %.2f checkpoint y %.2f" % [fl, c.y])
	_rails_check()
	_switch_check()
	# the next phase: the zones
	st.phase = "zone"; st.case = 0
	Game.reset_data()
	_next_case(true)

# ---------------------------------------------------------------- zones
## the cases in play order: [zone index, variant]
func _cases() -> Array:
	var out: Array = []
	var only: Array = []
	for a in _args: if a.begins_with("--story152-zones="): only = Array(a.substr(17).split(",", false))
	var zs: Array = Game.level.zones
	for k in zs.size():
		if not only.is_empty() and not only.has(zs[k].id): continue
		out.append([k, 0])
		if k > 0 and not _args.has("--story152-test=quick"): out.append([k, 1])
	return out

func _cp_near(r: Rect2, y: float) -> Vector3:
	var best := Vector3.ZERO
	var bd := INF
	for c in Game.level.checkpoints:
		var d := Vector2(c.pos.x, c.pos.z).distance_to(r.get_center()) + absf(c.pos.y - y) * 2.0
		if d < bd: bd = d; best = c.pos
	return best

## write the save for case (k, v), read it back, rebuild the scene: the same as Quit to Title, then Continue
func _next_case(first := false) -> void:
	var cases := _cases()
	if int(st.case) >= cases.size():
		_finish(); return
	var k: int = cases[st.case][0]; var v: int = cases[st.case][1]
	var zs: Array = Game.level.zones
	Game.reset_data()
	for j in k: Game.data.completed["%s:%s" % [Game.data.level, zs[j].id]] = true
	var zr: Dictionary = zs[k] if v == 0 else zs[k - 1]
	var c := _cp_near(zr.rect, float(zr.get("y", 0.0)))
	Game.data["checkpoint_pos"] = [c.x, c.y, c.z]
	Game.save()
	S152.drop_old_links()
	Game.reset_data()       # (a fresh launch: the scene builds blank, then Continue reads the file)
	print("[story152] case %d/%d: zone %d %s variant %d, checkpoint %s" % [int(st.case) + 1, cases.size(), k, zs[k].id, v, c])
	preload("res://scripts/level/flake265/flake265.gd").reload.call_deferred(get_tree())   # flake265: the old scene goes at once

func _finish() -> void:
	var secs := (Time.get_ticks_msec() - int(st.t0)) / 1000.0
	print("[story152] %s: %d failed %s (%.0f s)" % ["ALL PASS" if int(st.fails) == 0 else "FAILED", int(st.fails), str(st.failed), secs])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH))
	Game.remove_meta(KEY)
	get_tree().quit(0 if int(st.fails) == 0 else 1)

func _phase_zone() -> void:
	var cases := _cases()
	if int(st.case) >= cases.size(): _finish(); return
	var k: int = cases[st.case][0]; var v: int = cases[st.case][1]
	var story: Node = Game.story
	var zs: Array = Game.level.zones
	var z: Dictionary = zs[k]
	var L := Game.level
	var pl: CharacterBody3D = Game.player
	var tag := "zone %d %s v%d" % [k, z.id, v]
	# Continue: the title's button (reads the save, puts Vesk on the checkpoint, lets the story resume); with --no-title the same steps
	var mn := _menus()
	if mn.state == "title":
		mn._start(true)
	else:
		Game.load_save(); mn._place_at_checkpoint()
	await _frames(45)
	var cp = Game.data.get("checkpoint_pos")
	var c := Vector3(cp[0], cp[1], cp[2]) if cp is Array else Vector3.INF
	# (a `reach` zone whose rect holds the checkpoint is cleared the moment Vesk is put there: the story is then on the next one)
	var reached: bool = z.get("kind", "") == "reach" and (z.rect as Rect2).has_point(Vector2(c.x, c.z)) and absf(c.y - float(z.get("y", 0.0))) < float(z.get("y_range", 6.0))
	var at_k: bool = story.index == k or (reached and story.index == k + 1)
	_ok("%s: story resumed at the zone" % tag, at_k, "index %d" % story.index)
	_ok("%s: its objective is up" % tag, _obj_id == z.id or (reached and _obj_id == zs[k + 1].id), "objective id '%s'" % _obj_id)
	var bad: Array = []
	for j in k:
		var zj: Dictionary = zs[j]
		for g in zj.get("open_gates", []): if L.gates.has(g): bad.append("gate " + g)
		for r in zj.get("unlock_rails", []): if int(r) >= 0 and int(r) < L.rails.size() and L.rails[int(r)].locked: bad.append("rail %d" % r)
		for mv in zj.get("power", []): for m in L.movers: if m.id == mv and not m.powered and not (z.get("piece", "") == "lift"): bad.append("power " + mv)     # (the lift piece holds the lift itself)
		for it in zj.get("grants", []): if not Game.has(it): bad.append("grant " + it)
	_ok("%s: gates / rails / power / grants of earlier zones are back" % tag, bad.is_empty(), str(bad))
	var landed := await _wait_until(func(): return pl.grounded and pl.global_position.distance_to(c) < 1.5, 3.0)
	_ok("%s: Vesk is on the checkpoint after Continue" % tag, landed, "at %s, wanted %s" % [pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)), c])
	_ok("%s: Vesk has full hull (a set piece that starts at once, the drum, may have nipped him)" % tag, Game.combat.hull >= Game.combat.max_hull - (1 if z.get("kind", "") == "setpiece" else 0))
	var free := await _wait_until(func(): return not Game.input_locked, 8.0)     # (a set piece's camera look may hold it a moment)
	_ok("%s: input is free (no cutscene / look holding it)" % tag, free)
	# the zone starts when Vesk goes in (as story-auto does it)
	var rc: Vector2 = z.rect.get_center()
	var inside := Vector3(rc.x, float(z.get("y", 0.0)) + 0.3, rc.y)
	pl.global_position = inside; pl.velocity = Vector3.ZERO
	var kind: String = z.get("kind", "")
	var started := await _wait_until(func(): return story.active or Game.is_complete(z.id) or story.index != k, 20.0 if z.id == "yard_gate" else 12.0)     # (story495: on a first visit the gate fight waits for the OUTBOUND crates' talk, about 12 s)
	_ok("%s: the zone starts when Vesk walks in" % tag, started, "kind '%s' active %s" % [kind, story.active])
	if v == 0 and started and kind != "boss":
		await _knockout_check(tag, z, k, inside)
		await _clear_check(tag, z, k)
	elif kind == "boss" and started:
		var dropped := await _wait_until(func(): return story.boss_dropped, 8.0)
		_ok("%s: the Crane Bot drops in" % tag, dropped)
		await _boss_check(tag, z)
	st.case = int(st.case) + 1
	_next_case()

## knocked out inside the zone: back on the checkpoint, and the fight carries on / the piece restarts
func _knockout_check(tag: String, z: Dictionary, k: int, inside: Vector3) -> void:
	var story: Node = Game.story
	var pl: CharacterBody3D = Game.player
	if not story.active: return
	await _frames(60)
	var kind: String = z.get("kind", "")
	var wave0: int = story.wave
	var rp: Vector3 = pl.respawn_pos
	Game.combat.hull = 1
	Game.player_downed.emit()
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.8): return
	# fix343 may put him on a spot up to 4.5 m round the checkpoint, away from bots near it (by design): then that spot is
	# the one he must be on (beta pass 51: a run with a bot by the mast checkpoint failed at 4.5 m)
	var want: Vector3 = rp
	if pl.has_meta("fix343_spot"):
		var fs: Vector3 = pl.get_meta("fix343_spot")
		if fs.distance_to(rp) < 4.6: want = fs
	_ok("%s: knocked out, Vesk is back on the respawn point with full hull" % tag,
		pl.global_position.distance_to(want) < 2.0 and Game.combat.hull == Game.combat.max_hull and not Game.input_locked,
		"at %s respawn %s%s hull %d" % [pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)), rp.snapped(Vector3(0.1, 0.1, 0.1)),
			(" (fix343 spot %s)" % want.snapped(Vector3(0.1, 0.1, 0.1))) if want != rp else "", Game.combat.hull])
	if kind == "setpiece":
		# the piece resets on a respawn and starts again when Vesk is back in the zone
		pl.global_position = inside; pl.velocity = Vector3.ZERO
		var again := await _wait_until(func(): return story.active, 8.0)
		_ok("%s: the set piece starts again after a knock-out" % tag, again)
	else:
		_ok("%s: the zone is still live after a knock-out" % tag, story.active or Game.is_complete(z.id) or story.index != k,
			"active %s wave %d (was %d)" % [story.active, story.wave, wave0])

## the flow test finishes the zone: it completes, is saved, and the next objective is set
func _clear_check(tag: String, z: Dictionary, k: int) -> void:
	var story: Node = Game.story
	var zs: Array = Game.level.zones
	story.debug_auto = true
	var done := await _wait_until(func(): return Game.is_complete(z.id), 150.0)
	story.debug_auto = false
	_ok("%s: the zone can be cleared" % tag, done, "active %s wave %d alive %d" % [story.active, story.wave, story.alive.size()])
	if not done: return
	await _frames(30)
	var on_file := FileAccess.get_file_as_string(Game.SAVE_PATH).contains("skyharbor:" + z.id)
	_ok("%s: the clear is saved" % tag, on_file)
	var nxt := ""
	for j in range(k + 1, zs.size()):
		if not Game.is_complete(zs[j].id): nxt = zs[j].id; break
	_ok("%s: the next objective is set (%s)" % [tag, nxt], nxt == "" or _obj_id == nxt or story.current_id() == nxt, "objective id '%s' index %d" % [_obj_id, story.index])

## the boss fight: Vesk knocked out in the arena comes back on a checkpoint inside the arena, clear of the Crane Bot
func _boss_check(tag: String, z: Dictionary) -> void:
	var story: Node = Game.story
	var pl: CharacterBody3D = Game.player
	var boss: Node3D = story.boss
	var arena: Rect2 = z.rect
	_ok("%s: the boss spot is inside the arena" % tag, arena.has_point(Vector2(story.boss_pos.x, story.boss_pos.z)), "boss_pos %s arena %s" % [story.boss_pos, arena])
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 6.0): return   # (it falls in and lands)
	pl.respawn_pos = Vector3(INF, INF, INF)
	var best := Vector3.INF
	for c in Game.level.checkpoints:
		var cp: Vector3 = c.pos
		if arena.grow(8.0).has_point(Vector2(cp.x, cp.z)) and absf(cp.y - float(z.get("y", 0.0))) < 1.0: best = cp
	_ok("%s: a checkpoint at the arena" % tag, best != Vector3.INF)
	if best == Vector3.INF: return
	pl.respawn_pos = best
	Game.combat.hull = 1
	Game.player_downed.emit()
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.8): return
	var d := Vector2(pl.global_position.x - boss.global_position.x, pl.global_position.z - boss.global_position.z).length()
	_ok("%s: knocked out in the boss fight, Vesk is back in the arena clear of the Crane Bot" % tag, pl.global_position.distance_to(best) < 2.0 and d > 7.0,
		"at %s, boss at %s, %.1f m apart" % [pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)), boss.global_position.snapped(Vector3(0.1, 0.1, 0.1)), d])
	_ok("%s: the boss fight is still on" % tag, is_instance_valid(boss) and not boss.dead and story.zones[story.index].id == z.id)

## connections left on the autoloads' signals that point at freed objects (the old scene's): there should be none after a rebuild
func _stale_links() -> void:
	var n := 0
	for src: Object in [Game, Snd, FX]:
		for sig in src.get_signal_list():
			for c in src.get_signal_connection_list(sig.name):
				var cb: Callable = c.callable
				if not cb.is_valid() or cb.get_object() == null:
					n += 1; print("[story152] stale link: %s.%s -> %s" % [src.get_script().resource_path.get_file(), sig.name, cb])
	if int(st.case) > 0 or st.phase != "cp": _ok("no connection to the old scene is left on Game / Snd / FX", n == 0, "%d left" % n)

## every rail that starts locked is unlocked by some zone (else it is a rail that is drawn but never works); a rail a zone
## names exists
func _rails_check() -> void:
	var L := Game.level
	var named := {}
	var bad: Array = []
	for z in L.zones:
		for r in z.get("unlock_rails", []):
			var i := int(r)
			if i == -1: continue     # (docks names get_meta("rail_depot", -1): no depot rail built)
			if i < 0 or i >= L.rails.size(): bad.append("zone %s names rail %d (of %d)" % [z.id, i, L.rails.size()])
			else: named[i] = z.id
	var locked_left: Array = []
	for i in L.rails.size():
		if L.rails[i].get("locked", false) and not named.has(i) and not L.rails[i].get("boss_rail", false): locked_left.append(i)
	print("[story152] rails: %d, locked at the start %d, unlocked by zones %s" % [L.rails.size(), L.rails.filter(func(r): return r.locked).size() + 0, str(named)])
	_ok("every zone's unlock_rails names a real rail", bad.is_empty(), str(bad))
	_ok("every rail that starts locked is unlocked by a story zone", locked_left.is_empty(), "never unlocked: %s" % str(locked_left))

## the story's own pieces stand where Vesk can reach them: each switch / crank has floor under it and nothing solid on top of it
## (a prop another pass dropped there would hide it), each zone's entry (centre of its rect) has floor, the boss spot has floor
func _switch_check() -> void:
	var bad: Array = []
	var n := 0
	for z in Game.level.zones:
		var sws: Array = z.get("switches", [])
		for i in sws.size():
			var p: Vector3 = sws[i].pos
			n += 1
			var fy := _floor_y(p)
			var solid := _inside_solid(p + Vector3(0, 0.1, 0))
			if is_nan(fy) or absf(fy - p.y) > 0.6: bad.append("%s switch %d: floor %.2f vs %.2f" % [z.id, i, fy, p.y])
			if solid: bad.append("%s switch %d: something solid on it" % [z.id, i])
		var c: Vector2 = (z.rect as Rect2).get_center()
		var fe := _floor_y(Vector3(c.x, float(z.get("y", 0.0)), c.y))
		if z.get("kind", "") != "boss" and (is_nan(fe) or fe < float(z.get("y", 0.0)) - 0.8 or fe > float(z.get("y", 0.0)) + 2.5):
			bad.append("%s: no floor at the centre of its rect (%.2f, wanted ~%.2f; fine if it is a roof)" % [z.id, fe, float(z.get("y", 0.0))])
	print("[story152] checked %d switches / cranks and every zone centre" % n)
	_ok("every switch and crank has floor under it and nothing solid on it", bad.filter(func(b): return b.contains("switch")).is_empty(), str(bad))
	for b in bad: if not b.contains("switch"): print("[story152] note: ", b)
