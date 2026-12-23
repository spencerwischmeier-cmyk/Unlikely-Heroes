extends "res://scripts/enemy.gd"
## Work-Crew Roller: a hard-hatted roller that works in a crew of three (see enemy_crew.gd, which
## steers them). It rolls to wherever its crew tells it, hammers up barricade sections, and fires
## rivets over them with its riveter arm. It doesn't explode; it bumps Vesk if he gets in its way.
##   Telegraph   before a rivet the arm cocks back and the hat lamp flares for 0.6 s; it rises on its toes and
##               a glint swells where the rivet will leave from, over the barricade (chars/foes21.gd, `--no-rivet-glint`)
##   Turning     its head turns at a capped rate and keeps facing Vesk while staggered (`--no-turn-weight`)
##   Hit         flash, lean, stagger, knockback
##   Unstick     rolling into a container or wall on its way, it slides along it (enemy.gd wall_steer(),
##               `--no-unstick` off)

const F914 := preload("res://scripts/level/f914/f914.gd")         # f914: gets off railings and posts
const I856 := preload("res://scripts/level/i856/i856.gd")         # i856: landings answer the floor
const G38Curve := preload("res://scripts/level/difficulty_curve.gd")   # gentle38: bump pause per zone row
const Crew194 := preload("res://scripts/level/crew194/crew194.gd")      # crew194: one bump grace for the whole crew
const T259 := preload("res://scripts/level/tell259/tell259.gd")         # tell259: a bump lands after a short grumble + lamp flick
const SPEED := 4.0
const WIND := 0.6
const E495 := preload("res://scripts/level/eanim495/eanim495.gd")       # eanim495: drawn motion helpers
const B355 := preload("res://scripts/level/botmove355/botmove355.gd")   # botmove355: crew facing helpers

var ball: Node3D
var cap: Node3D
var arm: Node3D
var lamp_mats: Array = []
var goal := Vector3.ZERO      # set by the crew
var has_goal := false
var speed_mul := 1.0
var face_dir := Vector3.ZERO  # look this way when standing still (set by the crew)
var shoot_t := -1.0           # winding up a rivet when >= 0
var bump_cd := 0.0
var build_t := 0.0            # hammering animation while > 0
var landed := false
var chat_t := 0.0             # >0 while turned to grumble at a crewmate
var chat_cd := 0.0
var chat_dir := Vector3.ZERO
var backoff := 0.0            # ducks back a step after a hit (the crew reads this)
var glint: MeshInstance3D     # foes21: the rivet wind-up glint (made on the first wind-up)
var peek := 0.0               # foes21: up on its toes while winding up
var glint_ting := false       # audio35: the glint's ting has played this wind-up
var turn_max := deg_to_rad(420.0)   # foes21: head turn rate cap (rad/s; the Chief's is lower)

func _ready() -> void:
	hp = 3.0; max_hp = 3.0; nuts = 5
	hull_r = 0.5
	burst_color = Color(1, 0.7, 0.15)
	var cs := CollisionShape3D.new(); var sh := SphereShape3D.new(); sh.radius = 0.55
	cs.shape = sh; cs.position.y = 0.55; add_child(cs)
	setup_model("res://models/crew_roller.glb")
	ball = model.find_child("ball", true, false)
	cap = model.find_child("cap", true, false)
	arm = model.find_child("arm", true, false)
	floor_snap_length = 0.3
	# amber eye under the hard hat, a hat lamp, and a riveter arm on the right: flared as a telegraph
	var head: Node3D = cap if cap else model
	lamp_mats.append(add_eye(head, Vector3(0, 0.675, 0.33), 0.07, Color(1, 0.62, 0.12), 5.0))
	lamp_mats.append(add_eye(head, Vector3(0, 0.975, 0.36), 0.05, Color(1, 0.85, 0.45), 5.0, 0.3))
	arm = _build_arm(head)
	if cap: break_parts = [cap]
	scrap_count = 9
	cable_on = true
	chat_cd = randf_range(2.0, 6.0)
	# night-shift paint job: rust orange with a toolbox strapped to the back of the hat
	if roll_variant() and cap:
		apply_variant(Color(1.05, 0.74, 0.6), 1.05)
		var tb := Node3D.new(); tb.name = "loose495"; tb.position = Vector3(0.05, 0.72, -0.42); tb.rotation = Vector3(0.15, 0, 0); cap.add_child(tb)
		add_prop(tb, box(Vector3(0.36, 0.2, 0.16)), Color(0.62, 0.2, 0.14), Vector3.ZERO)
		add_prop(tb, box(Vector3(0.37, 0.04, 0.17)), Color(0.12, 0.13, 0.15), Vector3(0, 0.06, 0), Vector3.ZERO, 0.6)
		add_prop(tb, box(Vector3(0.2, 0.025, 0.03)), Color(0.6, 0.62, 0.66), Vector3(0, 0.15, 0), Vector3.ZERO, 0.85)
		add_prop(tb, box(Vector3(0.025, 0.06, 0.03)), Color(0.6, 0.62, 0.66), Vector3(-0.09, 0.12, 0), Vector3.ZERO, 0.85)
		add_prop(tb, box(Vector3(0.025, 0.06, 0.03)), Color(0.6, 0.62, 0.66), Vector3(0.09, 0.12, 0), Vector3.ZERO, 0.85)

## The riveter arm (pivot at the shoulder; the crew swings it to hammer and cocks it back to fire).
func _build_arm(head: Node3D) -> Node3D:
	if ResourceLoader.exists("res://models/chars/crew_riveter.glb"):
		var r: Node3D = preload("res://scripts/level/spawn304/spawn304.gd").scene("res://models/chars/crew_riveter.glb").instantiate()   # spawn304: kept loaded
		r.name = "arm"; r.position = Vector3(-0.5, 0.32, 0.02); head.add_child(r)
		_collect(r)
		return r
	var yellow := StandardMaterial3D.new(); yellow.albedo_color = Color(0.86, 0.6, 0.14); yellow.metallic = 0.4; yellow.roughness = 0.5
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.17, 0.19, 0.22); dark.metallic = 0.7; dark.roughness = 0.45
	var brass := StandardMaterial3D.new(); brass.albedo_color = Color(0.85, 0.62, 0.25); brass.metallic = 0.9; brass.roughness = 0.3
	var red := StandardMaterial3D.new(); red.albedo_color = Color(0.62, 0.2, 0.14); red.metallic = 0.4; red.roughness = 0.5
	for m in [yellow, dark, brass, red]:
		m.emission_enabled = true; m.emission = Color.WHITE; m.emission_energy_multiplier = 0.0; flash_mats.append(m)
	var a := Node3D.new(); a.name = "arm"; a.position = Vector3(-0.5, 0.32, 0.02); head.add_child(a)
	var parts := [
		["s", brass, Vector3.ZERO, Vector3.ZERO, Vector3(0.1, 0.2, 0.1)],
		["c", dark, Vector3(-0.05, -0.08, 0.15), Vector3(1.1, 0, 0), Vector3(0.045, 0.3, 0.045)],
		["b", yellow, Vector3(-0.08, -0.14, 0.36), Vector3.ZERO, Vector3(0.15, 0.17, 0.32)],
		["b", red, Vector3(-0.08, -0.05, 0.36), Vector3.ZERO, Vector3(0.155, 0.03, 0.33)],
		["c", dark, Vector3(-0.08, -0.14, 0.2), Vector3(PI / 2, 0, 0), Vector3(0.1, 0.06, 0.1)],
		["c", brass, Vector3(-0.08, -0.14, 0.58), Vector3(PI / 2, 0, 0), Vector3(0.04, 0.16, 0.04)],
	]
	for p in parts:
		var mesh: Mesh
		match p[0]:
			"s":
				var sm := SphereMesh.new(); sm.radius = p[4].x; sm.height = p[4].y; mesh = sm
			"c":
				var cm := CylinderMesh.new(); cm.top_radius = p[4].x; cm.bottom_radius = p[4].x * 1.1; cm.height = p[4].y; cm.radial_segments = 12; mesh = cm
			_:
				var bm := BoxMesh.new(); bm.size = p[4]; mesh = bm
		var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = p[1]; mi.position = p[2]; mi.rotation = p[3]
		a.add_child(mi)
	var muzzle := Node3D.new(); muzzle.name = "crew_muzzle"; muzzle.position = Vector3(-0.08, -0.14, 0.68); a.add_child(muzzle)
	return a

func center() -> Vector3:
	return global_position + Vector3(0, 0.6, 0)

func damage(amount: float, point: Vector3, dir: Vector3) -> bool:
	var killed := super.damage(amount, point, dir)
	if not killed and not no_tactics: backoff = 0.6
	return killed

## Wind up and fire a rivet at Vesk (called by the crew).
func fire() -> void:
	if shoot_t < 0.0 and not dead and combat.claim_aim(self, WIND + 0.1):
		shoot_t = WIND
		# the riveter cocks: an audible cue to dodge (audio_space.gd plays enemy_windup_rivet when it exists)
		if not no_tells and not Snd.has_sound("enemy_windup_rivet"): Snd.at("hook_lock", center(), -9, 0.1, 0.05)

func _physics_process(dt: float) -> void:
	if dead: return
	tick_common(dt)
	if paused(): return
	bump_cd -= dt; backoff = maxf(0.0, backoff - dt)
	var on_floor := is_on_floor()
	if on_floor and not landed:
		landed = true; FX.puff(global_position + Vector3(0, 0.1, 0), I856.tint(global_position, Color(1, 0.85, 0.5))); Snd.at("land", global_position, -6); I856.land(self)
	var flat := Vector3(velocity.x, 0, velocity.z)
	if on_floor and stun <= 0.0:
		var want := Vector3.ZERO
		if has_goal:
			var to := goal - global_position; to.y = 0
			if to.length() > 0.35: want = to.normalized() * SPEED * speed_mul * clampf(to.length() / 1.2, 0.3, 1.0)
			if to.length() > 1.0: want = wall_steer(preload("res://scripts/level/f793/f793.gd").steer(self, want), dt)     # f793: a way round what's between it and its goal; unstick: slide round a container in the way
			want = preload("res://scripts/level/close431/close431.gd").crew(self, want)     # close431: off its crewmates and out of Vesk's capsule
		velocity.x = lerpf(velocity.x, want.x, 1.0 - exp(-4.0 * dt))
		velocity.z = lerpf(velocity.z, want.z, 1.0 - exp(-4.0 * dt))
	velocity.y -= 25.0 * dt
	move_and_slide()
	F914.settle(self, dt)
	if not O696.ON or not in_zone(): clamp_to_zone()
	# rolling + facing
	var sp := flat.length()
	if sp > 0.05 and ball:
		ball.rotate(Vector3(flat.z, 0, -flat.x).normalized(), sp * dt / 0.5)
	if cap:
		cap.rotation.x = lerpf(cap.rotation.x, clampf(sp * 0.05, 0.0, 0.22) - (0.12 if shoot_t >= 0.0 else 0.0), 1.0 - exp(-6.0 * dt))
		cap.position.y = 0.5 + absf(sin(E495.bob(self, maxf(sp, 1.0) * 2.2, dt))) * 0.03 + sin(t * 3.0) * 0.012 + (absf(sin(t * 12.0)) * 0.04 if build_t > 0.0 else 0.0)
	var face := face_dir
	if shoot_t >= 0.0 or face.length() < 0.1:
		face = player.global_position - global_position; face.y = 0
	var reeling := Foes21.turn and stun > 0.0     # knocked back: it keeps its eyes on Vesk, not on where it's sliding
	if B355.crew_travel(self, sp) and shoot_t < 0.0 and build_t <= 0.0 and not reeling: face = flat     # botmove355: hysteresis
	_chat(dt)
	if chat_t > 0.0 and shoot_t < 0.0 and build_t <= 0.0 and not reeling and B355.crew_chat(sp): face = chat_dir
	if cap and face.length() > 0.05:
		if Foes21.turn: cap.rotation.y = Foes21.turn_toward(cap.rotation.y, atan2(face.x, face.z), 8.0, turn_max, dt)
		else: cap.rotation.y = lerp_angle(cap.rotation.y, atan2(face.x, face.z), 1.0 - exp(-8.0 * dt))
	# arm: hammering, winding up, or resting
	var arm_x := 0.0
	if build_t > 0.0:
		build_t -= dt; arm_x = E495.hammer(self)
	elif shoot_t >= 0.0:
		arm_x = -lerpf(0.0, 1.1, 1.0 - shoot_t / WIND)
	if arm: arm.rotation.x = lerpf(arm.rotation.x, arm_x, 1.0 - exp(-20.0 * dt))
	var glow := 5.0
	if shoot_t >= 0.0:
		shoot_t -= dt
		glow = 5.0 + (1.0 - shoot_t / WIND) * 14.0 * (0.6 + 0.4 * preload("res://scripts/level/a11y495/a11y495.gd").wave(t, 40.0))
		if shoot_t < 0.0: _shoot()
	for m in lamp_mats: Game.glow(m, glow)
	if Foes21.glint: _tick_glint(dt)
	# bump Vesk if he walks into the crew
	var dp := player.global_position - global_position
	if Vector2(dp.x, dp.z).length() < 1.15 and absf(dp.y) < 1.2 and bump_cd <= 0.0 and Crew194.can_bump(self) and T259.bump_ok(self):
		bump_cd = 1.2 * G38Curve.bump()
		combat.hurt_player(1, global_position); Crew194.bumped(self, dp)
		velocity -= Vector3(dp.x, 0, dp.z).normalized() * 4.0
	if global_position.y < -40.0: die(true)

## Crew chatter: now and then a crewmate turns to the nearest other one and grumbles.
func _chat(dt: float) -> void:
	chat_t -= dt; chat_cd -= dt
	if chat_cd > 0.0 or shoot_t >= 0.0 or build_t > 0.0 or stun > 0.0: return
	chat_cd = randf_range(4.0, 9.0)
	var best: Node3D = null; var bd := 3.5
	for b in get_tree().get_nodes_in_group("bots"):
		if b == self or b.get_script() != get_script() or b.dead: continue
		var d := global_position.distance_to(b.global_position)
		if d < bd: bd = d; best = b
	if best == null: return
	chat_dir = best.global_position - global_position; chat_dir.y = 0
	chat_t = 1.1; pop = 0.25
	Snd.at("chars_crew_grumble", center(), -14, 0.15, 0.2)

func can_startle() -> bool:
	return shoot_t < 0.0 and build_t <= 0.0

func can_relocate() -> bool:
	return super.can_relocate() and landed

func _startle(away: Vector3, k: float) -> void:
	super._startle(away, k)
	chat_t = 0.0
	Snd.at("chars_crew_grumble", center(), -8, 0.2, 0.2)

## Where the rivet leaves from: the riveter's muzzle, lifted to clear the barricade.
func _rivet_from() -> Vector3:
	var muzzle: Node3D = model.find_child("crew_muzzle", true, false)
	var from: Vector3 = muzzle.global_position if muzzle else center() + Vector3(0, 0.3, 0)
	# rivets go over the barricade: start a little above it
	from.y = maxf(from.y, global_position.y + 1.7)
	return from

## foes21 rivet glint: while the riveter cocks it rises on its toes and a glint swells at the spot the rivet
## will come from (above the barricade, where the rest of the bot can't be seen), white-hot at the end.
func _tick_glint(dt: float) -> void:
	var winding := shoot_t >= 0.0 and not dead
	peek = lerpf(peek, 1.0 if winding else 0.0, 1.0 - exp(-(14.0 if winding else 6.0) * dt))
	if cap and peek > 0.01: cap.position.y += peek * 0.13
	if not winding:
		if glint and glint.visible: glint.visible = false
		return
	if glint == null: glint = Foes21.make_glint(self)
	var k := 1.0 - clampf(shoot_t / WIND, 0.0, 1.0)
	var pulse := 1.0 if Game.reduce_flash else 1.0 + 0.18 * sin(t * 34.0)
	var at := _rivet_from() + (player.global_position + Vector3(0, 0.9, 0) - global_position).normalized() * 0.12
	# never smaller than a few percent of the view at the end, so a far crewmate's tell still reads on a phone
	var cam := get_viewport().get_camera_3d()
	var cd := cam.global_position.distance_to(at) if cam else 10.0
	var sz := maxf(lerpf(0.35, 1.15, k * k) * (model_scale if model_scale > 1.2 else 1.0), cd * lerpf(0.03, 0.11, k * k)) * pulse
	glint.visible = true
	glint.global_position = at
	if k < 0.5: glint_ting = false
	elif k > 0.72 and not glint_ting: glint_ting = true; A35.glint(at)     # (white-hot: the rivet is 0.15 s off)
	glint.scale = Vector3(sz, sz, sz)

func die(self_destruct := false) -> void:
	if glint: glint.visible = false
	super.die(self_destruct)

func _shoot() -> void:
	if glint: glint.visible = false
	var from := _rivet_from()
	var to := player.global_position + Vector3(0, 0.9, 0)
	combat.enemy_shot(from, to)
	FX.sparks(from, Color(1, 0.7, 0.3), 6, 3.0)
	pop = 0.4
