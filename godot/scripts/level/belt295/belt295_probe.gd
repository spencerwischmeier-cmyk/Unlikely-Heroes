extends Node
## belt295 probe (`--belt295-probe[=out]`, with --no-title --no-cutscenes --no-bots --no-capture --save=<scratch>):
## measures what every conveyor deck in level 1 (a StaticBody3D with a constant_linear_velocity) does to Vesk and to
## things on it, per physics tick, and writes one row per test. Speeds are along the belt's own axis (its slope
## included), so 100% means carried at exactly the belt's speed.
##   scroll       the belt texture's visible speed (from its material's uv offset each tick) against the carry
##   stand        no input, from 1 m in at the upstream end until 1.5 m from the far end: carried speed (m/s, %)
##   with         running downstream: speed over ground against RUN + belt
##   against      running upstream: speed over ground against belt - RUN (negative = he makes headway)
##   drop_on      dropped from 1.2 m onto the middle: ticks from touch-down until carried at 90%, skid (m)
##   jump_off     standing, a jump with the stick at rest: mean speed in the air (% of the belt's), where he lands
##                against the take-off point, and whether he lands back on the belt
##   dash_with / dash_against   a dash along / against the belt: distance over 0.6 s against belt x 0.6 + the same
##                dash on still floor (measured first)
##   roller       a Scrap Roller set down on the belt (asleep: no target): carried speed
##   cell         a repair-cell pickup dropped on the belt: carried speed once it has settled
## `--b295-only=<index>` probes one belt; `--b295-reverse` also presses Line 2's reverse button and probes it again.
## Run it at --fixed-fps 60 and 144 (engine args, before `--`) to check frame-rate independence.

var out := "user://belt295.txt"
var rows: PackedStringArray = []
var P: CharacterBody3D
var only := -1
var fell := false
var home := Vector3.ZERO
const RUN := 8.4

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--belt295-probe="): out = a.substr(16)
		if a.begins_with("--b295-only="): only = int(a.substr(12))
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[belt295] ", s)

func _rel() -> void:
	for a in ["move_forward", "jump", "move_left", "move_right", "move_back", "dash"]: Input.action_release(a)

func _tick() -> void:
	await get_tree().physics_frame

func _ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _secs(s: float) -> void:
	await _ticks(int(s * Engine.physics_ticks_per_second))

func _run() -> void:
	while Game.player == null or Game.level == null or Game.main == null: await get_tree().physics_frame
	var f0 := Engine.get_process_frames(); var t0 := Engine.get_physics_frames()
	await _secs(3.0)
	var fr_ratio := float(Engine.get_process_frames() - f0) / maxf(1, Engine.get_physics_frames() - t0)
	P = Game.player
	Game.complete("dodger_launch"); Game.complete("junkyard")
	Game.player_fell.connect(func(): fell = true)
	Game.input_locked = false
	if Game.combat: Game.combat.max_hull = 99; Game.combat.hull = 99
	_row("fps: %.2f frames per physics tick = %.0f fps, physics %d Hz, belt295 %s" % [fr_ratio, fr_ratio * Engine.physics_ticks_per_second, Engine.physics_ticks_per_second,
		"OFF" if OS.get_cmdline_user_args().has("--no-belt295") else "on"])
	home = P.global_position
	if OS.get_cmdline_user_args().has("--b295-ends"):
		await _ends()
		return
	var own := await _flat_dash()
	_row("still-floor dash: %.2f m in 0.6 s" % own)
	var bs := _belts()
	for i in bs.size():
		if only < 0 or only == i: await _belt(i, bs[i], own)
	await _citizens(bs)
	if OS.get_cmdline_user_args().has("--b295-reverse"):
		var A := _docks_anim()
		if A:
			A.set_belt("line2", 5.0)
			await _ticks(3)
			bs = _belts()
			for i in bs.size():
				if (bs[i] as StaticBody3D).constant_linear_velocity.length() > 4.9 and (bs[i] as StaticBody3D).constant_linear_velocity.length() < 5.1:
					await _belt(i, bs[i], own, " (Line 2 reversed)")
	_row("done")
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")
	get_tree().quit()

func _docks_anim() -> Node:
	for n in get_tree().root.find_children("*", "", true, false):
		if n.has_method("set_belt") and "belts" in n: return n
	return null

func _belts() -> Array:
	var outb := []
	for b in get_tree().root.find_children("*", "StaticBody3D", true, false):
		if (b as StaticBody3D).constant_linear_velocity.length() > 0.1: outb.append(b)
	outb.sort_custom(func(a, b): return (a as Node3D).global_position.x > (b as Node3D).global_position.x)
	return outb

## the belt's frame: { c: centre of the top surface, ax: unit axis (a->b of its box x), len, w, v (its velocity), vh: unit
## direction of travel along its axis (slope included), top normal }
func _frame(b: StaticBody3D) -> Dictionary:
	var ext := Vector3(2, 0.4, 2); var off := Vector3.ZERO
	for c in b.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			ext = ((c as CollisionShape3D).shape as BoxShape3D).size; off = (c as CollisionShape3D).position
	var bas := b.global_transform.basis.orthonormalized()
	var up := bas.y
	var c := b.global_transform * (off + Vector3(0, ext.y * 0.5, 0))
	var ax := bas.x
	var v := b.constant_linear_velocity
	if v.dot(ax) < 0: ax = -ax
	return { c = c, ax = ax, len = ext.x, w = ext.z, v = v, up = up }

func _on_belt(fr: Dictionary, s: float) -> Vector3:
	return fr.c + fr.ax * s + fr.up * 0.05

func _place(p: Vector3) -> void:
	_rel(); fell = false
	P.velocity = Vector3.ZERO
	P.global_position = p
	P.respawn_pos = p

func _steer_dir(d: Vector3) -> void:
	Game.cam.yaw = atan2(d.x, d.z)
	Input.action_press("move_forward")

## along-axis speed over a window of positions (first sample dropped)
func _speed(ps: Array, ax: Vector3, hz: float) -> float:
	if ps.size() < 3: return 0.0
	return (ps[-1] - ps[0]).dot(ax) / ((ps.size() - 1) / hz)

func _scroll(b: StaticBody3D, fr: Dictionary) -> String:
	# depot belts: docks anim belts list (plane mesh, u along the belt's a->b; period len / uv1_scale.x)
	var A := _docks_anim()
	var mat: StandardMaterial3D = null; var period := 0.0; var axis := Vector3.ZERO
	if A:
		for r in A.belts:
			if r.body == b and r.mat:
				mat = r.mat; period = fr.len / maxf(0.001, (r.mat as StandardMaterial3D).uv1_scale.x); axis = (r.dir as Vector3)
	if mat == null:
		for c in b.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).material_override is StandardMaterial3D:
				var m := (c as MeshInstance3D).material_override as StandardMaterial3D
				if m.uv1_triplanar: mat = m; period = 1.0 / maxf(0.001, m.uv1_scale.x); axis = Vector3(1, 0, 0)
	if mat == null: return "scroll: no scrolling material found"
	var o0 := mat.uv1_offset.x
	var n := int(Engine.physics_ticks_per_second)
	var acc := 0.0; var prev := o0
	for i in n:
		await _tick()
		var o := mat.uv1_offset.x
		var d := o - prev
		if d > 0.5: d -= 1.0
		if d < -0.5: d += 1.0
		acc += d; prev = o
	# an offset that grows moves the pattern toward -u
	var vis := -acc * period * axis
	var along := vis.dot(fr.ax)
	return "scroll %.2f m/s along the travel direction (%.0f%% of %.2f)" % [along, 100.0 * along / fr.v.length(), fr.v.length()]

func _belt(i: int, b: StaticBody3D, own: float, tag := "") -> void:
	var fr := _frame(b)
	var hz := float(Engine.physics_ticks_per_second)
	var spd: float = fr.v.length()
	var half: float = fr.len * 0.5
	_row("== belt %d at %s, %.1f m/s, %.1f m long, slope %.0f deg%s" % [i, (fr.c as Vector3).snapped(Vector3(0.1, 0.1, 0.1)), spd, fr.len,
		rad_to_deg(asin(clampf(absf((fr.ax as Vector3).y), 0, 1))), tag])
	_row("  " + await _scroll(b, fr))
	for sg in [-1.0, 1.0]:
		var sp := get_viewport().world_3d.direct_space_state
		var hits := []
		for hh in [0.08, 0.2, 0.35, 0.6, 0.9]:
			var from: Vector3 = fr.c + fr.up * hh + fr.ax * sg * (half - 1.0)
			var q := PhysicsRayQueryParameters3D.create(from, from + fr.ax * sg * 3.0); q.exclude = [P.get_rid()]
			var h := sp.intersect_ray(q)
			if h: hits.append("%.2f m up: %s %.2f m past the end" % [hh, str((h.collider as Node).name), (h.position - fr.c).dot(fr.ax) * sg - half])
		var land: Vector3 = fr.c + fr.ax * sg * (half + 0.45) + Vector3(0, 1.5, 0)
		var q2 := PhysicsRayQueryParameters3D.create(land, land - Vector3(0, 6, 0)); q2.exclude = [P.get_rid(), b.get_rid()]
		var g := sp.intersect_ray(q2)
		var top_end: float = (fr.c + fr.ax * sg * half).y
		_row("  %s end  landing 0.45 m past it: %s; %s" % ["upstream  " if sg < 0 else "downstream", ("%+.2f m vs the belt's end (%s)" % [g.position.y - top_end, str((g.collider as Node).name)]) if g else "nothing below", ", ".join(hits) if hits.size() > 0 else "nothing in the way"])
	var A := _docks_anim()
	var parked := []
	if A:
		for r in A.riders:
			if r.belt.body == b: parked.append(r)
		var crate_v: String = (await _crate_speed(A, parked, fr, hz)) if parked.size() > 0 else ""
		if crate_v != "": _row("  crates      " + crate_v)
		for r in parked: A.riders.erase(r); (r.body as Node3D).position += Vector3(0, -200, 0)
	# stand
	_place(_on_belt(fr, -half + 1.0))
	await _ticks(4)
	var ps := []
	for k in int(hz * 4):
		await _tick()
		var s: float = (P.global_position - fr.c).dot(fr.ax)
		if s > half - 1.5 or fell: break
		if P.is_on_floor(): ps.append(P.global_position)
	var sv := _speed(ps.slice(int(hz * 0.1)), fr.ax, hz)
	_row("  stand       carried %.2f m/s of %.2f (%.0f%%) over %d ticks%s" % [sv, spd, 100.0 * sv / spd, ps.size(), "  FELL" if fell else ""])
	# with
	_place(_on_belt(fr, -half + 1.0)); await _ticks(4)
	ps = []
	_steer_dir(Vector3(fr.ax.x, 0, fr.ax.z))
	for k in int(hz * 3):
		await _tick()
		if (P.global_position - fr.c).dot(fr.ax) > half - 1.0 or fell: break
		if k > int(hz * 0.35): ps.append(P.global_position)
	_rel()
	var wv := _speed(ps, fr.ax, hz)
	_row("  with        %.2f m/s over ground (run %.1f + belt %.1f = %.1f, %.0f%%)" % [wv, RUN, spd, RUN + spd, 100.0 * wv / (RUN + spd)])
	# against
	_place(_on_belt(fr, half - 1.0)); await _ticks(4)
	ps = []
	_steer_dir(-Vector3(fr.ax.x, 0, fr.ax.z))
	var p0 := P.global_position
	for k in int(hz * 3):
		await _tick()
		if (P.global_position - fr.c).dot(fr.ax) < -half + 1.6 or fell: break
		if (P.global_position - fr.c).dot(fr.ax) > half - 0.2: break
		if k > int(hz * 0.35): ps.append(P.global_position)
		if OS.get_cmdline_user_args().has("--b295-trace") and k % 12 == 0: print("[b295-trace] against k %d pos %s rv %s floor %s wall %s" % [k, P.global_position.snapped(Vector3(0.01, 0.01, 0.01)), P.get_real_velocity().snapped(Vector3(0.01, 0.01, 0.01)), P.is_on_floor(), P.is_on_wall()])
	_rel()
	var av := _speed(ps, fr.ax, hz)
	_row("  against     %.2f m/s along the belt (belt %.1f - run %.1f = %.1f); %s" % [av, spd, RUN, spd - RUN,
		"makes headway" if av < -0.2 else ("held in place" if av < 0.2 else "carried back")])
	# drop on
	_place(_on_belt(fr, -half * 0.3) + fr.up * 1.2); await _tick()
	var touch := -1; var carried := -1; var k2 := 0
	var land_s := 0.0
	while k2 < int(hz * 2):
		await _tick(); k2 += 1
		if touch < 0 and P.is_on_floor(): touch = k2; land_s = (P.global_position - fr.c).dot(fr.ax)
		if touch >= 0 and carried < 0 and P.get_real_velocity().dot(fr.ax) > 0.9 * spd: carried = k2; break
	_row("  drop_on     touch-down tick %d, carried at 90%% after %s" % [touch, ("%d ticks (%.2f s)" % [carried - touch, (carried - touch) / hz]) if carried >= 0 else "never in 2 s"])
	# jump off (stick at rest)
	_place(_on_belt(fr, -half + 1.0)); await _secs(0.4)
	var t0 := P.global_position
	Input.action_press("jump"); await _ticks(3); Input.action_release("jump")
	var air := 0; var airp := []
	for k in int(hz * 3):
		await _tick()
		if not P.is_on_floor(): air += 1; airp.append(P.global_position)
		elif air > 3: break
	var land := P.global_position
	var hv := Vector3(fr.ax.x, 0, fr.ax.z)
	var hs: float = hv.length() * spd
	var mid := _speed(airp, hv.normalized(), hz) if airp.size() > 3 else 0.0
	var rel := land - t0
	var on_b := _over(fr, land)
	_row("  jump_off    in the air %.2f s at %.2f m/s along (%.0f%% of the belt's %.2f horizontal); landed %.2f m downstream of take-off, %s" % [air / hz, mid, 100.0 * mid / maxf(0.01, hs), hs,
		rel.dot(hv.normalized()), "on the belt" if on_b else "off the belt"])
	# dashes
	for dname in ["dash_with", "dash_against"]:
		var sgn := 1.0 if dname == "dash_with" else -1.0
		_place(_on_belt(fr, -sgn * (half - 1.0) if half > 3.0 else 0.0)); await _secs(0.3)
		Game.cam.yaw = atan2(sgn * fr.ax.x, sgn * fr.ax.z)
		Input.action_press("move_forward"); await _ticks(2)
		var d0 := P.global_position
		Input.action_press("dash"); await _ticks(2); Input.action_release("dash")
		Input.action_release("move_forward")
		await _secs(0.6)
		var dd := (P.global_position - d0).dot(hv.normalized()) * sgn
		var want := own + sgn * hs * 0.6
		_row("  %-12s %.2f m %s in 0.6 s (still-floor dash %.2f %s belt %.2f = %.2f)%s" % [dname, absf(dd), "with" if sgn > 0 else "against", own, "+" if sgn > 0 else "-", hs * 0.6, want, "  FELL" if fell else ""])
	_rel()
	await _walk_on(fr, hz)
	await _ride_off(fr, spd, hz)
	await _roller(fr, spd, hz)
	if A:
		for r in parked: A.riders.append(r); (r.body as Node3D).position += Vector3(0, 200, 0)
	await _cell(fr, spd, hz)
	P.global_position = _on_belt(fr, -half - 3.0) + Vector3(0, 30, 0)   # park him away (falls back to a checkpoint)
	await _secs(0.3)

func _crate_speed(A: Node, rs: Array, fr: Dictionary, hz: float) -> String:
	var r: Dictionary = rs[0]
	var p0: Vector3 = (r.body as Node3D).global_position
	await _ticks(int(hz * 0.5))
	var d: Vector3 = (r.body as Node3D).global_position - p0
	if d.length() > 3.0: return "wrapped while measuring"
	var v := d.dot(fr.ax) / 0.5
	return "%d ride it at %.2f m/s (%.0f%%; scripted, Vesk's tests below run with them parked)" % [rs.size(), v, 100.0 * v / (fr.v as Vector3).length()]

## let the belt carry him off its far end with no input; how far he slides on the floor after it, and how long until
## he stops (the floor is still: he should stop about as fast as from a run)
func _ride_off(fr: Dictionary, spd: float, hz: float) -> void:
	_place(_on_belt(fr, fr.len * 0.5 - 2.5)); await _ticks(4)
	var left := -1; var lp := Vector3.ZERO; var air := 0
	for k in int(hz * 4):
		await _tick()
		if fell: break
		if OS.get_cmdline_user_args().has("--b295-trace") and (P.global_position - fr.c).dot(fr.ax) > fr.len * 0.5 - 0.6 and k % 6 == 0:
			var cols := []
			for ci in P.get_slide_collision_count():
				var sc := P.get_slide_collision(ci)
				cols.append("%s n%s" % [str((sc.get_collider() as Node).name), sc.get_normal().snapped(Vector3(0.01, 0.01, 0.01))])
			print("[b295-trace] end k %d s %.3f y %.3f pv %s fn %s cols %s" % [k, (P.global_position - fr.c).dot(fr.ax), P.global_position.y, P.get_platform_velocity().snapped(Vector3(0.01, 0.01, 0.01)), P.get_floor_normal().snapped(Vector3(0.01, 0.01, 0.01)), cols])
		if OS.get_cmdline_user_args().has("--b295-trace") and k % 30 == 0: print("[b295-trace] ride_off k %d pos %s s %.2f floor %s rv %s" % [k, P.global_position.snapped(Vector3(0.01, 0.01, 0.01)), (P.global_position - fr.c).dot(fr.ax), P.is_on_floor(), P.get_real_velocity().snapped(Vector3(0.01, 0.01, 0.01))])
		if left < 0 and P.is_on_floor() and P.get_platform_velocity().length() < 0.1 and (P.global_position - fr.c).dot(fr.ax) > fr.len * 0.5 - 0.6:
			left = k; lp = P.global_position
		if left >= 0:
			if not P.is_on_floor(): air += 1
			var hv := P.get_real_velocity(); hv.y = 0
			if P.is_on_floor() and hv.length() < 0.3 and k - left > 2: break
	if left < 0: _row("  ride_off    never left the far end in 4 s%s" % ("  FELL" if fell else "")); return
	var slide := P.global_position - lp; slide.y = 0
	_row("  ride_off    handed onto the floor past the far end (%.2f m before the belt's end); went on %.2f m (%.2f s in the air) before stopping%s" % [fr.len * 0.5 - (lp - fr.c).dot(fr.ax), slide.length(), air / hz, "  FELL" if fell else ""])

## citizens: crowd walk-grid cells that lie on a belt (they could stand there, uncarried), and people seen on one
func _citizens(bs: Array) -> void:
	var frs := bs.map(func(b): return _frame(b))
	var cells := 0; var seen := 0; var samples := 0
	var per := {}
	for cr in get_tree().root.find_children("Crowd", "", true, false):
		if not ("layers" in cr) or not cr.has_method("_world"): continue
		for ly in cr.layers:
			if not ly.has("walk"): continue
			for i in (ly.walk as PackedByteArray).size():
				if ly.walk[i] == 0: continue
				var w := cr.call("_world", ly, Vector2i(i % int(ly.w), i / int(ly.w))) as Vector3
				for fi in frs.size():
					if _over(frs[fi], w): cells += 1; per["%d/%s/%s" % [fi, str(cr.get_path()).get_slice("/", 3), ly.name]] = int(per.get("%d/%s/%s" % [fi, str(cr.get_path()).get_slice("/", 3), ly.name], 0)) + 1; break
	for k in 40:
		await _secs(0.25)
		for cr in get_tree().root.find_children("Crowd", "", true, false):
			if not ("people" in cr): continue
			for p in cr.people:
				samples += 1
				for fr in frs:
					if _over(fr, p.pos): seen += 1; break
	_row("citizens: %d crowd walk cells lie on a belt %s; %d of %d person samples over 10 s stood on one" % [cells, per, seen, samples])

## from the floor 1.5 m before the upstream end, run onto the belt along its axis: does he get on? what stops him?
func _walk_on(fr: Dictionary, hz: float) -> void:
	var st: Vector3 = fr.c - fr.ax * (fr.len * 0.5 + 1.5) + Vector3(0, 1.0, 0)
	_place(st); await _secs(0.5)
	if not P.is_on_floor() or fell:
		_row("  walk_on     no floor 1.5 m before the upstream end"); return
	_steer_dir(Vector3(fr.ax.x, 0, fr.ax.z))
	var got := false; var block := ""
	for k in int(hz * 1.5):
		await _tick()
		if P.is_on_floor() and belt_under(): got = true; break
		for ci in P.get_slide_collision_count():
			var sc := P.get_slide_collision(ci)
			if sc.get_normal().y < 0.6 and block == "":
				var cn := sc.get_collider() as Node
				var par := cn.get_parent()
				block = "%s (parent %s) at %s" % [str(cn.name), str(par.name) if par else "-", sc.get_position().snapped(Vector3(0.01, 0.01, 0.01))]
				if par is MeshInstance3D: block += " mesh aabb %s" % (par as MeshInstance3D).get_aabb()
	_rel()
	_row("  walk_on     running on from the floor at the upstream end: %s%s" % ["gets on" if got else "does NOT get on", (", first wall: " + block) if block != "" else ""])

func belt_under() -> bool:
	return P.get_platform_velocity().length() > 0.1

# ---------------------------------------------------------------- where riding pickups end up (`--b295-ends`)
func _ends() -> void:
	var A := _docks_anim()
	for pass_ in 2:
		if pass_ == 1:
			if A == null: break
			A.set_belt("line2", 5.0); await _ticks(3)
		var bs := _belts()
		for i in bs.size():
			var b: StaticBody3D = bs[i]
			if pass_ == 1 and absf(b.constant_linear_velocity.length() - 5.0) > 0.1: continue
			var fr := _frame(b)
			var tag := " (Line 2 reversed)" if pass_ == 1 else ""
			_row("== belt %d at %s, %.1f m/s%s" % [i, (fr.c as Vector3).snapped(Vector3(0.1, 0.1, 0.1)), (fr.v as Vector3).length(), tag])
			for kind in ["cell", "nut"]:
				await _end_one(fr, kind)
	# long session: drop 12 cells on the yard belt and Line 1 over 6 s, count what is left 30 s later
	var cb = Game.combat
	var bs2 := _belts()
	var n0: int = cb.pickups.size()
	for k in 12:
		var fr2 := _frame(bs2[k % bs2.size()])
		cb.drop_cell(_on_belt(fr2, -fr2.len * 0.5 + 1.0) + Vector3(0, 0.3, 0))
		await _secs(0.5)
	var peak: int = cb.pickups.size() - n0
	await _secs(30.0)
	_row("long session: dropped 12 cells onto the belts; %d pickups at most, %d left 30 s later (they expire after 25 s)" % [peak, cb.pickups.size() - n0])
	_row("done")
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")
	get_tree().quit()

func _end_one(fr: Dictionary, kind: String) -> void:
	var cb = Game.combat
	# Vesk waits on still floor far away (his start spot), so nothing pulls the pickup in
	_place(home); await _ticks(3)
	var at := _on_belt(fr, -fr.len * 0.5 + 1.0) + Vector3(0, 0.3, 0)
	var n0: int = cb.pickups.size()
	if kind == "cell": cb.drop_cell(at)
	else: cb.drop_nuts(at, 1)
	if cb.pickups.size() == n0: _row("  %-5s no drop" % kind); return
	var pk: Dictionary = cb.pickups[-1]
	pk.vel = Vector3(0, -1, 0)
	var still := 0; var last := at; var minh := 1e9; var t := 0.0
	var gone := ""
	while t < 24.0:
		await _tick(); t += 1.0 / Engine.physics_ticks_per_second
		if not is_instance_valid(pk.node) or not cb.pickups.has(pk): gone = "collected by Vesk" if is_instance_valid(P) else "gone"; break
		var q: Vector3 = (pk.node as Node3D).global_position
		minh = minf(minh, q.y)
		if q.distance_to(last) < 0.002: still += 1
		else: still = 0
		last = q
		if q.y < fr.c.y - 30.0: gone = "FELL out of the level"; break
		if still > Engine.physics_ticks_per_second * 0.75: break
	var q: Vector3 = last
	var where: float = (q - fr.c).dot(fr.ax) - fr.len * 0.5
	if gone != "":
		_row("  %-5s after %.1f s: %s (last seen %.2f m past the far end, %s)" % [kind, t, gone, where, q.snapped(Vector3(0.01, 0.01, 0.01))]); return
	var sp := get_viewport().world_3d.direct_space_state
	var rq := PhysicsRayQueryParameters3D.create(q + Vector3(0, 0.3, 0), q - Vector3(0, 1.0, 0))
	var g := sp.intersect_ray(rq)
	var fl := ("%s (belt: %s)" % [str((g.collider as Node).name), "YES" if (g.collider is StaticBody3D and (g.collider as StaticBody3D).constant_linear_velocity.length() > 0.1) else "no"]) if g else "NOTHING under it"
	# can Vesk walk up and take it? start him 2.5 m back the way it came (on whatever floor is there) and steer to it
	var reach := "not tried"
	var back := q - Vector3(fr.ax.x, 0, fr.ax.z).normalized() * 2.5 + Vector3(0, 1.0, 0)
	var g2 := sp.intersect_ray(PhysicsRayQueryParameters3D.create(back, back - Vector3(0, 3.0, 0)))
	if g2:
		_place(g2.position + Vector3(0, 0.1, 0)); await _ticks(3)
		reach = "NOT reached in 4 s"
		for k in int(Engine.physics_ticks_per_second * 4):
			await _tick()
			if not cb.pickups.has(pk): reach = "Vesk walks up and takes it"; break
			var d: Vector3 = (pk.node as Node3D).global_position - P.global_position; d.y = 0
			Game.cam.yaw = atan2(d.x, d.z); Input.action_press("move_forward")
			if fell: reach = "Vesk FELL trying"; break
		_rel()
	if cb.pickups.has(pk) and is_instance_valid(pk.node): (pk.node as Node3D).global_position.y = -60.0
	_row("  %-5s stops after %.1f s at %.2f m past the far end, %s, on %s, %.2f m over the belt end; %s" % [kind, t, where, q.snapped(Vector3(0.01, 0.01, 0.01)), fl,
		q.y - (fr.c + fr.ax * fr.len * 0.5).y, reach])

func _over(fr: Dictionary, p: Vector3) -> bool:
	var d: Vector3 = p - (fr.c as Vector3)
	return absf(d.dot(fr.ax)) < fr.len * 0.5 and absf(d.dot((fr.ax as Vector3).cross(fr.up).normalized())) < fr.w * 0.5 and absf(d.dot(fr.up)) < 0.6

func _roller(fr: Dictionary, spd: float, hz: float) -> void:
	P.global_position = _on_belt(fr, 0) + Vector3(0, 40, 0)
	var r: Node3D = Game.main.spawn_bot("roller", _on_belt(fr, -fr.len * 0.5 + 1.5) + Vector3(0, 0.6, 0))
	if r == null: _row("  roller      could not spawn"); return
	await _secs(1.6)   # spawn drop / lift settles
	if not is_instance_valid(r): _row("  roller      gone"); return
	var acc := 0.0; var n := 0
	for k in int(hz * 1.5):
		await _tick()
		if not is_instance_valid(r): break
		if absf((r.global_position - fr.c).dot(fr.ax)) > fr.len * 0.5 - 1.0: break
		var cb := r as CharacterBody3D
		if cb and cb.is_on_floor(): acc += (cb.get_real_velocity() - cb.velocity).dot(fr.ax); n += 1
	var rv := acc / maxf(1, n)
	_row("  roller      carried %.2f m/s of %.2f (%.0f%%) over %d grounded ticks (real velocity minus its own)" % [rv, spd, 100.0 * rv / spd, n])
	if is_instance_valid(r): r.queue_free()

func _cell(fr: Dictionary, spd: float, hz: float) -> void:
	var cb = Game.combat
	if cb == null: return
	var n0: int = cb.pickups.size()
	cb.drop_cell(_on_belt(fr, -fr.len * 0.5 + 1.0) + Vector3(0, 0.3, 0))
	if cb.pickups.size() == n0: _row("  cell        no drop"); return
	var pk: Dictionary = cb.pickups[-1]
	pk.vel = Vector3(0, -1, 0)
	await _secs(0.25)
	var ps := []
	for k in int(hz * 1.5):
		await _tick()
		if not is_instance_valid(pk.node): break
		var q: Vector3 = (pk.node as Node3D).global_position
		if (q - fr.c).dot(fr.ax) > fr.len * 0.5 - 0.8: break
		if Vector2(pk.vel.x, pk.vel.z).length() > 6.0: break     # streaming in to Vesk (he lands nearby after the roller test)
		ps.append(q)
		if OS.get_cmdline_user_args().has("--b295-trace") and k % 6 == 0: print("[b295-trace] cell k %d s %.2f h %.3f vel %s" % [k, (q - fr.c).dot(fr.ax), (q - fr.c).dot(fr.up), (pk.vel as Vector3).snapped(Vector3(0.01, 0.01, 0.01))])
	var cv := _speed(ps, fr.ax, hz)
	_row("  cell        carried %.2f m/s of %.2f (%.0f%%)" % [cv, spd, 100.0 * cv / spd])
	if is_instance_valid(pk.node): (pk.node as Node3D).global_position.y = -60.0

## a dash on still floor near the start (the probe's spawn), stick held forward
func _flat_dash() -> float:
	_rel(); P.velocity = Vector3.ZERO
	await _secs(0.5)
	Input.action_press("move_forward"); await _ticks(2)
	var d0 := P.global_position
	Input.action_press("dash"); await _ticks(2); Input.action_release("dash")
	Input.action_release("move_forward")
	await _secs(0.6)
	var d := P.global_position - d0; d.y = 0
	return d.length()
