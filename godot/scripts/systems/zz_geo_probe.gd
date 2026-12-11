extends Node
## Level collision and fall QA (geo23). Two tools, both off unless asked for:
##   --geo-log    passive, in any run (the zone autoplayer, --story-auto): prints every drop of 2.5 m or more
##                (where Vesk left the floor, where he came down, whether he had jumped, dashed or was just hit),
##                every fall off the world (with where he left the floor, not where he was mid-air), every stall
##                (stick held, standing on the floor, under 0.6 m/s for 0.8 s: something unseen is in the way)
##                and every bot that ends up off the floor (no floor under it 2.5 s after it appeared, or 3 m+
##                below the floor under where it appeared, without being knocked off a ledge). A summary at exit.
##   --geo-probe  active sweep, run with --no-bots --no-capture --no-batch (the batcher's merged meshes would hide
##                invisible walls): Vesk is set down on a grid over every story zone's fight floor and runs 0.6 s
##                in 8 directions with his real controller (scripted input, the game sped up). Per zone it prints
##                the runs that go off the deck (and the spot he left it; a drop of under 4 m onto a floor counts
##                as caught, listed apart), lip snags (stopped dead by something
##                under 0.45 m high that the step-up should take) and invisible walls (stopped where no visible
##                geometry is), then a ranked list.
##                --gp-islands: every named island / deck as well (ids island:<name>: route decks, bridges and
##                the sky routes' stations are islands too)  --gp-no-zones: islands only
##                --gp-zones=a,b (zone ids)  --gp-step=<grid metres, default 3>  --gp-ts=<speed-up, default 8>
##                --gp-shard=i/n: every n-th area from the i-th, to split a sweep over processes
##                --gp-full: no pre-screen (runs whose path is plainly clear are skipped otherwise; see _clear)
##                --gp-move=run,jump,double,airdash (rails31; default run): what each run does besides holding the
##                stick: jump at once (held), jump then the jetpack double jump at its peak, or jump then an air
##                dash. Jump runs last 1.2 s. An OFF line says "from a rail top" when the floor he last stood on
##                was 0.7 m or more above the zone floor (a railing's top bar; railtop count in the zone line)
##   --gp-one=x,y,z,yaw_deg[,s]  one run from that spot with a frame-by-frame trace
##   --gp-cam=px,py,pz,tx,ty,tz  (with --shot, windowed) a fixed camera at p looking at t, for before/after stills
##   --gp-gates   checks geo23's boom bars (level/rail_bar.gd): down while their rail is locked, up once it
##                unlocks; the plaza lift gate up only while the cargo lift is at its plaza stop
##   godot --headless --path . -- --no-title --no-bots --no-capture --no-cutscenes --no-batch --geo-probe

static var _args := OS.get_cmdline_user_args()
## the game's own physics rate; the probe runs faster than real time by raising the tick rate together with
## time_scale, so each step is still 1/BASE_HZ of game time (geo26: time_scale alone made every step 8x as long,
## so a "0.6 s" run was really 4.8 s of running: the junkyard's "thrown 35 m" cases were plain runs off the far
## end of the hull-dock causeway, and steps of 1/15 s could slip past lips and rails a real frame would not)
static var BASE_HZ := int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 120))
static func _speed(ts: float) -> void:
	Engine.time_scale = ts
	Engine.physics_ticks_per_second = roundi(BASE_HZ * ts)
	Engine.max_physics_steps_per_frame = maxi(8, ceili(ts * 6.0))
static func _dt() -> float: return 1.0 / BASE_HZ
var log_on := _args.has("--geo-log")
var probe_on := _args.has("--geo-probe")

# ---- passive log ----
var t := 0.0
var air := false
var air_from := Vector3.ZERO
var air_jumped := false
var air_dash := false
var air_hit := false
var last_ground := Vector3.ZERO
var hurt_t := -9.0
var stall_t := 0.0
var drops := 0
var falls := 0
var stalls := 0
var bot_off := 0
var bots := {}         # instance id -> [node, spawn pos, t0, reported]

func _ready() -> void:
	for a in _args: if a.begins_with("--gp-cam="): _cam.call_deferred(a.substr(9))
	if _args.has("--gp-gates"): _gates.call_deferred(); return
	for a in _args: if a.begins_with("--gp-one="): _one.call_deferred(a.substr(9)); return
	if probe_on: _probe.call_deferred(); return
	if not log_on: set_physics_process(false); return
	Game.player_hurt.connect(func(_h): hurt_t = t)
	Game.player_fell.connect(_on_fell)
	get_tree().node_added.connect(_on_node)
	get_tree().root.tree_exiting.connect(_summary)

func _summary() -> void:
	print("[geo-log] summary drops %d falls %d stalls %d bots_off_floor %d" % [drops, falls, stalls, bot_off])

func _on_node(n: Node) -> void:
	if n is CharacterBody3D and n != Game.player:
		(func():
			if is_instance_valid(n) and n.is_inside_tree() and n.is_in_group("bots"):
				var sp := (n as Node3D).global_position
				var fl := _ray_floor(sp + Vector3(0, 0.4, 0), 40.0, [(n as CollisionObject3D).get_rid()])
				bots[n.get_instance_id()] = [n, fl.position if fl else sp - Vector3(0, 40, 0), t, false]).call_deferred()

func _on_fell() -> void:
	falls += 1
	print("[geo-log] FALL off the world: left the floor at %s (jumped %s dash %s hit %s) t=%.1f" % [air_from.snapped(Vector3.ONE * 0.1), air_jumped, air_dash, air_hit, t])
	air = false

func _ray_floor(from: Vector3, down: float, excl: Array, mask := 1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, down, 0))
	q.collision_mask = mask; q.exclude = excl
	return get_viewport().get_world_3d().direct_space_state.intersect_ray(q)

func _physics_process(dt: float) -> void:
	t += dt
	var p: CharacterBody3D = Game.player
	if p == null or not p.is_inside_tree(): return
	var pos := p.global_position
	var gr: bool = p.grounded or p.is_on_floor()
	var busy: bool = p.riding or p.swing_hook != null or p.get("vault_dur") > 0.0
	if gr and not busy:
		if air:
			var d := air_from.y - pos.y
			if d >= 2.5:
				drops += 1
				print("[geo-log] DROP %.1f m: left the floor at %s, landed at %s (jumped %s dash %s hit %s) t=%.1f" % [d, air_from.snapped(Vector3.ONE * 0.1), pos.snapped(Vector3.ONE * 0.1), air_jumped, air_dash, air_hit, t])
			air = false
		last_ground = pos
		# stall: pushing the stick, on the floor, not getting anywhere
		var wish: Vector3 = p.wish_dir()
		var hs := Vector2(p.velocity.x, p.velocity.z).length()
		if wish.length() > 4.0 and hs < 0.6 and not Game.input_locked and p.get("slam") == 0:
			stall_t += dt
			if stall_t >= 0.8 and stall_t - dt < 0.8:
				stalls += 1
				var what := "nothing (no wall contact)"
				var best_n := 2.0
				for ci in p.get_slide_collision_count():
					var col := p.get_slide_collision(ci)
					if col.get_collider() and col.get_normal().y < best_n and col.get_normal().y < 0.7:
						best_n = col.get_normal().y
						what = "%s (contact %.2f m up, %s)" % [_name_of(col.get_collider()), col.get_position().y - pos.y, "seen" if vis.is_empty() or _visible_at(col.get_position()) else "nothing visible there"]
				print("[geo-log] STALL at %s pushing %s against %s t=%.1f" % [pos.snapped(Vector3.ONE * 0.1), wish.normalized().snapped(Vector3.ONE * 0.1), what, t])
		else: stall_t = 0.0
	elif not gr and not air and not busy:
		air = true; air_from = last_ground if last_ground != Vector3.ZERO else pos
		air_jumped = p.velocity.y > 2.0; air_dash = p.dash_t > 0.0; air_hit = t - hurt_t < 0.6
	elif busy: air = false; last_ground = pos
	if Engine.get_physics_frames() % 15 == 0: _check_bots(p)

## a readable name for a collider: its own name, or its parent's when it is an anonymous body
func _name_of(o: Object) -> String:
	var n := o as Node
	if n == null: return "?"
	var nm := String(n.name)
	if nm.begins_with("@") and n.get_parent(): nm = String(n.get_parent().name) + "/" + nm
	var cs := n.get_child(0) as CollisionShape3D if n.get_child_count() > 0 else null
	if cs and cs.shape is BoxShape3D: nm += " box %s" % (cs.shape as BoxShape3D).size.snapped(Vector3.ONE * 0.01)
	elif cs and cs.shape: nm += " " + cs.shape.get_class()
	if n is Node3D: nm += " at %s" % (n as Node3D).global_position.snapped(Vector3.ONE * 0.1)
	return nm

func _check_bots(p: Node) -> void:
	for id in bots.keys():
		var e: Array = bots[id]
		if not is_instance_valid(e[0]) or not (e[0] as Node).is_inside_tree() or e[0].get("dead"):
			bots.erase(id); continue
		var b: Node3D = e[0]
		if e[3] or b.get("flier") or t - e[2] < 2.5: continue
		var bp := b.global_position
		var why := ""
		if bp.y < (e[1] as Vector3).y - 3.0 and b.get("ledge_pos") == Vector3.INF: why = "3 m+ below the floor it appeared over"
		elif _ray_floor(bp + Vector3(0, 0.4, 0), 3.0, [b.get_rid(), p.get_rid()], (b as CollisionObject3D).collision_mask).is_empty(): why = "no floor under it"
		if why != "":
			e[3] = true; bot_off += 1
			print("[geo-log] BOT OFF FLOOR %s %s at %s (floor under its spawn %s) t=%.1f" % [b.name, why, bp.snapped(Vector3.ONE * 0.1), (e[1] as Vector3).snapped(Vector3.ONE * 0.1), t])

func _cam(spec: String) -> void:
	var v := spec.split_floats(",")
	await _frames(20)
	var c := Camera3D.new(); c.fov = 55; c.far = 900
	get_tree().current_scene.add_child(c)
	c.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]))
	while true:
		c.make_current()
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _gates() -> void:
	set_physics_process(false)
	await _frames(240)
	while Game.level == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var L: Node = Game.level
	var bars := L.find_children("*", "Node3D", false, false).filter(func(n): return n.get("arm") != null and n.has_method("_player_in_line"))
	var st := func() -> String:
		return ", ".join(bars.map(func(b): return "%s %s" % [b.name, "up" if b.body.disabled else "down"]))
	print("[geo-gates] start: ", st.call())
	for b in bars: if b.rail >= 0: L.set_rail_locked(b.rail, false)
	await _frames(60)
	print("[geo-gates] rails unlocked: ", st.call())
	for b in bars: if b.rail >= 0: L.set_rail_locked(b.rail, true)
	await _frames(60)
	print("[geo-gates] locked again: ", st.call())
	L.power("cargo_lift")
	# lift gates (bars with a mover): up only while their lift is at the stop
	var lgs := bars.filter(func(b): return b.mover != null)
	if not lgs.is_empty():
		_speed(4.0)
		var ups := {}; var bad := {}
		for lg in lgs: ups[lg] = 0; bad[lg] = 0
		var tt := 0.0
		while tt < 32.0:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
			tt += _dt()
			for lg in lgs:
				# where the lift's collider is this step (its node position trails by a step: see rail_bar.lift_pos)
				var lm: Dictionary = {}
				for m in L.movers: if m.body == lg.mover: lm = m
				var lp := (lm.a as Vector3).lerp(lm.b, 0.5 - 0.5 * cos(lm.t / lm.period * TAU))
				if lg.mover.get_parent() is Node3D: lp = (lg.mover.get_parent() as Node3D).to_global(lp)
				var near: bool = lp.distance_to(lg.dock) <= lg.open_r
				if lg.body.disabled: ups[lg] += 1
				if lg.body.disabled != near and not lg._player_in_line(): bad[lg] += 1
		_speed(1.0)
		for lg in lgs: print("[geo-gates] %s over 32 s of lift cycles: up %.1f s, mismatched frames %d" % [lg.name, ups[lg] * _dt(), bad[lg]])
	print("[geo-gates] done")
	get_tree().quit()

## --gp-one=x,y,z,yaw_deg[,seconds]: one probe run from that spot with a frame-by-frame trace (position,
## velocity, state, what he touches), to see what threw him
func _one(spec: String) -> void:
	set_physics_process(false)
	var v := spec.split_floats(",")
	await _frames(240)
	while Game.player == null or Game.cam == null or Game.level == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	await _frames(30)
	var L: Node = Game.level
	for g in L.gates.keys(): L.open_gate(g)
	var p: CharacterBody3D = Game.player
	var yaw := deg_to_rad(v[3]); var dur := v[4] if v.size() > 4 else 1.2
	p.velocity = Vector3.ZERO; p.global_position = Vector3(v[0], v[1] + 0.05, v[2]); p.face_yaw = yaw; Game.cam.yaw = yaw
	await _frames(3)
	for a in _args: if a.begins_with("--gp-ts="): _speed(float(a.substr(8)))
	Input.action_press("move_forward")
	var tt := 0.0
	while tt < dur:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		tt += _dt()
		var cols: Array = []
		for ci in p.get_slide_collision_count():
			var c := p.get_slide_collision(ci)
			if c.get_collider(): cols.append("%s n%s" % [_name_of(c.get_collider()), c.get_normal().snapped(Vector3.ONE * 0.1)])
		print("[gp-one] t %.3f pos %s vel %s gr %s ride %s hook %s dash %.2f ledge %.2f vault %s %s" % [tt, p.global_position.snapped(Vector3.ONE * 0.01), p.velocity.snapped(Vector3.ONE * 0.1), p.grounded, p.riding, p.swing_hook, p.dash_t, p.ledge_t, p.get("vault_dur"), cols])
	_release()
	print("[gp-one] done")
	get_tree().quit()

# ---- active sweep ----
const DIRS := 8
const RUN_T := 0.6
var moves: Array = ["run"]
var tot_off := 0; var tot_void := 0; var tot_rail := 0
var fell_n := 0
var vis: Array = []     # [AABB] of visible geometry (small pieces; huge ones say nothing)

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _probe() -> void:
	set_physics_process(false)
	Game.player_fell.connect(func(): fell_n += 1)
	await _frames(240)
	while Game.player == null or Game.cam == null or Game.level == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	await _frames(30)
	var L: Node = Game.level
	for g in L.gates.keys(): L.open_gate(g)
	_collect_vis(L)
	var step := 3.0; var ts := 8.0; var only: Array = []
	for a in _args:
		if a.begins_with("--gp-step="): step = float(a.substr(10))
		elif a.begins_with("--gp-ts="): ts = float(a.substr(8))
		elif a.begins_with("--gp-zones="): only = Array(a.substr(11).split(","))
		elif a.begins_with("--gp-move="): moves = Array(a.substr(10).split(","))
	_speed(ts)
	var p: CharacterBody3D = Game.player
	var rank: Array = []
	var seen := {}
	var t_start := Time.get_ticks_msec()
	var areas: Array = Game.level.zones.duplicate()
	# --gp-islands: every named island and deck too (piers, routes' landings, perches), at its own height
	if _args.has("--gp-islands"):
		for nm in L.islands.keys():
			areas.append({ id = "island:" + nm, rect = L.islands[nm], y = float(L.heights.get(nm, 0.0)) })
	# --gp-shard=i/n: this process takes every n-th area from the i-th (0-based), so a sweep can be split
	# over several processes; --gp-no-zones: islands only
	var shard := [0, 1]
	for a in _args: if a.begins_with("--gp-shard="): shard = Array(a.substr(11).split("/")).map(func(x): return int(x))
	if _args.has("--gp-no-zones"): areas = areas.filter(func(z): return str(z.id).begins_with("island:"))
	var ai := -1
	for z in areas:
		if not z.has("rect") or seen.has(z.id): continue
		if not only.is_empty() and not only.has(z.id): continue
		if z.get("kind", "") in ["reach", "setpiece"] and only.is_empty(): continue
		seen[z.id] = true
		var rk := str(z.rect) + str(z.get("y", 0.0)) + str(str(z.id).begins_with("island:"))
		if seen.has(rk): continue
		seen[rk] = true
		ai += 1
		if ai % shard[1] != shard[0]: continue
		var r: Rect2 = (z.rect as Rect2).grow(-0.8)
		var zy := float(z.get("y", 0.0))
		var pts: Array = []
		var nx := maxi(1, int(r.size.x / step)); var nz := maxi(1, int(r.size.y / step))
		for ix in nx + 1:
			for iz in nz + 1:
				var x := r.position.x + r.size.x * (float(ix) / nx); var zz := r.position.y + r.size.y * (float(iz) / nz)
				# islands: route decks can slope (a bridge's ends are at its neighbours' heights), so take the
				# deck anywhere 3 m either side of its nominal height
				var tol := 3.0 if str(z.id).begins_with("island:") else 0.8
				var h := _ray_floor(Vector3(x, zy + tol + 1.8, zz), tol * 2.0 + 1.8, [p.get_rid()])
				# the zone's floor or a step on it (raised beds, pallets), not the top of a hedge or railing
				if h.is_empty() or h.normal.y < 0.7 or absf(h.position.y - zy) > tol: continue
				# room to stand
				var qs := PhysicsShapeQueryParameters3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.4; cap.height = 1.7
				qs.shape = cap; qs.transform = Transform3D(Basis(), h.position + Vector3(0, 0.95, 0)); qs.exclude = [p.get_rid()]; qs.collision_mask = 1
				if not p.get_world_3d().direct_space_state.intersect_shape(qs, 1).is_empty(): continue
				pts.append(h.position)
		var scr0 := screened
		var offs: Array = []; var snags: Array = []; var walls: Array = []; var caught: Array = []
		for sp: Vector3 in pts:
			for k in DIRS:
				for mv in moves:
					var yaw := TAU * k / DIRS
					var res: Dictionary = await _run(p, sp, yaw, mv)
					match res.kind:
						"off": offs.append(res)
						"snag": snags.append(res)
						"wall": walls.append(res)
						"caught": caught.append(res)
		var nvoid := offs.filter(func(o): return o.lost).size()
		var nrail := offs.filter(func(o): return o.get("railtop", false)).size()
		print("[geo-probe] zone %s y %.1f: %d spots, %d runs (%d screened clear, %d s so far): off the deck %d (%d into the void, %d from a rail top), lip snags %d, invisible walls %d (dropped onto a floor under 4 m down %d)" % [z.id, zy, pts.size(), pts.size() * DIRS * moves.size(), screened - scr0, (Time.get_ticks_msec() - t_start) / 1000, offs.size(), nvoid, nrail, snags.size(), walls.size(), caught.size()])
		for e in _cluster(offs): print("[geo-probe]   OFF   %s x%d (%s) e.g. from %s" % [e.at, e.n, ("off the world" if e.drop > 90.0 else "still falling after 4 s, %.0f m down" % e.drop) if e.lost else "landed %.1f m down" % e.drop, str(e.from) + (" (%d from a rail top)" % e.rt if e.rt > 0 else "")])
		for e in _cluster(caught): print("[geo-probe]   CAUGHT %s x%d (drop %.1f m)" % [e.at, e.n, e.drop])
		for e in _cluster(snags): print("[geo-probe]   SNAG  %s x%d (lip %.2f m, %s)" % [e.at, e.n, e.h, e.what])
		for e in _cluster(walls): print("[geo-probe]   WALL  %s x%d (%s, contact %.2f m up)" % [e.at, e.n, e.what, e.h])
		rank.append([z.id, offs.size(), snags.size(), walls.size(), pts.size() * DIRS * moves.size()])
		tot_off += offs.size(); tot_void += nvoid; tot_rail += nrail
	_speed(1.0)
	rank.sort_custom(func(a, b): return a[1] + a[2] + a[3] > b[1] + b[2] + b[3])
	print("[geo-probe] ---- ranked (zone: off / snag / wall of runs) ----")
	for e in rank: print("[geo-probe] %-14s off %3d  snag %3d  wall %3d  of %d" % e)
	print("[geo-probe] TOTAL off %d (void %d, from a rail top %d) moves %s" % [tot_off, tot_void, tot_rail, ",".join(moves)])
	print("[geo-probe] runs that ended under 1 m from the start with nothing reported (a visible wall, or a stuck Vesk): %d, waits for a locked input: %d" % [dead_runs, locked_waits])
	print("[geo-probe] done")
	get_tree().quit()

func _collect_vis(L: Node) -> void:
	for g in L.get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree() or gi is Label3D: continue
		if gi is MultiMeshInstance3D:
			var mm: MultiMesh = (gi as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null: continue
			var ma := mm.mesh.get_aabb()
			for i in mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count:
				vis.append(gi.global_transform * mm.get_instance_transform(i) * ma)
		else:
			var ab := gi.global_transform * gi.get_aabb()
			if ab.size.length() < 400.0: vis.append(ab)

## something visible at the contact or in the column above it up to handrail height (railings are open
## between their posts and top bar)
func _visible_at(at: Vector3) -> bool:
	for ab: AABB in vis:
		var g := ab.grow(0.3)
		for k in 4:
			if g.has_point(at + Vector3(0, 0.25 * k, 0)): return true
	return false

func _release() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "jump", "dash"]: Input.action_release(a)

## geo26 pre-screen: a run whose whole path is plainly clear (his capsule swept along it touches nothing, and
## flat static floor at the start's height all the way) can only end "clean", so it is not run. Anything
## else (an edge, a lip, a post, a moving floor, a slope) gets the real run. --gp-full runs every one.
## Areas (pads, triggers) are not looked at: nothing on a fight floor changes his velocity from an Area3D.
var _full := _args.has("--gp-full")
var screened := 0
var locked_waits := 0
var dead_runs := 0      # runs that went nowhere with nothing in the way (should stay 0)
func _clear(p: CharacterBody3D, sp: Vector3, fwd: Vector3, run_t := RUN_T) -> bool:
	if _full: return false
	var ss := p.get_world_3d().direct_space_state
	var reach := 8.6 * run_t * (1.8 if run_t > RUN_T else 1.0) + 0.9
	var q := PhysicsShapeQueryParameters3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.42; cap.height = 1.7
	q.shape = cap; q.transform = Transform3D(Basis(), sp + Vector3(0, 0.85 + 0.05, 0)); q.exclude = [p.get_rid()]
	q.collision_mask = p.collision_mask; q.motion = fwd * reach
	var m := ss.cast_motion(q)
	if m.is_empty() or m[0] < 1.0: return false
	var d := 0.0
	while d <= reach:
		var h := _ray_floor(sp + fwd * d + Vector3(0, 0.5, 0), 1.0, [p.get_rid()], p.collision_mask)
		if h.is_empty() or h.normal.y < 0.97 or absf(h.position.y - sp.y) > 0.06 or not (h.collider is StaticBody3D) or h.collider is AnimatableBody3D: return false
		d += 0.35
	return true

## one run: set down at sp facing yaw, stick forward RUN_T seconds
func _run(p: CharacterBody3D, sp: Vector3, yaw: float, mv := "run") -> Dictionary:
	var run_t := RUN_T if mv == "run" else 1.2
	if _clear(p, sp, Vector3(sin(yaw), 0, cos(yaw)), run_t): screened += 1; return { kind = "" }
	_release()
	# keep him fit to run: every fall off the world costs a hull cell, and after a handful he was knocked out
	# (input locked through the fade), so every run after that went nowhere and read as clean
	if p.combat and p.combat.hull < p.combat.max_hull: p.combat.hull = p.combat.max_hull; p.combat.invuln = 0.0
	if Game.input_locked:
		locked_waits += 1
		var w0 := 0
		while Game.input_locked and w0 < 600: await get_tree().physics_frame; w0 += 1
	p.riding = false; p.swing_hook = null; p.velocity = Vector3.ZERO
	p.global_position = sp + Vector3(0, 0.05, 0); p.respawn_pos = sp + Vector3(0, 0.1, 0)
	p.face_yaw = yaw; Game.cam.yaw = yaw
	await _frames(3)
	var y0 := p.global_position.y
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	Input.action_press("move_forward")
	if mv != "run": Input.action_press("jump")
	var tt := 0.0; var slow := 0.0; var f0 := fell_n
	var last_gr := p.global_position
	var out := { kind = "" }
	var step := 0
	while tt < run_t:
		await get_tree().physics_frame
		tt += _dt()
		var pos := p.global_position
		if mv != "run":
			if step == 0 and tt > 0.12: Input.action_release("jump"); step = 1
			elif step == 1 and tt > 0.32 and not p.grounded:
				if mv == "double": Input.action_press("jump")
				elif mv == "airdash": Input.action_press("dash")
				step = 2
			elif step == 2 and tt > 0.45: Input.action_release("jump"); Input.action_release("dash"); step = 3
		if p.riding or p.swing_hook != null: out = { kind = "rail" }; break
		if p.grounded: last_gr = pos
		if pos.y < y0 - 1.6 and out.kind == "":
			out = { kind = "off", at = last_gr, from = sp, drop = y0 - pos.y, railtop = last_gr.y > y0 + 0.7 }
		if out.kind == "off": continue    # keep the stick held to the end of the run, then see where he settles
		if mv != "run": continue          # jump runs: only falls count
		if tt < 0.2 or not p.grounded: continue
		var along := Vector2(p.velocity.x, p.velocity.z).dot(Vector2(fwd.x, fwd.z))
		if along < 1.5: slow += _dt()
		else: slow = 0.0
		if slow >= 0.12:
			var col := p.get_last_slide_collision()
			if col == null or col.get_collider() == null: break
			var c := col.get_position(); var h := c.y - pos.y
			var nm: String = _name_of(col.get_collider())
			if col.get_normal().y > 0.5: break
			# how high is the thing in the way? (ray down just past the contact)
			var top := _ray_floor(c + fwd * 0.12 + Vector3(0, 2.2, 0), 2.6, [p.get_rid()])
			var th: float = top.position.y - pos.y if not top.is_empty() else 9.0
			if th > 0.04 and th < 0.45: out = { kind = "snag", at = pos, h = th, what = nm }
			elif not _visible_at(c): out = { kind = "wall", at = pos, h = h, what = nm }
			break
	_release()
	if out.kind == "" and Vector2(p.global_position.x - sp.x, p.global_position.z - sp.z).length() < 1.0: dead_runs += 1
	if out.kind == "off":
		var w := 0.0
		while w < 4.0 and fell_n == f0 and p.global_position.y > y0 - 30.0 and not (p.grounded and w > 0.1):
			await get_tree().physics_frame
			w += _dt()
		out.drop = y0 - p.global_position.y
		# landed on some floor below (a lower tier, a route) or gone (off the world / still falling)
		out.lost = fell_n != f0 or not p.grounded
		if fell_n != f0: out.drop = 99.0
		if out.drop < 4.0 and p.grounded and fell_n == f0: out.kind = "caught"; out.at = p.global_position
	if out.kind in ["off", "caught", "rail"]:
		p.riding = false; p.swing_hook = null
		p.global_position = sp + Vector3(0, 0.1, 0); p.velocity = Vector3.ZERO
		await _frames(2)
	return out

## group findings within 1.5 m of each other
func _cluster(list: Array) -> Array:
	var out: Array = []
	for r in list:
		var a: Vector3 = r.at
		var hit := false
		for e in out:
			if (e.at as Vector3).distance_to(a) < 1.5: e.n += 1; e.rt += 1 if r.get("railtop", false) else 0; hit = true; break
		if not hit:
			var e := { at = a.snapped(Vector3.ONE * 0.1), n = 1, rt = 0, drop = r.get("drop", 0.0), h = r.get("h", 0.0), what = r.get("what", ""), lost = r.get("lost", false), from = (r.get("from", Vector3.ZERO) as Vector3).snapped(Vector3.ONE * 0.1) }
			if r.get("railtop", false): e.rt = 1
			out.append(e)
	out.sort_custom(func(a, b): return a.n > b.n)
	return out
