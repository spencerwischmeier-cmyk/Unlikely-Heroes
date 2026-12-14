extends Node
## space386: covered and enclosed places sound enclosed. `--no-space386`.
##
## A small classifier reads the space around the listener (Vesk) from rays: audio_space's roof cover, plus 16 side rays
## at chest height and 16 at 4 m (4 rays a tick at 10 Hz, a full ring every 0.8 s) and one ray up for the ceiling.
## It sorts the spot into one of five spaces:
##   open   no roof, walls far or on one side only          dry open air (the area's own reverb, as before)
##   alley  no roof, tall walls close on both sides         short bright slap
##   under  a roof (awning, deck, walkway, market row)      short damped room
##   hall   a roof, walls on most sides, high ceiling       boomy (docks warehouse, depot bays)
##   tight  a roof, walls close all round or a low ceiling  very short tight room (lift car, tunnel, kiosk)
## The space has to hold 0.3 s before it counts, and the reverb settings glide to its row of ROOMS at a limited rate,
## so a doorway is a short blend, never a jump.
##
## Driven per space (ROOMS, data only):
##   - the World bus reverb (every 3D sound: shots at Vesk, enemies, booms, footsteps of others), after the director;
##   - a "Near386" bus (send SFX) for Vesk's own 2D gameplay sounds (shots, steps, wrench), via uisnd374's bus_for.
##     Its reverb is switched off in open air (no idle effect chain, audio308), and when off nothing is routed to it;
##   - boom368's space for big hits (_space() asks space386 first): hall and tight get their own tail rows.
## Voices stay on the dry Voice bus; while a voice line plays the room is held 25 % drier (duck284).
## Wind already drops under cover (windsnd365) and the beds are muffled under a roof (audio_space); this pass does
## not change those, the logger checks them per space.

static var ON := not OS.get_cmdline_user_args().has("--no-space386")
static var inst: Node = null

const RAY_L := 30.0
const TICK := 0.1
const HOLD := 0.3
## room, damping, predelay ms, wet (floor: the area's own reverb is kept when it is wetter), hipass, near wet
const ROOMS := {
	"open":  [0.42, 0.55, 40.0, 0.0, 0.30, 0.0],
	"alley": [0.28, 0.25, 11.0, 0.17, 0.38, 0.09],
	"under": [0.34, 0.72, 7.0, 0.15, 0.30, 0.07],
	"hall":  [0.80, 0.40, 26.0, 0.25, 0.20, 0.13],
	"tight": [0.14, 0.55, 2.0, 0.19, 0.45, 0.11],
}
## glide rate per second for each column (room, damping, predelay, wet, hipass, near wet)
const RATE := [0.6, 0.8, 40.0, 0.22, 0.4, 0.12]
const NEAR := "Near386"

var h1: Array = []   # side distances at 1.2 m (16)
var h4: Array = []   # side distances at 4 m (16)
var ceil_h := RAY_L
var ray_i := 0
var t := 0.0
var space := "open"
var want := "open"
var want_t := 0.0
var cur: Array = (ROOMS["open"] as Array).duplicate()
var near_i := -1
var near_on := false
var near_off_t := 0.0
var last_pos := Vector3.ZERO
var us := 0.0          # script time, µs per frame (smoothed)
var frames := 0
var us_sum := 0.0

const Device := preload("res://scripts/device.gd")

## PC only: the phone keeps the old fixed room (cheaper)
static func usable() -> bool:
	return ON and not Device.phone()

func _ready() -> void:
	inst = self
	process_priority = 310   # after the director (wet = area verb + cover) and windsnd365
	for k in 16: h1.append(RAY_L); h4.append(RAY_L)
	_near_bus()

func _exit_tree() -> void:
	if inst == self: inst = null

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	t -= dt
	if t <= 0.0:
		t = TICK
		_rays(pl, 4); last_pos = pl.global_position
		var s := classify(h1, h4, _cover(), ceil_h)
		if s != want: want = s; want_t = 0.0
		else: want_t += TICK
		if want != space and want_t >= HOLD: space = want
	_glide(dt)
	_apply(dt)
	var u := float(Time.get_ticks_usec() - t0)
	us = lerpf(us, u, 0.05); frames += 1; us_sum += u

func _cover() -> float:
	return float(Snd.director.get("cover")) if Snd.director and Snd.director.get("cover") != null else 0.0

func _rays(pl: Node3D, n: int) -> void:
	var ss := pl.get_world_3d().direct_space_state
	var ex: Array[RID] = []
	if pl is CollisionObject3D: ex.append((pl as CollisionObject3D).get_rid())
	for k in n:
		var a := float(ray_i % 16) * TAU / 16.0
		var y := 1.2 if ray_i < 16 else 4.0
		var from := pl.global_position + Vector3(0, y, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(cos(a), 0, sin(a)) * RAY_L, 1, ex)
		var h := ss.intersect_ray(q)
		var d := RAY_L if h.is_empty() else from.distance_to(h.position)
		if ray_i < 16: h1[ray_i] = d
		else: h4[ray_i - 16] = d
		ray_i = (ray_i + 1) % 32
		if ray_i % 8 == 0:
			var f2 := pl.global_position + Vector3(0, 1.0, 0)
			var hu := ss.intersect_ray(PhysicsRayQueryParameters3D.create(f2, f2 + Vector3.UP * RAY_L, 1, ex))
			ceil_h = RAY_L if hu.is_empty() else f2.distance_to(hu.position) + 1.0

## the space from 16 side distances at 1.2 m and at 4 m, roof cover (0-1, audio_space's rays) and ceiling height.
## Shared with the logger's ground truth, which reads every ray at once.
static func classify(a1: Array, a4: Array, cover: float, top: float) -> String:
	var short := 0; var near := 0; var walled := 0
	for d in a1:
		if d < 3.5: short += 1
		if d < 6.0: near += 1
		if d < RAY_L - 0.01: walled += 1
	if cover >= 0.5:
		if short >= 10 or (top < 4.0 and near >= 11): return "tight"
		if walled >= 12 and top >= 4.3: return "hall"
		return "under"
	var pairs := 0
	for i in 8:
		if a4[i] < 7.0 and a4[i + 8] < 7.0 and a1[i] < 7.0 and a1[i + 8] < 7.0: pairs += 1
	if pairs >= 2: return "alley"
	return "open"

func _glide(dt: float) -> void:
	var row: Array = ROOMS[space]
	for k in 6:
		var tgt: float = row[k]
		if k == 3:
			var av: float = float(Snd.director.get("verb")) if Snd.director and Snd.director.get("verb") != null else 0.08
			tgt = maxf(av, tgt)
			if Snd.voice_player and Snd.voice_player.playing: tgt *= 0.75
		if k == 5 and Snd.voice_player and Snd.voice_player.playing: tgt *= 0.75
		cur[k] = move_toward(cur[k], tgt, RATE[k] * dt)

func _apply(dt: float) -> void:
	var rv := Snd.bus_fx("World", "AudioEffectReverb") as AudioEffectReverb
	if rv:
		rv.room_size = cur[0]; rv.damping = cur[1]; rv.predelay_msec = cur[2]; rv.wet = cur[3]; rv.hipass = cur[4]
	if near_i < 0 or AudioServer.get_bus_name(near_i) != NEAR: _near_bus()
	if near_i < 0: return
	var nr := AudioServer.get_bus_effect(near_i, 0) as AudioEffectReverb
	nr.room_size = cur[0]; nr.damping = cur[1]; nr.predelay_msec = cur[2]; nr.wet = cur[5]; nr.hipass = cur[4]
	# off in open air once the tail has had 2 s to ring out
	if cur[5] > 0.005:
		near_off_t = 0.0
		if not near_on: AudioServer.set_bus_effect_enabled(near_i, 0, true); near_on = true
	elif near_on:
		near_off_t += dt
		if near_off_t > 2.0: AudioServer.set_bus_effect_enabled(near_i, 0, false); near_on = false

func _near_bus() -> void:
	near_i = AudioServer.get_bus_index(NEAR)
	if near_i < 0:
		var sfx := AudioServer.get_bus_index("SFX")
		if sfx < 0: return
		AudioServer.add_bus(AudioServer.bus_count); near_i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(near_i, NEAR)
		AudioServer.set_bus_send(near_i, "SFX")
		var r := AudioEffectReverb.new()
		r.dry = 1.0; r.wet = 0.0; r.spread = 0.6; r.predelay_feedback = 0.1
		AudioServer.add_bus_effect(near_i, r)
		AudioServer.set_bus_effect_enabled(near_i, 0, false)
		near_on = false

## uisnd374's bus_for: Vesk's own 2D gameplay sounds go through the near room when it is on
static func near_bus(b: StringName) -> StringName:
	if b != &"SFX" or inst == null or not is_instance_valid(inst) or not inst.near_on: return b
	return &"Near386"

## boom368's space rule: the big-hit tail rows (open, alley, under, hall, tight)
static func boom_space() -> String:
	if inst == null or not is_instance_valid(inst): return ""
	return inst.space

## audio_space's roof rays miss a market awning while Vesk stands under it: fix186 switches the slab's collision off
## then (so it does not bump his head). Counts such a slab as a full roof. Called by audio_space every 0.12 s.
static var _slabs: Array = []
static var _slabs_t := -99.0
static func awning_cover(pl: Node3D) -> float:
	if inst == null or not is_instance_valid(inst) or pl == null: return 0.0
	var now := Time.get_ticks_msec() / 1000.0
	if now - _slabs_t > 5.0: _slabs = pl.get_tree().get_nodes_in_group("awning_slab178"); _slabs_t = now
	var feet := pl.global_position
	for b in _slabs:
		if not is_instance_valid(b) or not (b is StaticBody3D) or (b as StaticBody3D).collision_layer != 0: continue
		var sb := b as StaticBody3D
		var l: Vector3 = sb.global_transform.affine_inverse() * feet
		if absf(l.x) < 1.5 and absf(l.z) < 1.25 and l.y < 0.0 and l.y > -6.0: return 1.0
	return 0.0
