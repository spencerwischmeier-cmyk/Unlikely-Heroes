extends Node3D
## env42: the small ambient life of Vesk's home yard (built by env42.gd): a pulsing amber beacon on each gate
## pillar, a work lantern that flickers a little, and crows that sit on the gate, the porch beam and the heaps,
## take off when Vesk walks close (flap away, circle out of sight) and come back a while after he has left,
## plus two far crows circling over the yard. Everything sleeps while Vesk is far away; the crows are left out on
## phones (Device tier). Positions live in the Junkyard's original coordinates (this node sits under the level
## root, which the Spread pass moves as a group), so the player is compared through to_local.
## `--no-env42` leaves all of it out.

const R_SCARE := 6.5
const R_BACK := 16.0

const C561 := preload("res://scripts/level/crow561/crow561.gd")
var pulse_mats: Array = []     # { mat: StandardMaterial3D, base: float, rate: float, ph: float, flicker: bool }
var crows: Array = []          # { node, wl, wr, perch: Vector3, yaw: float, state: int, t: float, vel: Vector3, ph: float }
var circlers: Array = []       # { node, wl, wr, c: Vector3, r: float, h: float, spd: float, ph: float }
var gate: Node3D                # the sky pad's end gate (env42.gd): down while the lift is docked, up while it is away
var _lift: Node3D
var t := 0.0
var center := Vector3(0, 0, 84)
var _pp := Vector3.ZERO

func _player_pos() -> Vector3:
	var g := get_node_or_null("/root/Game")
	if g and g.get("player") and is_instance_valid(g.player): return to_local(g.player.global_position)
	return Vector3(0, 0, 200)

func _process(dt: float) -> void:
	_pp = _player_pos()
	if _pp.distance_to(center) > 80.0: return
	t += dt
	_gate(dt)
	for p in pulse_mats:
		var k: float
		if p.flicker: k = 0.8 + 0.2 * sin(t * 9.0 + p.ph) * sin(t * 5.3 + p.ph) + (0.0 if fmod(t * 0.37 + p.ph, 5.0) > 0.12 else -0.5)
		else: k = 0.55 + 0.45 * pow(0.5 + 0.5 * sin(t * p.rate + p.ph), 2.0)
		(p.mat as StandardMaterial3D).emission_energy_multiplier = p.base * k
	for c in crows: _crow(c, dt)
	for c in circlers:
		var a: float = t * c.spd + c.ph
		var n: Node3D = c.node
		n.position = c.c + Vector3(cos(a) * c.r, c.h + sin(a * 0.7) * 1.2, sin(a) * c.r)
		n.rotation.y = -a + PI           # tangent heading (the crow's nose is -z)
		n.rotation.z = -0.25
		_flap(c, 0.5 + 0.5 * sin(t * 0.8 + c.ph) > 0.35, dt)

func _gate(dt: float) -> void:
	if gate == null: return
	if _lift == null:
		var L: Node = get_parent()
		while L != null and not ("movers" in L): L = L.get_parent()
		if L == null: gate = null; return      # no level with movers above us: drop the gate logic
		for m in L.movers: if m.id == "junk_lookout": _lift = m.body
		if _lift == null: return
	var docked: bool = _lift.position.z - 2.25 < 121.5      # its north edge within about a metre and a half of the pad
	gate.position.y = move_toward(gate.position.y, -1.4 if docked else 0.0, 5.0 * dt)

func _flap(c: Dictionary, flapping: bool, _dt: float) -> void:
	var w := 0.35 * sin(t * 16.0 + c.ph) if flapping else 0.12
	(c.wl as Node3D).rotation.z = w
	(c.wr as Node3D).rotation.z = -w

# state 0 perched, 1 fleeing, 2 gone
func _crow(c: Dictionary, dt: float) -> void:
	var n: Node3D = c.node
	var d := _pp.distance_to(c.perch)
	match c.state:
		0:
			# a little head-bob / hop now and then
			var b := fmod(t * 0.9 + c.ph, 7.0)
			n.position.y = c.perch.y + (0.05 * sin(b * 40.0) if b < 0.3 else 0.0)
			_flap(c, false, dt)
			(c.wl as Node3D).rotation.z = 0.0; (c.wr as Node3D).rotation.z = 0.0
			if d < R_SCARE and _pp.y > c.perch.y - 5.0:
				c.state = 1; c.t = 0.0; C561.sit(c, false)
				var away: Vector3 = c.perch - _pp; away.y = 0.0
				away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
				c.vel = away * 5.0 + Vector3(0, 4.5, 0)
				c.vel = c.vel.rotated(Vector3.UP, randf_range(-0.6, 0.6))
		1:
			c.t += dt
			c.vel.y = lerpf(c.vel.y, 2.2, dt * 0.8)
			n.position += c.vel * dt
			n.rotation.y = atan2(-c.vel.x, -c.vel.z)
			n.rotation.z = 0.0
			_flap(c, true, dt)
			if c.t > 5.5:
				c.state = 2; c.t = 0.0; n.visible = false
		2:
			c.t += dt
			if c.t > 20.0 and _pp.distance_to(c.perch) > R_BACK:
				c.state = 0; C561.sit(c, true); n.visible = true; n.position = c.perch; n.rotation = Vector3(0, c.yaw, 0)
