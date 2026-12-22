extends "res://scripts/level/arrive248/arrive248_probe.gd"
## snag320 route runner (`--snag320-walk --a248-zone=<zone id> --snag320-style=<style>`, with --no-title --no-cutscenes
## --story-from=<same id> --save=<fresh name> --snag320-log=<out> --snag320-tag=<zone>_<style>, headless --fixed-fps 60).
## arrive248 puts Vesk where the previous story area ended; then he runs the way on to the beacon (wayfinding) the way a
## human does, never stopping to look round, in one of these styles:
##   run     straight for the beacon, a dash tap every 2.5 s
##   weave   swings 35 deg either side of the beacon line (cuts corners, crosses curbs, kerbs and scatter at angles)
##   hug     keeps to the nearest wall, railing or prop line within 3 m, leaning 15 deg into it (wall slides, corners)
##   strafe  the camera turned 90 deg off the way on and the side stick held (strafing), sides swap every 6 s
## Fights play as open237's walker. Hops when blocked and the 8 s nudge are open237's. The snag logger does the counting.
var style := "run"
var _st := 0.0
var _dash_t := 0.0
var _plain_t := 0.0
var _falls: Array = []
var _trace320 := OS.get_cmdline_user_args().has("--snag320-trace")

func _ready() -> void:
	super._ready()
	_rng.seed = 320
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snag320-style="): style = a.substr(16)
	Game.player_fell.connect(func(): _falls.append(_ground))

func _walk(dt: float, pl: Node3D, cam: Camera3D, tg, bots: Array) -> void:
	if not bots.is_empty() or not (tg is Vector3):
		_hold("move_left", false); _hold("move_right", false); _hold("dash", false)
		super._walk(dt, pl, cam, tg, bots); return
	_st += dt
	if _trace320 and fmod(_st, 0.25) < dt: print("[s320w] t %.2f pos %s vel %s gr %s plain %.2f edge %.2f yaw %.0f" % [t, pl.global_position.snapped(Vector3.ONE * 0.1), (pl as CharacterBody3D).velocity.snapped(Vector3.ONE * 0.1), pl.get("grounded"), _plain_t, _edge_t, rad_to_deg(Game.cam.yaw)])
	var goal: Vector3 = tg
	var d := goal - pl.global_position; d.y = 0.0
	var flat := d.length()
	var up: bool = goal.y - 2.0 - pl.global_position.y > 0.6
	var go := flat > 1.2 or up
	var h := atan2(d.x, d.z)
	# near an edge (no floor 1.6 m ahead of where he is going), or a gap to jump: go straight for the beacon for 1.5 s,
	# so the styles never walk him off a deck the plain walker keeps to
	if _edge_t >= 0.0 or not _floor_near(pl): _plain_t = 1.5
	# after a fall: every later pass within 12 m of where he fell off goes the plain way (a gap the plain walker clears)
	for f in _falls: if (f as Vector3).distance_to(pl.global_position) < 12.0: _plain_t = maxf(_plain_t, 0.3)
	_plain_t -= dt
	if _plain_t <= 0.0 and style == "weave": h += deg_to_rad(35.0) * sin(_st * 1.3)
	elif _plain_t <= 0.0 and style == "hug": h += _hug(pl, h)
	var side := 0
	var want_yaw := h
	if style == "strafe":
		side = 1 if fmod(_st, 12.0) < 6.0 else -1
		want_yaw = h + PI / 2.0 * side           # move_right with yaw h + 90 deg runs along h (player.wish_dir)
	Game.cam.yaw += angle_difference(Game.cam.yaw, want_yaw) * 0.25
	Game.cam.pitch = lerpf(Game.cam.pitch, -0.15, 0.05)
	_hold("move_forward", go and side == 0)
	_hold("move_right", go and side == 1)
	_hold("move_left", go and side == -1)
	if style == "run":
		_dash_t += dt
		_hold("dash", go and fmod(_dash_t, 2.5) < 0.08 and pl.get("grounded") == true)
	# blocked: hop; still stuck after 8 s: nudged along (as open237)
	var moved := Vector2(pl.global_position.x - _last_p.x, pl.global_position.z - _last_p.z).length()
	if moved < 0.6 * dt * 4.0 and go:
		_stuck_t += dt
		_hold("jump", fmod(_stuck_t, 0.9) < 0.15)
		if _stuck_t > 8.0:
			stats.stuck += 1
			var at: Vector3 = pl.global_position
			pl.global_position += d.normalized() * minf(3.0, flat) + Vector3(0, 1.5, 0)
			_ev("stuck", "at %s nudged toward %s" % [at.snapped(Vector3.ONE * 0.1), goal.snapped(Vector3.ONE)])
			_stuck_t = 0.0
	else:
		_stuck_t = maxf(_stuck_t - dt, 0.0)
		if _edge_t < 0.0: _hold("jump", false)
	_last_p = pl.global_position

func _floor_near(pl: Node3D) -> bool:
	var v := Vector3((pl as CharacterBody3D).velocity.x, 0, (pl as CharacterBody3D).velocity.z)
	if v.length() < 2.0 or pl.get("grounded") != true: return true
	var a := pl.global_position + v.normalized() * 1.6
	var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 0.6, 0), a - Vector3(0, 1.2, 0)); q.collision_mask = 1 | (1 << 23)   # with the snag320 filler layer
	q.exclude = [(pl as CollisionObject3D).get_rid()]
	return not pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## the lean toward the nearest side wall (rays at knee height, 3 m out each side), or 0
func _hug(pl: Node3D, h: float) -> float:
	var space := pl.get_world_3d().direct_space_state
	var ex: Array[RID] = [(pl as CollisionObject3D).get_rid()]
	var fwd := Vector3(sin(h), 0, cos(h))
	var best := INF; var sgn := 0.0
	for s in [-1.0, 1.0]:
		var dir := fwd.rotated(Vector3.UP, s * PI / 2.0)
		var from := pl.global_position + Vector3(0, 0.5, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 3.0); q.exclude = ex; q.collision_mask = 1 | (1 << 23)
		var hit := space.intersect_ray(q)
		if hit and (hit.normal as Vector3).y < 0.5:
			var dd := from.distance_to(hit.position)
			if dd < best: best = dd; sgn = s
	if sgn == 0.0: return 0.0
	# s = +1 is the wall to the left (rotating fwd +90 deg about up turns it left): lean that way
	var lean := deg_to_rad(15.0) if best < 1.2 else deg_to_rad(30.0)
	return lean * sgn
