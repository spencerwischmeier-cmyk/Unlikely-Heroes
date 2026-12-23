extends RefCounted
## fx498: a budget for fight effects (PC tier, `--no-fx498` = off; web and phone keep their own caps).
## fx498_probe.gd's list of the busiest moments (Crane Bot phase 2, plaza fights): what costs is not the size of a burst but
## how many there are. Every FX burst is an emitter, a draw call and a CPU step of its own, and some things ask for one on
## nearly every tick: a crate sliding to the magnet (100+ live emitters of 3 sparks), the quake ring's dust (90), a falling
## hornet's smoke (42), several bots dying at once.
##   JOIN    sparks, puffs, smoke trails and wisps of one look asked for together leave as ONE burst with a birth point per
##           request. No particle is lost. The first goes out at once; more from the same frame leave at its end; only a
##           stream (STREAM requests in RATE s) is held, up to HOLD s. Never within LENS m of the camera.
##   SHADOW  of the torn plates in the air only the CASTERS nearest-in-time within CAST_R m throw shadows (25 emitters
##           were being drawn again into every sun cascade)
##   STACK   the small blasts of a machine coming apart (14 a second for the Crane Bot): past STACK_N in STACK_T s on one
##           spot the next small one keeps its fire, smoke, sparks and light, and leaves the lingering second smoke
##           (and, every other time, the plates) to the ones already in the air
## Hooks: fx.gd sparks / puff / smoke_trail / wisp (`join`), explosion (`blast`) and _emit (`shape`); fx495 blasts (`stacked`); fx497's far flash counts `cards`.
const Device := preload("res://scripts/device.gd")
const X495 := preload("res://scripts/level/fx495/fx495.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-fx498") and Device.tier() == "pc"

const HOLD := 0.08
const STREAM := 4
const RATE := 0.25
const REACH := 20.0       # m between the points of one burst
const LENS := 5.0
const MOST := 16          # points in one burst
const CASTERS := 4
const CAST_R := 18.0
const STACK_N := 5
const STACK_T := 0.8
const STACK_R := 6.0
const STACK_MAX := 0.9    # blasts this big are always whole

static var tally := { asked = 0, joined = 0, bursts = 0, plates = 0, unshadowed = 0, stacked = 0 }
static var _groups := {}                  # look -> Group
static var _pts := PackedVector3Array()   # the birth points of the burst being made now
static var _cast := PackedFloat32Array()  # when each shadow-throwing burst ends
static var _flush: Flush
static var _blasts: Array = []            # [when, where] of the last ones
static var stacked := false               # the blast being made now is one of many on its spot
static var plates := true                 # ... and whether it throws plates

class Group:
	var fn := ""
	var args: Array
	var at := Vector3.ZERO           # the last burst: where, when
	var sent := -9.0
	var asked := PackedFloat32Array()  # the last STREAM requests
	var pts := PackedVector3Array()

static func _now() -> float:
	return float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second

## true = this burst leaves with others of its look
static func join(fn: String, pos: Vector3, args: Array) -> bool:
	if not ON or not _pts.is_empty(): return false
	tally.asked += 1
	var key := hash([fn, args])
	var g: Group = _groups.get(key)
	if g == null:
		if _groups.size() > 128: _tidy()
		g = Group.new(); g.fn = fn; g.args = args; _groups[key] = g
	var now := _now()
	g.asked.append(now)
	if g.asked.size() > STREAM: g.asked.remove_at(0)
	var stream := g.asked.size() == STREAM and now - g.asked[0] < RATE
	if not g.pts.is_empty() or now - g.sent < (HOLD if stream else 0.001):
		var cam := FX.get_viewport().get_camera_3d()
		if pos.distance_to(g.at) < REACH and g.pts.size() < MOST and cam and cam.global_position.distance_to(pos) > LENS:
			g.pts.append(pos)
			_wake()
			return true
		return false
	g.sent = now; g.at = pos
	return false

## fx.gd explosion, first thing
static func blast(pos: Vector3, scale: float) -> void:
	stacked = false; plates = true
	if not ON: return
	var now := _now(); var n := 0
	_blasts = _blasts.filter(func(b: Array) -> bool: return absf(now - b[0]) < STACK_T)
	for b in _blasts: if pos.distance_to(b[1]) < STACK_R: n += 1
	_blasts.append([now, pos])
	stacked = scale < STACK_MAX and n >= STACK_N
	if stacked: tally.stacked += 1; plates = tally.stacked % 2 == 0

## fx.gd _emit, before fx497 thins it: the birth points, and whether plates throw a shadow
static func shape(p: CPUParticles3D, pos: Vector3) -> void:
	if not ON: return
	if p.has_meta(&"fx498"):
		p.remove_meta(&"fx498"); p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINT
	if not _pts.is_empty():
		p.set_meta(&"fx498", true)
		var rel := PackedVector3Array()
		var off: Vector3 = preload("res://scripts/level/g1061/g1061.gd").shift      # g1061: the glow cards stand nearer the lens than their bursts
		for q in _pts: rel.append(q + off - pos)
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
		p.emission_points = rel
		p.amount *= rel.size()
	if p.has_meta(&"fx497"): p.remove_meta(&"fx497")   # (its shadow is set here)
	var b := p.material_override as BaseMaterial3D
	var solid := b != null and b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and int(p.get_meta(&"fx495", X495.NONE)) != X495.CHIP
	if solid: tally.plates += 1; solid = _may_cast(p, pos)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if solid else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## the burst being made was already asked for (vfx255 counted its puffs then)
static func sending() -> bool:
	return not _pts.is_empty()

## fx497: how many cards a one-card flash has in the burst being made
static func cards() -> int:
	return maxi(1, _pts.size())

static func _may_cast(p: CPUParticles3D, pos: Vector3) -> bool:
	var now := _now()
	var live := PackedFloat32Array()
	for e in _cast: if e > now and e < now + 10.0: live.append(e)
	_cast = live
	var cam := FX.get_viewport().get_camera_3d()
	if _cast.size() >= CASTERS or cam == null or cam.global_position.distance_to(pos) > CAST_R: tally.unshadowed += 1; return false
	_cast.append(now + p.lifetime)
	return true

static func _tidy() -> void:
	var now := _now()
	for k in _groups.keys():
		if _groups[k].pts.is_empty() and absf(now - _groups[k].sent) > 1.0: _groups.erase(k)

static func _wake() -> void:
	if _flush == null or not is_instance_valid(_flush):
		_flush = Flush.new(); _flush.send = _send; _flush.name = "Fx498Flush"; FX.add_child(_flush)
	_flush.set_process(true)

static func _send() -> bool:
	var now := _now(); var left := false
	for g: Group in _groups.values():
		if g.pts.is_empty(): continue
		var stream := g.asked.size() == STREAM and g.asked[-1] - g.asked[0] < RATE
		if stream and g.pts.size() < MOST and now - g.sent < HOLD and now >= g.sent: left = true; continue
		_pts = g.pts; g.pts = PackedVector3Array()
		g.sent = now; g.at = _pts[0]
		tally.joined += _pts.size(); tally.bursts += 1
		FX.callv(g.fn, [_pts[0]] + g.args)
		_pts = PackedVector3Array()
	return left

## after everything that asks for bursts in a frame, before fx482's watch
class Flush extends Node:
	var send: Callable
	func _init() -> void: process_priority = 900
	func _process(_dt: float) -> void:
		if not send.call(): set_process(false)
