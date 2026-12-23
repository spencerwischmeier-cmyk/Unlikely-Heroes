extends RefCounted
## swing380 (`--no-swing380` = off): swinging reads smoothly. Probe: swing380_probe.gd (`--swing380-probe`).
## Measured (4 hook chains x 9 human-like variants x 3 jittered reps): the first swing of every chain except the gardens one starts
## on a deck or ledge, and player.gd flies the arc by SETTING the position (a pendulum from the hook, no collision). A pendulum
## first swings DOWN, so for the first ~0.1-0.3 of the arc Vesk's body sinks into the deck he launched from (legs through the floor,
## 15% of all swing frames), the rope's hand end goes below the deck edge so the line cuts through it, and the camera's pivot (it
## follows his body) ends up inside the deck: the boom cast starts inside a solid, returns 0 and the lens collapses into his head
## (boom 0.11 m, lens jumps of 2-5 m in one frame, mast and docks chains).
## Fix (player.gd _step_swing, 2 lines): in the first half of the arc a ball the width of his body is dropped from 3 m above the
## arc point; if it lands on a floor above the arc point his body rides that floor instead (so it leaves a deck edge on a curve
## instead of sinking through the corner). When the floor ends the lift eases away at LIFT_EASE m/s (never a one-frame drop, which
## the camera follows) and is always gone by K_GONE, before the release at 0.8. The arc itself, its timing, the release point and
## the release speed are unchanged (the position is recomputed from the arc every frame), so routes, reach and difficulty stay the
## same (paired: all 108 attempts end at the same spot). The rope now leaves from the DRAWN body's hand (it left from the logical
## body, so while the swing carry's vis_off eased out the line hung up to 1.6 m off his hand).
## Tried and dropped: pushing the body out of deck SIDES (jittered him sideways: more lens jumps), leaving the solid the camera
## pivot sits in out of the boom cast, and a look-ahead boom cast (neither changed the snaps). The snaps left are the docks and
## mast arcs passing under a deck lip / beside the mast pylon (route geometry; see the report).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-swing380")
const LIFT_MAX := 3.0     # never lift the body more than this (a floor further above the arc point is not the launch deck)
const K_MAX := 0.5        # only look for a floor in the first half of the arc (the downswing)
const R := 0.38           # body radius (player.gd capsule)
const K_GONE := 0.65      # the lift is always fully gone by here (release is at 0.8)
const LIFT_EASE := 6.0    # m/s: how fast the lift goes away once the floor ends
static var _q: PhysicsShapeQueryParameters3D = null

## the body position for this swing frame: the arc point, or the floor it would sink into
static func ride(p: CharacterBody3D, at: Vector3, k: float) -> Vector3:
	if not ON: return at
	var want := 0.0
	if k <= K_MAX:
		if _q == null:
			_q = PhysicsShapeQueryParameters3D.new(); _q.collision_mask = 1
			var sp := SphereShape3D.new(); sp.radius = R; _q.shape = sp
		_q.transform = Transform3D(Basis(), at + Vector3(0, R + LIFT_MAX, 0)); _q.motion = Vector3(0, -LIFT_MAX - 0.02, 0)
		_q.exclude = [p.get_rid()]
		var ss := p.get_world_3d().direct_space_state
		var f := ss.cast_motion(_q)
		# f[0] == 0: the ball starts inside something (a wall or beam above the arc point): not a floor under him
		if f.size() == 2 and f[0] > 0.0 and f[0] < 1.0: want = maxf(0.0, LIFT_MAX - f[0] * (LIFT_MAX + 0.02) + 0.02)
	var was: float = p.get_meta(&"s380_lift", 0.0)
	if k < float(p.get_meta(&"s380_k", 0.0)) - 0.001 or (p.get_meta(&"s380_h") if p.has_meta(&"s380_h") else null) != p.swing_hook: was = 0.0   # a new swing
	p.set_meta(&"s380_k", k); p.set_meta(&"s380_h", p.swing_hook)
	var lift := maxf(want, was - LIFT_EASE * p.get_physics_process_delta_time())
	lift = clampf(lift, 0.0, LIFT_MAX * clampf((K_GONE - k) / 0.25, 0.0, 1.0))   # always gone by K_GONE: the release (k 0.8) is never moved
	if lift != was: p.set_meta(&"s380_lift", lift)
	preload("res://scripts/level/swingcam493/swingcam493.gd").eased(p, was, lift)   # swingcam493: a lift step eases on screen (`--no-swingcam493`)
	return at + Vector3(0, lift, 0)

## the rope's hand end: the drawn body's hand (the body is drawn at vis_off while a snap eases out), not the logical one
static func hand(p) -> Vector3:
	var hd: Vector3 = p.global_position + Vector3(0, 1.2, 0)
	if not ON: return hd
	_note(p)
	return hd + (p.vis_off as Vector3)

## ---- chain carry (player.gd _start_swing, 1 line) ----
## Measured: 33 of the 34 failed human-like attempts were two-hook chains where the second swing started with the first swing's
## speed gone. Between the hooks of the mast and docks chains (and the grove) there is a deck right under the second hook: a release
## that comes down on it (a slightly later press, a few degrees off line, a slower run-in) lands or ledge-catches there, Vesk stops,
## and the second press then starts a swing from a stand: a short dead-hang arc (a press under the hook gave an 8 deg arc whose plane
## was the 1 m offset to the hook, so it threw him SIDEWAYS off the pier into the water). swing232 already carries the release speed,
## but only for a press within 0.3 s that the normal finder did not offer and only from his CURRENT speed.
## Rule: a swing started within CHAIN_WIN s of letting go of a different hook, (a) while his speed is under KEEP of the speed he let
## go with, or (b) from under UNDER m of the spot below the hook, starts with his speed ((a): the speed he let go with): the arc's plane is his release direction and it starts at the phase whose speed matches
## (swing232's speed-matched start, same arc shape and time). Chains that keep their speed never take this path.
## Not done (measured, see the report): also matching the speed of an in-air second press that player.gd's run-in carry slows (its
## start phase is capped at k 0.16). It lifts the mast and docks chains but the grove chain is tuned to that slower second swing and
## then lands on its far edge or past it (grove 20 -> 18/27), so it would change the routes.
const CHAIN_WIN := 0.5
const KEEP := 0.7
const UNDER := 2.0     # m: closer than this to under the hook, the offset is no plane for the arc
const MIN_SPD := 6.0

## called every swing frame from hand() (after player.gd set the arc velocity): the speed and plane he will let go with
static func _note(p) -> void:
	var hv := Vector3(p.velocity.x, 0, p.velocity.z)
	p.set_meta(&"s380_rel", {"f": Engine.get_physics_frames(), "v": hv + hv.normalized() * 2.0, "h": p.swing_hook})

static func chain(p, h: Node3D) -> bool:
	if not ON or not p.has_meta(&"s380_rel"): return false
	var r: Dictionary = p.get_meta(&"s380_rel")
	if r.h == h or float(Engine.get_physics_frames() - int(r.f)) / Engine.physics_ticks_per_second > CHAIN_WIN: return false
	var rv: Vector3 = r.v
	var hv := Vector3(p.velocity.x, 0, p.velocity.z)
	var rel: Vector3 = p.global_position - h.global_position
	var lost := hv.length() < rv.length() * KEEP
	# (b) pressed nearly under the hook: player.gd takes the arc's plane from the offset to the hook, so a 1 m offset sideways
	# gives a sideways 8 deg arc with none of his speed (it threw him off the docks pier into the water)
	var under := Vector2(rel.x, rel.z).length() < UNDER
	if not (lost or under): return false
	var spd := minf(maxf(hv.length(), rv.length()) if lost else hv.length(), 16.0)
	if spd < MIN_SPD: return false
	var vdir := rv / rv.length() if lost else hv / hv.length()
	var s := rel.dot(vdir)
	var lat := Vector3(rel.x, 0, rel.z) - vdir * s
	var down := -rel.y
	if lat.length() > 2.2 or down < 1.5: return false
	var L := Vector2(s, down).length()
	var th := atan2(s, down)
	var A := minf(maxf(spd * 1.05 / (L * PI * 0.588) * 0.9, absf(th) * 1.3), 1.3)
	if absf(th) >= A * 0.78: return false
	var k0 := acos(clampf(-th / A, -1.0, 1.0)) / PI
	if k0 > 0.7: return false
	p.swing_hook = h; p.swing_L = L; p.swing_A = A; p.swing_dirv = vdir
	p.swing_t = k0 * 1.05; p.swing_t0 = p.swing_t
	var at: Vector3 = h.global_position + vdir * L * sin(th) + Vector3(0, -L * cos(th), 0)
	p.vis_off = (p.vis_off + p.global_position - at).limit_length(1.6)
	p.s232 = {"last": h}
	p.remove_meta(&"s380_rel")
	if OS.get_cmdline_user_args().has("--swing380-trace"): print("   [s380 chain] spd=%.1f A=%.0f k0=%.2f L=%.1f" % [spd, rad_to_deg(A), k0, L])
	return true

## ---- camera: Vesk under an overhang mid-swing (camera_rig, 1 line after the boom limiters) ----
## The docks hook 6 arc passes under a deck lip and the mast arcs beside the MastPylon: for a moment Vesk is below the lip while the
## lens is out over it, the pivot (pulled to his head by _safe_pivot) and the boom cast meet the lip, and the boom was cut from ~4 m
## to 0.11 m in ONE frame (a 4 m lens snap into his head and back). While he swings, and HOLD s after, the boom may only come in at
## EASE_IN m/s and the pivot drop at PIV_EASE m/s: a short cut eases in over a few frames instead (the lens may sit behind the lip that long). The lip is not moved.
const HOLD := 0.3
const EASE_IN := 12.0
const PIV_EASE := 12.0
static var CAM_ON: bool = not OS.get_cmdline_user_args().has("--no-swing380-cam")   # this camera part alone off (for A/B)
static func ease_boom(rig: Node3D, len: float, dt: float) -> float:
	if not ON or not CAM_ON: return len
	var t = rig.get("target")
	if t == null or not ("swing_hook" in t): return len
	var f := Engine.get_physics_frames()
	if t.swing_hook != null: rig.set_meta(&"s380_sw", f)
	var since := float(f - int(rig.get_meta(&"s380_sw", -100000))) / Engine.physics_ticks_per_second
	var prev: float = rig.get_meta(&"s380_boom", len)
	var out := len
	var py: float = rig.global_position.y
	if since <= HOLD:
		out = maxf(len, prev - EASE_IN * dt)
		# the pivot too: _safe_pivot drops it to his head in one frame when the lip comes between (0.65 m a frame seen)
		py = maxf(py, float(rig.get_meta(&"s380_piv", py)) - preload("res://scripts/level/f852/f852.gd").rate(rig) * dt)     # f852: faster the further he is below (was PIV_EASE)
		rig.global_position.y = py
	rig.set_meta(&"s380_boom", out); rig.set_meta(&"s380_piv", py)
	return out

## ---- the docks cargo lift as a cam187 hide unit (cam187._refresh, 1 line) ----
## Mid-swing off Pier C (hook 6) the line from the lens to Vesk is blocked for k 0.31-0.44: first by the Pier C deck's own edge, then
## by the parked "cargo_lift" platform (w_routes.gd, an unpowered moving_platform beside the pier). The lift is a small separate body,
## so cam187 may now take it off the picture like a container (rays through the picture, never while he stands on it, back 0.6 s
## after). The pier deck is NOT a unit: it is one 16 x 16 m slab and hiding it would drop the whole pier out of the picture.
static var _units: Array = []
static func units(L: Node) -> Array:
	if not ON or not CAM_ON or L == null: return []
	# re-listed on every cam187 refresh (2 s): plat173 dresses the lift late (its hazard-painted Plat173Body), and that is the
	# yellow-black face that filled the picture; one unit dict is kept so cam187's hide key stays the same
	for mv in L.get("movers") if L.get("movers") != null else []:
		if mv.get("id", "") != "cargo_lift" or not is_instance_valid(mv.body): continue
		var ms: Array = (mv.body as Node).find_children("*", "MeshInstance3D", true, false)
		if ms.is_empty(): continue
		if _units.is_empty() or not is_instance_valid(_units[0].ms[0]): _units = [{ ms = ms, box = AABB(), name = "s380:cargo_lift" }]
		elif (_units[0].ms as Array).size() != ms.size():
			# keep the first mesh first (it is the key); add the late pieces
			for m in ms: if not (_units[0].ms as Array).has(m): (_units[0].ms as Array).append(m)
	return _units
