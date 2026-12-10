extends Node
## splash218 (`--no-splash218` = off): the Dock Plaza fountain pool answers Vesk, shots and bots. Until now only the Roof Gardens' water
## (inter91) splashed; the plaza fountain's pool is a solid disc (rim collider r 3.5, top 1.15 m) with a water sheet drawn on it, so
## hopping in, shooting it or knocking a bot into it did nothing. Now (all existing FX and sounds, borrowed from inter91's pooled splash,
## no new meshes, no lights, no collision, no instance uniforms; nothing runs unless Vesk is within 14 m of the fountain):
##  - walking / running / dashing through the pool: ripples, a spray and a splash; landing in it (jumping in) is a big one
##  - a wrench swing made while standing in the water kicks a splash out in front of him
##  - blaster shots that hit the water surface splash (weapon_feel.impact calls `shot`)
##  - bots (alive or knocked flying) that come down onto the water splash once
## The pool surface is the rim collider's top, so nothing floats or falls through. cam188's lens_guard is not touched.
## `--splash218-log` prints counts, `--splash218-test` runs a headless check and quits.
const I91 := preload("res://scripts/level/inter91/inter91.gd")
const AE := preload("res://scripts/systems/ambient_emitters.gd")

const C := Vector3(0, 0, 28)      # fountain axis (plaza.gd _fountain)
const SURF := 1.15                # top of the rim collider = the water's floor
const R_IN := 1.4                 # the central column (collider r 1.3)
const R_OUT := 3.3                # inside the rim lip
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

func _ready() -> void:
	inst = self
	name = "Splash218"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--splash218-shots="):
			var sh: Node = load("res://scripts/level/splash218/splash218_shots.gd").new(); sh.name = "Splash218Shots"; sh.R = self; sh.prefix = a.substr(18)
			add_child(sh)
	if OS.get_cmdline_user_args().has("--splash218-test"):
		var t: Node = load("res://scripts/level/splash218/splash218_test.gd").new(); t.name = "Splash218Test"; t.R = self
		add_child(t)

## is this point over the water (not the column, not past the lip, near the surface)?
static func in_water(p: Vector3, tol := 0.9) -> bool:
	var r := Vector2(p.x - C.x, p.z - C.z).length()
	return r > R_IN and r < R_OUT and absf(p.y - SURF) < tol

func _splash(pos: Vector3, size: float, big: bool) -> void:
	var i: Node = I91.inst
	if i == null or not is_instance_valid(i) or not i.stats.ready or i._boss: return      # (inter91 animates the rings and sleeps in boss fights)
	if _cd > 0.0 and not big: i._ripple(pos, size); return      # (rings only; the sound waits its turn)
	_cd = 0.12
	i._splash(pos, size, big)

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
		var foot := Vector3(pp.x, SURF + 0.03, pp.z)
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
