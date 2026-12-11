extends "res://scripts/level/open237/open237_probe.gd"
## arrive248 dev probe (`--arrive248-probe --a248-zone=<zone id>`, with --no-title --no-cutscenes --story-from=<same id>
## --save=<fresh name> --teach-log, headless): arriving in a later story area as a new player would. Every zone before it
## counts as done (story-from); when the story turns to the zone and control is free, Vesk is put where the previous zone
## ended (its goal: a fight's middle, the last switch, the reach spot, a set piece's far side), facing the way on, and t = 0. Then open237's
## walkers play it (`--o237-walk=direct|idle|wander`, `--o237-seed`), with the same log (voice, objectives, zones,
## waypoint moves, HUD cards, Teach notes, bots, stuck nudges, the lens within 0.6 m and what the boom met).
## Ends 45 s after the zone is entered (or reached / cleared, +8 s), or at `--o237-secs` (default 150).
## Prints [a248] summary lines: time to the first cue (voice / card), to the zone (enter), the longest silence before it,
## objective changes before the first bot, nudges, lens time. `--a248-list` prints the story zones and quits.
var zone := ""
var _zi := -1
var _put := false
var _t_enter := -1.0
var _t_clear := -1.0
var _t_first_cue := -1.0
var _t_bot := -1.0
var _last_cue := 0.0
var _gap := 0.0
var _obj_before_bot := 0
var _ground := Vector3.ZERO     # where Vesk last stood (a fall is logged from there)

func _ready() -> void:
	super._ready()
	secs = 150.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a248-zone="): zone = a.substr(12)
		if a.begins_with("--o237-secs="): secs = float(a.substr(12))
	Game.zone_entered.connect(func(id: String):
		if id == zone and _t_enter < 0.0 and _ctl: _t_enter = t; _done_t = minf(_done_t, t + 45.0))
	Game.zone_cleared.connect(func(id: String):
		if id == zone and _ctl:
			_t_clear = t; _done_t = minf(_done_t, t + 8.0)
			if _t_enter < 0.0: _t_enter = t)
	Game.objective_set.connect(func(_id, _tx): if _ctl and _t_bot < 0.0 and t > 0.2: _obj_before_bot += 1)
	if OS.get_cmdline_user_args().has("--a248-list"): _list.call_deferred()
	for a in OS.get_cmdline_user_args(): if a.begins_with("--a248-at="): _at.call_deferred(a.substr(10))

## `--a248-at=x,y,z;...`: every body within 1 m of each point, its shapes and sizes, its node path and meshes (then quits)
func _at(spec: String) -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 4.0): return
	var space := get_viewport().world_3d.direct_space_state
	for one in spec.split(";"):
		var f := one.split(",")
		var at := Vector3(float(f[0]), float(f[1]), float(f[2]))
		var sq := PhysicsShapeQueryParameters3D.new(); var sph := SphereShape3D.new(); sph.radius = 1.0
		sq.shape = sph; sq.transform = Transform3D(Basis(), at); sq.collision_mask = 1
		for r in space.intersect_shape(sq, 16):
			var c: Node = r.collider
			var path := ""; var n: Node = c
			for k in 5:
				if n == null: break
				path = String(n.name) + ("/" + path if path != "" else ""); n = n.get_parent()
			var sh := ""
			for ch in c.get_children():
				if ch is CollisionShape3D and (ch as CollisionShape3D).shape:
					var s: Shape3D = (ch as CollisionShape3D).shape
					if s is BoxShape3D: sh += " box %s" % (s as BoxShape3D).size
					elif s is CylinderShape3D: sh += " cyl r %.2f h %.2f" % [(s as CylinderShape3D).radius, (s as CylinderShape3D).height]
					elif s is ConcavePolygonShape3D: sh += " trimesh %d faces" % ((s as ConcavePolygonShape3D).get_faces().size() / 3)
					else: sh += " " + s.get_class()
					sh += " @%s" % (ch as Node3D).global_position.snapped(Vector3.ONE * 0.01)
			var ms := ""
			var par: Node = c.get_parent()
			if par is MeshInstance3D: ms = " parent mesh aabb %s %s" % [(par as MeshInstance3D).get_aabb(), (par as MeshInstance3D).mesh.resource_path if (par as MeshInstance3D).mesh else ""]
			print("[a248-at] %s: %s%s%s scripts %s" % [at, path, sh, ms, par.get_script().resource_path if par and par.get_script() else ""])
		var near := AABB(at - Vector3(0.5, 1.0, 0.5), Vector3(1, 2, 1))
		var stack: Array = [get_tree().root]
		while not stack.is_empty():
			var nd: Node = stack.pop_back()
			for ch in nd.get_children(): stack.append(ch)
			if nd is MeshInstance3D and (nd as MeshInstance3D).mesh:
				var gb: AABB = (nd as MeshInstance3D).global_transform * (nd as MeshInstance3D).get_aabb()
				if gb.intersects(near) and gb.size.length() < 30.0: print("[a248-at]   mesh %s aabb %s" % [nd.get_path(), gb])
			elif nd is MultiMeshInstance3D and (nd as MultiMeshInstance3D).multimesh:
				var mm := (nd as MultiMeshInstance3D).multimesh
				var xs = nd.get_meta("xforms", null)
				if mm.mesh == null: continue
				for i in mm.instance_count:
					var xf: Transform3D = (xs[i] if xs is Array and i < (xs as Array).size() else mm.get_instance_transform(i))
					var gb: AABB = (nd as Node3D).global_transform * xf * mm.mesh.get_aabb()
					if gb.intersects(near) and gb.size.length() < 30.0: print("[a248-at]   multimesh %s #%d aabb %s" % [nd.get_path(), i, gb])
	get_tree().quit()

func _list() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 4.0): return
	var st = Game.story
	if st:
		for z in st.zones: print("[a248] zone %-14s kind %-9s rect %s y %s objective %s" % [z.id, z.get("kind", "fight"), z.rect, z.get("y", 0.0), z.get("objective", "")])
	get_tree().quit()

func _cue() -> void:
	if not _ctl: return
	if _t_first_cue < 0.0: _t_first_cue = t
	if _t_enter < 0.0: _gap = maxf(_gap, t - _last_cue)
	_last_cue = t

## a voice line or a HUD card / toast / Teach note (the log's own "voice" and "hud" events) is a cue
func _ev(kind: String, s: String) -> void:
	if kind == "voice" and (s.contains(" intro_") or s.contains(" cs_")): return     # (--no-cutscenes: a skipped cutscene's own lines)
	if kind == "fall": s = "off %s" % _ground.snapped(Vector3.ONE * 0.1)
	super._ev(kind, s)
	if kind == "voice" or kind == "hud": _cue()

## where the previous zone ended: its goal (a fight's middle at its height, the last switch, the reach spot) on the floor
func _prev_end() -> Variant:
	var st = Game.story
	if st == null or _zi <= 0: return null
	var z: Dictionary = st.zones[_zi - 1]
	var c: Vector2 = (z.rect as Rect2).get_center()
	var p := Vector3(c.x, float(z.get("y", 0.0)), c.y)
	var sw: Array = z.get("switches", [])
	if not sw.is_empty(): p = sw[sw.size() - 1].pos
	if z.get("kind", "") == "setpiece":
		# a set piece (a gangway run, a lift ride, the rail down) ends on its far side: the point of its area nearest the next zone
		var n: Vector2 = (st.zones[_zi].rect as Rect2).get_center()
		var r2: Rect2 = z.rect
		p = Vector3(clampf(n.x, r2.position.x + 0.5, r2.end.x - 0.5), p.y, clampf(n.y, r2.position.y + 0.5, r2.end.y - 0.5))
	var space := (Game.player as Node3D).get_world_3d().direct_space_state
	for r in [0.0, 2.0, 4.0, 6.0]:
		for k in 8:
			var o: Vector3 = Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * float(r)
			var q := PhysicsRayQueryParameters3D.create(p + o + Vector3(0, 3, 0), p + o - Vector3(0, 4, 0)); q.collision_mask = 1
			var h := space.intersect_ray(q)
			if h and (h.normal as Vector3).y > 0.8: return (h.position as Vector3) + Vector3(0, 0.1, 0)
			if r == 0.0: break
	return p + Vector3(0, 0.1, 0)

func _process(dt: float) -> void:
	var pl: Node3D = Game.player
	if not _ctl and pl and zone != "" and Game.story and not Game.input_locked and not _cut:
		var st = Game.story
		if _zi < 0:
			for i in st.zones.size(): if st.zones[i].id == zone: _zi = i
		if _zi >= 0 and int(st.index) == _zi and not _put:
			_put = true
			var e = _prev_end()
			if e is Vector3:
				pl.global_position = e
				pl.set("respawn_pos", e)     # (as if the last checkpoint was the previous area's: a fall puts him back here)
				if pl is CharacterBody3D: (pl as CharacterBody3D).velocity = Vector3.ZERO
				var wf: Node = Game.main.get_node_or_null("Wayfinding") if Game.main else null
				var tg = wf.target() if wf else null
				if tg is Vector3: Game.cam.yaw = atan2((tg as Vector3).x - e.x, (tg as Vector3).z - e.z)
			return
		if not _put: return
	if _ctl and _t_bot < 0.0 and not _bots(pl, 30.0).is_empty(): _t_bot = t
	if pl.get("grounded") == true: _ground = pl.global_position
	super._process(dt)
	if _ctl: _edge(dt, pl)

## a new player jumps a gap: running at an edge with no floor within 2.5 m below, a held jump, then a second press (double
## jump / glide) on the way down. (open237's walker only hops when blocked: here it ran off the viaduct's broken end.)
var _edge_t := -1.0
func _edge(dt: float, pl: Node3D) -> void:
	if _edge_t >= 0.0:
		_edge_t += dt
		_hold("jump", _edge_t < 0.4 or (_edge_t > 0.55 and _edge_t < 1.0))
		if _edge_t > 1.0: _edge_t = -1.0
		return
	if Game.input_locked or _cut or pl.get("grounded") != true or not Input.is_action_pressed("move_forward"): return
	var v := Vector3((pl as CharacterBody3D).velocity.x, 0, (pl as CharacterBody3D).velocity.z)
	if v.length() < 3.0: return
	var space := pl.get_world_3d().direct_space_state
	var ex: Array[RID] = [(pl as CollisionObject3D).get_rid()]
	var ahead := pl.global_position + v.normalized() * 1.1
	var q := PhysicsRayQueryParameters3D.create(ahead + Vector3(0, 0.5, 0), ahead - Vector3(0, 2.5, 0)); q.collision_mask = 1; q.exclude = ex
	if not space.intersect_ray(q).is_empty(): return
	# only a gap with floor across it (3-7 m on, near this height): at a plain edge a player stops, he doesn't leap off
	for d in [3.0, 4.0, 5.0, 6.0, 7.0]:
		var a2: Vector3 = pl.global_position + v.normalized() * float(d)
		var q2 := PhysicsRayQueryParameters3D.create(a2 + Vector3(0, 2.0, 0), a2 - Vector3(0, 1.5, 0)); q2.collision_mask = 1; q2.exclude = ex
		if not space.intersect_ray(q2).is_empty(): _edge_t = 0.0; return

func _report() -> void:
	if _t_enter < 0.0: _gap = maxf(_gap, t - _last_cue)
	print("[a248] zone %s mode %s seed %d  first cue %s, enter %s, clear %s, longest silence before enter %.1f s, objective changes before first bot %d, first bot %s, nudges %d, falls %d, lens<0.6 m %.2f s (closest %.2f m)" % [
		zone, mode, _rng.seed, _f(_t_first_cue), _f(_t_enter), _f(_t_clear), _gap, _obj_before_bot, _f(_t_bot), stats.stuck, stats.falls, _cam_close_t, _cam_min])
	super._report()

func _f(v: float) -> String:
	return "%.1f s" % v if v >= 0.0 else "-"
