extends RefCounted
## Dodger's life layer (2026-11-29): makes the follower drone (systems/dodger.gd) move and act like a companion
## instead of a point glued to Vesk's shoulder. `--no-dodger-life` turns it off (the old shoulder spring);
## `--dodger-test` (systems/zz_dodger_test.gd) measures both.
##   Movement  a soft, slightly springy follow that trails a run and banks into turns (jet flames swing against
##             his acceleration like little fins); sits on the screen-right side of Vesk, away from the
##             crosshair, and swaps sides when a wall is there; tucks in close in corridors and under low
##             ceilings, ranges out in the open; never through walls (sphere casts), never in Vesk's face, and
##             slides out of the camera's sight line to Vesk.
##   Reactions perfect landing: a barrel roll; combo 3/6/10: hops; hit: a flinch with the lens shrinking;
##             secret found: a spin with the lens opening wide; fight won: a little victory loop; a boss or the
##             Crew Chief turning up: he ducks behind Vesk for a couple of seconds and peeks out.
##   Idle      once Vesk stands still a few seconds Dodger looks around at what's near (Gizmart kiosks,
##             landmarks, citizens, now and then Vesk himself), squints at it, and sometimes chirps.
##   Added by dodger60: combo 6 = a roll, combo 10 = a cheer; a nearby blast makes him duck (a quick crouch with
##             the lens squeezed and the jets sputtering); an idle spell sometimes ends with him pointing his nose
##             toward the next objective (a little nudge and a jet blip); he slides out of Vesk's line of fire
##             (the crosshair ray) so he never sits in front of the muzzle; a fight ending gives a happy loop.
##   Hooks     every beat emits `Dodger.reacted(kind, at)` (see `react`); lines61 can attach voice to it.
## Body language only: lens size (aperture), lids, tilts, spins, hops and jets. Never the eye colour.
## Cost: one sight-probe ray a frame (every other frame on phones), two sphere casts a frame, a bot scan four
## times a second, a look-around pick every few seconds; queries and shapes are cached, nothing is allocated
## per frame.

const Device := preload("res://scripts/device.gd")
const Spots := preload("res://scripts/systems/landmark_banter.gd")
const R := 0.3                  # Dodger's body radius for wall checks (0.75 scale egg + pods)
const FACE_MIN := 0.78          # closest he comes to Vesk's head
const HEAD_Y := 1.55
const LENS_MIN := 1.7           # closest he comes to the camera
const Pass495 := preload("res://scripts/level/dodger495/dodger495.gd")
const Pass497 := preload("res://scripts/level/dodger497/dodger497.gd")
const Fix354 := preload("res://scripts/level/fix354/fix354.gd")   # fix354: out of the scenery that has no collider (fly339's map)
const F884 := preload("res://scripts/level/f884/f884.gd")
const L765 := preload("res://scripts/level/l765/l765.gd")

var d: Node                     # systems/dodger.gd
var phone := Device.phone()
var t := 0.0
var _frame := 0
# probes: free distance from Vesk's head to the camera-right, camera-left and up
var free := PackedFloat32Array([3.0, 3.0, 2.0])
var _pi := 0
var side := 1.0
var side_w := 1.0
var reach := 0.7                # 0 = tucked in tight, 1 = open area
var _rq := PhysicsRayQueryParameters3D.new()
var _sq := PhysicsShapeQueryParameters3D.new()
var _ball := SphereShape3D.new()
var _ex: Array[RID] = []
var _safe := 1.0                # last goal clamp fraction (phones reuse it every other frame)
var _prev_v := Vector3.ZERO
# Vesk's recent path (head height): when a wall cuts Dodger off he follows it round the corner instead
var _trail := PackedVector3Array()
var _trail_i := 0
var _trail_t := 0.0
var _blocked_t := 0.0
var _acc_s := Vector3.ZERO
# looking
var _bot: Node3D = null
var _bot_t := 0.0
var idle_t := 0.0
var poi := Vector3.ZERO
var poi_k := 0.0
var poi_on := false
var _poi_t := 0.0
var keep_poi := Vector3.ZERO      # finds495: while keep_t runs his look stays here, whatever other idle glance comes due
var keep_t := 0.0
var _chirp_cd := 6.0
var _crowd: Node = null
var _crowd_t := 0.0
var _pick := PackedVector3Array()
# reactions
var act := ""
var act_t := 9.0
var hide_t := 0.0
var hide_from := Vector3.ZERO
var hide_k := 0.0
var _perfect_n := 0
var _was_fight := false
var _ap := 1.0
var _sq_lid := 0.0
var stats := {}                 # reaction counts (the test reads them)
var _find_t := -99.0

func _init(owner_: Node) -> void:
	d = owner_
	_ball.radius = R
	_sq.shape = _ball; _sq.collision_mask = 1
	_rq.collision_mask = 1
	_listen(Game.player_hurt, func(_h): react("flinch"))
	_listen(Game.collectible_found, func(_k, id): react(preload("res://scripts/level/finds497/finds497.gd").body(id, "spin" if t - _find_t > 4.0 or OS.get_cmdline_user_args().has("--no-dodger199-cp") else "hop")); _find_t = t)   # dodger199: a quick second find gets a hop
	_listen(Game.boss_defeated, func(_n): react("cheer"))
	_listen(Game.boss_started, func(_n): _hide_from_big())
	_listen(Game.combat_event, _on_event)
	if not OS.get_cmdline_user_args().has("--no-t859"): owner_.tree_exiting.connect(_let_go)

## t859: Game outlives the scene. After a restart the old Dodger's helper still heard every shot and failed on its freed owner,
## one more of them with each restart: it lets go when he leaves.
var _heard: Array = []           # [signal, callable]
func _listen(s: Signal, c: Callable) -> void:
	s.connect(c); _heard.append([s, c])

func _let_go() -> void:
	for h in _heard: if (h[0] as Signal).is_connected(h[1]): (h[0] as Signal).disconnect(h[1])
	_heard.clear()

func _on_event(kind: String, at: Vector3) -> void:
	if kind == "chief_seen": hide(at, 2.4)
	elif kind == "blast" or kind == "boss_quake" or kind == "airburst":
		if _ok() and Game.player and at.distance_to(Game.player.global_position) < 11.0 and act != "flinch":
			duck_from = at
			react("duck")
			d.drone.jet_kick = 0.9
			if _chirp_cd <= 0.0 and randf() < 0.3: Snd.at("chars_dodger_worried", d.drone.global_position, -14, 0.08, 1.0)

var duck_from := Vector3.ZERO
var nudge := Vector3.ZERO       # dodger119: a soft offset added to the follow goal (level/dodger119)
var fight_goal := Vector3.ZERO  # dodger235: an in-frame spot for fights (level/dodger235), blended in by fight_k
var fight_k := 0.0
var out_off := Vector3.ZERO     # dodger495: where a trip away from Vesk's side takes him, from Vesk's head (level/dodger495), blended in by out_k
var out_k := 0.0
var low := 0.0                  # dodger495: m his calm spot is lowered to stay in the picture
var hold_t := 0.0               # dodger119: keeps a look on (seconds) even while Vesk moves
var ext_poi := Vector3.INF      # dodger119: something near he'd like to look at (taken by the next look pick)
var _pt_cd := 0.0

## where the objective is (same source as the HUD marker), or INF
func _objective() -> Vector3:
	var wf: Node = Game.main.get_node_or_null("Wayfinding") if Game.main else null
	if wf and wf.has_method("is_on") and wf.is_on():
		var w = wf.target()
		return w if w is Vector3 else Vector3.INF
	var st = Game.get("story")
	if st == null or not is_instance_valid(st) or not "zones" in st or st.active: return Vector3.INF
	var i: int = st.index
	if i < 0 or i >= st.zones.size() or not st.zones[i].has("rect"): return Vector3.INF
	var r: Rect2 = st.zones[i].rect
	return Vector3(r.get_center().x, float(st.zones[i].get("y", 0.0)) + 2.0, r.get_center().y)

static var F851 := not OS.get_cmdline_user_args().has("--no-f851")
func _ok() -> bool:
	return d.state == "follow" and d.drone != null and (d.drone.is_inside_tree() or not F851)      # f851: a find picked up in the level's first ticks: he isn't in it yet

## a body beat: "roll" | "hop" | "spin" | "flinch" | "cheer" | "peek" | "curious" | "duck" | "point"
## ("cheer" is also the happy loop after a fight). Each one emits d.reacted(kind, position).
func react(n: String) -> void:
	if not _ok() or not preload("res://scripts/level/repeat271/repeat271.gd").beat_ok(n): return   # repeat271: the curious tilt rests between goes
	if d.has_signal("reacted"): d.reacted.emit(n, d.drone.global_position)
	# a hit or a big moment cuts in; small beats don't interrupt a bigger one still playing
	if act_t < 0.5 and act in ["cheer", "roll", "duck"] and n in ["hop", "curious", "point"]: return
	act = n; act_t = 0.0
	stats[n] = int(stats.get(n, 0)) + 1
	if n == "roll" or n == "cheer" or n == "spin": d.drone.jet_kick = 1.2
	if n == "spin": Snd.at("chars_dodger_happy", d.drone.global_position, -10, 0.12, 1.0)
	if n == "roll" and randf() < 0.5: Snd.at("chars_dodger_happy", d.drone.global_position, -12, 0.15, 2.0)

## duck behind Vesk, away from `from`, for `secs`
func hide(from: Vector3, secs: float) -> void:
	if not _ok(): return
	hide_from = from; hide_t = secs
	react("peek")
	stats["hide"] = int(stats.get("hide", 0)) + 1
	d._emote("surprised", 1.0)
	Snd.at("chars_dodger_worried", d.drone.global_position, -10, 0.08, 1.0)

func _hide_from_big() -> void:
	var b: Node3D = null
	for n in d.get_tree().get_nodes_in_group("boss"):
		if n is Node3D: b = n; break
	if b == null: b = d._nearest_bot(40.0)
	if b: hide(b.global_position, 2.8)

# ------------------------------------------------------------------ per frame
func follow(dt: float) -> void:
	t += dt; _frame += 1
	var pl: Node3D = Game.player
	var drone: Node3D = d.drone
	d.zip_t -= dt
	var zipping: bool = d.zip_t > 0.0
	var head := preload("res://scripts/level/jitter263/jitter263.gd").drawn(pl) + Vector3(0, HEAD_Y, 0)   # jitter263: Vesk as drawn
	if _ex.is_empty() or not (pl as CollisionObject3D).get_rid() in _ex:
		_ex.clear(); _ex.append((pl as CollisionObject3D).get_rid())
		_rq.exclude = _ex; _sq.exclude = _ex
	_bot_t -= dt
	if _bot_t <= 0.0: _bot_t = 0.25; _bot = d._nearest_bot(22.0)
	_events(pl)
	_probe(head, pl)
	var goal: Vector3 = d.zip_to if zipping else _goal(dt, pl, head)
	var p := drone.global_position
	_trail_t -= dt
	if _trail_t <= 0.0 or _trail.is_empty():
		_trail_t = 0.12
		if _trail.is_empty(): _trail.resize(12); _trail.fill(head)
		_trail_i = (_trail_i + 1) % 12; _trail[_trail_i] = head
	_blocked_t -= dt
	if _blocked_t > 0.0 and not zipping and Pass495.ON and p.distance_to(head) > 18.0: _blocked_t = 0.0; _trail.fill(head)   # dodger495: Vesk respawned while he was caught on a wall: pop back (below), don't chase the old path
	if _blocked_t > 0.0 and not zipping: goal = _around(p, goal)
	if not zipping and (p.distance_to(goal) > 16.0 or F884.cut_off(self, p, head, dt)):   # f884: or under a floor he can't get through
		FX.puff(goal, Color(0.6, 0.9, 1.0)); drone.global_position = goal; d.vel = Vector3.ZERO; return
	# a soft spring, a touch under-damped so he swings in and settles instead of locking on; it is fed most
	# of Vesk's own velocity, so he keeps up on a run and only lags (and swings) on starts, stops and turns
	var far := clampf((p.distance_to(goal) - 1.5) / 4.0, 0.0, 1.0)
	var k := 70.0 if zipping else lerpf(16.0, 40.0, far) + 25.0 * hide_k + preload("res://scripts/level/dodge464/dodge464.gd").hurry_k() + Pass497.stiff(p.distance_to(goal), dt)   # dodge464: quicker off a threat; dodger497: quicker to a spot far off
	var gv: Vector3 = Vector3.ZERO if zipping else pl.velocity * 0.85
	if not zipping: gv += Pass497.feed(pl)   # dodger497: the rest of it in fights, on swings and rails
	var acc: Vector3 = (goal - p) * k + (gv - d.vel) * 1.6 * sqrt(k)
	d.vel += acc * dt
	if d.vel.length() > 30.0: d.vel = d.vel.normalized() * 30.0
	var np: Vector3 = p + d.vel * dt
	if not zipping: np += Pass497.carry(self, p, head, pl, dt)   # dodger497: carried round Vesk with the view's turn
	if not zipping: np += preload("res://scripts/level/l1066/l1066.gd").step(self, p, head, goal, dt, Pass497._k)   # l1066: the same in calm play, and off Vesk
	# never in his face, even mid-swing
	var off := np - head
	if off.length() < FACE_MIN * 0.85 and not zipping:
		np = head + (off.normalized() if off.length() > 0.01 else _right() * side) * FACE_MIN * 0.85
	if not zipping:   # fix354: not into scenery that has no collider (fly339's map); _slide then keeps him out of colliders
		var f354: Array = Fix354.step(p, np, d.vel, dt, head)
		np = f354[0]; d.vel = f354[1]
	np = _slide(p, np)
	drone.global_position = np
	_orient(dt, pl)
	_tick_act(dt)

## where he wants to be this frame
func _goal(dt: float, pl: Node3D, head: Vector3) -> Vector3:
	var right := _right()
	var fwd := Vector3(right.z, 0, -right.x)            # camera forward (flat)
	# side: screen-right of Vesk (away from the crosshair) unless a wall is right there
	if side > 0.0 and free[0] < 1.1 and free[1] > free[0] + 0.5: side = -1.0
	elif side < 0.0 and (free[0] > 1.6 or free[0] > free[1] + 0.5): side = 1.0
	side_w = move_toward(side_w, side, dt * 2.2)
	var room := minf(free[0] if side > 0.0 else free[1], 2.6)
	var open := clampf((minf(room, free[2] + 0.6) - 0.9) / 1.4, 0.0, 1.0)
	reach = lerpf(reach, open, 1.0 - exp(-(2.5 if open < reach else 0.8) * dt))   # tucks in fast, ranges out slowly
	var hv := Vector3(pl.velocity.x, 0, pl.velocity.z)
	var hs := hv.length()
	var idle_out := clampf((idle_t - 2.0) / 3.0, 0.0, 1.0) * reach
	var lat := lerpf(0.72, 1.3, reach) + 0.25 * idle_out
	# the camera pulled in close (a wall behind Vesk): come in tighter so he doesn't fill the lens
	# (and drifts up and a little past him, further from the lens, rather than out to the side)
	var lens := _lens()
	var near_k := 0.0
	if lens != Vector3.INF: near_k = clampf((3.4 - lens.distance_to(head)) / 1.8, 0.0, 1.0)
	lat *= lerpf(1.0, 0.6, near_k)
	var up := lerpf(0.2, 0.45, reach) - 0.1 * minf(hs / 9.0, 1.0)
	up = minf(up, free[2] - R - 0.15)                    # low ceilings
	var g := head + right * side_w * lat + Vector3(0, up, 0)
	g -= fwd * (0.15 + 0.3 * minf(hs / 9.0, 1.0)) * reach
	g -= hv * 0.035                                       # trails the run a little
	g += fwd * 0.75 * near_k + Vector3(0, 0.15 * near_k, 0)
	# a lazy figure-eight drift so he never hangs dead still
	g += right * sin(t * 0.63) * 0.12 * reach + Vector3(0, sin(t * 1.07) * 0.08, 0) + fwd * sin(t * 0.41) * 0.14 * reach
	# idle: drifts a little toward whatever he's looking at
	if poi_k > 0.01:
		var to := poi - head; to.y = 0.0
		if to.length() > 0.5: g += to.normalized() * 0.35 * poi_k * reach
	g = g.lerp(fight_goal, fight_k).lerp(head + out_off, smoothstep(0.0, 1.0, out_k)) + nudge * (1.0 - out_k) - Vector3(0, low * (1.0 - out_k), 0)   # dodger495: his trips in calm play
	# hiding: tucked in low behind Vesk, away from the big bot
	hide_t -= dt
	hide_k = move_toward(hide_k, 1.0 if hide_t > 0.0 else 0.0, dt * (5.0 if hide_t > 0.0 else 1.5))
	if hide_k > 0.0:
		var a := head - hide_from; a.y = 0.0
		a = a.normalized() if a.length() > 0.1 else -fwd
		var peek := sin(t * 2.2) * 0.25
		var hg := head + a * 0.8 + right * side * (0.35 + peek) + Vector3(0, -0.25, 0)
		g = g.lerp(hg, hide_k)
	# out of the line of fire: the crosshair ray runs from Vesk's head straight ahead of the camera
	var rel := g - head
	var ahead := rel.dot(fwd)
	if ahead > 0.0:
		var lat_d := rel.dot(right)
		var want_l := 0.8 * side
		if absf(lat_d) < 0.8 and ahead < 14.0:
			g += right * (want_l - lat_d) * clampf(1.0 - absf(lat_d) / 0.8, 0.0, 1.0)
	g = _clear_view(preload("res://scripts/level/dodge464/dodge464.gd").clear(self, g), pl, right)   # dodge464: off the lens line to an attacking enemy first
	# and never right up against the lens
	if lens != Vector3.INF:
		var dc := g - lens
		if dc.length() < LENS_MIN: g = lens + (dc.normalized() if dc.length() > 0.01 else Vector3.UP) * LENS_MIN
	var off := g - head
	if off.length() < FACE_MIN: g = head + (off.normalized() if off.length() > 0.01 else right * side) * FACE_MIN
	g = preload("res://scripts/level/dodge464/dodge464.gd").final(self, head, g)   # dodge464: still on a threat after the clamps? slide off it, in frame
	g = preload("res://scripts/level/dodge483/dodge483.gd").final(self, head, g, _clamp(head, F884.goal(self, head, Fix354.goal(self, head, g, dt), dt)))   # fix354: out of scenery with no collider (then the collider clamp); f884: where the player can see him; dodge483: off Vesk's aim line
	return Pass497.settle(self, head, g, dt)   # dodger497: he keeps a spot that is in nobody's way

func _right() -> Vector3:
	var cam: Node3D = Game.cam
	if cam and cam.get("yaw") != null:
		var y: float = cam.yaw
		return Vector3(-cos(y), 0, sin(y))
	var fy: float = Game.player.get("face_yaw") if Game.player.get("face_yaw") != null else 0.0
	return Vector3(-cos(fy), 0, sin(fy))

func _lens() -> Vector3:
	var cam: Node3D = Game.cam
	if cam == null or cam.get("camera") == null: return Vector3.INF
	return (cam.camera as Camera3D).global_position

## keep out of the camera's sight lines to Vesk's body (a cone from the lens to his chest and head)
func _clear_view(g: Vector3, pl: Node3D, right: Vector3) -> Vector3:
	var cam: Node3D = Game.cam
	if cam == null or cam.get("camera") == null: return g
	var c: Vector3 = (cam.camera as Camera3D).global_position
	for j in 2:
		var v := pl.global_position + Vector3(0, 0.9 if j == 0 else 1.6, 0)
		var s := v - c
		var l2 := s.length_squared()
		if l2 < 0.01: continue
		var u := clampf((g - c).dot(s) / l2, 0.0, 1.0)
		if u <= 0.02 or u >= 1.0: continue
		var cp := c + s * u
		var rad := R + 0.15 + 0.45 * u
		var n := g - cp
		var dist := n.length()
		if dist < rad:
			n = n - s * (n.dot(s) / l2)
			if n.length() < 0.02: n = right * side + Vector3(0, 0.3, 0)
			g = cp + n.normalized() * rad
	return g

## pull the goal back toward Vesk's head so it's never inside or behind a wall
func _clamp(head: Vector3, g: Vector3) -> Vector3:
	if not phone or _frame % 2 == 0:
		_sq.transform = Transform3D(Basis(), head)
		_sq.motion = g - head
		var r := _space().cast_motion(_sq)
		_safe = r[0] if r.size() > 0 and not (r[0] == 0.0 and r[1] == 0.0) else 1.0
	return head + (g - head) * _safe

## move from p to np without going through anything; if he's already touching, slide out along the contact
func _slide(p: Vector3, np: Vector3) -> Vector3:
	var m := np - p
	if m.length_squared() < 0.000001: return np
	_sq.transform = Transform3D(Basis(), p)
	_sq.motion = m
	var r := _space().cast_motion(_sq)
	if r.size() < 2 or r[0] >= 1.0: return np
	if r[0] == 0.0 and r[1] == 0.0:
		# starts in contact: keep the part of the move that leaves the surface
		_sq.motion = Vector3.ZERO
		var info := _space().get_rest_info(_sq)
		if info.is_empty(): return np
		var n: Vector3 = info.normal
		var out := m - n * minf(0.0, m.dot(n)) + n * 0.01
		d.vel -= n * minf(0.0, d.vel.dot(n))
		return p + out
	# hit something on the way: move up to it, then slide the rest of the move along the surface (one more
	# cast), and follow Vesk's path for a moment in case it's a corner
	var hit := p + m * r[0]
	_sq.transform = Transform3D(Basis(), p + m * r[1])
	_sq.motion = Vector3.ZERO
	var info := _space().get_rest_info(_sq)
	_blocked_t = 0.7
	if info.is_empty(): d.vel *= 0.6; return hit
	var n: Vector3 = info.normal
	var rest := m * (1.0 - r[0])
	rest -= n * rest.dot(n)
	d.vel -= n * minf(0.0, d.vel.dot(n))
	if rest.length_squared() < 0.000001: return hit
	_sq.transform = Transform3D(Basis(), hit)
	_sq.motion = rest
	var r2 := _space().cast_motion(_sq)
	if r2.size() < 2 or (r2[0] == 0.0 and r2[1] == 0.0): return hit
	return hit + rest * r2[0]

## cut off by a wall: aim for the newest point of Vesk's path he can see (a few rays, only while blocked)
func _around(p: Vector3, goal: Vector3) -> Vector3:
	_rq.from = p; _rq.to = goal
	if _space().intersect_ray(_rq).is_empty(): return goal
	var tries := 2 if phone else 4
	for j in 12:
		if tries <= 0: break
		var q: Vector3 = _trail[(_trail_i - j + 12) % 12]
		if j % 3 != 0 and j != 11: continue
		tries -= 1
		_rq.to = q
		if _space().intersect_ray(_rq).is_empty(): return q
	return _trail[(_trail_i + 1) % 12]   # the oldest point

func _space() -> PhysicsDirectSpaceState3D:
	return (d.drone as Node3D).get_world_3d().direct_space_state

## one ray a frame (every other on phones), round robin: how much room there is around Vesk's head
func _probe(head: Vector3, _pl: Node3D) -> void:
	if phone and _frame % 2 == 1: return
	var right := _right()
	var i := _pi; _pi = (_pi + 1) % 3
	var dir := right if i == 0 else (-right if i == 1 else Vector3.UP)
	var ln := 1.4 if i == 2 else 2.6
	_rq.from = head; _rq.to = head + dir * ln
	var h := _space().intersect_ray(_rq)
	free[i] = head.distance_to(h.position) if not h.is_empty() else ln + 0.4

# ------------------------------------------------------------------ facing, banking, looking around
func _orient(dt: float, pl: Node3D) -> void:
	var drone: Node3D = d.drone
	var v: Vector3 = d.vel
	_acc_s = _acc_s.lerp((v - _prev_v) / maxf(dt, 0.001), 1.0 - exp(-10.0 * dt)); _prev_v = v
	var hv := Vector3(pl.velocity.x, 0, pl.velocity.z)
	var moving: bool = hv.length() > 0.4 or pl.get("grounded") != true
	# idle look-around
	if moving or _bot or Game.input_locked or hide_t > 0.0: idle_t = 0.0
	else: idle_t += dt
	_tick_look(dt, pl)
	var look_yaw: float = pl.get("face_yaw") if pl.get("face_yaw") != null else drone.rotation.y
	var look_y := 0.0
	var fv := Vector3(v.x, 0, v.z)
	if hide_t > 0.0:
		var hd := hide_from - drone.global_position; look_yaw = atan2(hd.x, hd.z)
	elif is_instance_valid(_bot):
		var bd: Vector3 = _bot.global_position - drone.global_position; look_yaw = atan2(bd.x, bd.z)
	elif poi_k > 0.3:
		var pd := poi - drone.global_position
		look_yaw = atan2(pd.x, pd.z)
		look_y = clampf(-atan2(pd.y, Vector2(pd.x, pd.z).length()), -0.6, 0.6)
	elif fv.length() > 3.0:
		look_yaw = lerp_angle(look_yaw, atan2(fv.x, fv.z), 0.6)   # leads with his nose on a fast swing
	drone.rotation.y = lerp_angle(drone.rotation.y, look_yaw, 1.0 - exp(-5.0 * dt))
	drone.look_dir = drone.look_dir.lerp(Vector2(0.0001, look_y) if poi_k > 0.3 else Vector2.ZERO, 1.0 - exp(-4.0 * dt))
	# bank into the turn: lean with the motion and harder into acceleration (a turn's pull points inward)
	var ry := drone.rotation.y
	var sidev := Vector3(cos(ry), 0, -sin(ry))
	var aheadv := Vector3(sin(ry), 0, cos(ry))
	var side_s := v.dot(sidev) * 0.05 + _acc_s.dot(sidev) * 0.012
	var ahead_s := v.dot(aheadv) * 0.045 + _acc_s.dot(aheadv) * 0.01
	var want := Vector3(clampf(ahead_s, -0.45, 0.45), 0, clampf(side_s, -0.6, 0.6))
	drone.tilt = drone.tilt.lerp(want, 1.0 - exp(-7.0 * dt))
	# jet flames swing against the acceleration (fins), with a little flutter at speed
	var fl := sin(t * 11.0) * 0.05 * minf(fv.length() / 6.0, 1.0)
	var jl := Vector2(clampf(-_acc_s.dot(aheadv) * 0.02, -0.5, 0.5) + fl, clampf(_acc_s.dot(sidev) * 0.02, -0.5, 0.5) - fl)
	drone.jet_lean = drone.jet_lean.lerp(jl, 1.0 - exp(-9.0 * dt))
	drone.jet_kick = maxf(0.0, drone.jet_kick - dt * 2.5) + clampf(_acc_s.length() * 0.008, 0.0, 0.4) * dt * 6.0
	drone.jet_max = L765.longest(drone, fight_k)   # l765: no long flames over the fight

func _tick_look(dt: float, pl: Node3D) -> void:
	_chirp_cd -= dt
	hold_t -= dt
	if keep_t > 0.0:
		keep_t -= dt
		poi = keep_poi; poi_on = true; hold_t = maxf(hold_t, 0.05); _poi_t = maxf(_poi_t, 0.5)
		poi_k = move_toward(poi_k, 1.0, dt * 1.5)
		return
	if idle_t < 3.0:
		if hold_t <= 0.0: poi_on = false
	else:
		_poi_t -= dt
		if _poi_t <= 0.0: _pick_poi(pl)
	poi_k = move_toward(poi_k, 1.0 if poi_on else 0.0, dt * (1.5 if poi_on else 3.0))

func _pick_poi(pl: Node3D) -> void:
	_poi_t = randf_range(2.2, 4.2)
	var me: Vector3 = pl.global_position
	_pick.clear()
	var gz: Node = Game.main.get_node_or_null("Gizmart") if Game.main else null
	if gz and gz.get("kiosks") is Array:
		for kk in gz.kiosks:
			if kk is Dictionary and kk.has("node") and is_instance_valid(kk.node):
				var kp: Vector3 = (kk.node as Node3D).global_position + Vector3(0, 1.2, 0)
				if kp.distance_to(me) < 20.0: _pick.append(kp); _pick.append(kp)   # shops are interesting: twice
	for s in Spots.SPOTS.values():
		var sp: Vector3 = s[0] + Vector3(0, 3.0, 0)
		if sp.distance_to(me) < 28.0: _pick.append(sp)
	_crowd_t -= _poi_t
	if (_crowd == null or not is_instance_valid(_crowd)) and _crowd_t <= 0.0 and Game.level:
		_crowd_t = 8.0
		_crowd = preload("res://scripts/level/spike532/spike532.gd").named(Game.level, "Crowd")     # spike532
	if _crowd and is_instance_valid(_crowd) and _crowd.get("people") is Array:
		var n := 0
		for pp in _crowd.people:
			if n >= 4: break
			if pp is Dictionary and pp.has("node") and is_instance_valid(pp.node) and (pp.node as Node3D).visible:
				var cp: Vector3 = (pp.node as Node3D).global_position + Vector3(0, 1.0, 0)
				if cp.distance_to(me) < 14.0: _pick.append(cp); n += 1
	_pt_cd -= _poi_t
	var ob := _objective()
	if ob != Vector3.INF and _pt_cd <= 0.0 and ob.distance_to(me) > 12.0 and randf() < 0.4 and not preload("res://scripts/level/lost279/lost279.gd").finding(me):     # lost279: not while he is after a find
		_pt_cd = 14.0
		poi = ob; poi_on = true
		react("point")
		stats["look"] = int(stats.get("look", 0)) + 1
		return
	if ext_poi != Vector3.INF and randf() < 0.7:
		poi = ext_poi; poi_on = true; react("curious"); stats["look"] = int(stats.get("look", 0)) + 1
		return
	var r := randf()
	if r < 0.18 or _pick.is_empty():
		# checks on Vesk, or just glances off somewhere
		if r < 0.1: poi = me + Vector3(0, HEAD_Y, 0)
		else:
			var a := randf() * TAU
			poi = me + Vector3(sin(a) * 8.0, randf_range(0.5, 4.0), cos(a) * 8.0)
	else:
		poi = _pick[randi() % _pick.size()]
	poi_on = true
	react("curious")
	stats["look"] = int(stats.get("look", 0)) + 1
	if _chirp_cd <= 0.0 and randf() < 0.35 and not (Snd.voice_player and Snd.voice_player.playing):
		_chirp_cd = randf_range(10.0, 18.0)
		Snd.at("chars_dodger_happy", d.drone.global_position, -16, 0.2, 2.0)
		stats["chirp"] = int(stats.get("chirp", 0)) + 1

# ------------------------------------------------------------------ reactions
func _events(pl: Node3D) -> void:
	var pn = pl.get("perfect_n")
	if pn != null:
		if int(pn) > _perfect_n: react("roll")
		_perfect_n = int(pn)
	var fr: Node = Game.main.get_node_or_null("FightReward") if Game.main else null
	var inf: bool = fr != null and fr.get("in_fight") == true
	if _was_fight and not inf and not Game.input_locked: react("cheer")
	_was_fight = inf

## the procedural pose for the current beat (model-local offsets on top of the drone's own bob and faces)
func _tick_act(dt: float) -> void:
	var drone: Node3D = d.drone
	act_t += dt
	var u := act_t
	var pp := Vector3.ZERO
	var pr := Vector3.ZERO
	var ap := 1.0
	var sq := 0.0
	match act:
		"roll":
			if u < 0.6: pr.z = smoothstep(0.0, 0.6, u) * TAU; pp.y = sin(u / 0.6 * PI) * 0.22
		"hop":
			if u < 0.7: pp.y = absf(sin(u / 0.35 * PI)) * 0.2 * (1.0 - u / 0.9); ap = 1.1
		"spin":
			if u < 1.2:
				pr.y = smoothstep(0.0, 0.7, u) * TAU; pp.y = sin(clampf(u / 0.7, 0, 1) * PI) * 0.25
				ap = 1.0 + 0.35 * sin(clampf(u / 1.2, 0, 1) * PI)
		"flinch":
			if u < 0.9:
				var k := clampf(minf(u / 0.06, (0.9 - u) / 0.6), 0.0, 1.0)
				pp.z = -0.18 * k; pr.x = -0.45 * k; pr.z = sin(u * 40.0) * 0.12 * k; ap = 1.0 - 0.4 * k; sq = 0.5 * k
		"cheer":
			if u < 1.6:
				pp.y = absf(sin(u / 0.4 * PI)) * 0.22
				if u > 0.8: pr.y = smoothstep(0.8, 1.5, u) * TAU
				ap = 1.15
		"duck":
			if u < 1.0:
				var k := clampf(minf(u / 0.07, (1.0 - u) / 0.7), 0.0, 1.0)
				pp.y = -0.22 * k; pr.x = 0.3 * k; pr.z = sin(u * 30.0) * 0.1 * k; ap = 1.0 - 0.45 * k; sq = 0.6 * k
		"point":
			if u < 2.2:
				var k := clampf(minf(u / 0.25, (2.2 - u) / 0.4), 0.0, 1.0)
				pr.x = 0.35 * k + sin(u * 9.0) * 0.05 * k; pp.z = 0.12 * k; ap = 1.2 * k + (1.0 - k)
				if u < 0.3: drone.jet_kick = maxf(drone.jet_kick, 0.6)
		"peek":
			if hide_k > 0.05:
				ap = 1.25; pr.z = sin(t * 2.2) * 0.3 * hide_k; pr.x = -0.15 * hide_k
		"curious":
			if u < 2.4:
				var k := clampf(minf(u / 0.3, (2.4 - u) / 0.4), 0.0, 1.0)
				pr.z = 0.2 * k * signf(sin(float(stats.get("look", 0)) * 1.7) + 0.01)
				sq = 0.45 * k * (1.0 - smoothstep(1.2, 1.5, u)); ap = lerpf(1.0, 0.9, k) if u < 1.2 else lerpf(1.0, 1.18, k)
	_ap = lerpf(_ap, ap, 1.0 - exp(-12.0 * dt))
	_sq_lid = lerpf(_sq_lid, sq, 1.0 - exp(-12.0 * dt))
	drone.pose_pos = pp
	drone.pose_rot = pr
	drone.aperture = _ap
	drone.squint = _sq_lid

## life switched off at runtime (the test): put the body back at rest
func rest() -> void:
	var drone: Node3D = d.drone
	if drone == null: return
	drone.pose_pos = Vector3.ZERO; drone.pose_rot = Vector3.ZERO; drone.aperture = 1.0; drone.squint = 0.0
	drone.jet_lean = Vector2.ZERO; drone.jet_kick = 0.0; drone.jet_max = 99.0
	act = ""; hide_t = 0.0; hide_k = 0.0; idle_t = 0.0; poi_on = false; poi_k = 0.0
