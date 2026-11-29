extends "res://scripts/enemy.gd"
## Spot Welder: a Grudd Works repair drone in a welding mask, hovering low on two little rotors with a
## torch arm hanging underneath and a gas bottle on its back. It doesn't shoot Vesk; it welds the floor.
##   Telegraph   it stops, flips its mask down (the visor slit goes from amber to blue-white), the torch
##               tip flares and hisses, and a dashed chalk line appears on the floor across Vesk's spot
##   Attack      the torch spits a bead that races along that line (weld_seam.gd): hop it as it arrives,
##               or step off the line during the chalk. Hurt (half health) it welds two lines back to back
##   Overheat    every seam heats the bottle (it glows redder); after the third it vents: steam, sags
##               to the floor, eyes dim, and takes extra damage for a moment. That is the time to wrench it
##   Hit         a wrench hit during the telegraph knocks the torch off target and the seam fizzles
##   Death       the bottle pops off, spinning, and the drone bursts
## Low enough to wrench at any time (unlike the Tin Hornet). `--no-welder` spawns a Tin Hornet instead.

const Seam := preload("res://scripts/weld_seam.gd")
const AIM_T := 0.85        # matches weld_seam.PREVIEW: the chalk line shows while the torch charges
const HOVER := 1.35
const VENT_T := 2.0
const HEAT_MAX := 3

var state := "arrive"      # arrive, hover, aim, weld, vent
var st_t := 1.0
var floor_y := 0.0
var floor_t := 0.0
var spot := Vector3.ZERO   # where it is drifting to (a side spot ~6 m from Vesk)
var spot_t := 0.0
var heat := 0
var seams_left := 0
var seam: Node3D
var seam_a := Vector3.ZERO
var seam_b := Vector3.ZERO
var wobble := 0.0
var spin := 0.0
var announced := false
var steam_t := 0.0

var body: Node3D
var arm: Node3D
var rotors: Array = []
var tip_mat: StandardMaterial3D
var bottle_mat: StandardMaterial3D
var visor: StandardMaterial3D
var tip_light: OmniLight3D
var mask: Node3D
var tip: Node3D
var bottle: Node3D

func _ready() -> void:
	hp = 5.0; max_hp = 5.0; nuts = 8
	stagger_time = 0.3
	flier = true; hull_r = 0.38; react_mass = 1.2
	burst_color = Color(1, 0.6, 0.2)
	burst_scale = 0.9
	scrap_count = 10
	var cs := CollisionShape3D.new(); var sh := SphereShape3D.new(); sh.radius = 0.6
	cs.shape = sh; add_child(cs)
	collision_mask = 0
	_build()
	st_t = 1.0
	spot_t = 0.0

func _build() -> void:
	model = Node3D.new(); add_child(model)
	body = Node3D.new(); model.add_child(body)
	var mustard := Color(0.88, 0.63, 0.16)
	var smooth := SphereMesh.new(); smooth.radius = 0.42; smooth.height = 0.84; smooth.radial_segments = 24; smooth.rings = 12
	var shell := add_prop(body, smooth, mustard, Vector3.ZERO, Vector3.ZERO, 0.25)
	shell.scale = Vector3(1.12, 0.82, 1.0)
	add_prop(body, cyl(0.47, 0.09), Color(0.08, 0.08, 0.09), Vector3(0, -0.04, 0), Vector3.ZERO, 0.3)   # hazard band
	# the welding mask: a dark hinged plate with a narrow visor slit
	mask = Node3D.new(); mask.position = Vector3(0, 0.12, 0.3); body.add_child(mask)
	add_prop(mask, box(Vector3(0.5, 0.3, 0.08)), Color(0.2, 0.22, 0.24), Vector3(0, -0.03, 0.08), Vector3.ZERO, 0.5)
	add_prop(mask, box(Vector3(0.5, 0.06, 0.12)), Color(0.88, 0.63, 0.16), Vector3(0, 0.13, 0.08), Vector3.ZERO, 0.3)   # brim
	for x in [-0.29, 0.29]: add_prop(mask, cyl(0.05, 0.06), Color(0.15, 0.16, 0.18), Vector3(x, 0.0, 0.0), Vector3(0, 0, PI / 2), 0.7)
	visor = add_eye(mask, Vector3(0, -0.02, 0.13), 0.045, Color(1, 0.62, 0.15), 3.0, 0.4)
	(eyes[-1].node as Node3D).scale.x = 4.2
	# gas bottle on its back (glows with heat) and a little steam stack on top
	bottle = Node3D.new(); bottle.position = Vector3(0, 0.08, -0.4); bottle.rotation.x = -0.3; body.add_child(bottle)
	var bm := add_prop(bottle, cyl(0.13, 0.5), Color(0.72, 0.18, 0.14), Vector3.ZERO, Vector3.ZERO, 0.35, 0.01)
	bottle_mat = bm.material_override; bottle_mat.emission = Color(1, 0.3, 0.1); bottle_mat.emission_energy_multiplier = 0.0
	add_prop(bottle, ball_mesh(0.13), Color(0.72, 0.18, 0.14), Vector3(0, 0.25, 0), Vector3.ZERO, 0.35)
	add_prop(bottle, cyl(0.045, 0.1), Color(0.2, 0.2, 0.22), Vector3(0, 0.38, 0), Vector3.ZERO, 0.8)
	add_prop(body, cyl(0.05, 0.16, 0.07), Color(0.2, 0.2, 0.22), Vector3(0.15, 0.38, -0.08), Vector3(0, 0, -0.2), 0.7)
	# two rotor pods
	for x in [-0.55, 0.55]:
		add_prop(body, cyl(0.14, 0.12), Color(0.18, 0.19, 0.21), Vector3(x, 0.02, 0), Vector3.ZERO, 0.6)
		add_prop(body, box(Vector3(0.22, 0.05, 0.05)), Color(0.18, 0.19, 0.21), Vector3(x * 0.72, 0.02, 0), Vector3.ZERO, 0.6)
		var r := Node3D.new(); r.position = Vector3(x, -0.07, 0); body.add_child(r)
		add_prop(r, box(Vector3(0.44, 0.015, 0.06)), Color(0.85, 0.85, 0.82), Vector3.ZERO, Vector3.ZERO, 0.5)
		add_prop(r, box(Vector3(0.06, 0.015, 0.44)), Color(0.85, 0.85, 0.82), Vector3.ZERO, Vector3.ZERO, 0.5)
		rotors.append(r)
	# torch arm: a shoulder under the chin, an upper arm reaching forward, an elbow, a nozzle pointing down
	# at the floor, a hot tip, and a gas hose looping back to the bottle
	arm = Node3D.new(); arm.position = Vector3(0, -0.26, 0.1); body.add_child(arm)
	var steel := Color(0.3, 0.3, 0.32)
	add_prop(arm, ball_mesh(0.07), Color(0.2, 0.2, 0.22), Vector3.ZERO, Vector3.ZERO, 0.8)
	add_prop(arm, cyl(0.035, 0.3), steel, Vector3(0, -0.08, 0.13), Vector3(1.05, 0, 0), 0.8)
	add_prop(arm, ball_mesh(0.05), Color(0.2, 0.2, 0.22), Vector3(0, -0.15, 0.26), Vector3.ZERO, 0.8)
	add_prop(arm, cyl(0.03, 0.18), steel, Vector3(0, -0.24, 0.29), Vector3(0.3, 0, 0), 0.8)
	add_prop(arm, cyl(0.022, 0.12, 0.055), Color(0.75, 0.58, 0.25), Vector3(0, -0.36, 0.32), Vector3(0.3, 0, 0), 0.9)
	tip = Node3D.new(); tip.position = Vector3(0, -0.43, 0.34); arm.add_child(tip)
	tip_mat = add_prop(tip, ball_mesh(0.04), Color(0.6, 0.85, 1.0), Vector3.ZERO, Vector3.ZERO, 0.0, 2.0).material_override
	var hose := TorusMesh.new(); hose.inner_radius = 0.2; hose.outer_radius = 0.235; hose.rings = 14; hose.ring_segments = 6
	add_prop(body, hose, Color(0.12, 0.12, 0.13), Vector3(0.3, -0.18, -0.12), Vector3(0, 0.4, PI / 2), 0.2)
	if Device.tier() != "phone":
		tip_light = OmniLight3D.new(); tip_light.light_color = Color(0.6, 0.8, 1.0); tip_light.light_energy = 0.0; tip_light.omni_range = 3.0
		tip.add_child(tip_light)
	for m in flash_mats: if chunk_mats.size() < 3: chunk_mats.append(m)
	break_parts = [bottle, mask]

func center() -> Vector3:
	return global_position

func knock(v: Vector3) -> void:
	velocity += v * 2.0 + Vector3(0, randf_range(0.3, 1.2), 0)
	wobble = 1.0
	stun = maxf(stun, stagger_time)
	# a solid hit during the telegraph knocks the torch off target: the seam fizzles
	if state == "aim" and last_hit >= 2.0:
		if seam and is_instance_valid(seam): seam.fizzle()
		if Engine.has_meta("et_log"): print("[welder] knocked off the weld")
		seam = null; seams_left = 0
		_release_aim()
		state = "hover"; st_t = randf_range(1.4, 2.0)
		Snd.at("chars_grudd_steam", global_position, -8, 0.2, 0.1)

func damage(amount: float, point: Vector3, dir: Vector3) -> bool:
	if state == "vent": amount *= 1.5      # overheated and wide open
	var killed := super.damage(amount, point, dir)
	# hit while it hovers: it backs off to a spot further out (`--no-bot-tactics` off)
	if not killed and not no_tactics and state == "hover" and player:
		_pick_spot(player.global_position, 2.0)
	return killed

func can_startle() -> bool:
	return state in ["hover", "arrive"]

func _startle(away: Vector3, k: float) -> void:
	velocity += away * (2.5 + k * 2.5) + Vector3(0, 1.5 + k, 0)
	wobble = 1.0; pop = maxf(pop, 0.5); stun = maxf(stun, 0.25)

func _physics_process(dt: float) -> void:
	if dead: return
	tick_common(dt)
	_animate(dt)
	if paused(): return
	var pp := player.global_position
	floor_t -= dt
	if floor_t <= 0.0: floor_t = 0.15; _probe_floor()
	st_t -= dt
	var want_h := HOVER
	match state:
		"arrive":
			if spot == Vector3.ZERO: spot = Vector3(global_position.x, 0, global_position.z)
			if st_t <= 0.0: state = "hover"; st_t = randf_range(1.0, 1.8)
		"hover":
			spot_t -= dt
			if spot_t <= 0.0 or global_position.distance_to(spot) < 0.6: _pick_spot(pp)
			if st_t <= 0.0 and stun <= 0.0:
				if combat.claim_aim(self, AIM_T + 1.4): _start_aim(pp)
				else:
					st_t = randf_range(0.3, 0.6)
					if not no_tactics and spot_t > 0.8 and randf() < 0.35: _pick_spot(pp)   # not its turn: drift somewhere new
		"aim":
			# hold still, torch flaring, mask down
			var k := 1.0 - clampf(st_t / AIM_T, 0.0, 1.0)
			tip_mat.emission_energy_multiplier = 2.0 + k * 5.0
			if tip_light: tip_light.light_energy = k * 2.5
			if st_t <= 0.0: _spit()
		"weld":
			# leans after its bead, torch pointed at it
			if seam and is_instance_valid(seam):
				if seam.get("state") == "cool" or not seam.is_inside_tree(): seam = null
			if seam == null or not is_instance_valid(seam):
				_release_aim()
				if seams_left > 0: _start_aim(pp, true)
				elif heat >= HEAT_MAX: _start_vent()
				else: state = "hover"; st_t = randf_range(1.8, 2.8)
		"vent":
			want_h = 0.75
			steam_t -= dt
			if steam_t <= 0.0:
				steam_t = 0.12 if Device.tier() != "phone" else 0.25
				FX.puff(global_position + Vector3(0.15, 0.5, -0.1), Color(0.9, 0.92, 0.95))
			if st_t <= 0.0:
				state = "hover"; st_t = randf_range(1.2, 2.0); heat = 0
				Snd.at("terrace_fan", global_position, -10, 0.2, 0.2)
	# fly: drift to the spot (or hold during the weld), hover over the floor, keep a little way off Vesk
	var goal := spot if state in ["hover", "arrive"] else global_position
	var want := Vector3(goal.x, floor_y + want_h + sin(t * 2.1) * 0.08, goal.z)
	var steer := (want - global_position) * (3.0 if state == "arrive" else 1.6)
	var away := global_position - pp; away.y = 0
	if away.length() < 3.0 and state != "vent": steer += away.normalized() * (3.0 - away.length()) * 3.0
	if state in ["aim", "weld"]: steer.x *= 0.3; steer.z *= 0.3
	if stun <= 0.0: velocity = velocity.lerp(steer, 1.0 - exp(-2.5 * dt))
	else: velocity *= exp(-1.5 * dt)
	global_position += velocity * dt
	clamp_to_zone()
	# face Vesk (or the bead while welding)
	var look := pp
	if state == "weld" and seam and is_instance_valid(seam): look = seam.bead_pos()
	elif state == "aim": look = (seam_a + seam_b) * 0.5
	var fl := look - global_position; fl.y = 0
	if fl.length() > 0.1: rotation.y = lerp_angle(rotation.y, atan2(fl.x, fl.z), 1.0 - exp(-6.0 * dt))

func _probe_floor() -> void:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), global_position + Vector3(0, -20, 0)); q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty(): floor_y = hit.position.y
	elif zone.size.x > 0.0:      # over a gap: head back in over the deck
		spot = Vector3(zone.get_center().x, floor_y, zone.get_center().y); spot_t = 1.5

## A spot to one side of Vesk, about six metres off, inside the zone.
func _pick_spot(pp: Vector3, extra := 0.0) -> void:
	var a := atan2(global_position.z - pp.z, global_position.x - pp.x) + randf_range(-1.1, 1.1) * (0.4 if extra > 0.0 else 1.0)
	var r := randf_range(5.0, 7.0) + extra
	spot = pp + Vector3(cos(a) * r, 0, sin(a) * r)
	if zone.size.x > 0.0:
		spot.x = clampf(spot.x, zone.position.x + 1.5, zone.end.x - 1.5)
		spot.z = clampf(spot.z, zone.position.y + 1.5, zone.end.y - 1.5)
	spot_t = randf_range(1.5, 2.5)

## Telegraph: a line across Vesk's spot, at right angles to the welder, about nine metres long.
func _start_aim(pp: Vector3, again := false) -> void:
	var to := pp - global_position; to.y = 0
	if to.length() < 0.1: to = Vector3.FORWARD
	var side := Vector3(-to.z, 0, to.x).normalized() * (1.0 if randf() < 0.5 else -1.0)
	var feet_y := pp.y if player.is_on_floor() else floor_y
	var mid := Vector3(pp.x, feet_y, pp.z) + player.velocity * Vector3(0.25, 0, 0.25)
	seam_a = mid - side * 4.5; seam_b = mid + side * 4.5
	seam_a.y = feet_y; seam_b.y = feet_y
	if not again:
		if seams_left <= 0: seams_left = 2 if hp <= max_hp * 0.5 else 1
	seams_left -= 1
	state = "aim"; st_t = AIM_T if not again else AIM_T * 0.8
	if Engine.has_meta("et_log"): print("[welder] aim%s heat %d hp %.1f" % [" again" if again else "", heat, hp])
	seam = Seam.lay(get_parent(), combat, player, seam_a, seam_b)
	if again: seam.set("t", Seam.PREVIEW * 0.2)
	visor.emission = Color(0.55, 0.85, 1.0)
	eyes[0].color = Color(0.55, 0.85, 1.0)
	mask.rotation.x = 0.35     # flips down
	Snd.at("welder_torch_flare" if Snd.has_sound("welder_torch_flare") else "yard_weld", global_position, -4, 0.1, 0.1)
	if not no_tells: Snd.at("enemy_windup_charge", global_position, -8, 0.15, 0.1)
	if not announced:
		announced = true
		Game.combat_event.emit("welder_seen", global_position)

func _spit() -> void:
	state = "weld"; st_t = 3.0
	heat = mini(HEAT_MAX, heat + 1)
	tip_mat.emission_energy_multiplier = 3.0
	if tip_light: tip_light.light_energy = 1.0
	FX.sparks(tip.global_position, Color(0.7, 0.9, 1.0), 10, 5.0)
	velocity -= (seam_a - global_position).normalized() * 1.2     # recoil

func _start_vent() -> void:
	state = "vent"; st_t = VENT_T; steam_t = 0.0
	if Engine.has_meta("et_log"): print("[welder] vent")
	Snd.at("welder_vent_steam" if Snd.has_sound("welder_vent_steam") else "os_hiss", global_position, -2, 0.1, 0.1)
	Snd.at("chars_grudd_steam", global_position, -4, 0.1, 0.1)
	FX.ring(Vector3(global_position.x, floor_y + 0.05, global_position.z), Color(0.9, 0.9, 0.95), 0.8)
	Game.combat_event.emit("welder_vent", global_position)

func _release_aim() -> void:
	if combat: (combat.aimers as Dictionary).erase(get_instance_id())
	visor.emission = Color(1, 0.62, 0.15); eyes[0].color = Color(1, 0.62, 0.15)
	mask.rotation.x = 0.0
	if tip_light: tip_light.light_energy = 0.0
	tip_mat.emission_energy_multiplier = 2.0

func _animate(dt: float) -> void:
	var fast := 1.0 if state != "vent" else 0.35
	for i in rotors.size(): (rotors[i] as Node3D).rotation.y += dt * 38.0 * fast * (1.0 if i == 0 else -1.0)
	wobble = maxf(0.0, wobble - dt * 2.0)
	var hk := float(heat) / float(HEAT_MAX)
	bottle_mat.emission_energy_multiplier = lerpf(bottle_mat.emission_energy_multiplier, hk * 2.2 + (sin(t * 12.0) * 0.6 if state == "vent" else 0.0), 1.0 - exp(-4.0 * dt))
	eye_open = 0.35 if state == "vent" else 1.0
	if body:
		var tilt := Vector3(clampf(velocity.length() * 0.04, 0.0, 0.25), 0, 0)
		if state == "vent": tilt = Vector3(0.3, 0, sin(t * 3.0) * 0.12)
		body.rotation = tilt + Vector3(sin(t * 23.0) * wobble * 0.3, 0, sin(t * 29.0) * wobble * 0.4 + sin(t * 1.7) * 0.05)
	if arm:
		var swing := 0.0
		if state == "aim": swing = -0.35 + sin(t * 40.0) * 0.03
		elif state == "weld": swing = -0.6
		arm.rotation.x = lerpf(arm.rotation.x, swing, 1.0 - exp(-8.0 * dt))
	if state == "aim" and randf() < (0.5 if Device.tier() != "phone" else 0.2):
		FX.sparks(tip.global_position, Color(0.7, 0.9, 1.0), 2, 2.0)
	if state == "arrive":
		var k := clampf(1.0 - st_t, 0.0, 1.0)
		eye_open = 0.1 if k < 0.6 else 1.0

## Caught venting: a style bonus (fight_reward.gd pays "vent_kill").
func die(self_destruct := false) -> void:
	if not dead and not self_destruct and state == "vent": Game.combat_event.emit("vent_kill", center())
	super.die(self_destruct)

func _death_fx(self_destruct: bool) -> void:
	if seam and is_instance_valid(seam): seam.fizzle()
	_release_aim()
	Snd.at("welder_die" if Snd.has_sound("welder_die") else "os_hiss", center(), -2, 0.1, 0.0)
	FX.sparks(center(), Color(1, 0.7, 0.3), 14, 6)
	_break_up(self_destruct)
