extends Node
## rail499 (`--rail499-log`): one line per rail ride, under any driver (the grind315 probe, a route walk, play). Passive.
## It watches from the tick he is caught, so it sees the start of a ride that the grind315 probe's camera columns skip.
##   pop      m the drawn body jumps in the catch (worst of the first 3 ticks) beyond his own speed: along / across the rail
##   boom     shortest boom on the ride and the biggest cut in one frame (m), with the boom at the catch
##   in, hid  ticks the lens is inside something, ticks a solid stands between it and his chest, and what those solids are
##   lens     biggest lens move in one frame beyond his own (m)
const EARLY := 3

var P: CharacterBody3D
var _riding := false
var _r := {}
var _drawn := Vector3.INF
var _step := Vector3.ZERO
var _boom := -1.0
var _lens := Vector3.INF
var _at := Vector3.ZERO

func _ready() -> void:
	process_physics_priority = 1000; process_priority = 1000

func _lens_at() -> Vector3:
	return (P.cam.camera as Camera3D).global_position

func _physics_process(dt: float) -> void:
	P = Game.player
	if P == null or Game.level == null or P.cam == null: return
	var drawn: Vector3 = (P.model as Node3D).global_position
	var was := _riding
	_riding = P.riding
	if _riding and not was: _begin()
	elif was and not _riding: _end()
	if _riding:
		_r.n += 1
		if _r.n <= EARLY and _drawn != Vector3.INF:
			var j := drawn - _drawn - P.velocity * dt
			var t: Vector3 = P.velocity.normalized()
			if OS.get_cmdline_user_args().has("--rail499-each"): print("[r499] tick %d body moved %.3f (%.3f) root speed %.3f m a tick, still to ease %.2f" % [_r.n, (drawn - _drawn).length(), (drawn - _drawn - _step).length(), P.velocity.length() * dt, P.vis_off.length()])
			_r.along = maxf(_r.along, absf(j.dot(t))); _r.across = maxf(_r.across, (j - t * j.dot(t)).length())
		var ss := P.get_world_3d().direct_space_state
		var q := PhysicsPointQueryParameters3D.new(); q.position = _lens_at(); q.collision_mask = 1; q.exclude = [P.get_rid()]
		var inside := ss.intersect_point(q, 1)
		if not inside.is_empty(): _r.inside += 1; _who(inside[0].collider)
		var rq := PhysicsRayQueryParameters3D.create(_lens_at(), P.global_position + Vector3(0, 0.9, 0)); rq.collision_mask = 1; rq.exclude = [P.get_rid()]
		var h := ss.intersect_ray(rq)
		if _boom >= 0.0 and _boom < 0.6:   # the boom is shut: what does its foot touch
			var sh := SphereShape3D.new(); sh.radius = 0.35
			var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = sh; sq.collision_mask = 1; sq.exclude = [P.get_rid()]
			sq.transform = Transform3D(Basis(), (P.cam as Node3D).global_position)
			_r.shut += 1
			for t2 in ss.intersect_shape(sq, 3): _who(t2.collider)
		if not h.is_empty(): _r.hid += 1; _who(h.collider)
	_step = drawn - _drawn; _drawn = drawn

func _process(_dt: float) -> void:
	if P == null or not is_instance_valid(P) or P.cam == null: return
	var boom: float = P.cam._boom_len
	if _riding and _boom >= 0.0:
		if boom < _r.boom_min: _r.boom_min = boom; _r.boom_at = P.rail_off
		_r.cut = maxf(_r.cut, _boom - boom)
		_r.lens = maxf(_r.lens, (_lens_at() - _lens - (P.global_position - _at)).length())
	_boom = boom; _lens = _lens_at(); _at = P.global_position

func _who(c: Object) -> void:
	var s := "?"
	if c is Node3D:
		s = str((c as Node3D).get_path()).get_file()
		for k in (c as Node3D).get_children():
			if k is CollisionShape3D and k.shape is BoxShape3D: s += " %s at %s" % [(k.shape as BoxShape3D).size.snapped(Vector3.ONE * 0.1), (k as Node3D).global_position.snapped(Vector3.ONE * 0.1)]; break
	_r.who[s] = _r.who.get(s, 0) + 1

func _begin() -> void:
	_r = {rail = Game.level.rails.find(P.rail), dir = P.rail_dir, off = P.rail_off, n = 0, along = 0.0, across = 0.0, boom0 = _boom,
		boom_min = _boom, boom_at = P.rail_off, cut = 0.0, lens = 0.0, inside = 0, hid = 0, shut = 0, who = {}}

func _end() -> void:
	print("[r499] rail %d dir %d from %.1f ticks %d | pop along %.2f across %.2f | boom %.2f min %.2f at %.1f cut %.2f | in %d hid %d lens %.2f shut %d | %s" % [_r.rail, _r.dir, _r.off,
		_r.n, _r.along, _r.across, _r.boom0, _r.boom_min, _r.boom_at, _r.cut, _r.inside, _r.hid, _r.lens, _r.shut, _r.who])
