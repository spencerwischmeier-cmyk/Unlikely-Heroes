extends "res://scripts/level/arrive248/arrive248_probe.gd"
## lost279 dev probe (`--lost279-probe --a248-zone=<zone id> --o237-walk=<mode>`, with --no-title --no-cutscenes
## --story-from=<same id> --save=<fresh name> --teach-log, headless): a player who gets lost on the way into a story area.
## arrive248 puts Vesk where the previous area ended, facing on (t = 0). Then one of these walkers plays:
##   wrongway   heads straight away from the way on for 18-28 s (turning off edges), then stands, looks round and
##              ambles about at random: lost, not going anywhere in particular
##   backtrack  heads back the way he came (the previous area's middle) and mills about there
##   circle     circles a landmark 10 m off to the side of the way on, round and round (keeps moving: never idle)
##   explore    not lost: goes after the washers and pages within 45 m one by one, stops to look at each
## The lost walkers notice help the way a player would: the HUD marker, a LOST? card (then they press Ping), Dodger's
## glance or point when the drone is on screen. 1 s after noticing they follow the waypoint (open237's direct walker).
## Every help event is logged with how far its aim is off the way on from where Vesk stands now (the next way-in he has
## not passed, worked out from his position alone, or the goal), and whether he was looking at a find (explorer).
## Prints [l279] lines: first help (kind, t), first noticed, recovered (back as close to the goal as at t = 0, or in
## the zone), helps that aimed > 45 deg off, nag count (explorer: helps while exploring). Ends 6 s after recovery, at
## `--o237-secs` (default 130), or (explorer) 8 s after the last find in reach.
const Wayfinding := preload("res://scripts/systems/wayfinding.gd")
const LOST_MAX := 110.0
var helps: Array = []          # [t, kind, err_deg, noticed, note]
var _wf: Node
var _ping: Node
var _dg: Node
var _d0 := -1.0                # distance to the zone goal at t = 0
var _goal := Vector3.INF
var _t_help := -1.0
var _t_notice := -1.0
var _notice_kind := ""
var _t_rec := -1.0
var _phase := "lost"           # lost | recover | done | explore
var _head := Vector3.ZERO
var _seg_t := 0.0
var _amble_t := 0.0
var _mark := Vector3.INF       # circle: the landmark
var _was_glance := false
var _was_marker := false
var _lost_seen := false
var _finds: Array = []
var _find: Dictionary = {}
var _look_find := 0.0
var _found := 0
var _explore_end := INF
var _charge0 := -1.0
var _active0 := false

func _ready() -> void:
	super._ready()
	secs = 130.0
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o237-secs="): secs = float(a.substr(12))

func _hook() -> void:
	_wf = Game.main.get_node_or_null("Wayfinding")
	_ping = Game.main.get_node_or_null("DodgerPing")
	_dg = Game.main.get_node_or_null("Dodger")
	if _dg and _dg.has_signal("reacted"):
		_dg.reacted.connect(func(kind: String, _at: Vector3):
			if kind != "point" or not _ctl: return
			var life = _dg.get("life")
			var poi: Vector3 = life.poi if life else Vector3.INF
			_help("point", poi, _drone_seen()))

## the next point on the way on from where Vesk stands now: wayfinding's way-ins without its latch (a way-in counts as
## passed only while he is closer to the goal than it is), or the nearest switch (its own way-in) in an activate area
func truth(p: Vector3) -> Variant:
	var st = Game.story
	if st == null or _wf == null: return null
	var i: int = st.index
	if i < 0 or i >= st.zones.size(): return null
	var z: Dictionary = st.zones[i]
	if st.active:
		var w = _wf.target()
		return (w - Vector3(0, 2, 0)) if w is Vector3 else null
	var c: Vector2 = (z.rect as Rect2).get_center()
	var g := Vector3(c.x, float(z.get("y", 0.0)), c.y)
	var vs: Array = Wayfinding.VIA.get(z.id, [])
	for k in range(int(_wf.get("via_i")), vs.size()):     # (a way-in wayfinding saw him reach stays passed: the cargo lift ridden in sp_lift)
		var v: Vector3 = vs[k]
		if z.id == "mast" and k == 0:     # the pylon lift counts once he is going up on it (wayfinding's own rule)
			if p.y > v.y + 3.0: continue
			return v
		if p.distance_to(g) < v.distance_to(g) - 4.0 or p.distance_to(v) < 4.0: continue
		return v
	return g

func _err(aim: Vector3, p: Vector3) -> float:
	var tr = truth(p)
	if not (tr is Vector3) or aim == Vector3.INF: return -1.0
	var a := Vector2(aim.x - p.x, aim.z - p.z)
	var b := Vector2((tr as Vector3).x - p.x, (tr as Vector3).z - p.z)
	if b.length() < 4.0: return 0.0     # standing at it: any way is fine
	if a.length() < 0.5: return -1.0
	return rad_to_deg(absf(a.angle_to(b)))

func _drone_seen() -> bool:
	var cam := get_viewport().get_camera_3d()
	var dr: Node3D = _dg.get("drone") if _dg else null
	if cam == null or dr == null or not dr.is_inside_tree(): return false
	if cam.is_position_behind(dr.global_position): return false
	var sp := cam.unproject_position(dr.global_position)
	return Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).has_point(sp)

func _help(kind: String, aim: Vector3, noticeable: bool, note := "") -> void:
	if not _ctl or _phase == "done": return
	var pl: Node3D = Game.player
	var e := _err(aim, pl.global_position)
	var near_find := _phase == "explore" and (_look_find > 0.0 or not _find.is_empty())
	helps.append([t, kind, e, noticeable and _phase == "lost", note + (" (at a find)" if near_find else "")])
	_ev("help", "%s aim off %s%s%s" % [kind, ("%.0f deg" % e) if e >= 0.0 else "-", " NOTICED" if noticeable and _phase == "lost" else "", " " + note if note != "" else ""])
	if _t_help < 0.0: _t_help = t
	if noticeable and _phase == "lost" and _t_notice < 0.0:
		_t_notice = t; _notice_kind = kind

func _ev(kind: String, s: String) -> void:
	super._ev(kind, s)
	if kind == "hud" and s.contains("LOST?") and not _lost_seen:
		_lost_seen = true
		_help("lost_card", _wf.target() if _wf and _wf.target() is Vector3 else Vector3.INF, true, "charge %.0f" % (_ping.charge if _ping else -1.0))
	if kind == "fall" and _head != Vector3.ZERO: _head = _head.rotated(Vector3.UP, PI + _rng.randf_range(-0.7, 0.7))
	if kind == "voice" and (s.contains(" us_back") or s.contains(" us_one") or s.contains(" us_two")):
		_help("callout", Vector3.INF, true, s.get_slice(" ", 1))

func _process(dt: float) -> void:
	var was_ctl := _ctl
	super._process(dt)
	if not _ctl or Game.player == null: return
	var pl: Node3D = Game.player
	if not was_ctl or _d0 < 0.0:
		if _wf == null: _hook()
		var st = Game.story
		if st == null or st.index < 0: return
		var z: Dictionary = st.zones[st.index]
		var c: Vector2 = (z.rect as Rect2).get_center()
		_goal = Vector3(c.x, float(z.get("y", 0.0)), c.y)
		_active0 = st.active
		if st.active and _wf and _wf.target() is Vector3: _goal = (_wf.target() as Vector3) - Vector3(0, 2, 0)     # a switch area: the nearest switch
		_d0 = pl.global_position.distance_to(_goal)
		if _ping: _charge0 = _ping.charge
		if mode == "explore": _phase = "explore"; _list_finds(pl)
		_ev("lost", "start %s d0 %.0f m to %s, ping charge %.0f" % [mode, _d0, _goal.snapped(Vector3.ONE), _charge0])
	# help: the HUD marker coming up, Dodger's glance
	var hud = Game.hud
	var mk: bool = hud != null and float(hud.get("wp_a")) > 0.5
	if mk and not _was_marker: _help("marker", _wf.target() if _wf and _wf.target() is Vector3 else Vector3.INF, true)
	_was_marker = mk
	var gl: bool = _wf != null and float(_wf.get("glance")) > 0.5
	if gl and not _was_glance: _help("glance", _wf.target() if _wf.target() is Vector3 else Vector3.INF, _drone_seen())
	_was_glance = gl
	if _phase == "recover" and _t_rec < 0.0:
		var st2 = Game.story
		var inzone: bool = st2 != null and ((st2.active and not _active0) or st2.index != _zi)
		if pl.global_position.distance_to(_goal) <= _d0 - 5.0 or inzone:
			_t_rec = t; _ev("lost", "recovered (%s)" % ("in the zone" if inzone else "back as close as at the start"))
			_done_t = minf(_done_t, t + 6.0)
	if _phase == "explore" and t > _explore_end: _done_t = minf(_done_t, t)

func _list_finds(pl: Node3D) -> void:
	var col: Node = Game.main.get_node_or_null("Collectibles")
	if col == null: return
	for it in col.items:
		if is_instance_valid(it.node) and not Game.is_collected(it.kind, it.id) and (it.node as Node3D).global_position.distance_to(pl.global_position) < 60.0:
			_finds.append(it)
	_ev("lost", "%d finds within 60 m" % _finds.size())

func _floor_ahead(pl: Node3D, dir: Vector3) -> bool:
	var space := pl.get_world_3d().direct_space_state
	for d in [1.0, 2.0, 3.0]:
		var a: Vector3 = pl.global_position + dir.normalized() * float(d)
		var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 1.2, 0), a - Vector3(0, 1.5, 0)); q.collision_mask = 1
		q.exclude = [(pl as CollisionObject3D).get_rid()]
		if space.intersect_ray(q).is_empty(): return false
	return true

func _floor_at(pl: Node3D, at: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 3, 0), at - Vector3(0, 3, 0)); q.collision_mask = 1
	return not pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## walk along a heading (turns off edges, hops when blocked)
func _go(dt: float, pl: Node3D, dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length() < 0.01: _release_all(); return
	if not _floor_ahead(pl, dir):
		_head = dir.rotated(Vector3.UP, deg_to_rad(110.0 if _rng.randf() < 0.5 else -110.0)); dir = _head
	_face(pl.global_position + dir * 5.0, pl, 0.2)
	Game.cam.pitch = lerpf(Game.cam.pitch, -0.15, 0.05)
	_hold("move_forward", true)
	var moved := Vector2(pl.global_position.x - _last_p.x, pl.global_position.z - _last_p.z).length()
	if moved < 0.6 * dt * 4.0:
		_stuck_t += dt; _hold("jump", fmod(_stuck_t, 0.9) < 0.15)
		if _stuck_t > 3.0: _head = dir.rotated(Vector3.UP, deg_to_rad(_rng.randf_range(90, 270))); _stuck_t = 0.0
	else: _stuck_t = maxf(_stuck_t - dt, 0.0); _hold("jump", false)
	_last_p = pl.global_position

func _walk(dt: float, pl: Node3D, cam: Camera3D, tg, bots: Array) -> void:
	if _phase == "recover" or mode in ["direct", "idle", "wander"] or not bots.is_empty():
		super._walk(dt, pl, cam, tg, bots); return
	if _phase == "done": _release_all(); return
	if _phase == "explore": _explore(dt, pl); return
	if _t_notice >= 0.0 and t > _t_notice + 1.0:
		_phase = "recover"; _ev("lost", "follows the help (%s)" % _notice_kind); _release_all()
		if _notice_kind == "lost_card" and _ping and _ping.has_method("try_ping"): _ev("lost", "ping %s" % str(_ping.try_ping()))
		return
	if t > LOST_MAX: _phase = "recover"; _ev("lost", "gives up being lost (no help noticed)"); return
	var tr = truth(pl.global_position)
	var on: Vector3 = ((tr as Vector3) - pl.global_position) if tr is Vector3 else Vector3.FORWARD
	on.y = 0.0
	_seg_t += dt
	match mode:
		"wrongway", "backtrack":
			if _head == Vector3.ZERO:
				if mode == "wrongway": _head = -on.normalized()
				else:
					var st = Game.story
					var pz: Dictionary = st.zones[maxi(_zi - 1, 0)]
					var pc: Vector2 = (pz.rect as Rect2).get_center()
					_head = Vector3(pc.x, 0, pc.y) - pl.global_position; _head.y = 0.0
					if _head.length() < 6.0: _head = -on
					_head = _head.normalized()
				_amble_t = _rng.randf_range(18.0, 28.0)
			if _seg_t < _amble_t: _go(dt, pl, _head); return
			# lost: stand and look round, then amble a few seconds somewhere random, again and again
			var k := fmod(_seg_t - _amble_t, 9.0)
			if k < 4.5: _release_all(); Game.cam.yaw += dt * 0.8
			else:
				if k - dt < 4.5: _head = Vector3.FORWARD.rotated(Vector3.UP, _rng.randf_range(0, TAU))
				if _head.dot(on.normalized()) > 0.5: _head = _head.rotated(Vector3.UP, PI * 0.6)   # not by chance the way on
				_go(dt, pl, _head)
		"circle":
			if _mark == Vector3.INF:
				var side := on.normalized().cross(Vector3.UP)
				_mark = pl.global_position + side * 10.0
				if not _floor_at(pl, _mark): _mark = pl.global_position - side * 10.0
				if not _floor_at(pl, _mark): _mark = pl.global_position - on.normalized() * 8.0
			var r := pl.global_position - _mark; r.y = 0.0
			if r.length() < 0.1: r = Vector3.RIGHT
			var tang := r.normalized().cross(Vector3.UP)
			_go(dt, pl, tang + r.normalized() * (6.0 - r.length()) * 0.3)

func _explore(dt: float, pl: Node3D) -> void:
	if _look_find > 0.0:
		_look_find -= dt; _release_all(); Game.cam.yaw += dt * 0.6; return
	if _find.is_empty() or Game.is_collected(_find.kind, _find.id) or not is_instance_valid(_find.node):
		if not _find.is_empty():
			_found += 1; _look_find = _rng.randf_range(3.0, 5.0); _ev("lost", "find %s %s (%d)" % [_find.kind, _find.id, _found]); _find = {}
			return
		var best: Dictionary = {}
		for it in _finds:
			if not is_instance_valid(it.node) or Game.is_collected(it.kind, it.id) or it.get("_skip", false): continue
			if best.is_empty() or (it.node as Node3D).global_position.distance_to(pl.global_position) < (best.node as Node3D).global_position.distance_to(pl.global_position): best = it
		if best.is_empty():
			# nothing left in reach: browse round here (walk a few seconds, stop and look), as someone poking about does
			if _explore_end == INF: _explore_end = maxf(t + 20.0, 90.0); _ev("lost", "no more finds in reach: browses"); _seg_t = 0.0; _mark = pl.global_position
			_seg_t += dt
			var k := fmod(_seg_t, 8.0)
			if k < 3.0: _release_all(); Game.cam.yaw += dt * 0.6
			else:
				if k - dt < 3.0:
					_head = Vector3.FORWARD.rotated(Vector3.UP, _rng.randf_range(0, TAU))
					var back := _mark - pl.global_position; back.y = 0.0
					if back.length() > 15.0: _head = back.normalized()
				_go(dt, pl, _head)
			return
		_find = best; _seg_t = 0.0
		_ev("lost", "heads for %s %s %.0f m" % [best.kind, best.id, (best.node as Node3D).global_position.distance_to(pl.global_position)])
	_seg_t += dt
	if _seg_t > 30.0:     # can't get there: give it up
		_find["_skip"] = true; _ev("lost", "gives up on %s" % _find.id); _find = {}; return
	var to: Vector3 = (_find.node as Node3D).global_position - pl.global_position
	var flat := Vector2(to.x, to.z).length()
	_face((_find.node as Node3D).global_position, pl, 0.2)
	_hold("move_forward", flat > 0.4)
	var cyc := fmod(_seg_t, 1.3)
	_hold("jump", (to.y > 0.8 and flat < 4.0 and (cyc < 0.25 or (cyc > 0.45 and cyc < 0.75))) or (_stuck_t > 0.5 and fmod(_stuck_t, 0.9) < 0.15))
	var moved := Vector2(pl.global_position.x - _last_p.x, pl.global_position.z - _last_p.z).length()
	if moved < 0.6 * dt * 4.0 and flat > 0.6:
		_stuck_t += dt
		if _stuck_t > 8.0:
			stats.stuck += 1; pl.global_position += Vector3(to.x, 0, to.z).normalized() * minf(3.0, flat) + Vector3(0, 1.5, 0); _stuck_t = 0.0
			_ev("stuck", "explorer nudged toward %s" % _find.id)
	else: _stuck_t = maxf(_stuck_t - dt, 0.0)
	_last_p = pl.global_position

func _report() -> void:
	var off45 := 0
	var nag := {}
	for h in helps:
		if h[2] > 45.0: off45 += 1
		nag[h[1]] = int(nag.get(h[1], 0)) + 1
	var at_find := helps.filter(func(h): return String(h[4]).contains("at a find")).size()
	print("[l279] zone %s mode %s seed %d  d0 %.0f m, first help %s (%s), first noticed %s (%s), recovered %s (%s after noticing), helps %d %s, aimed >45 deg off %d, finds %d, helps at a find %d, ping charge at start %.0f" % [
		zone, mode, _rng.seed, _d0, _f(_t_help), helps[0][1] if not helps.is_empty() else "-", _f(_t_notice), _notice_kind if _notice_kind != "" else "-",
		_f(_t_rec), _f(_t_rec - _t_notice) if _t_rec >= 0.0 and _t_notice >= 0.0 else "-", helps.size(), JSON.stringify(nag), off45, _found, at_find, _charge0])
	for h in helps: print("[l279-help] %s %s %6.1f %-10s off %s%s %s" % [zone, mode, h[0], h[1], ("%.0f" % h[2]) if h[2] >= 0.0 else "-", " noticed" if h[3] else "", h[4]])
	super._report()
