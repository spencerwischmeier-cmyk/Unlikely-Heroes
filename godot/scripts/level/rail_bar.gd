extends Node3D
## A striped boom bar across a locked grind rail's mouth (geo23, built by areas/x_geo23.gd: the dish rail on the
## Signal Mast dish deck, the Gardens Express on the Roof Gardens).
## While the rail is locked (the dish fight) the bar is down and solid, so a strafe or a back-step through the
## railing gap no longer drops Vesk off the deck; the moment the rail unlocks it swings up out of the way and
## its collider goes. Watches the rail's `locked` flag, so a loaded save or the traversal test works too.
## Lift mode (`mover` set): down unless the mover (the cargo lift) is within OPEN_R of its stop at `dock`.
## audio35 (`--no-audio35`): a motor whirr and clunk as it swings up, a clack as it comes down (near Vesk only).

var level: Node
var rail := -1
var arm: Node3D
var body: CollisionShape3D
var up_t := -1.0
var mover: Node3D = null
var dock := Vector3.ZERO
var mv: Dictionary = {}      # geo26: the level's mover entry; where the lift is this step (see lift_pos)
var w := 2.0                 # arm length (along local -x)
const OPEN_R := 2.0
var open_r := OPEN_R         # geo26: per gate (the yard's sideways pallet opens only when it's nearly docked)
var age := 0.0               # audio35: a bar settling as the level loads stays quiet
const A35 := preload("res://scripts/audio35.gd")
static var H352_ON := not OS.get_cmdline_user_args().has("--no-hinge352")
const DOWN_S := 0.45      # hinge352: the fall's length
var down_t := -1.0; var down_from := 0.0; var landed := false

var side_done := false
const O736 := preload("res://scripts/level/o736/o736.gd")
var _nap := 0
var _nap_dt := 0.0

func _init() -> void: add_to_group("swim579_late")      # g1102: a bar may first swing long after the load

## o736: with Vesk far off, a bar that is lying still or fully up only looks at its rail or lift every 8th tick
func _physics_process(dt: float) -> void:
	if O736.ON and side_done and _nap > 0:
		_nap -= 1; _nap_dt += dt
		return
	_step(dt + _nap_dt)
	_nap_dt = 0.0
	if O736.ON and age > 1.0 and down_t < 0.0 and (up_t >= 0.7 or (up_t < 0.0 and arm.rotation.z == 0.0)):
		var p: Node3D = Game.player
		if p and p.global_position.distance_squared_to(global_position) > 1600.0: _nap = 7

func _step(dt: float) -> void:
	age += dt
	if not side_done and age > 0.3 and H352_ON:     # hinge352 (beta pass 50): arm beside its post, clear of the railing
		side_done = true; preload("res://scripts/level/hinge352/hinge352.gd").side_mount(self)
	var locked: bool
	if mover: locked = lift_pos().distance_to(dock) > open_r
	elif level == null or rail < 0 or rail >= level.rails.size(): return
	else: locked = level.rails[rail].locked
	if locked:
		if up_t >= 0.0 and not _player_in_line():     # locked again (a story replay; the lift leaving): swing back down
			up_t = -1.0
			if H352_ON: down_t = 0.0; down_from = arm.rotation.z
			else:
				body.disabled = false
				if age > 1.0: A35.bar(arm.global_position, false, mover != null)     # audio35: a clack coming down
		elif up_t >= 0.0: return
		if H352_ON and down_t >= 0.0:
			# hinge352: the bar falls (slow off the top, quicker as it drops), lands with a clack and a small kick back
			# up; its collider comes on once the bar is low enough to read as across the way (not while it is still up)
			down_t += dt
			var k := minf(down_t / DOWN_S, 1.0)
			var a := down_from * (1.0 - k * k)
			if down_t > DOWN_S: a = -sin(minf((down_t - DOWN_S) / 0.16, 1.0) * PI) * 0.05
			arm.rotation.z = a
			if body.disabled and a > -0.6 and not _player_in_line(): body.disabled = false
			if down_t > DOWN_S + 0.16 and body.disabled:      # Vesk stepped into its line as it fell: solid once he is out
				if not _player_in_line(): body.disabled = false
				arm.rotation.z = 0.0
				return
			if k >= 1.0 and not landed:
				landed = true
				if age > 1.0: A35.bar(arm.global_position, false, mover != null)     # audio35: the clack, as it lands
			if down_t > DOWN_S + 0.16: down_t = -1.0; arm.rotation.z = 0.0
			return
		arm.rotation.z = minf(0.0, arm.rotation.z + get_physics_process_delta_time() * 4.0)
		return
	down_t = -1.0; landed = false
	if up_t < 0.0:
		up_t = 0.0; body.disabled = true
		if age > 1.0: A35.bar(arm.global_position, true, mover != null)     # audio35: a whirr and clunk going up
	up_t = minf(up_t + dt, 0.7)
	# swings up past vertical and settles back (a little cartoon bounce)
	var k := up_t / 0.7
	arm.rotation.z = -lerpf(0.0, PI * 0.5, 1.0 - pow(1.0 - k, 3.0)) - sin(k * PI) * 0.18
	if H352_ON: arm.rotation.z = maxf(arm.rotation.z, -_up_limit())    # hinge352: never up into a roof or beam over it

## hinge352: how far the arm may swing up without its outer part entering scenery (a canopy over the cargo lift's stop
## caught the raised tip). Worked out once, the first time it opens; things the arm already touches lying down
## (the post it rests on) don't count.
var up_lim := -1.0
func _up_limit() -> float:
	if up_lim >= 0.0: return up_lim
	up_lim = PI * 0.5 + 0.18
	var space := get_world_3d().direct_space_state
	var sh := BoxShape3D.new(); sh.size = Vector3(maxf(w - 0.4, 0.2), 0.11, 0.11)
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collide_with_areas = false
	q.collision_mask = 1      # the world itself (not rails31's Vesk-only guards, which ride on this bar's body)
	var own: Array[RID] = []
	var sb := body.get_parent() as CollisionObject3D
	if sb: own.append(sb.get_rid())
	var at := func(a: float) -> Array:
		q.transform = global_transform * Transform3D(Basis(), arm.position) * Transform3D(Basis(Vector3.BACK, -a), Vector3.ZERO) \
			* Transform3D(Basis(), Vector3(-(w + 0.4) * 0.5, 0, 0))
		q.exclude = own
		return space.intersect_shape(q, 16).map(func(h): return h.rid)
	own.append_array(at.call(0.0))
	var a := PI * 0.5 + 0.18
	while a > 0.9:
		if at.call(a).is_empty(): break
		a -= 0.03
	up_lim = a
	if Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--hinge352-probe")):
		var why := []
		for t in [PI * 0.5, 1.3, 1.0]:
			q.transform = global_transform * Transform3D(Basis(), arm.position) * Transform3D(Basis(Vector3.BACK, -t), Vector3.ZERO) * Transform3D(Basis(), Vector3(-(w + 0.4) * 0.5, 0, 0))
			for h in space.intersect_shape(q, 8):
				var co: Node = h.collider
				var cs := (co.get_child(h.shape) if co and h.shape < co.get_child_count() else null) as CollisionShape3D
				why.append("%.2f:%s %s %s" % [t, co.get_path() if co else "?", cs.global_position.snapped(Vector3.ONE * 0.01) if cs else "", (cs.shape as BoxShape3D).size if cs and cs.shape is BoxShape3D else (cs.shape.get_class() if cs else "")])
		print("[hinge352] BARLIMIT %s pivot %s up to %.2f rad; hits %s" % [name, global_position.snapped(Vector3.ONE * 0.01), up_lim, "; ".join(why)])
	return up_lim

## the lift's position this physics step. The lift is an AnimatableBody3D synced to physics, so its node
## position only catches up a step later; with the mover entry (set by areas/x_geo26.gd, which also steps this
## bar after the level) it is worked out the way the level moves it, so the gate opens and shuts with the lift.
func lift_pos() -> Vector3:
	if mv.is_empty() or not mv.powered: return mover.global_position
	var lp := (mv.a as Vector3).lerp(mv.b, preload("res://scripts/level/ridefeel391/ridefeel391.gd").u(mv))   # ridefeel391: the level's own curve
	return (mover.get_parent() as Node3D).to_global(lp) if mover.get_parent() is Node3D else lp

## Vesk standing in the bar's line (crossing as it closes): wait, so the collider never springs up inside him
func _player_in_line() -> bool:
	var p: Node3D = Game.player
	if p == null: return false
	var l := to_local(p.global_position)
	return l.x > -w - 0.5 and l.x < 0.5 and absf(l.z) < 0.7 and absf(l.y) < 2.0
