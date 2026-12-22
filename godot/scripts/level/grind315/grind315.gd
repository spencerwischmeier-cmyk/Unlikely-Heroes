extends Node
## grind315 (2026-12-12): rail grinding feel pass. `--no-grind315` turns all of it off.
## The probe (`--grind315-probe`, grind315_probe.gd) rides every grind rail in level 1 from the intended entries and
## from awkward ones (mid-jump, dash, swing release, shallow angle, backwards, jumps and pops off, the twin-line hop,
## pause and a cutscene freeze mid-ride). What it found and what this changes:
##   - Freeze: a cutscene turns Vesk's processing off; if he was on a rail the grind loop kept playing through the
##     whole cutscene (player._post() is what turns it off, and it no longer runs). Silenced while he is frozen; it
##     comes back by itself if he is still riding when the cutscene hands back.
##   - Guards: rails31 / late197 put an invisible safety wall over edge railings (3 m up) that only Vesk collides with,
##     to keep him on the deck. Where a grind rail crosses such a railing, the ride carries him through it (a rail sets
##     his position), so on a jump, a pop or the end of the line he is on the outside of the wall, and the wall then
##     keeps him OUT: the Twin Lines near line crosses the viaduct's east railing 1.5 m before its cut end, and a pop
##     there hit the wall and dropped him into the clouds; a jump off the Cargo Docks line put him on a railing's top
##     bar on the outside of its wall, where rails31's hop-back-inside bounced him into the wall for as long as the stick
##     was left alone. While he is on a rail and for EXIT_T after he leaves one, a guard he runs into FROM ITS OUTSIDE
##     (outside its plane, and the contact pushes him away from the deck) stops blocking him (a collision exception)
##     until he is 0.5 m inside it or 4 m away, so he can come in over it. Guards he is inside of are never touched:
##     edge guards over a drop (rails31, late197) still hold him on the deck exactly as before.
##   - Hop: a rail hop (steer sideways and jump) is a full jump plus a 6.5 m/s side kick, and the steering turns his
##     momentum sideways too, so he crosses the other line near the top of the jump, 1.6-1.8 m above it, where the
##     catch (0.75 m above a rail, 1.0 m falling) doesn't take him: from the Twin Lines near line only 4 of 15 jump
##     points reached the twin. For HOP_T after a hop, a rail other than the one he left also catches him up to HOP_DY
##     above it when he passes within HOP_R of it across (the catch eases his body onto the line, player vis_off).
##   - Jumps off a rail: hook81's landing help (a nudge toward a pad when the flight would come down in the clouds, and
##     the ledge catch) started at a rail's end but not on a jump or a pop off a rail. It starts on those too, so a pop
##     off the yard descent, which throws him over the yard's south gap, or a jump off the Twin Lines near line past
##     its curve, can be brought in. (Not on a hop: that flight is aimed at the other line.)
##   - Pop carry: a pop (a jump in a rail's last metres) adds 15% speed and a big jump. At the bottom of the 58 m yard
##     descent that is 27 m/s, and the flight crossed the yard's 9.5 m of floor and came down in its south gap
##     (z -111..-119), with or without hook81's nudge. After a pop the flight is predicted (the player's gravity and
##     the stick-at-rest air drag, 0.05 s steps, rays down); only if it would come down in the clouds and a flight with
##     less sideways speed (down to POP_MIN of it) would land on a floor no more than 6 m below, the sideways speed is
##     cut to the fastest such. Pops that already land (the Pop Line onto its ledge, every other rail) are untouched.
##   - The RAIL HOP tip ("steer and jump to hop onto the next one") was asked for on every plain jump off any rail,
##     including the 12 of 14 rails with no line beside them; it is only asked for on a rail that has one.
## Per-rail numbers, before/after and the method: /mnt/project-files/manager/grind315/report.md.

const GUARD_LAYER := 1 << 9     # rails31.GUARD_LAYER (fight-only guards)
const ZONE_LAYER := 1 << 10     # rails31.ZONE_LAYER (always-up guards: rails31, late197, falls192, edge97)
const EXIT_T := 1.5             # s after leaving a rail that the outside of a guard doesn't block him
const NEAR := 4.0               # m: guards further than this are left alone
const TWIN_D := 7.0             # m: another rail this close, running the same way for 3 m or more, is "beside"
const HOP_T := 1.0              # s after a hop that the wider catch applies
const HOP_DY := 1.9             # m above a rail the catch reaches just after a hop (else 0.75, 1.0 falling)
const HOP_R := 1.0              # m across: the wider catch only when he passes this close over the line
const POP_MIN := 0.3            # a pop's sideways speed is never cut below this share of it

static var _args := OS.get_cmdline_user_args()
static func on() -> bool: return not _args.has("--no-grind315")

## player.gd _rail_trick: the RAIL HOP tip only on a rail with another line beside it
## player.gd _catch_rail: how far above a rail he may be for it to catch him
static var hop_left := 0.0
static var hop_from: Variant = null
static func dy_top(r: Dictionary, p: Vector3, q: Vector3, falling: bool) -> float:
	var top := 1.0 if falling else 0.75
	if hop_left > 0.0 and r != hop_from and Vector2(p.x - q.x, p.z - q.z).length() < HOP_R: return maxf(top, HOP_DY)
	return top

static var _twin := {}
static func tip_ok(r: Dictionary) -> bool:
	if not on() or Game.level == null: return true
	var key: int = (r.path as Node).get_instance_id() if r.has("path") and is_instance_valid(r.path) else 0
	if key == 0: return true
	if _twin.has(key): return _twin[key]
	var rails: Array = Game.level.get("rails")
	var has := false
	for o in rails:
		if o == r or not is_instance_valid(o.get("path")): continue
		if _beside(r, o): has = true; break
	_twin[key] = has
	return has

static func _beside(r: Dictionary, o: Dictionary) -> bool:
	var close := 0.0
	var u := 0.0
	while u < float(r.length):
		var p: Vector3 = r.path.to_global(r.curve.sample_baked(u))
		var ou: float = o.curve.get_closest_offset(o.path.to_local(p))
		var w: Vector3 = o.path.to_global(o.curve.sample_baked(ou))
		if w.distance_to(p) < TWIN_D and absf(w.y - p.y) < 2.5: close += 0.5
		u += 0.5
	return close >= 3.0

var r31: Node = null
var _inward := {}               # guard instance id -> inward (in its basis), from rails31's edges
var _cands_t := 0.0
var _edges_n := -1
var _off_t := 99.0
var _ex := {}                   # guard instance id -> guard body (exceptions in place)
var _froze := false
var _was_riding := false
var _last_v := Vector3.ZERO
var log_on := _args.has("--grind315-log")

func _physics_process(dt: float) -> void:
	var P: CharacterBody3D = Game.player
	if P == null or not is_instance_valid(P) or not P.is_inside_tree(): return
	# --- freeze: no grind loop while Vesk isn't processing (cutscenes)
	var frozen: bool = P.riding and not P.can_process()
	if frozen: Snd.loop("grind_loop", false)
	if frozen != _froze and log_on: print("[grind315] grind loop %s (Vesk %s)" % ["held off" if frozen else "back", "frozen" if frozen else "running"])
	_froze = frozen
	# --- leaving a rail: a hop opens the wider catch; a jump or a pop starts hook81's landing help
	hop_left = maxf(hop_left - dt, 0.0)
	if _was_riding and not P.riding:
		var lt: float = P.last_rail_t
		if lt > 0.6 and lt <= 0.8 and P.last_rail != null:         # _rail_trick's hop (last_rail_t 0.8; a rail end sets 1.2)
			hop_left = HOP_T; hop_from = P.last_rail
			if log_on: print("[grind315] hop at %s" % P.global_position.snapped(Vector3.ONE * 0.1))
		elif lt <= 0.0 and P.velocity.y > 5.0 and P.swing_hook == null:  # a jump or a pop
			var rr: Dictionary = P.rail
			var left: float = (float(rr.length) - P.rail_off) if P.rail_dir > 0.0 else P.rail_off
			if left < 3.6: _cap_pop(P)
			preload("res://scripts/hook81.gd").begin(P)
			if log_on: print("[grind315] rail jump at %s: hook81 landing help" % P.global_position.snapped(Vector3.ONE * 0.1))
	if P.riding: hop_left = 0.0
	var last_v := _last_v
	_last_v = P.velocity
	_was_riding = P.riding
	# --- guards: the outside of a guard doesn't block him on and just off a rail
	_off_t = 0.0 if P.riding or (P.swing_hook != null and preload("res://scripts/level/s692/s692.gd").ON) else _off_t + dt   # s692: just off a swing hook too
	if _off_t >= EXIT_T:
		if not _ex.is_empty(): _clear(P)
		return
	_cands_t -= dt
	if _cands_t <= 0.0: _cands_t = 3.0; _find()
	var pp := P.global_position
	# only a guard he actually ran into from its outside (the slide normal points out of the deck) stops blocking; a
	# guard he is inside of is never touched, so edge guards over a drop still hold him on the deck
	for k in P.get_slide_collision_count():
		var sc := P.get_slide_collision(k)
		var g = sc.get_collider()
		if not (g is StaticBody3D) or not _inward.has(g.get_instance_id()) or _ex.has(g.get_instance_id()): continue
		var inward: Vector3 = (g as StaticBody3D).global_basis * (_inward[g.get_instance_id()] as Vector3); inward.y = 0.0
		var outside := (pp - (g as StaticBody3D).global_position).dot(inward) < 0.0
		if outside and sc.get_normal().dot(inward) < -0.3:
			P.add_collision_exception_with(g); _ex[g.get_instance_id()] = g
			# the bump took his speed into the wall: give back what he had a frame ago, so he carries on over it
			if Vector2(last_v.x, last_v.z).length() > Vector2(P.velocity.x, P.velocity.z).length(): P.velocity.x = last_v.x; P.velocity.z = last_v.z
			if log_on: print("[grind315] pushed against guard %s from outside at %s: lets him in" % [g.name, pp.snapped(Vector3.ONE * 0.1)])
	# back to normal once he is inside it (or well away from it)
	for id in _ex.keys():
		var g2: StaticBody3D = _ex[id]
		if not is_instance_valid(g2): _ex.erase(id); continue
		var inw: Vector3 = g2.global_basis * (_inward[id] as Vector3); inw.y = 0.0
		var d := pp - g2.global_position
		if d.dot(inw) > 0.5 or Vector2(d.x, d.z).length() > NEAR + _half_len(g2):
			P.remove_collision_exception_with(g2); _ex.erase(id)

## a pop's predicted flight: where it comes down (floor point) or Vector3.INF (the clouds)
func _land(P: CharacterBody3D, v0: Vector3) -> Vector3:
	var ss := P.get_world_3d().direct_space_state
	var p := P.global_position; var v := v0
	var t := 0.0
	const G := 28.0
	while t < 4.0:
		var dt := 0.05
		var g := 0.7 if absf(v.y) < 2.5 else (1.25 if v.y < 0.0 else 1.0)
		v.y = maxf(v.y - G * dt * g, -30.0)
		var drag := 0.35 if t < 0.7 else 2.5
		var k := exp(-drag * dt); v.x *= k; v.z *= k
		var np := p + v * dt
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), np); q.collision_mask = 1; q.exclude = [P.get_rid()]
		var h := ss.intersect_ray(q)
		if not h.is_empty():
			if (h.normal as Vector3).y > 0.7: return h.position
			return h.position     # a wall: he stops against it (counts as not the clouds; ledge catch / slide handle it)
		p = np; t += dt
		if p.y < P.global_position.y - 30.0: break
	return Vector3.INF

func _cap_pop(P: CharacterBody3D) -> void:
	var v := P.velocity
	var y0 := P.global_position.y
	var full := _land(P, v)
	if full != Vector3.INF and full.y > y0 - 6.0: return
	var k := 0.95
	while k >= POP_MIN - 0.001:
		var lp := _land(P, Vector3(v.x * k, v.y, v.z * k))
		if lp != Vector3.INF and lp.y > y0 - 6.0:
			P.velocity.x = v.x * k; P.velocity.z = v.z * k
			if log_on: print("[grind315] pop at %s would come down in the clouds: sideways speed x%.2f (%.1f -> %.1f m/s)" % [P.global_position.snapped(Vector3.ONE * 0.1), k, Vector2(v.x, v.z).length(), Vector2(v.x, v.z).length() * k])
			return
		k -= 0.05
	if log_on: print("[grind315] pop at %s: no slower flight lands either, left alone" % P.global_position.snapped(Vector3.ONE * 0.1))

func _clear(P: CharacterBody3D) -> void:
	for id in _ex:
		if is_instance_valid(_ex[id]): P.remove_collision_exception_with(_ex[id])
	_ex.clear()

## the guard's long half-length (its box)
func _half_len(g: StaticBody3D) -> float:
	for c in g.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			var s: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
			return maxf(s.x, s.z) * 0.5
	return 1.0

## Vesk is level with the guard along its length (not past one of its ends)
func _along(g: StaticBody3D, pp: Vector3) -> bool:
	for c in g.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			var cs := c as CollisionShape3D
			var l: Vector3 = cs.global_transform.affine_inverse() * pp
			var s: Vector3 = (cs.shape as BoxShape3D).size
			return absf(l.x) <= s.x * 0.5 + 0.6 and absf(l.z) <= s.z * 0.5 + 0.6
	return false

const S427 := preload("res://scripts/level/spike427/spike427.gd")
func _find() -> void:
	if r31 == null or not is_instance_valid(r31):
		r31 = null
		if S427.ON and Game.main:      # spike427: main.gd adds the systems by file name: rails31.gd is Main/Rails31
			var c: Node = Game.main.get_node_or_null("Rails31")
			if c and c.get_script() and str(c.get_script().resource_path).ends_with("rails31.gd"): r31 = c
		if r31 == null or S427.CHECK:
			var f: Node = null
			for c in get_tree().root.find_children("*", "Node", true, false):
				if c.get_script() and str(c.get_script().resource_path).ends_with("rails31.gd"): f = c; break
			if S427.CHECK and r31 != null: S427.check("grind315 rails31", f == r31)
			r31 = f
	if r31 == null: return
	var edges: Dictionary = r31.get("edges")
	if edges == null or edges.size() == _edges_n: return
	_edges_n = edges.size()
	_inward.clear()
	for id in edges:
		var g = instance_from_id(id)
		if is_instance_valid(g) and g is StaticBody3D and ((g as StaticBody3D).collision_layer & (GUARD_LAYER | ZONE_LAYER)) != 0:
			_inward[id] = edges[id]
