extends Node
## close431 (`--no-close431`, PC only): enemies up close behave believably around Vesk.
## Measured with close431_log.gd (`--close431-log=<file>`, `--close431-perch` puts an idle Vesk up on a ledge) over every
## level 1 zone fight and the boss: idle Vesk (et-god), the weak bot, the weak bot wrenching rollers, Vesk on a perch.
## Most of it was already clean (no bot inside Vesk, no snap turns over 900 deg/s, nothing freezing under him on a ledge,
## no endless circling). What this changes, with the bots' own steering (no speed, damage, attack rate, aggression or
## how-many-at-once changes):
##   pinned   a Scrap / Plated Roller that has taken its turn but is pressed against something between it and Vesk
##            (a terrace stall counter, 2.2-2.5 m from him: inside the 2.6 m where its detour starts and outside the
##            1.9 m it fuses at) pushed into it for as long as he stood there (a minute in idle runs), bouncing off it
##            and off the next roller (separation) back and forth, and sinking into that roller. See pinned().
##   crew     Work-Crew Rollers steer only to their goal and don't collide with each other, so on a charge or a
##            close march (all goals at Vesk) they rolled into one another. Now each eases out of a crewmate closer
##            than APART. (Also holding them 1 m off Vesk was tried: it kept them in bump reach longer, Container Row
##            got harder, so it's out; the short stuck-on-his-capsule spells after a bump are left.)
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-close431")
static var PC := not Device.phone()

const HOLD := 2.5
const APART := 0.9

static func usable() -> bool:
	return ON and PC

## enemy_roller.gd, after _detour: the chase/committed steer of a roller that can't get at Vesk from where it is.
## "Pinned": 1.9-3.4 m from him (closer than its detour starts, farther than it fuses), no line from it to him
## (something in between), and no closer for PIN_T s. It then holds still where it is for HOLD s (only easing out of
## a bot it is inside of) and goes again at once if Vesk moves 1 m or the line clears. (Backing it off the counter
## let it find the way round in paired runs and made the terrace harder, so it stays put: same reach as before.)
const PIN_T := 1.0
static func pinned(b: CharacterBody3D, want: Vector3, dirn: Vector3, dist: float, dt: float) -> Vector3:
	if not ON or not PC: return want
	var now: float = preload("res://scripts/level/f973/f973.gd").sec()
	var h: Dictionary = b.get_meta("c431", {})
	var pp: Vector3 = b.player.global_position
	if dist > 3.4 or dist < 1.9 or not b.is_on_floor():
		if not h.is_empty(): b.set_meta("c431", {})
		return want
	h.ray = float(h.get("ray", 0.0)) - dt
	if h.ray <= 0.0:
		h.ray = 0.25
		var q := PhysicsRayQueryParameters3D.create(b.global_position + Vector3(0, 0.5, 0), pp + Vector3(0, 0.9, 0))
		q.collision_mask = 1; q.exclude = [b.get_rid(), b.player.get_rid()]
		h.blocked = not b.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if float(h.get("until", 0.0)) > now:
		if (pp - (h.pp as Vector3)).length() > 1.0 or not h.blocked:
			h.until = 0.0; h.t = 0.0; b.set_meta("c431", h); return want
		b.set_meta("c431", h)
		# holds where it was pinned (no more pushing into the counter or bouncing off the roller beside it): only a
		# push off a bot it is inside of, so where it can and can't get to is the same as before
		return _apart(b, 1.0) * 1.2
	if not h.get("blocked", false):
		h.t = 0.0; b.set_meta("c431", h); return want
	if float(h.get("t", 0.0)) <= 0.0 or dist < float(h.get("d0", 9.0)) - 0.4: h.d0 = dist; h.t = 0.0
	h.t = float(h.t) + dt
	if h.t > PIN_T:
		h.until = now + HOLD; h.pp = pp; h.at = b.global_position; h.t = 0.0
	b.set_meta("c431", h)
	return want

## a push out of any bot closer than r (bodies inside each other), strongest at the centre
static func _apart(m: Node3D, r: float) -> Vector3:
	var push := Vector3.ZERO
	for o in m.get_tree().get_nodes_in_group("bots"):
		if o == m or not (o is CharacterBody3D) or o.get("dead") or o.get("collision_mask") == 0: continue
		var d: Vector3 = m.global_position - (o as Node3D).global_position; d.y = 0
		var l := d.length()
		if l < r and l > 0.01: push += d / l * (r - l) / r
	return push.limit_length(1.0)

## enemy_crew_roller.gd: a crew roller's goal steer, eased out of a crewmate it has rolled into (no change to where
## it goes: only while their bodies overlap).
static func crew(m: CharacterBody3D, want: Vector3) -> Vector3:
	if not ON or not PC: return want
	return want + _apart(m, APART) * 2.0
