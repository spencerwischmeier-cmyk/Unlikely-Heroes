extends Node
## env451 air (PC only; `--no-env451-air` = off for the follow-me haze; the static pieces belong to their areas).
## Soft unshaded alpha quads only (nothing additive, so nothing feeds the glow), every drift and swing on the shared wind
## (wind225):
##  - routes: a light low haze drifting along the walking routes between areas (the viaduct, the lantern bridge, the
##    freight gangway, the yard approach spans and causeways), following Vesk while he is on one.
##  - wind streaks: a few long faint streaks racing downwind past the turbines and over the pylon decks (E451_near_*).
##  - movers: pennants (E451_flag), cup anemometers (E451_anemo) and windsocks (E422_sock) swing, flutter and spin with
##    the wind's gusts, only while Vesk is within MOVE_R of them.
## Static emitters (named E451_near_*) only run while Vesk is within WAKE. No lights, no shadows, cached materials.
const A4 := preload("res://scripts/level/env402/env402_air.gd")
const W225 := preload("res://scripts/level/wind225/wind225.gd")

## the walking routes (island names; their rectangles come from L.islands in final coordinates)
const ROUTES := ["plaza_viaduct", "plaza_bridge_west", "pier_gangway", "yard_approach", "yard_approach_n", "causeway",
	"yard_approach_span", "causeway_2", "yard_liftbridge_s", "yard_liftbridge"]
const WAKE := 70.0
const MOVE_R := 80.0

static var _streak_mat: StandardMaterial3D

var L
var _haze: CPUParticles3D
var _rects: Array = []
var _near: Array = []
var _flags: Array = []
var _anemos: Array = []
var _socks: Array = []
var _scan := 0
var _t := 0.0
var _log := OS.get_cmdline_user_args().has("--env451-log")

static func _wind() -> Vector3:
	var w: Vector2 = W225.dir()
	return Vector3(w.x, 0, w.y)

static func _ramp(c: Color, peaks: Array, offs: Array) -> Gradient:
	var g := Gradient.new(); g.offsets = PackedFloat32Array(offs)
	var cs := PackedColorArray()
	for a in peaks: cs.append(Color(c, float(a)))
	g.colors = cs
	return g

static func _base(name_: String, w: float, h: float, m: Material) -> CPUParticles3D:
	var p := CPUParticles3D.new(); p.name = name_
	var q := QuadMesh.new(); q.size = Vector2(w, h); p.mesh = q
	p.material_override = m; p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	return p

static func streak_mat() -> StandardMaterial3D:
	if _streak_mat == null:
		_streak_mat = A4.wisp_mat().duplicate() as StandardMaterial3D
		_streak_mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		_streak_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _streak_mat

## long faint streaks racing downwind through a box (`ext` metres across, `hgt` tall) round `pos`
static func streaks(pos: Vector3, i: int, ext: float, hgt := 2.0) -> CPUParticles3D:
	var wv := _wind()
	var p := _base("E451_near_streaks_%d" % i, 0.05, 2.2, streak_mat())
	p.position = pos - wv * ext * 0.5; p.seed = 4510 + i
	p.amount = 9; p.lifetime = 1.5; p.preprocess = 1.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(ext * 0.5, hgt * 0.5, ext * 0.5)
	p.direction = wv; p.spread = 3.0; p.initial_velocity_min = 7.0; p.initial_velocity_max = 10.0
	p.gravity = Vector3.ZERO
	p.particle_flag_align_y = true
	p.color_ramp = _ramp(Color(1, 1, 1), [0.0, 0.32, 0.32, 0.0], [0.0, 0.25, 0.7, 1.0])
	p.visibility_range_end = 70.0
	return p

func _ready() -> void:
	process_priority = 214
	var wv := _wind()
	_haze = _base("Haze_routes", 6.0, 2.2, A4.mat(false))
	_haze.amount = 9; _haze.lifetime = 12.0; _haze.preprocess = 8.0
	_haze.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; _haze.emission_box_extents = Vector3(14, 0.4, 14)
	_haze.direction = wv; _haze.spread = 25.0; _haze.initial_velocity_min = 0.35; _haze.initial_velocity_max = 0.7
	_haze.gravity = wv * 0.05
	_haze.scale_amount_min = 0.8; _haze.scale_amount_max = 1.4
	_haze.color_ramp = _ramp(Color(0.95, 0.95, 0.97), [0.0, 0.32, 0.32, 0.0], [0.0, 0.3, 0.7, 1.0])
	add_child(_haze)
	if L != null:
		for n in ROUTES:
			if L.islands.has(n): _rects.append([L.islands[n], float(L.heights.get(n, 0.0))])
	_collect.call_deferred()

func _collect() -> void:
	_near.clear(); _flags.clear(); _anemos.clear(); _socks.clear()
	var me := get_parent()
	if me == null or me.get_parent() == null: return
	for h in me.get_parent().get_children():
		if not String(h.name).begins_with("Env451_"): continue
		for n in h.get_children():
			var nm := String(n.name)
			if n is CPUParticles3D and nm.begins_with("E451_near_"): _near.append(n)
			elif nm.begins_with("E451_flag"): _flags.append(n)
			elif nm.begins_with("E451_anemo"): _anemos.append(n)
			elif nm.begins_with("E422_sock"): _socks.append(n)

func _on_route(pos: Vector3) -> bool:
	for r in _rects:
		if (r[0] as Rect2).grow(1.0).has_point(Vector2(pos.x, pos.z)) and absf(pos.y - float(r[1])) < 3.0: return true
	return false

func _physics_process(dt: float) -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	var pos: Vector3 = pl.global_position
	# the follow-me route haze
	if _on_route(pos):
		_haze.global_position = pos + Vector3(0, 0.6, 0)
		if not _haze.emitting:
			preload("res://scripts/level/fx482/fx482.gd").warm_restart(_haze)   # fx482: preprocess capped, a frame later past the frame budget (it starts it)
			if _log: print("[env451] air on: route haze at ", _haze.global_position)
	elif _haze.emitting:
		_haze.emitting = false
	# the static emitters (one checked per frame)
	if not _near.is_empty():
		_scan = (_scan + 1) % _near.size()
		var s := _near[_scan] as CPUParticles3D
		if is_instance_valid(s):
			var near: bool = s.global_position.distance_to(pos) < WAKE
			if near and not s.emitting:
				preload("res://scripts/level/fx482/fx482.gd").warm_restart(s)   # fx482: preprocess capped, a frame later past the frame budget (it starts it)
				if _log: print("[env451] air on: ", s.name, " at ", s.global_position)
			elif not near and s.emitting:
				s.emitting = false
	# the movers
	_t += dt
	var wv := _wind()
	var yaw := atan2(-wv.z, wv.x)
	var peak: float = W225.STRENGTH * (0.7 + W225.GUSTY)
	var r2 := MOVE_R * MOVE_R
	for i in _flags.size():
		var f := _flags[i] as Node3D
		if not is_instance_valid(f) or f.global_position.distance_squared_to(pos) > r2: continue
		var k := clampf(W225.strength_at(f.global_position, _t) / peak, 0.0, 1.0)
		var flap := sin(_t * (6.0 + 4.0 * k) + i * 2.1) * (0.12 + 0.18 * k)
		f.rotation = Vector3(flap, yaw + sin(_t * 1.3 + i) * 0.15 * (1.2 - k), -lerpf(0.55, 0.05, k))
	for i in _anemos.size():
		var a := _anemos[i] as Node3D
		if not is_instance_valid(a) or a.global_position.distance_squared_to(pos) > r2: continue
		var k2 := clampf(W225.strength_at(a.global_position, _t) / peak, 0.0, 1.0)
		a.rotate_y(dt * (3.0 + 9.0 * k2))
	for i in _socks.size():
		var sk := _socks[i] as Node3D
		if not is_instance_valid(sk) or sk.global_position.distance_squared_to(pos) > r2: continue
		var k3 := clampf(W225.strength_at(sk.global_position, _t) / peak, 0.0, 1.0)
		var wob := sin(_t * 2.3 + i * 1.7) * 0.12 + sin(_t * 5.1 + i) * 0.05
		sk.rotation = Vector3(sin(_t * 3.7 + i) * 0.06 * k3, yaw + wob * (0.4 + k3), -lerpf(0.75, 0.12, k3))
