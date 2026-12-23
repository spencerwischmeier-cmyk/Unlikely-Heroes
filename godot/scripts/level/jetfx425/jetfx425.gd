extends RefCounted
## jetfx425: Vesk's back jets match what he's doing (player._update_jets; same flames, lights and sparks, no new effect).
##  - Fade, not pop: the flame's width followed jet_power only once it passed 0.04 and then jumped from nothing to
##    0.62-0.76 wide in one tick (and back to nothing at the end of every puff, 30 pops in 19 probe cases). The width
##    now eases with the power over its first 0.18 and opens over ~60 ms; the nozzle lights ease the same way.
##  - Landing brake: a hard landing (falling faster than 9 m/s, the fall_land / high_land / swing drop cases) never lit
##    the jets. A short brake puff now fires just before touchdown (0.12 s out, once per fall).
##  - Near the lens: the flames had no near fade, while his suit dithers out from 1.15 m (player._near_fade, further
##    with body414 when a wall pushes the lens in). The flame materials now fade by distance from the lens the same
##    way (alpha, they're additive), so a pushed-in lens doesn't leave two bright flames over a see-through suit.
##  - The crosshair (PC): a lit flame passing within 0..20 px of the screen centre in jumps, glides and dashes is
##    dimmed to 35% there (back to full 90 px out), so it never sits bright on the crosshair.
## Off with --no-jetfx425.

const JF425S = preload("res://scripts/level/jetfx425/jetfx425.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-jetfx425")
const Device := preload("res://scripts/device.gd")

const EASE := 0.18          # jet_power over which a flame grows to its full width
const GROW := 12.0          # width per second a flame can open by (full in ~60 ms)
const BRAKE_VY := -9.0      # m/s: falls faster than this get a brake puff
const BRAKE_LEAD := 0.12    # s before touchdown
const BRAKE := 0.7          # puff size (jet_burst units; a ground jump is 0.6, the double jump 1.15)
const NEAR_MIN := 0.35      # m from the lens: flame fully faded
const NEAR_MAX := 1.2       # m: full flame
const RET_IN := 20.0        # px (1080p) from the crosshair: dimmest
const RET_OUT := 90.0       # px: full
const RET_DIM := 0.35

static var _braked := false
static var _base_a: Array = []      # the flame materials' own alpha
static var _mats: Array = []
static var _pc := true
static var _ret_k := 1.0
static var _ws := 0.0

## once, after player._build_flames
static func setup(p) -> void:
	if not ON or p.flames.is_empty(): return
	_pc = not Device.phone()
	var late := Late.new(); late.name = "Jetfx425Late"; late.p = p; late.process_priority = 1000; p.add_child(late)
	_mats = [p.flame_mat_core, p.flame_mat_outer, (p.flames[0].sparks as CPUParticles3D).material_override]
	_base_a.clear()
	for m in _mats:
		var sm := m as StandardMaterial3D
		_base_a.append(sm.albedo_color.a)
		sm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		sm.distance_fade_min_distance = NEAR_MIN
		sm.distance_fade_max_distance = NEAR_MAX
	preload("res://scripts/level/g964/g964.gd").follow(true)

## the extra burst for this tick (a landing brake), 0 when none
static func burst(p) -> float:
	if not ON: return 0.0
	if p.grounded or p.riding or p.swing_hook != null: _braked = false; return 0.0
	var vy: float = p.velocity.y
	if _braked or vy > BRAKE_VY: return 0.0
	if p._air_height() > -vy * BRAKE_LEAD + 0.15: return 0.0
	_braked = true
	return BRAKE

## how wide a flame is drawn for this power (old: 0.6 + 0.6 p once p > 0.04, else nothing)
## and it opens over ~60 ms (GROW per second) rather than in one tick
static func width(power: float, dt: float) -> float:
	var w := 0.6 + power * 0.6
	if not ON: return w if power > 0.04 else 0.01
	var want := w * smoothstep(0.0, EASE, power)
	_ws = minf(want, _ws + GROW * dt) if want > _ws else want
	return maxf(0.01, _ws)

static func on(power: float) -> bool:
	return power > (0.004 if ON else 0.04)

## nozzle light energy (old: 0.3 + p * (3 + rand))
static func light(power: float) -> float:
	var e := power * (3.0 + randf())
	if ON: e *= smoothstep(0.0, EASE, power)
	return 0.3 + e

## the crosshair dim, once per frame from the Late node (after the camera rig has placed the lens; during the
## player's own step the lens still sits where the rig resets it, ~4 m off): where a lit flame crosses the centre (PC)
static func dim(p) -> void:
	if not ON or _mats.is_empty() or not _pc or p.flames.is_empty(): return
	var cam: Camera3D = p.get_viewport().get_camera_3d()
	var k := 1.0
	if cam != null:
		var vs: Vector2 = p.get_viewport().get_visible_rect().size
		var mid := vs * 0.5
		var px := 1080.0 / maxf(vs.y, 1.0)
		for fl in p.flames:
			var pv: Node3D = fl.pivot
			if pv.scale.x < 0.05: continue
			var a3 := pv.global_position
			var b3: Vector3 = pv.global_transform * Vector3(0, -0.75, 0)
			if cam.is_position_behind(a3) or cam.is_position_behind(b3): continue
			var a := cam.unproject_position(a3)
			var b := cam.unproject_position(b3)
			var ab := b - a
			var u := clampf((mid - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			var d := (a + ab * u).distance_to(mid) * px
			k = minf(k, lerpf(RET_DIM, 1.0, smoothstep(RET_IN, RET_OUT, d)))
	_ret_k = k if k < _ret_k else lerpf(_ret_k, k, 0.25)   # dims at once, comes back over a few frames
	for i in _mats.size():
		var sm := _mats[i] as StandardMaterial3D
		sm.albedo_color.a = float(_base_a[i]) * _ret_k
	preload("res://scripts/level/g964/g964.gd").follow()

class Late extends Node:
	var p: Node
	func _process(_dt: float) -> void:
		JF425S.dim(p)
