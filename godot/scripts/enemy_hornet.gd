extends "res://scripts/enemy.gd"
## Tin Hornet: swoops in from above, circles Vesk at a distance and fires red bolts.
##   Telegraph   it buzzes, its eye charges up and a thin red aim line points at Vesk; the line freezes
##               for the last moment before the shot, so a sidestep or a jump dodges it
##   Hit         it is batted off course and wobbles; a hit while charging staggers it and delays the shot
##   Hurt        badly hurt (half health) it breaks off: drops its aim, peels away to a wide, high strafe
##               for a moment, smoking, then comes back (`--no-bot-react` turns it and flinches off)
##   Sight       it checks it can see Vesk; with a wall or crate in the way it slides round its circle
##               (and climbs, or with Reach swings in closer) until it has a clear line before it asks
##               for a shot (`--no-bot-tactics` off)
##   Rattled     a close call nearby makes it wobble and lose its rhythm (the next shot comes later)
##   Death       it spins down trailing smoke and bursts when it hits the ground (or after a moment)
##   Reach       it stays within a fair reach of Vesk: its circle tops out MAX_ABOVE over his feet, and
##               with no clear line it swings in closer round the cover rather than climbing away
##               over stalls and awnings (`--no-hornet-reach` restores the old climb)

const AIM_T := 0.95       # how long the aim line shows before the shot
const LOCK_T := 0.22      # the aim freezes this long before firing
const MAX_ABOVE := 4.6    # Reach: highest point of its circle over Vesk's feet (bob and retreat on top)
static var no_reach: bool = OS.get_cmdline_user_args().has("--no-hornet-reach")

const A108 := preload("res://scripts/player/anim108.gd")
const F495 := preload("res://scripts/level/foes495/foes495.gd")
const F498 := preload("res://scripts/level/foes498/foes498.gd")
const F228 := preload("res://scripts/level/foes228/foes228.gd")
const X129 := preload("res://scripts/level/fix129/fix129.gd")
var inner: Node3D
var fire_t := 2.0
var orbit_a := 0.0
var orbit_r := 10.0
var height := 4.0
var spawn_t := 1.0
var eye_light: OmniLight3D
var aim_line: MeshInstance3D
var aim_mat: StandardMaterial3D
var aim_at := Vector3.ZERO
var aiming := false
var wobble := 0.0
var fall_t := 0.0
var spin_v := 0.0
var buzz_t := 0.0
var wings: Array = []

var beacon_mat: StandardMaterial3D
var orbit_dir := 1.0      # circles one way, then sometimes turns round
var orbit_spd := 0.35
var dart_t := 0.0         # after a shot it darts sideways to a new spot
var turn_t := 4.0
var retreat_t := 0.0      # peeling away after a bad hit
var retreated := false
var los_t := 0.0
var blocked := false      # no clear line to Vesk: reposition before shooting
var climb := 0.0

var fall_kind := "spiral"    # how it goes down when scrapped: spiral, drop or pop

func _ready() -> void:
	hp = 4.0; max_hp = 4.0; nuts = 8
	stagger_time = 0.3
	flier = true; hull_r = 0.42
	burst_color = Color(1, 0.3, 0.2)
	var cs := CollisionShape3D.new(); var sh := SphereShape3D.new(); sh.radius = 0.85
	cs.shape = sh; add_child(cs)
	collision_mask = 0
	setup_model("res://models/hornet.glb")
	inner = model.find_child("inner", true, false)
	wings = [model.find_child("wing_L", true, false), model.find_child("wing_R", true, false)]
	wings = wings.filter(func(w): return w != null)
	for x in [-0.14, 0.14]: add_eye(inner if inner else model, Vector3(x, 0.2, 0.56), 0.065, Color(1, 0.15, 0.08), 5.0)
	scrap_count = 11
	# night-shift paint job: rust orange, a touch smaller and quicker-looking, with a spinning beacon
	if roll_variant() and inner:
		apply_variant(Color(1.05, 0.74, 0.6), 0.9)
		add_prop(inner, cyl(0.07, 0.05, 0.09), Color(0.17, 0.19, 0.22), Vector3(0, 0.5, 0.3), Vector3.ZERO, 0.7)
		beacon_mat = add_prop(inner, ball_mesh(0.065), Color(1, 0.45, 0.1), Vector3(0, 0.55, 0.3), Vector3.ZERO, 0.0, 4.0).material_override
	fire_t = randf_range(1.8, 3.0); orbit_a = randf() * TAU; orbit_spd = randf_range(0.28, 0.45); orbit_dir = 1.0 if randf() < 0.5 else -1.0; orbit_r = randf_range(8, 12); height = randf_range(3, 5.5 if no_reach else MAX_ABOVE - 0.2)
	eye_light = OmniLight3D.new(); eye_light.light_color = Color(1, 0.2, 0.1); eye_light.light_energy = 0.5; eye_light.omni_range = 4
	add_child(eye_light)
	aim_mat = StandardMaterial3D.new(); aim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; aim_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	aim_mat.albedo_color = Color(1, 0.15, 0.1, 0.6)
	var cm := CylinderMesh.new(); cm.top_radius = 0.018; cm.bottom_radius = 0.018; cm.height = 1.0; cm.radial_segments = 6; cm.rings = 1
	aim_line = MeshInstance3D.new(); aim_line.mesh = cm; aim_line.material_override = aim_mat; aim_line.top_level = true
	aim_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; aim_line.visible = false
	add_child(aim_line)
	preload("res://scripts/level/aim519/aim519.gd").line(aim_line)     # aim519: a smooth beam
	buzz_t = randf_range(0.5, 3.0)

func center() -> Vector3:
	return global_position

func knock(v: Vector3) -> void:
	velocity += v * 2.2 + Vector3(randf_range(-1, 1), randf_range(0.5, 2), randf_range(-1, 1))
	wobble = 1.0
	stun = maxf(stun, stagger_time)
	if aiming: fire_t = maxf(fire_t, LOCK_T + 0.35)   # a hit while charging delays the shot

func damage(amount: float, point: Vector3, dir: Vector3) -> bool:
	var killed := super.damage(amount, point, dir)
	if not killed and not dead and not retreated and not _no_react and hp <= max_hp * 0.5:
		retreated = true; retreat_t = 1.8
		if aiming and combat: (combat.aimers as Dictionary).erase(get_instance_id())   # give the shot turn back
		aiming = false; aim_line.visible = false; remove_meta("lock_click")
		fire_t = AIM_T + retreat_t + randf_range(0.3, 0.8)
		orbit_dir = -orbit_dir; wobble = 1.0
		Snd.at("hornet_buzz", global_position, -2, 0.2, 0.0)
	return killed

func can_startle() -> bool:
	return not aiming and spawn_t <= 0.0

func _flustered() -> void:
	fire_t = maxf(fire_t, AIM_T + randf_range(0.6, 1.0)); orbit_dir = -orbit_dir

## Line of sight to Vesk (a few times a second): world geometry only.
func _check_los(hero_c: Vector3) -> void:
	los_t -= get_physics_process_delta_time()
	if los_t > 0.0: return
	los_t = 0.3
	var q := PhysicsRayQueryParameters3D.create(global_position, hero_c); q.collision_mask = 1
	q.exclude = [player.get_rid()]
	blocked = not get_world_3d().direct_space_state.intersect_ray(q).is_empty() or preload("res://scripts/level/fly339/fly339.gd").cover(self, global_position, hero_c)   # fly339: visible cover too

func _startle(away: Vector3, k: float) -> void:
	velocity += away * (3.0 + k * 3.0) + Vector3(0, 2.5 + k * 2.0, 0)
	wobble = 1.0; pop = maxf(pop, 0.5); stun = maxf(stun, 0.25)

func _physics_process(dt: float) -> void:
	if dead:
		if fall_t > 0.0: _fall(dt)
		return
	tick_common(dt)
	if beacon_mat: Game.glow(beacon_mat, 1.0 + 7.0 * maxf(0.0, sin(t * 9.0)))
	if paused(): aim_line.visible = false; return
	if spawn_t > 0.0 and spawn_t + 0.02 >= 1.0: Snd.at("chars_hornet_dive", global_position, -6, 0.12, 0.2)
	var hp_ := player.global_position
	var hero_c := hp_ + Vector3(0, 0.9, 0)
	hp_ = F228.hornet(self, hp_, dt)     # foes228: drifts round its drop point until it notices Vesk
	# a livelier circle: its own speed, an occasional change of direction or range, a dart after each shot
	turn_t -= dt
	if turn_t <= 0.0:
		turn_t = randf_range(3.0, 6.0)
		if randf() < 0.45: orbit_dir = -orbit_dir
		orbit_r = clampf(orbit_r + randf_range(-2.5, 2.5), 7.0, 13.0); height = clampf(height + randf_range(-1.0, 1.0), 2.8, 6.0 if no_reach else MAX_ABOVE)
	dart_t = maxf(0.0, dart_t - dt)
	retreat_t = maxf(0.0, retreat_t - dt)
	var rk := minf(1.0, retreat_t / 0.6)    # eases back in over the last moment
	if not no_tactics and spawn_t <= 0.0: _check_los(hero_c)
	climb = lerpf(climb, 2.5 if blocked else 0.0, 1.0 - exp(-1.5 * dt))
	var fly := F495.hornet(self, dt)     # foes495: low and fast, high, wide
	orbit_a += dt * orbit_spd * orbit_dir * (fly.x + dart_t * 5.0 + rk * 1.6 + (2.2 if blocked else 0.0))
	var rr := orbit_r + rk * 6.0 + fly.z
	var up := height + climb + rk * 2.5 + fly.y
	if not no_reach:
		# no clear line: it swings in closer round the cover (and only lifts a little) instead of climbing
		# away over it; each hornet keeps its own height in the band, so the circle still wanders
		var cl := climb / 2.5
		rr = maxf(6.5, rr - cl * 3.5)
		up = clampf(height + cl * 0.6 + fly.y, 1.7, MAX_ABOVE) + rk * 1.5
	var want := Vector3(hp_.x + cos(orbit_a) * rr, hp_.y + up + sin(t * 1.3) * 0.5, hp_.z + sin(orbit_a) * rr)
	want = F498.fly(self, want, hp_, dt)     # foes498: cross, weave or stoop between bolts (Roof Gardens)
	want = preload("res://scripts/level/fly339/fly339.gd").spot(self, want, hp_, hero_c)     # fly339: a point of its circle that is open, with a clear line
	var steer := (want - global_position) * (3.0 if spawn_t > 0.0 else 1.4) * F228.hk(self) + F498.push(self)
	var away := global_position - hero_c
	if away.length() < 6.0: steer += away.normalized() * (6.0 - away.length()) * 4.0
	steer += preload("res://scripts/level/pos390/pos390.gd").apart(self)     # pos390: not on top of another hornet
	if stun <= 0.0: velocity = velocity.lerp(steer, 1.0 - exp(-2.0 * dt))
	else: velocity *= exp(-1.5 * dt)
	velocity = preload("res://scripts/level/fly339/fly339.gd").steer(self, velocity, dt)     # fly339: nor through visible things with no collider
	velocity = preload("res://scripts/level/ai212/ai212.gd").fly_clear(self, velocity, dt)     # ai212: not through the level
	global_position += velocity * dt
	spawn_t -= dt
	var face := F228.hface(self, hero_c) - global_position
	if face.length_squared() > 0.01 and absf(face.normalized().y) < 0.995:   # not straight above/below Vesk
		if A108.off: look_at(hero_c, Vector3.UP, true)
		else:
			# anim108: turn toward Vesk with an ease and a rate cap instead of snapping every frame
			var tq := global_transform.looking_at(hero_c, Vector3.UP, true).basis.get_rotation_quaternion()
			var cq := global_basis.get_rotation_quaternion()
			var ang := cq.angle_to(tq)
			if ang > 0.0005:
				var st := minf(ang * (1.0 - exp(-16.0 * dt)), 9.0 * dt)
				global_basis = Basis(cq.slerp(tq, st / ang))
	wobble = maxf(0.0, wobble - dt * 2.0)
	if inner:
		inner.rotation.z = clampf(-velocity.x * 0.05, -0.5, 0.5) + sin(t * 2.0) * 0.08 + sin(t * 30.0) * wobble * 0.5
		inner.rotation.x = sin(t * 23.0) * wobble * 0.3 + sin(t * 3.1) * 0.06
		_flap(1.0 + wobble)
		inner.position = Vector3(sin(t * 61.0) * 0.012, sin(t * 2.4) * 0.08 + sin(t * 53.0) * 0.012, 0)
		inner.position.y += X129.hover_lift(self, dt)    # fix129: visual only, clears a scrap-heap prop under it
	buzz_t -= dt
	if buzz_t <= 0.0: buzz_t = randf_range(2.5, 4.5); Snd.at("hornet_buzz", global_position, -10, 0.12, 0.3)
	# attack: charge with an aim line, freeze the aim, fire
	if spawn_t <= 0.0: fire_t -= dt
	if blocked and aiming and fire_t > LOCK_T:
		# lost sight mid-charge: drop the aim, hand the turn back and find a clear line
		aiming = false; aim_line.visible = false
		(combat.aimers as Dictionary).erase(get_instance_id())
		fire_t = AIM_T + randf_range(0.3, 0.6)
	if blocked and not aiming and fire_t < AIM_T and fire_t > 0.0:
		fire_t = AIM_T + randf_range(0.12, 0.3)    # no clear shot: keep moving
	elif not aiming and fire_t < AIM_T and fire_t > 0.0 and preload("res://scripts/level/fly339/fly339.gd").hold(self, hero_c):
		fire_t = AIM_T + randf_range(0.12, 0.3)    # fly339: scenery in the way of the shot: keep moving to a clear line first
	elif not aiming and fire_t < AIM_T and fire_t > 0.0 and preload("res://scripts/level/arrive384/arrive384.gd").hold(self, true):
		fire_t = AIM_T + randf_range(0.12, 0.3)    # arrive384: no first bolt before Vesk has seen it arrive
	elif not aiming and fire_t < AIM_T and fire_t > 0.0 and not combat.claim_aim(self, AIM_T + 0.1):
		fire_t = AIM_T + randf_range(0.12, 0.35)    # someone else has the shot: keep circling a moment
	if fire_t < AIM_T and fire_t > 0.0:
		if not aiming:
			aiming = true; Snd.at("hornet_buzz", global_position, -3, 0.0, 0.0)
		if fire_t > LOCK_T: aim_at = hero_c + player.velocity * 0.15
		elif not has_meta("lock_click"):
			set_meta("lock_click", true)   # the aim freezes: a click says "move now"
			if not no_tells: Snd.at("hook_lock", global_position, -6, 0.05, 0.05)
		var charge := 1.0 - fire_t / AIM_T
		Game.light(eye_light, 0.5 + charge * 7.0)
		for e in eyes: Game.glow(e.mat as StandardMaterial3D, 5.0 + charge * 16.0)
		eye_open = 1.0 - charge * 0.45     # it squints down the sights
		_aim_line(charge, fire_t <= LOCK_T)
	else:
		Game.light(eye_light, 0.5)
		aim_line.visible = false
		eye_open = 1.0
		for e in eyes: Game.glow(e.mat as StandardMaterial3D, 5.0)
	if spawn_t > -0.1: _arrive()
	if fire_t <= 0.0:
		aiming = false; aim_line.visible = false; remove_meta("lock_click")
		fire_t = randf_range(2.4, 3.6)
		var from := global_position + (aim_at - global_position).normalized() * 0.9
		combat.enemy_shot(from, aim_at)
		FX.sparks(from, Color(1, 0.35, 0.2), 6, 3.0)
		velocity -= (aim_at - global_position).normalized() * 2.0   # recoil
		F495.hornet_next(self); F498.next(self)
		dart_t = 0.5; if randf() < 0.35: orbit_dir = -orbit_dir

## Arrival: it dives in tucked up in a spin, snaps its wings open, brakes and boots its eyes on.
func _arrive() -> void:
	var k := clampf(1.0 - spawn_t, 0.0, 1.0)          # 0 at spawn .. 1 when it takes up its orbit
	var unfold := smoothstep(0.35, 0.7, k)
	for w in wings: (w as Node3D).scale = Vector3.ONE * lerpf(0.15, 1.0, unfold)
	if inner: inner.rotation.z += (1.0 - unfold) * k * TAU * 2.0
	eye_open = 0.05 if k < 0.6 else minf(1.0, (k - 0.6) * 5.0)
	if k >= 0.6 and not has_meta("booted"):
		set_meta("booted", true); flash = 0.6; pop = 0.7
		FX.sparks(center(), Color(1, 0.5, 0.3), 5, 2.0)

## Buzzing wings: a fast flap that the frame rate turns into a blur, flaring when it is knocked about.
func _flap(k: float) -> void:
	for i in wings.size():
		var w: Node3D = wings[i]
		var sx := 1.0 if i == 0 else -1.0
		w.rotation.z = sx * (0.15 + sin(t * 57.0 + i * 0.6) * 0.42 * k)

func _aim_line(charge: float, locked: bool) -> void:
	var from := global_position
	var to := aim_at
	var d := to - from
	var l := d.length()
	if l < 0.1: aim_line.visible = false; return
	aim_line.visible = true
	preload("res://scripts/level/hornet456/hornet456.gd").aim(self, aim_line, aim_mat, from, d, l, charge)   # hornet456: the line reaches Vesk, with a dark edge on sky
	aim_mat.albedo_color = Color(1, 0.9 if locked else 0.15, 0.1 if not locked else 0.6, (0.9 if locked else 0.25 + charge * 0.4))
	preload("res://scripts/level/aim519/aim519.gd").tint(aim_line, aim_mat)

func _death_fx(self_destruct: bool) -> void:
	aim_line.visible = false; eye_light.light_energy = 0.0
	if self_destruct:
		_burst(); queue_free(); return
	# spin down in flames and burst on impact; with hit reactions on it varies (chars/hit_react.gd):
	# a spiral, a dead drop like a stone with a wing gone limp, or popping in mid-air
	fall_kind = "spiral" if HitReact.off else HitReact.pick(self, ["spiral", "drop", "pop"])
	if fall_kind == "pop":
		Snd.at("hr_popapart", center(), -4, 0.1, 0.05)
		FX.stop(kill_stop() * 0.6); set_physics_process(false); preload("res://scripts/level/o802/o802.gd").end(self); return     # o802
	fall_t = 1.1; spin_v = randf_range(8, 12) * (1 if randf() < 0.5 else -1)
	velocity = velocity * 0.4 + Vector3(0, 2.0, 0)
	if fall_kind == "drop":
		fall_t = 0.9; spin_v *= 0.2
		velocity = last_push * 3.0 + Vector3(0, -1.0, 0)
	FX.sparks(center(), Color(1, 0.6, 0.3), 14, 6)
	Snd.at("explode_small", center(), -6, 0.2)
	if fall_kind == "drop" and Snd.has_sound("hr_hornet_drop"):
		Snd.at("hr_hornet_drop", center(), -1, 0.08, 0.1)   # drops like a stone: the engine cuts out (chars/hit_react.gd)
	else: Snd.at("chars_hornet_dive", center(), -4, 0.0, 0.1)

func _fall(dt: float) -> void:
	fall_t -= dt; t += dt
	velocity.y -= (26.0 if fall_kind == "drop" else 16.0) * dt
	global_position += velocity * dt
	rotate_y(spin_v * dt)
	if model:
		if fall_kind == "drop": model.rotation.x = lerpf(model.rotation.x, 1.2, 1.0 - exp(-preload("res://scripts/level/death407/death407.gd").drop_k() * dt)); model.rotation.z += dt * 1.2   # death407: noses over sooner
		else: model.rotation.z += dt * 4.0
	_flap(0.5)
	preload("res://scripts/level/flash503/flash503.gd").clear(self)     # flash503
	for m in flash_mats: m.emission = Color(1, 0.4, 0.1); Game.glow(m, 0.8 + preload("res://scripts/level/a11y495/a11y495.gd").wave(t, 30.0) * 0.6)
	if randf() < 0.7: FX.smoke_trail(global_position, 0.8)
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3(0, -0.9, 0) + velocity * dt); q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit or fall_t <= 0.0:
		_burst(); FX.ring(global_position, Color(1, 0.5, 0.2), 1.0)
		queue_free()
