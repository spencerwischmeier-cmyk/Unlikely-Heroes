extends Node
## splash218 (`--no-splash218` = off): the Dock Plaza fountain pool answers Vesk, shots and bots. Until now only the Roof Gardens' water
## (inter91) splashed; the plaza fountain's pool is a solid disc (rim collider r 3.5, top 1.15 m) with a water sheet drawn on it, so
## hopping in, shooting it or knocking a bot into it did nothing. Now (all existing FX and sounds, borrowed from inter91's pooled splash,
## no new meshes, no lights, no collision, no instance uniforms; nothing runs unless Vesk is within 14 m of the fountain):
##  - walking / running / dashing through the pool: ripples, a spray and a splash; landing in it (jumping in) is a big one
##  - a wrench swing made while standing in the water kicks a splash out in front of him
##  - blaster shots that hit the water surface splash (weapon_feel.impact calls `shot`)
##  - bots (alive or knocked flying) that come down onto the water splash once
## The pool is now a real wading pool: the solid disc (rim collider r 3.5, top 1.15 m, so Vesk stood on top of the water) is replaced by a rim wall
## (r 3.05 to 3.55, 1.15 m) round an inner floor 0.7 m up, so the drawn water (about 0.9 m) is shin deep; the jump out over the 0.45 m step is easy.
## The floor is high enough that the camera pivot (feet + 1.55 m) stays above cam188's lens_guard bowl zone (2.12 m). The ripple rings the plaza
## hangs over the pool (card94 "Card94Splash", were 1.17 m up) are lowered onto the water. On PC a splash also throws a burst of drops (a pooled
## handful of one-shot emitters on card94's shared drop card); phones get a few small ones.
## `--splash218-log` prints counts, `--splash218-test` runs a headless check and quits.
const I91 := preload("res://scripts/level/inter91/inter91.gd")
const C94 := preload("res://scripts/level/card94/card94.gd")
const AE := preload("res://scripts/systems/ambient_emitters.gd")

const C := Vector3(0, 0, 28)      # fountain axis (plaza.gd _fountain)
const WATER := 0.88               # the drawn water surface (fountain mesh: 0.93 at r 2.7 to 0.85 at r 3.2)
const SURF := 0.88                # (splashes and bot landings are placed here)
const FLOOR := 0.7                # the walkable pool floor (collider top)
const R_IN := 1.4                 # the central column (collider r 1.3)
const R_OUT := 3.0                # inside the rim wall (inner face r 3.05)
const NEAR := 14.0

static var inst: Node = null
var stats := { wades = 0, jumps = 0, swings = 0, shots = 0, bots = 0 }
var _step_t := 0.0
var _prev_ground := true
var _vy_min := 0.0
var _prev_melee := 0.0
var _bot_t := 0.0
var _bots := {}                   # instance id -> previous height above the surface
var _cd := 0.0                    # global gap between splash sounds

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-splash218")

## weapon_feel.impact(): a shot hit the world here
static func shot(pos: Vector3, n: Vector3) -> void:
	if inst != null and is_instance_valid(inst): inst._shot(pos, n)

func _exit_tree() -> void:
	if inst == self: inst = null

var _phone := false
var _drops: Array = []
var _drop_i := 0

func _ready() -> void:
	inst = self
	name = "Splash218"
	_phone = preload("res://scripts/device.gd").phone()
	_build_pool.call_deferred()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--splash218-shots="):
			var sh: Node = load("res://scripts/level/splash218/splash218_shots.gd").new(); sh.name = "Splash218Shots"; sh.R = self; sh.prefix = a.substr(18)
			add_child(sh)
	if OS.get_cmdline_user_args().has("--splash218-test"):
		var t: Node = load("res://scripts/level/splash218/splash218_test.gd").new(); t.name = "Splash218Test"; t.R = self
		add_child(t)

## swap the solid rim disc for a rim wall and a lower floor; lower the ripple rings onto the water
func _build_pool() -> void:
	var L := get_parent()
	for b in L.get_children():
		if b is StaticBody3D and (b as StaticBody3D).get_child_count() == 1 and (b.get_child(0) as CollisionShape3D).shape is CylinderShape3D:
			var cy := (b.get_child(0) as CollisionShape3D).shape as CylinderShape3D
			if is_equal_approx(cy.radius, 3.5) and is_equal_approx(cy.height, 1.15) and Vector2(b.position.x - C.x, b.position.z - C.z).length() < 0.1:
				b.queue_free()
				break
	var n := 24
	for i in n:
		var a := TAU * (i + 0.5) / n
		var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
		bx.size = Vector3(0.5, 1.15, 0.95); cs.shape = bx; sb.add_child(cs)
		sb.position = C + Vector3(cos(a) * 3.3, 0.575, sin(a) * 3.3); sb.rotation.y = -a
		L.add_child(sb)
	var fl := StaticBody3D.new(); var fc := CollisionShape3D.new(); var cyl := CylinderShape3D.new()
	cyl.radius = 3.1; cyl.height = FLOOR; fc.shape = cyl; fl.add_child(fc); fl.position = C + Vector3(0, FLOOR / 2, 0)
	L.add_child(fl)
	for p in L.find_children("Card94Splash", "CPUParticles3D", false, false):
		if Vector2(p.position.x - C.x, p.position.z - C.z).length() < 0.1 and absf(p.position.y - 1.17) < 0.05: p.position.y = WATER + 0.02

## is this point over the water (not the column, not past the lip, near the surface)?
static func in_water(p: Vector3, tol := 0.55) -> bool:
	var r := Vector2(p.x - C.x, p.z - C.z).length()
	return r > R_IN and r < R_OUT and absf(p.y - FLOOR) < tol

func _splash(pos: Vector3, size: float, big: bool) -> void:
	var i: Node = I91.inst
	if i == null or not is_instance_valid(i) or not i.stats.ready or i._boss: return      # (inter91 animates the rings and sleeps in boss fights)
	if _cd > 0.0 and not big: i._ripple(pos, size); return      # (rings only; the sound waits its turn)
	_cd = 0.12
	i._splash(pos, size, big)
	_throw(pos, size)

## PC: a burst of drops on card94's shared drop card (a few pooled one-shot emitters); phones: a small one
func _throw(pos: Vector3, size: float) -> void:
	var n := 2 if _phone else 4
	if _drops.is_empty():
		for k in n:
			var p := CPUParticles3D.new(); p.one_shot = true; p.local_coords = false; p.emitting = false; p.explosiveness = 0.95
			p.mesh = C94.water_quad("drop"); p.material_override = C94.water_mat("drop")
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.amount = 8 if _phone else 36; p.lifetime = 0.8
			p.direction = Vector3.UP; p.spread = 50.0; p.gravity = Vector3(0, -11.0, 0)
			p.scale_amount_min = 1.2; p.scale_amount_max = 2.2
			var ramp := Gradient.new(); ramp.set_color(0, Color(0.9, 0.98, 1.0, 0.95)); ramp.set_color(1, Color(0.75, 0.92, 1.0, 0.0)); p.color_ramp = ramp
			add_child(p); _drops.append(p)
	var q: CPUParticles3D = _drops[_drop_i]; _drop_i = (_drop_i + 1) % _drops.size()
	q.global_position = pos
	q.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; q.emission_sphere_radius = 0.25 + 0.2 * size
	q.initial_velocity_min = 1.6 + 1.2 * size; q.initial_velocity_max = 3.6 + 2.6 * size
	q.restart(); q.emitting = true

func _process(dt: float) -> void:
	_cd = maxf(0.0, _cd - dt)
	var pl = Game.player
	if pl == null or not is_instance_valid(pl) or Game.level == null: return
	var pp: Vector3 = pl.global_position
	if Vector2(pp.x - C.x, pp.z - C.z).length() > NEAR: _prev_ground = pl.grounded; return
	var vel: Vector3 = pl.velocity
	var grounded: bool = pl.grounded
	var hs := Vector2(vel.x, vel.z).length()
	var dashing: bool = pl.dash_t > 0.0 or pl.since_dash < 0.25
	var impact := 0.0
	if not grounded: _vy_min = minf(_vy_min, vel.y)
	elif not _prev_ground:
		impact = -_vy_min; _vy_min = 0.0
	_prev_ground = grounded
	_step_t -= dt
	var wet := in_water(pp)
	if wet:
		var foot := Vector3(pp.x, WATER + 0.03, pp.z)
		if impact > 3.0:
			stats.jumps += 1
			_splash(foot, clampf(0.7 + impact / 14.0, 0.7, 1.6), true)
		elif _step_t <= 0.0 and hs > 1.5 and grounded:
			_step_t = 0.11 if dashing else (0.2 if hs > 6.0 else 0.32)
			stats.wades += 1
			_splash(foot, 1.0 if dashing else 0.55, dashing)
		# a wrench swing starting in the water
		if pl.melee_t > 0.0 and _prev_melee <= 0.0:
			stats.swings += 1
			var fwd := Vector3(sin(pl.face_yaw), 0, cos(pl.face_yaw))
			var at := foot + fwd * 1.1
			if not in_water(Vector3(at.x, SURF, at.z)): at = foot
			_splash(at, 0.95, true)
	_prev_melee = pl.melee_t
	_bot_t -= dt
	if _bot_t <= 0.0:
		_bot_t = 0.1
		_scan_bots()

## bots that come down onto the water
func _scan_bots() -> void:
	var seen := {}
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or not (b is Node3D): continue
		var p: Vector3 = (b as Node3D).global_position
		var id: int = b.get_instance_id()
		var r := Vector2(p.x - C.x, p.z - C.z).length()
		if r > R_OUT + 1.0 or p.y > SURF + 6.0 or p.y < SURF - 1.0: continue
		seen[id] = true
		var h: float = p.y - SURF
		if _bots.has(id) and _bots[id] > 0.35 and h <= 0.35 and r > R_IN and r < R_OUT:
			stats.bots += 1
			_splash(Vector3(p.x, SURF + 0.03, p.z), 1.2, true)
		_bots[id] = h
	for id in _bots.keys():
		if not seen.has(id): _bots.erase(id)

func _shot(pos: Vector3, n: Vector3) -> void:
	if n.y < 0.5 or not in_water(pos, 0.25): return
	stats.shots += 1
	_splash(Vector3(pos.x, SURF + 0.03, pos.z), 0.7, false)
