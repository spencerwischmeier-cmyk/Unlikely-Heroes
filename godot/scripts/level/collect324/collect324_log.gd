extends Node
## collect324 log (`--collect324-log[=out.txt]`, with --no-title --no-cutscenes): bots walk / run / dash / grind / jump past sprays of sprockets on a
## test slab built 80 m above the level (layer 1, freed after; Vesk's own physics is switched off and the bot sets his position each tick).
## Per mode and scene it prints how far away each pull started, pull -> collect time, orbit (pull more than 3 s), overshoot (flew past, then back),
## stall (not collected 6 s after the bot stops), wall cross (a pickup's path crossed a wall or rail), the collect sounds started and the HUD gain.
## Scenes: ahead (12 sprockets sprayed 8 m ahead as he runs in), feet (12 at his feet, he keeps going), big (60), wall (a 5 m wall between), rail (a 1 m rail),
## placed (washers laid on his line at 0..1.6 m to the side), fall (sprockets thrown off the edge: wallet313's fall-return).
## Prints rows "[collect324] ..." and a TABLE at the end, then quits. `--collect324-fps=30` runs the physics and render at 30 Hz.
const SPEED := { walk = 4.5, run = 8.4, dash = 24.0, grind = 18.0, jump = 8.4 }
var _slab: StaticBody3D
var _base := Vector3.ZERO
var rows: Array = []
var _snd_n := 0
var _cnt := {}

func _ready() -> void:
	process_priority = 300
	_go.call_deferred()

var _cam: Camera3D
func _wait(s: float) -> void:
	var e := 0.0
	while e < s:
		await get_tree().physics_frame
		if _cam and is_instance_valid(_cam): _cam.make_current()
		e += get_physics_process_delta_time()

func _box(pos: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = 1
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh; b.add_child(cs)
	add_child(b); b.global_position = pos
	return b

func _vbox(pos: Vector3, size: Vector3, col: Color) -> StaticBody3D:
	var b := _box(pos, size)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm
	var m := StandardMaterial3D.new(); m.albedo_color = col; mi.material_override = m; b.add_child(mi)
	return b

## stills: `--collect324-shots=<prefix>`: a test slab in the sky with a wall, a rail and a spray at Vesk's feet, sprockets sprayed at each, grabs a few frames
func _shots(prefix: String) -> void:
	for i in 150: await get_tree().process_frame
	var pl = Game.player; var cb = Game.combat
	var o: Vector3 = pl.global_position + Vector3(40, 90, 0)
	_slab = _box(o - Vector3(0, 0.1, 0), Vector3(40, 0.2, 30))
	var sm := MeshInstance3D.new(); var sbm := BoxMesh.new(); sbm.size = Vector3(40, 0.2, 30); sm.mesh = sbm
	var smat := StandardMaterial3D.new(); smat.albedo_color = Color(0.62, 0.66, 0.7); sm.material_override = smat; _slab.add_child(sm)
	pl.set_physics_process(false); pl.velocity = Vector3.ZERO
	if Game.hud: Game.hud.visible = false
	var cam := Camera3D.new(); cam.fov = 55.0; Game.level.add_child(cam); cam.current = true
	_cam = cam
	var wall := _vbox(o + Vector3(0, 2.5, 0), Vector3(0.5, 5.0, 8.0), Color(0.95, 0.85, 0.6))
	pl.global_position = o + Vector3(3.5, 0.0, 0.0)
	cam.global_position = o + Vector3(-1.5, 3.0, 13.0); cam.look_at(o + Vector3(0.5, 2.0, 0.0))
	await _wait(1.0)
	cb.drop_nuts(o + Vector3(-5.0, 0.8, 0.0), 16)
	var t0 := 0.0
	for e in [[0.45, "a"], [0.75, "b"], [1.1, "c"]]:
		await _wait(float(e[0]) - t0); t0 = float(e[0])
		Game.level.get_viewport().get_texture().get_image().save_png("%s_wall_%s.png" % [prefix, e[1]])
		print("[collect324] shot wall %s, pickups %d" % [e[1], cb.pickups.size()])
	await _wait(2.5)
	wall.queue_free()
	_vbox(o + Vector3(0, 0.5, 0), Vector3(0.12, 1.0, 8.0), Color(0.95, 0.6, 0.15))
	cb.drop_nuts(o + Vector3(-5.0, 0.8, 0.0), 16)
	t0 = 0.0
	for e in [[1.3, "a"], [1.7, "b"]]:
		await _wait(float(e[0]) - t0); t0 = float(e[0])
		Game.level.get_viewport().get_texture().get_image().save_png("%s_rail_%s.png" % [prefix, e[1]])
		print("[collect324] shot rail %s, pickups %d" % [e[1], cb.pickups.size()])
	await _wait(2.5)
	cam.global_position = o + Vector3(3.5, 2.2, 7.0); cam.look_at(o + Vector3(3.5, 1.0, 0.0))
	cb.drop_nuts(o + Vector3(3.5, 1.4, 0.3), 24)
	await _wait(0.22)
	Game.level.get_viewport().get_texture().get_image().save_png("%s_feet.png" % prefix)
	get_tree().quit()

func _go() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--collect324-shots="): _shots(a.substr(19)); return
	for i in 90: await get_tree().process_frame
	var pl = Game.player; var cb = Game.combat
	_base = pl.global_position + Vector3(40, 90, 0)
	_slab = _box(_base - Vector3(0, 0.03, 0), Vector3(400, 0.06, 40))
	pl.set_physics_process(false)
	Game.input_locked = false
	var scenes: Array = ["ahead", "feet", "big", "wall", "rail", "tall", "placed", "fall"]
	var modes: Array = ["walk", "run", "dash", "grind", "jump"]
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--collect324-only="): only = a.substr(18)
	for sc in scenes:
		for m in modes:
			if only != "" and not (sc + ":" + m in only.split(",") or sc in only.split(",")): continue
			if sc in ["wall", "rail", "tall", "fall"] and m != "run" and m != "dash": continue
			await _scene(sc, m)
	print("[collect324] ===== TABLE =====")
	for r in rows: print(r)
	var out := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--collect324-log="): out = a.substr(17)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE); f.store_string("\n".join(rows)); f.close()
	get_tree().quit(0)

## where the bot is at time t on its line (x), height and whether it is moving
func _bot_pos(m: String, x0: float, t: float, stop_x: float) -> Vector3:
	var v: float = SPEED[m]
	var x := minf(x0 + v * t, stop_x)
	var y := 0.0
	if m == "grind": y = 1.0
	if m == "jump" and x < stop_x: y = 1.6 * sin(fposmod(x * 0.5, PI))   # hops, 6.3 m a jump
	return _base + Vector3(x, y, 0)

func _scene(sc: String, m: String) -> void:
	var pl = Game.player; var cb = Game.combat
	for p in cb.pickups: if is_instance_valid(p.node): p.node.queue_free()
	cb.pickups.clear()
	var x0 := -30.0; var stop_x := 6.0
	if sc == "placed": stop_x = 30.0
	var still := sc == "wall" or sc == "rail" or sc == "tall"
	if still: x0 = stop_x - 0.1
	if sc == "big": stop_x = 14.0
	var n_drop := 60 if sc == "big" else 12
	var ev_nuts := [0]; var ev_gain := [0]
	var cn := func(t: int): ev_nuts[0] += 1; ev_gain[0] = t
	Game.nuts_changed.connect(cn)
	var n0: int = Game.nuts()
	pl.global_position = _bot_pos(m, x0, 0, stop_x)
	var tracked: Array = []
	var wall: StaticBody3D = null
	var walls: Array = []
	var placed: Array = []
	var snd0: int = cb.get("nut_snd") if cb.get("nut_snd") != null else 0
	var t := 0.0
	var spawned := false
	var recs: Array = []
	var run_t := (stop_x - x0) / float(SPEED[m]) + (11.0 if sc == "fall" else 7.0)
	var spawn_at := (stop_x - x0 - 16.0) / float(SPEED[m])   # 16 m before the stop line
	if still: spawn_at = 0.3
	if sc == "feet": spawn_at = (stop_x - x0 - 14.0) / float(SPEED[m])
	var flyers_peak := 0
	var coll: Node = null
	for c in get_tree().root.find_children("*", "", true, false): if c.get_script() and String(c.get_script().resource_path).ends_with("systems/collectibles.gd"): coll = c; break
	var placed_items: Array = []
	if sc == "wall":
		walls.append(_box(_base + Vector3(stop_x - 3.0, 2.5, 0), Vector3(0.4, 5.0, 14)))
	if sc == "tall":
		walls.append(_box(_base + Vector3(stop_x - 3.0, 10.0, 0), Vector3(0.4, 20.0, 14)))
	if sc == "rail":
		walls.append(_box(_base + Vector3(stop_x - 3.0, 0.5, 0), Vector3(0.1, 1.0, 14)))
	if sc == "placed":
		for k in 6:
			var off: float = [0.0, 0.5, 0.9, 1.1, 1.25, 1.6][k]
			var wx := -12.0 + k * 6.0
			var spot := _bot_pos(m, x0, (wx - x0) / float(SPEED[m]), stop_x + 99.0) + Vector3(0, 0.8, off)
			coll.call("_spawn", "washer", "test_c324_%d" % k, spot)
			placed_items.append([k, off, coll.items[coll.items.size() - 1]])
	var thrown := []
	while t < run_t:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		var prev: Vector3 = pl.global_position
		if sc == "tall" and t > 4.0 and walls.size() > 0:
			print("[collect324]   tall wall: %d of %d still held at 4 s, wall comes down" % [recs.filter(func(r): return not r.done).size(), recs.size()])
			for w in walls: w.queue_free()
			walls.clear()
		var bp := _bot_pos(m, x0, t, stop_x)
		if sc == "placed": bp.z = _base.z
		if sc == "fall": bp.z = _base.z + 14.0
		pl.global_position = bp; pl.velocity = (bp - prev) / dt
		if not spawned and t >= spawn_at and sc != "placed":
			spawned = true
			if sc == "fall":
				# off the edge: the slab ends at z=20; Vesk is at the near edge, sprockets thrown outward and down
				for i in 12:
					cb.drop_nuts(bp + Vector3(0, 1.2, 4.0), 1)
					var p: Dictionary = cb.pickups[cb.pickups.size() - 1]
					p.vel = Vector3(randf_range(-2, 2), 4.0, 22.0 + randf_range(0, 6))
			elif sc == "feet":
				cb.drop_nuts(bp + Vector3(SPEED[m] * 0.25, 1.0, 0), n_drop)
			else:
				cb.drop_nuts(_base + Vector3(bp.x - _base.x + (-8.0 if still else 8.0), 0.8, 0), n_drop)
			for p in cb.pickups: if not tracked.has(p): tracked.append(p); recs.append({ p = p, ps = -1.0, d_ps = 0.0, mind = INF, mind_t = 0.0, over = false, orbit = false, done = false, out = "", cross = false, prev = p.node.global_position, hom_t = 0.0, born = t })
		for r in recs:
			if r.done: continue
			var p: Dictionary = r.p
			var alive: bool = is_instance_valid(p.node) and cb.pickups.has(p)
			var tp: Vector3 = pl.global_position + Vector3(0, 0.8, 0)
			if not alive:
				r.done = true
				r.out = "collected" if (r.get("last", tp) as Vector3).distance_to(tp) < 3.0 else "lost"
				r.t_end = t
				continue
			var pos: Vector3 = p.node.global_position
			var d := pos.distance_to(tp)
			var homing: bool = float(p.t) > float(p.get("pull", 0.5)) and (d < 10.0 * cb.magnet or float(p.t) > 2.2)
			if homing and r.ps < 0.0: r.ps = t; r.d_ps = d; r.near_ps = d < 10.0 * cb.magnet
			if homing: r.hom_t += dt
			if d < r.mind: r.mind = d; r.mind_t = t
			elif r.mind < 2.5 and d > r.mind + 1.5 and not r.over: r.over = true
			if r.hom_t > 3.0: r.orbit = true
			if walls.size() > 0:
				var wx: float = walls[0].global_position.x
				var wtop: float = walls[0].global_position.y + (walls[0].get_child(0).shape.size.y * 0.5)
				if (r.prev.x - wx) * (pos.x - wx) < 0.0 and pos.y < wtop - 0.05: r.cross = true
			r.prev = pos; r["last"] = pos
		flyers_peak = maxi(flyers_peak, (Game.hud.flyers.size() if Game.hud and "flyers" in Game.hud else 0))
		if sc == "placed":
			for e in placed_items: pass
	# result
	Game.nuts_changed.disconnect(cn)
	var coll_n := 0; var lost_n := 0; var orbit_n := 0; var over_n := 0; var cross_n := 0; var stall_n := 0
	var pulls: Array = []; var ttc: Array = []
	for r in recs:
		if r.out == "collected": coll_n += 1
		else:
			lost_n += 1
			if is_instance_valid(r.p.node) and cb.pickups.has(r.p):
				stall_n += 1
				print("[collect324]   stalled nut at %s vel %s t %.1f vs vesk %s mind %.2f" % [r.p.node.global_position - _base, r.p.vel, float(r.p.t), pl.global_position - _base, r.mind])
		if r.orbit: orbit_n += 1
		if r.over: over_n += 1
		if r.cross: cross_n += 1
		if r.ps >= 0.0:
			pulls.append(r.d_ps)
			if r.out == "collected": ttc.append(float(r.t_end) - float(r.ps))
	pulls.sort(); ttc.sort()
	var snd1: int = cb.get("nut_snd") if cb.get("nut_snd") != null else 0
	var got_gain := (Game.nuts() - n0)
	var row := ""
	if sc == "placed":
		var got := 0; var missed := []
		for e in placed_items:
			var it: Dictionary = e[2]
			if not is_instance_valid(it.node) or it.node.is_queued_for_deletion(): got += 1
			else: missed.append(e[1])
		row = "%-6s %-5s washers %d/6 taken; missed at side offsets %s" % [sc, m, got, str(missed)]
		for e in placed_items: if is_instance_valid(e[2].node): e[2].node.queue_free(); coll.items.erase(e[2])
	else:
		row = "%-6s %-5s n=%d collected=%d lost/stalled=%d/%d orbit=%d overshoot=%d wallcross=%d pull_d med=%.1f max=%.1f ttc med=%.2f max=%.2f sounds=%d hud_gain=%d(+%d ticks) flyers_peak=%d" % [
			sc, m, recs.size(), coll_n, lost_n, stall_n, orbit_n, over_n, cross_n,
			(pulls[pulls.size() / 2] if pulls.size() > 0 else -1.0), (pulls.back() if pulls.size() > 0 else -1.0),
			(ttc[ttc.size() / 2] if ttc.size() > 0 else -1.0), (ttc.back() if ttc.size() > 0 else -1.0), snd1 - snd0, got_gain, ev_nuts[0], flyers_peak]
	print("[collect324] ", row); rows.append(row)
	for w in walls: w.queue_free()
	for p in cb.pickups: if is_instance_valid(p.node): p.node.queue_free()
	cb.pickups.clear()
