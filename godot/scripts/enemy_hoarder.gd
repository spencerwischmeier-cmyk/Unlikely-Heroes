extends "res://scripts/enemy.gd"
## Scrap Hoarder: a squat, dumpster-shaped Grudd Works collector that waddles about on two stubby feet,
## holding up a big horseshoe magnet. It keeps a wall of loose scrap (a hubcap, a sign panel, a crate lid,
## a wheel rim, a stop plate) clinging to the magnet in an arc in front of it, and it would rather not
## part with any of it. It changes where Vesk stands and what he shoots first:
##   Wall        bolts that come at it from the front CLANK off the scrap (no number). It turns to keep the
##               wall on Vesk, but slowly: strafe or dash round the side, or come down on it from above
##   Smash       a heavy hit on the wall (wrench, slam, stomp, lobber) knocks the scrap loose: SCATTERED!
##               It is dazed and bare until it pulls the scrap back in. Dodger's ping fizzles the magnet: same
##   Toss        the only way it can attack is to throw its hoard. Tell: it stops, the magnet goes from blue
##               to red, the scrap whirls up over its head with a rising hum, and red rings on the floor
##               follow Vesk (they stop following just before the throw). Every ring is where a piece lands:
##               get out of them. A wrench swing at a piece as it arrives bats it back: BONK
##   Bare        after a toss it stands there with an empty magnet for a couple of seconds, looking sheepish:
##               the time to hit it. Then it yanks the scrap back along the floor. A piece Vesk is standing
##               next to when the magnet pulls gets stamped flat (CRUNCH): the wall comes back thinner,
##               and with no scrap left it panics and is easy to finish
##   Death       one of the hit_react deaths; the scrap it was holding is flung off with the rest
## main.spawn_bot("hoarder", ...); `--no-hoarder` spawns a Plated Roller instead; `--enemy-test=hoarder`.
## Cost: meshes and the scrap/ring materials are static (shared by every hoarder); five scrap nodes and five
## floor rings per bot are made once and moved each frame (no allocation per frame).
## Sound: existing assets only (magnet charge/yank/clang, armour tink/clatter, throw whoosh).

const WIND_T := 1.0        # whirl-up before the throw
const LOCK_T := 0.35       # the rings stop following Vesk this long before the throw
const FLIGHT := 0.8
const BARE_T := 2.3        # empty-handed after a toss (from the throw)
const DAZE_T := 2.0        # after the wall is smashed or pinged
const PULL_T := 0.6
const TURN := 1.3          # rad/s the wall can turn to follow Vesk
const BLOCK_DOT := 0.42    # front arc (about 65 degrees each side)
const RING_R := 0.85
const N_PLATES := 5
const SPEED := 2.4
const RANGE := 6.5
const OFFS := [Vector2(0, 0), Vector2(2.3, 0.5), Vector2(-2.3, 0.5), Vector2(1.2, -2.2), Vector2(-1.2, 2.3)]

static var _meshes := {}
static var _plate_mats: Array = []
static var _ring_mat: StandardMaterial3D
static var _ring_mesh: TorusMesh
static var _disc_mat: StandardMaterial3D
static var _disc_mesh: CylinderMesh

var state := "arrive"      # arrive, guard, wind, bare, dazed, pull, naked
var st_t := 0.0
var guard_yaw := 0.0
var plates: Array = []     # { node, st (held/fly/lie/pull/back/gone), from, to, t, ring, spin, hurt, kind }
var floor_ok := true
var tink_t := 2.0
var clink_t := 1.5
var wind_k := 0.0
var dodged := false
var mag_mat: StandardMaterial3D
var body: Node3D
var arm: Node3D
var feet: Array = []
var bounce_frame := -1     # a batted-back plate hits it on this frame (goes through the wall)
var announced := false
var strafe := 1.0
var strafe_t := 2.0
var tosses := 0

func _ready() -> void:
	hp = 7.0; max_hp = 7.0; nuts = 9
	stagger_time = 0.25
	hull_r = 0.5; react_mass = 1.3
	burst_color = Color(0.95, 0.65, 0.2)
	scrap_count = 10
	var cs := CollisionShape3D.new(); var sh := SphereShape3D.new(); sh.radius = 0.6
	cs.shape = sh; cs.position.y = 0.6; add_child(cs)
	floor_snap_length = 0.3
	cable_on = true
	add_to_group("hoarders")
	_shared()
	_build()
	if roll_variant():
		apply_variant(Color(1.05, 0.74, 0.6), 1.06)
		# night shift: a traffic cone worn as a hat
		add_prop(body, _mesh("cone"), Color(1.0, 0.42, 0.12), Vector3(0.08, 1.12, -0.05), Vector3(0, 0, -0.18), 0.1)
		add_prop(body, _mesh("cone_band"), Color(0.95, 0.95, 0.92), Vector3(0.075, 1.1, -0.05), Vector3(0, 0, -0.18), 0.1)
	guard_yaw = rotation.y

static func _shared() -> void:
	if _ring_mat: return
	var m := {}
	m.body = _cyl(0.46, 0.62, 0.4); m.band = _cyl(0.475, 0.1); m.lid = _half(0.47); m.foot = _box(Vector3(0.2, 0.12, 0.3))
	m.leg = _cyl(0.06, 0.18); m.mast = _cyl(0.05, 0.42); m.prong = _cyl(0.075, 0.38); m.tip = _cyl(0.08, 0.1)
	m.yoke = _box(Vector3(0.42, 0.13, 0.15)); m.cone = _cyl(0.02, 0.32, 0.16); m.cone_band = _cyl(0.1, 0.06, 0.11)
	m.slot = _box(Vector3(0.44, 0.17, 0.06)); m.rivet = _ball(0.035); m.handle = _box(Vector3(0.36, 0.05, 0.05))
	# the hoard: five different pieces of scrap
	m.p0 = _cyl(0.44, 0.07)                              # hubcap
	m.p1 = _box(Vector3(0.82, 0.6, 0.06))                # sign panel
	m.p2 = _box(Vector3(0.74, 0.52, 0.09))                # crate lid
	var rim := TorusMesh.new(); rim.inner_radius = 0.27; rim.outer_radius = 0.44; rim.rings = 16; rim.ring_segments = 6
	m.p3 = rim                                           # wheel rim
	var oct := CylinderMesh.new(); oct.top_radius = 0.42; oct.bottom_radius = 0.42; oct.height = 0.06; oct.radial_segments = 8
	m.p4 = oct                                           # stop plate
	_meshes = m
	for c in [Color(0.55, 0.57, 0.6), Color(0.3, 0.55, 0.62), Color(0.62, 0.42, 0.24), Color(0.25, 0.26, 0.28), Color(0.78, 0.2, 0.16)]:
		var pm := StandardMaterial3D.new(); pm.albedo_color = c; pm.metallic = 0.6; pm.roughness = 0.5
		_plate_mats.append(pm)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(1.0, 0.3, 0.15, 0.85)
	_ring_mesh = TorusMesh.new(); _ring_mesh.inner_radius = RING_R - 0.16; _ring_mesh.outer_radius = RING_R; _ring_mesh.rings = 28; _ring_mesh.ring_segments = 4
	_disc_mat = StandardMaterial3D.new()
	_disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_disc_mat.albedo_color = Color(1.0, 0.35, 0.15, 0.22)
	_disc_mesh = CylinderMesh.new(); _disc_mesh.top_radius = RING_R - 0.1; _disc_mesh.bottom_radius = RING_R - 0.1; _disc_mesh.height = 0.01; _disc_mesh.radial_segments = 24; _disc_mesh.rings = 1

static func _cyl(r: float, h: float, r2 := -1.0) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r if r2 < 0.0 else r2; c.height = h; c.radial_segments = 14
	return c

static func _box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new(); b.size = sz
	return b

static func _ball(r: float) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2.0; s.radial_segments = 10; s.rings = 5
	return s

static func _half(r: float) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = r; s.is_hemisphere = true; s.radial_segments = 16; s.rings = 6
	return s

func _mesh(k: String) -> Mesh:
	return _meshes[k]

func _build() -> void:
	model = Node3D.new(); add_child(model)
	body = Node3D.new(); model.add_child(body)
	var mustard := Color(0.88, 0.63, 0.16)
	var dark := Color(0.12, 0.12, 0.13)
	add_prop(body, _mesh("body"), mustard, Vector3(0, 0.55, 0), Vector3.ZERO, 0.3)
	add_prop(body, _mesh("band"), dark, Vector3(0, 0.42, 0), Vector3.ZERO, 0.3)
	var lid := add_prop(body, _mesh("lid"), Color(0.32, 0.5, 0.36), Vector3(0, 0.86, 0), Vector3.ZERO, 0.35)
	lid.scale = Vector3(1, 0.7, 1)
	add_prop(body, _mesh("handle"), dark, Vector3(0, 0.98, -0.12), Vector3.ZERO, 0.6)
	for a in [0.5, 1.4, 2.4, 3.6, 4.6, 5.5]:
		add_prop(body, _mesh("rivet"), Color(0.5, 0.5, 0.52), Vector3(sin(a) * 0.47, 0.72, cos(a) * 0.47), Vector3.ZERO, 0.8)
	# one wide, nervous eye in a slot on the front
	add_prop(body, _mesh("slot"), dark, Vector3(0, 0.66, 0.44), Vector3.ZERO, 0.4)
	add_eye(body, Vector3(0, 0.66, 0.47), 0.07, Color(0.5, 0.85, 1.0), 4.0, 0.4)
	(eyes[-1].node as Node3D).scale.x = 2.6
	for x in [-0.2, 0.2]:
		var f := Node3D.new(); f.position = Vector3(x, 0.12, 0.02); body.add_child(f)
		add_prop(f, _mesh("leg"), dark, Vector3(0, 0.04, 0), Vector3.ZERO, 0.6)
		add_prop(f, _mesh("foot"), Color(0.25, 0.26, 0.28), Vector3(0, -0.06, 0.05), Vector3.ZERO, 0.5)
		feet.append(f)
	# the magnet on a stubby mast: a red horseshoe with silver tips that glow blue (holding) or red (throwing)
	arm = Node3D.new(); arm.position = Vector3(0, 0.95, 0.05); body.add_child(arm)
	add_prop(arm, _mesh("mast"), dark, Vector3(0, 0.2, 0), Vector3.ZERO, 0.6)
	var head := Node3D.new(); head.position = Vector3(0, 0.44, 0.0); head.rotation.x = 0.6; arm.add_child(head)
	add_prop(head, _mesh("yoke"), Color(0.82, 0.16, 0.12), Vector3.ZERO, Vector3.ZERO, 0.3)
	for x in [-0.17, 0.17]:
		add_prop(head, _mesh("prong"), Color(0.82, 0.16, 0.12), Vector3(x, 0, 0.2), Vector3(PI / 2, 0, 0), 0.3)
	mag_mat = StandardMaterial3D.new(); mag_mat.albedo_color = Color(0.8, 0.82, 0.85); mag_mat.metallic = 0.8; mag_mat.roughness = 0.3
	mag_mat.emission_enabled = true; mag_mat.emission = Color(0.4, 0.75, 1.0); mag_mat.emission_energy_multiplier = 1.5
	for x in [-0.17, 0.17]:
		var tp := MeshInstance3D.new(); tp.mesh = _mesh("tip"); tp.material_override = mag_mat
		tp.position = Vector3(x, 0, 0.43); tp.rotation.x = PI / 2; head.add_child(tp)
	for m in flash_mats: if chunk_mats.size() < 3: chunk_mats.append(m)
	break_parts = [arm]
	# the hoard (top level: positioned in world space every frame) and one floor ring per piece
	for i in N_PLATES:
		var mi := MeshInstance3D.new(); mi.mesh = _mesh("p%d" % i); mi.material_override = _plate_mats[i]
		mi.top_level = true; add_child(mi)
		var r := MeshInstance3D.new(); r.mesh = _ring_mesh; r.material_override = _ring_mat; r.top_level = true
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; r.visible = false; add_child(r)
		var disc := MeshInstance3D.new(); disc.mesh = _disc_mesh; disc.material_override = _disc_mat
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; disc.position.y = -0.02; r.add_child(disc)
		plates.append({ node = mi, st = "held", from = Vector3.ZERO, to = Vector3.ZERO, t = 0.0, ring = r, spin = 0.0, hurt = false, kind = i })

func center() -> Vector3:
	return global_position + Vector3(0, 0.6, 0)

func _fwd() -> Vector3:
	return Vector3(sin(guard_yaw), 0, cos(guard_yaw))

func held() -> int:
	var n := 0
	for p in plates: if p.st == "held": n += 1
	return n

## True while the scrap wall is up (two or more pieces held, not mid-throw).
func shielding() -> bool:
	return state in ["guard", "arrive"] and held() >= 2

## The autoplayer's question: does the wall face `from` right now?
func walled_from(from: Vector3) -> bool:
	if not shielding(): return false
	var d := from - global_position; d.y = 0
	return d.length() > 0.1 and d.normalized().dot(_fwd()) > BLOCK_DOT

func can_startle() -> bool:
	return state in ["guard", "bare", "naked"]

## The unstick safety net only moves it with its wall up or empty-handed (no scrap in the air or on the floor).
func can_relocate() -> bool:
	return super.can_relocate() and state in ["guard", "naked"]

func damage(amount: float, point: Vector3, dir: Vector3) -> bool:
	if dead: return false
	var f := Engine.get_physics_frames()
	if shielding() and f != bounce_frame:
		var inc := -dir; inc.y = 0
		if inc.length() > 0.2 and inc.normalized().dot(_fwd()) > BLOCK_DOT:
			if amount >= 1.5:
				_scatter(inc.normalized(), "SCATTERED!")
				amount *= 0.5      # most of a heavy blow goes into the scrap
			else:
				Game.bot_hit.emit(self, amount)
				_clank(point, dir)
				return false
	var winding := state == "wind"
	var killed := super.damage(amount, point, dir)
	# a heavy hit while it winds up knocks the hoard loose before it can throw
	if not killed and winding and amount >= 1.5 and held() > 0:
		var inc2 := -dir; inc2.y = 0
		_scatter(inc2.normalized() if inc2.length() > 0.1 else -_fwd(), "KNOCKED LOOSE!")
	if not killed and not no_tactics and state == "bare" and player:
		strafe_t = 0.0      # hit while bare: it scurries off sideways
	return killed

## A light hit on the wall: a clank, a spark, the scrap rattles. No damage number.
func _clank(point: Vector3, dir: Vector3) -> void:
	no_number_frame = Engine.get_physics_frames()
	flash = maxf(flash, 0.3); pop = maxf(pop, 0.2)
	var hit_at := point
	var best := INF
	for p in plates:
		if p.st != "held": continue
		var d: float = (p.node as Node3D).global_position.distance_to(point)
		if d < best: best = d; hit_at = (p.node as Node3D).global_position
	FX.hit_sparks(hit_at, -dir if dir.length() > 0.01 else Vector3.UP, Color(0.85, 0.92, 1.0), 5)
	clink_t = 0.0
	tink_t -= 1.0
	Snd.at("armor_tink" if Snd.has_sound("armor_tink") else "rail_spark", hit_at, -9, 0.2, 0.05)
	if combat and tink_t <= 0.0:
		tink_t = 1.4
		combat.float_text(hit_at + Vector3(0, 0.3, 0), "CLANK", Color(0.75, 0.82, 0.92), 30)

## The scrap is knocked or fizzled loose: every held piece hops off and lands nearby; it is dazed and bare.
func _scatter(away: Vector3, word: String) -> void:
	if Engine.has_meta("et_log"): print("[hoarder] scattered (%s) held %d" % [word, held()])
	var c := center()
	var n := 0
	for p in plates:
		if p.st != "held": continue
		var a := atan2(-away.x, -away.z) + randf_range(-1.3, 1.3)
		var to := global_position + Vector3(sin(a), 0, cos(a)) * randf_range(1.6, 3.0)
		_launch(p, (p.node as Node3D).global_position, _floor_at(to), 0.45, false)
		n += 1
	state = "dazed"; st_t = DAZE_T
	stun = maxf(stun, 0.9)
	_release_aim()
	FX.sparks(c, Color(0.6, 0.85, 1.0), 14, 6); FX.ring(c, Color(0.6, 0.85, 1.0), 0.7)
	Snd.at("hz_magnet_clang" if Snd.has_sound("hz_magnet_clang") else "crate_break", c, -2, 0.1, 0.05)
	Snd.at("armor_clatter" if Snd.has_sound("armor_clatter") else "chars_bot_break", c, -4, 0.1, 0.05)
	if combat and n > 0: combat.float_text(c + Vector3(0, 1.0, 0), word, Color(0.65, 0.88, 1.0), 50)
	if n > 0: Game.combat_event.emit("hoarder_scatter", c)

## Dodger's ping (dodger_ping.gd): the magnet fizzles and drops the lot.
func ping_stun(secs: float) -> void:
	if dead: return
	if held() > 0 and state in ["guard", "arrive", "wind"]:
		var away := global_position - player.global_position if player else Vector3.FORWARD
		away.y = 0
		_scatter(-away.normalized() if away.length() > 0.1 else Vector3.FORWARD, "FIZZLE!")
	stun = maxf(stun, secs * 0.6); st_t = maxf(st_t, secs)

func _floor_at(p: Vector3) -> Vector3:
	if zone.size.x > 0.0:
		p.x = clampf(p.x, zone.position.x + 0.8, zone.end.x - 0.8)
		p.z = clampf(p.z, zone.position.y + 0.8, zone.end.y - 0.8)
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, global_position.y - p.y + 3.0, 0), p + Vector3(0, -12.0 + global_position.y - p.y, 0))
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty(): return Vector3(p.x, -INF, p.z)
	return hit.position

## A piece flies from `a` to `b` on an arc (a toss when `hurts`).
func _launch(p: Dictionary, a: Vector3, b: Vector3, dur: float, hurts: bool) -> void:
	p.st = "fly"; p.from = a; p.to = b; p.t = 0.0; p.hurt = not hurts; p.dur = dur
	p.spin = randf_range(8.0, 14.0) * (1.0 if randf() < 0.5 else -1.0)
	(p.ring as Node3D).visible = hurts and b.y > -1e6

func _physics_process(dt: float) -> void:
	if dead: return
	tick_common(dt)
	_animate(dt)
	_tick_plates(dt)
	if paused(): return
	var pp := player.global_position
	var to := pp - global_position; to.y = 0
	var dist := to.length()
	var want_yaw := atan2(to.x, to.z) if dist > 0.1 else guard_yaw
	st_t -= dt
	var move := Vector3.ZERO
	match state:
		"arrive":
			if is_on_floor():
				if ticks > 3 and st_t <= 0.0: state = "guard"; st_t = randf_range(2.6, 3.6)     # (shows off its wall first)
				if not announced:
					announced = true
					Game.combat_event.emit("hoarder_seen", global_position)
			else: st_t = 0.3
		"guard":
			guard_yaw = rotate_toward(guard_yaw, want_yaw, TURN * dt)
			# keep to mid range and drift sideways a little (so a still Vesk still sees it move)
			strafe_t -= dt
			if strafe_t <= 0.0: strafe_t = randf_range(1.5, 3.0); strafe = -strafe
			var side := Vector3(to.z, 0, -to.x).normalized() * strafe * 0.35 if dist > 0.1 else Vector3.ZERO
			var rad := (to.normalized() if dist > 0.1 else Vector3.ZERO) * clampf((dist - RANGE) * 0.6, -1.0, 1.0)
			move = (rad + side) * SPEED
			if held() == 0: _go_naked()
			elif st_t <= 0.0 and stun <= 0.0 and held() >= 1 and dist < 14.0:
				if combat.claim_aim(self, WIND_T + 0.3): _start_wind()
				else: st_t = randf_range(0.3, 0.6)
		"wind":
			guard_yaw = rotate_toward(guard_yaw, want_yaw, TURN * 1.5 * dt)
			wind_k = 1.0 - clampf(st_t / WIND_T, 0.0, 1.0)
			mag_mat.emission = Color(0.4, 0.75, 1.0).lerp(Color(1.0, 0.25, 0.1), wind_k)
			mag_mat.emission_energy_multiplier = 1.5 + wind_k * 3.5 + sin(t * 30.0) * wind_k
			if st_t > LOCK_T: _aim_rings(pp)
			if st_t <= 0.0: _toss()
		"bare", "dazed":
			# empty-handed: it backs off a little, facing Vesk, and looks at its magnet
			guard_yaw = rotate_toward(guard_yaw, want_yaw, TURN * 2.0 * dt)
			if state == "bare" and dist < 4.5 and dist > 0.1: move = -to.normalized() * SPEED * 0.6
			if state == "bare" and strafe_t <= 0.0 and dist > 0.1:
				move += Vector3(to.z, 0, -to.x).normalized() * strafe * SPEED * 1.4
			strafe_t -= dt
			if strafe_t <= -0.6: strafe_t = 9.0
			if st_t <= 0.0 and stun <= 0.0: _start_pull(pp)
		"pull":
			guard_yaw = rotate_toward(guard_yaw, want_yaw, TURN * dt)
			var busy := false
			for p in plates: if p.st in ["pull", "fly", "back"]: busy = true
			if not busy or st_t < -1.5:
				if held() == 0: _go_naked()
				else:
					state = "guard"; st_t = randf_range(2.6, 3.8)
					mag_mat.emission = Color(0.4, 0.75, 1.0); mag_mat.emission_energy_multiplier = 1.5
					pop = maxf(pop, 0.6)     # a happy little squish: got its stuff back
					Snd.at("hz_magnet_clang" if Snd.has_sound("hz_magnet_clang") else "os_clank", center(), -6, 0.1, 0.05)
		"naked":
			# no scrap left: it dithers away from Vesk, wobbling, magnet sputtering
			guard_yaw = rotate_toward(guard_yaw, want_yaw + sin(t * 2.3) * 1.2, TURN * 2.0 * dt)
			if dist < 7.0 and dist > 0.1: move = -to.normalized() * SPEED * 0.9
			move += Vector3(sin(t * 1.7), 0, cos(t * 1.3)) * 1.2
			if randf() < dt * 3.0 and Device.tier() != "phone": FX.sparks(arm.global_position + Vector3(0, 0.5, 0), Color(0.5, 0.8, 1.0), 2, 2.0)
	if state != "wind" and state != "guard": wind_k = maxf(0.0, wind_k - dt * 4.0)
	var on_floor := is_on_floor()
	if on_floor and stun <= 0.0 and state != "wind":
		move = wall_steer(move, dt)     # unstick: slide along a container it backs or drifts into
		velocity.x = lerpf(velocity.x, move.x, 1.0 - exp(-5.0 * dt))
		velocity.z = lerpf(velocity.z, move.z, 1.0 - exp(-5.0 * dt))
	elif on_floor and state == "wind":
		velocity.x *= exp(-8.0 * dt); velocity.z *= exp(-8.0 * dt)
	velocity.y -= 25.0 * dt
	move_and_slide()
	clamp_to_zone()
	rotation.y = guard_yaw

func _go_naked() -> void:
	if state == "naked": return
	state = "naked"
	mag_mat.emission_energy_multiplier = 0.3
	if Engine.has_meta("et_log"): print("[hoarder] naked")
	if combat: combat.float_text(center() + Vector3(0, 1.0, 0), "MY STUFF!", Color(1.0, 0.85, 0.4), 40)

func _start_wind() -> void:
	state = "wind"; st_t = WIND_T; dodged = false
	if Engine.has_meta("et_log"): print("[hoarder] wind, held %d hp %.1f" % [held(), hp])
	Snd.at("hz_magnet_charge" if Snd.has_sound("hz_magnet_charge") else "enemy_windup_charge", center(), -4, 0.08, 0.1)
	if not no_tells and Snd.has_sound("enemy_windup_throw"): Snd.at("enemy_windup_throw", center(), -10, 0.1, 0.1)
	_aim_rings(player.global_position)
	for p in plates: if p.st == "held": (p.ring as Node3D).visible = true

## The landing spots: one on Vesk (a little ahead of where he is running), the rest round him in a
## fixed pattern with gaps between the rings.
func _aim_rings(pp: Vector3) -> void:
	var to := pp - global_position; to.y = 0
	var fwd := to.normalized() if to.length() > 0.1 else _fwd()
	var side := Vector3(fwd.z, 0, -fwd.x)
	var lead := player.velocity * 0.3; lead.y = 0
	var c := pp + lead
	var i := 0
	for p in plates:
		if p.st != "held": continue
		var o: Vector2 = OFFS[i % OFFS.size()]
		var at: Vector3 = c + side * o.x + fwd * o.y
		p.to = Vector3(at.x, pp.y, at.z)
		var r: Node3D = p.ring
		r.global_position = Vector3(at.x, pp.y + 0.06, at.z)
		i += 1

func _toss() -> void:
	var c := center()
	var n := 0
	for p in plates:
		if p.st != "held": continue
		var land := _floor_at(p.to)
		var a: Vector3 = (p.node as Node3D).global_position
		_launch(p, a, land, FLIGHT + n * 0.05, true)
		if land.y > -1e6: (p.ring as Node3D).global_position = land + Vector3(0, 0.06, 0)
		n += 1
	state = "bare"; st_t = BARE_T; strafe_t = 0.9; tosses += 1
	mag_mat.emission = Color(0.5, 0.6, 0.7); mag_mat.emission_energy_multiplier = 0.4
	pop = 1.0
	velocity -= _fwd() * 1.5
	_release_aim()
	Snd.at("hz_magnet_yank" if Snd.has_sound("hz_magnet_yank") else "dash_whoosh", c, -3, 0.1, 0.05)
	Snd.at("cutscenes_whoosh" if Snd.has_sound("cutscenes_whoosh") else "dash", c, -8, 0.15, 0.05)
	if Engine.has_meta("et_log"): print("[hoarder] toss %d" % n)

func _release_aim() -> void:
	if combat: (combat.aimers as Dictionary).erase(get_instance_id())

## Pull the scrap back. Any piece Vesk is standing next to gets stamped flat instead.
func _start_pull(pp: Vector3) -> void:
	state = "pull"; st_t = PULL_T
	mag_mat.emission = Color(0.4, 0.75, 1.0); mag_mat.emission_energy_multiplier = 3.0
	var crushed := 0
	for p in plates:
		if p.st != "lie": continue
		var pos: Vector3 = (p.node as Node3D).global_position
		var d := Vector2(pos.x - pp.x, pos.z - pp.z).length()
		if d < 1.15 and absf(pos.y - pp.y) < 1.2 and player.is_on_floor():
			p.st = "gone"; (p.node as Node3D).visible = false; crushed += 1
			FX.sparks(pos + Vector3(0, 0.1, 0), Color(1, 0.85, 0.5), 10, 4.0); FX.dust(pos, 5, 0.6)
			if combat: combat.float_text(pos + Vector3(0, 0.6, 0), "CRUNCH", Color(1.0, 0.85, 0.45), 40)
			Snd.at("crate_break" if Snd.has_sound("crate_break") else "chars_bot_break", pos, -6, 0.15, 0.05)
		else:
			p.st = "pull"; p.from = pos; p.t = 0.0
	if crushed > 0:
		Game.combat_event.emit("hoarder_crunch", pp)
		if Engine.has_meta("et_log"): print("[hoarder] crunched %d" % crushed)
	Snd.at("hz_magnet_yank" if Snd.has_sound("hz_magnet_yank") else "hook_lock", center(), -6, 0.1, 0.05)

## Where held piece number `k` of `n` hangs: an arc of scrap in front of the magnet.
func _slot(k: int, n: int) -> Vector3:
	var a := guard_yaw + (float(k) - float(n - 1) * 0.5) * 0.55
	var bob := sin(t * 3.1 + k * 1.7) * 0.05
	return global_position + Vector3(sin(a) * 1.15, 0.75 + bob + (0.12 if k % 2 == 0 else -0.05), cos(a) * 1.05)

func _tick_plates(dt: float) -> void:
	var n := 0
	var pulling := 0
	for p in plates:
		if p.st == "held": n += 1
		elif p.st == "pull": pulling += 1
	var k := 0
	var j := 0
	var hero := player.global_position + Vector3(0, 0.9, 0) if player else Vector3.INF
	clink_t -= dt
	for p in plates:
		var node: Node3D = p.node
		match p.st:
			"held":
				var want: Vector3
				if state == "wind":
					# whirl up over its head, faster and tighter as the throw nears
					var a := t * (4.0 + wind_k * 10.0) + TAU * float(k) / float(maxi(n, 1))
					want = global_position + Vector3(cos(a) * (0.9 - wind_k * 0.25), 1.75 + wind_k * 0.25, sin(a) * (0.9 - wind_k * 0.25))
					node.rotation = Vector3(a, a * 0.5, 0)
				else:
					want = _slot(k, n)
					var a2 := guard_yaw + (float(k) - float(n - 1) * 0.5) * 0.55
					node.rotation = Vector3(PI / 2 if p.kind in [0, 3, 4] else 0.0, a2, sin(t * 2.0 + k) * 0.1 + (0.0 if p.kind != 1 else 0.15))
					if clink_t <= 0.0 and n > 0 and k == 0:
						clink_t = randf_range(2.0, 4.0)
						if state == "guard": Snd.at("armor_tink" if Snd.has_sound("armor_tink") else "os_clank", want, -18, 0.25, 0.1)
				node.global_position = node.global_position.lerp(want, 1.0 - exp(-14.0 * dt)) if node.global_position.distance_to(want) < 3.0 else want
				k += 1
			"fly":
				p.t += dt
				var u := clampf(p.t / p.dur, 0.0, 1.0)
				var a: Vector3 = p.from; var b: Vector3 = p.to
				if b.y < -1e6: b = Vector3(b.x, a.y - 6.0, b.z)
				var h := 1.6 + a.distance_to(b) * 0.12
				var pos := a.lerp(b, u) + Vector3(0, 4.0 * h * u * (1.0 - u), 0)
				node.global_position = pos
				node.rotation = Vector3(p.t * p.spin, p.t * p.spin * 0.4, 0)
				if (p.ring as Node3D).visible:
					var s := lerpf(1.35, 1.0, u)
					(p.ring as Node3D).scale = Vector3(s, 1, s)
				if not p.hurt and player:
					# a wrench swing as it comes in bats it back at the hoarder
					if player.melee_t > 0.14 and pos.distance_to(hero) < 2.1 and u > 0.4 \
							and (pos - hero).normalized().dot(Vector3(sin(player.face_yaw), 0, cos(player.face_yaw))) > -0.1:
						_bat_back(p, pos)
						continue
					# (only inside its ring: the rings are the whole truth about where it can hurt)
					if u > 0.8 and pos.distance_to(hero) < 0.8 and Vector2(hero.x - b.x, hero.z - b.z).length() < RING_R + 0.2:
						if player.since_dash < 0.4: _dodge()
						else: _hit_vesk(p, pos)
				if u >= 1.0: _land(p)
			"back":
				p.t += dt
				var aim := center()
				var d := aim - node.global_position
				if d.length() < 0.6 or p.t > 1.5:
					bounce_frame = Engine.get_physics_frames()
					p.st = "lie"; node.global_position = _floor_at(global_position + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8)))
					if node.global_position.y < -1e6: p.st = "gone"; node.visible = false
					if combat:
						combat.float_text(aim + Vector3(0, 1.0, 0), "BONK!", Color(1.0, 0.85, 0.35), 50)
						Game.combat_event.emit("hoarder_bonk", aim)
						var killed := damage(3.0, aim, d.normalized())
						combat.damage_number(aim, 3.0, killed)
					if dead: return
				else:
					node.global_position += d.normalized() * 20.0 * dt
					node.rotation += Vector3(18.0, 7.0, 0) * dt
			"pull":
				p.t += dt
				var u := clampf(p.t / PULL_T, 0.0, 1.0)
				var goal := _slot(n + j, n + pulling)
				j += 1
				node.global_position = (p.from as Vector3).lerp(goal, u * u) + Vector3(0, sin(u * PI) * 0.3, 0)
				node.rotation.y += dt * 8.0
				if u >= 1.0:
					p.st = "held"
					if not no_tells: Snd.at("os_clank" if Snd.has_sound("os_clank") else "armor_tink", goal, -14, 0.2, 0.05)

func _hit_vesk(p: Dictionary, pos: Vector3) -> void:
	p.hurt = true
	if combat.invuln > 0.0: return
	combat.hurt_player(1, pos)
	FX.sparks(pos, Color(1, 0.6, 0.3), 10, 5)
	Snd.at("impact_metal" if Snd.has_sound("impact_metal") else "melee_hit", pos, -2, 0.1, 0.05)

func _dodge() -> void:
	for p in plates: if p.st == "fly": p.hurt = true
	if not dodged:
		dodged = true
		combat._close_call()

func _bat_back(p: Dictionary, pos: Vector3) -> void:
	p.st = "back"; p.t = 0.0; p.hurt = true
	(p.ring as Node3D).visible = false
	FX.sparks(pos, Color(1, 0.95, 0.6), 16, 6); FX.ring(pos, Color(1, 0.85, 0.4), 0.4)
	FX.stop(0.06); FX.shake(0.4)
	Snd.play("melee_hit", 0, 0.05, 0.0, 1.2)
	combat.float_text(pos + Vector3(0, 0.5, 0), "PARRY", Color(1.0, 0.85, 0.35), 40)
	Game.shot_parried.emit()

func _land(p: Dictionary) -> void:
	var node: Node3D = p.node
	(p.ring as Node3D).visible = false
	if (p.to as Vector3).y < -1e6:
		p.st = "gone"; node.visible = false      # off the edge: lost
		return
	p.st = "lie"
	node.global_position = p.to + Vector3(0, 0.04, 0)
	node.rotation = Vector3(0.0 if p.kind in [0, 3, 4] else PI / 2, randf() * TAU, 0)     # lying flat
	if not p.hurt and player:
		var pp := player.global_position
		var d := Vector2(pp.x - node.global_position.x, pp.z - node.global_position.z).length()
		var dy := pp.y - node.global_position.y
		if d < RING_R + 0.1 and dy > -0.4 and dy < 1.2:
			if player.since_dash < 0.4: _dodge()
			else: _hit_vesk(p, node.global_position + Vector3(0, 0.4, 0))
	p.hurt = true
	FX.dust(node.global_position, 4, 0.6)
	if Device.tier() != "phone": FX.sparks(node.global_position + Vector3(0, 0.1, 0), Color(1, 0.8, 0.5), 4, 3)
	Snd.at("os_scrap_fall" if Snd.has_sound("os_scrap_fall") else "land", node.global_position, -8, 0.2, 0.08)

func _animate(dt: float) -> void:
	if body == null: return
	var flat := Vector2(velocity.x, velocity.z).length()
	var waddle := clampf(flat / SPEED, 0.0, 1.2)
	var w := sin(t * 9.0)
	var held_still := state == "wind"
	body.rotation = Vector3(-wind_k * 0.35, 0, w * 0.1 * waddle + (sin(t * 1.9) * 0.03 if not held_still else sin(t * 40.0) * 0.02 * wind_k))
	body.position.y = absf(w) * 0.05 * waddle
	for i in feet.size():
		var f: Node3D = feet[i]
		var ph := w if i == 0 else -w
		f.position.z = 0.02 + ph * 0.1 * waddle
		f.position.y = 0.12 + maxf(0.0, ph) * 0.06 * waddle
	if arm:
		var lift := 0.0
		match state:
			"wind": lift = -0.9 * wind_k        # magnet raised back over its head
			"bare", "dazed", "naked": lift = 0.55 + sin(t * 2.0) * 0.08     # drooping, peering at the empty magnet
			"pull": lift = -0.3
		arm.rotation.x = lerpf(arm.rotation.x, lift, 1.0 - exp(-8.0 * dt))
	eye_open = 0.45 if state in ["bare", "dazed"] else (0.6 if state == "wind" else 1.0)
	if state == "naked": eye_open = 1.0 + sin(t * 11.0) * 0.1
	if state in ["dazed", "bare"] and mag_mat: mag_mat.emission_energy_multiplier = 0.3 + absf(sin(t * 13.0)) * 0.5

func die(self_destruct := false) -> void:
	if not dead and not self_destruct and state in ["bare", "dazed"]: Game.combat_event.emit("hoarder_bare_kill", center())
	_release_aim()
	super.die(self_destruct)

func _death_fx(self_destruct: bool) -> void:
	# the hoard: held pieces are flung off with the scrap burst, loose ones on the floor are left to fade
	for p in plates:
		(p.ring as Node3D).visible = false
		var node: Node3D = p.node
		if p.st == "held": node.top_level = false; break_parts.append(node)
		elif p.st in ["lie", "fly", "pull", "back"]:
			p.st = "gone"
			var gp := node.global_position
			node.reparent(get_parent()); node.global_position = gp
			var tw := node.create_tween()
			tw.tween_interval(0.8)
			tw.tween_property(node, "scale", Vector3(0.05, 0.05, 0.05), 0.35)
			tw.tween_callback(node.queue_free)
	Snd.at("armor_clatter" if Snd.has_sound("armor_clatter") else "chars_bot_break", center(), -4, 0.1, 0.05)
	_break_up(self_destruct)
