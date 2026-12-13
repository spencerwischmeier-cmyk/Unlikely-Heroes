extends Node
## idle367 (2026-12-13): enemies look alive before and between fights. Builds on foes228 (the pre-fight life and the
## "noticed you" beat) and botmove355 (drawn motion); existing models and motion only. Off with `--no-idle367`.
## Logger: idle367_log.gd (`--idle367-log=<dir>/<tag>`). Measured in zone fights and the crew / mix test arenas.
## Found:
##   CREW   an unaware Work Crew shuffled forward and back on one shared sine (heading * sin(t*0.5 + i*2)), so every
##          member started and stopped on the same beat (SYNC 42 of ~240 moves in a minute) and, as the sway reversed, its
##          head swung round 180 deg at the full 420 deg/s turn rate while standing (SPIN 3-6 a minute); the hammering was
##          one random member at a time for the whole crew.
##          Now each member keeps its own small round of busy work on its own clock: walks a step or two to a spot near
##          its place in the line, faces it and hammers at it a few times (the existing build swing, sparks and clank),
##          looks round (head turn capped at 150 deg/s while unaware), and goes again. The crewmates' grumble chat stays.
##   Rollers, Plated Rollers and hornets: foes228's wander loops / drift already start each bot on its own random clock;
##   no freezes or in-step moves of note were measured, so they are unchanged.
## Aggro is untouched: foes228's phase() still decides when a bot or crew notices Vesk (sight from the crew node, which
## does not move, a hit, an alert or the 7 s wait), and nothing here runs once the crew has noticed him.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-idle367")
const IDLE_TURN := deg_to_rad(150.0)
const REACH := 2.2              # m round a member's place in the line its busy work stays within

## foes228.crew, unaware (phase 0): one member's busy work. `slot` is the member's place in the line. True when handled.
static func crew_member(c: Node3D, m: CharacterBody3D, slot: Vector3, dt: float) -> bool:
	if not ON: return false
	var s: Dictionary = m.get_meta(&"i367", {})
	if s.is_empty():
		var rng := RandomNumberGenerator.new(); rng.seed = int(m.get_instance_id())
		s = {rng = rng, mode = "", t = rng.randf_range(0.2, 1.6), spot = slot, look = 0.0, hits = 0, hit_t = 0.0, turn0 = m.turn_max}
		m.set_meta(&"i367", s)
	var rng: RandomNumberGenerator = s.rng
	m.has_goal = true
	m.turn_max = IDLE_TURN
	s.t = float(s.t) - dt
	match String(s.mode):
		"walk":
			m.goal = s.spot; m.speed_mul = 0.3
			var to: Vector3 = (s.spot as Vector3) - m.global_position; to.y = 0.0
			if to.length() > 0.1: m.face_dir = to.normalized()
			if to.length() < 0.45 or float(s.t) <= 0.0:
				s.mode = "work" if rng.randf() < 0.65 else "look"
				s.t = rng.randf_range(2.0, 3.6) if s.mode == "work" else rng.randf_range(1.4, 2.6)
				s.hits = 0; s.hit_t = rng.randf_range(0.2, 0.6)
				s.look = rng.randf() * TAU
		"work":
			m.goal = m.global_position
			s.hit_t = float(s.hit_t) - dt
			if float(s.hit_t) <= 0.0 and m.build_t <= 0.0 and m.shoot_t < 0.0:
				# a short burst of hammering at the spot in front of it (the crew's own build swing and clank)
				s.hit_t = rng.randf_range(1.0, 1.8)
				m.build_t = rng.randf_range(0.6, 0.9)
				var at: Vector3 = m.global_position + m.face_dir * 0.8 + Vector3(0, 0.6, 0)
				Snd.at("melee_hit", at, -17, 0.2, 0.08)
				FX.sparks(at, Color(1, 0.8, 0.4), 3, 2.5)
		"look":
			m.goal = m.global_position
			var a: float = float(s.look) + sin(m.t * 0.9 + float(int(m.get_instance_id()) % 7)) * 0.9
			m.face_dir = Vector3(sin(a), 0, cos(a))
		_:
			m.goal = m.global_position
	if String(s.mode) != "walk" and float(s.t) <= 0.0:
		# next: a step or two to another spot round its place (on the floor, no wall between)
		s.mode = "walk"; s.t = 3.0
		var spot: Vector3 = slot
		for k in 4:
			var ang := rng.randf() * TAU
			var p: Vector3 = slot + Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(0.6, REACH)
			p.y = m.global_position.y
			if _ok(m, p): spot = p; break
		s.spot = spot
	return true

static func _ok(m: Node3D, p: Vector3) -> bool:
	var sp := m.get_world_3d().direct_space_state
	var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -1.6, 0), 1))
	if h.is_empty() or absf(float(h.position.y) - m.global_position.y) > 0.7: return false
	var a := m.global_position + Vector3(0, 0.5, 0)
	return sp.intersect_ray(PhysicsRayQueryParameters3D.create(a, Vector3(p.x, a.y, p.z), 1)).is_empty()

## once the crew has noticed Vesk: its fighting turn rate back (this node, after the crews have run)
func _physics_process(_dt: float) -> void:
	if not ON: return
	for c in get_tree().get_nodes_in_group("crews"):
		if not c.has_meta("f228") or int((c.get_meta("f228") as Dictionary).ph) == 0: continue
		var ms = c.get("members")
		if not (ms is Array): continue
		for m in ms:
			if is_instance_valid(m) and m.has_meta(&"i367"):
				m.turn_max = float((m.get_meta(&"i367") as Dictionary).turn0)
				m.remove_meta(&"i367")
