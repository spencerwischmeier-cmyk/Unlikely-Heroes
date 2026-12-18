extends Node3D
## snd50 (2026-12-05): a small reusable "ambient emitter" API, so every area (and every later level) can sound alive.
## One node per level (`AmbientEmitters.of(level)`), no per-emitter nodes:
##   add_bed(sound, pos, db, unit, maxd, opts)   a looping positional bed (crowd murmur, hum, water lapping, cable wind)
##   add_burst(sounds, pos, db, every, opts)     a random one-shot now and then at a spot (a bird, a creak, a gust)
##   add_kind(kind, pos, opts)                   either of those from a preset (KINDS below), the easy way
##   add_ring(kind, centre, r, n, opts)          n of a preset spread round a centre (birds in a garden)
##   set_tag(tag, on) / clear_tag(tag)           switch a group on or off (a fight, a cutscene), or drop it
##   flyby(...)                                  one distant airship crossing the sky now and then (automatic, see _flyby_tick)
##   AmbientEmitters.play3(name, pos, db, pitch, pitch_var, gap)   a one-shot with a fixed base pitch (prop sounds)
## Bounded voices: every bed is only a record. A pool of at most `bed_budget()` 3D players (phone 3, web 5, pc 8) is handed to the
## nearest beds in range and returned as the hero walks away (fades, no pops); one-shots are spaced by a global gap
## (phone twice as long). Beds sit on the Amb bus (they dip under dialogue and the pause menu, muffle under cover - audio_space.gd),
## one-shots on the World bus. During a fight the beds drop and the one-shots wait, like the director's own ambience.
## Skyharbor's own placements: scripts/level/areas/zz_snd50.gd -> scripts/level/ambient_places.gd.
## `--no-snd50` turns the whole pass off (also the prop sounds), `--snd50-log` prints what is placed and what is playing.

const S83 := preload("res://scripts/level/snd83/snd83.gd")

const KINDS := {
	# loops (beds): sound(s) to pick from, db at the spot, unit size, max distance
	"murmur_market": {"loop": true, "s": ["mk_market_bed"], "db": -8.0, "unit": 5.0, "maxd": 24.0},
	"murmur_plaza": {"loop": true, "s": ["plaza_crowd"], "db": -15.0, "unit": 5.0, "maxd": 26.0, "pitch": 0.94},
	"cable_wind": {"loop": true, "s": ["s50_cable_wind", "amb_route_wind"], "db": -3.0, "unit": 9.0, "maxd": 38.0},
	"water_lap": {"loop": true, "s": ["s50_water_lap"], "db": 0.0, "unit": 4.0, "maxd": 22.0},
	"hum_vending": {"loop": true, "s": ["vending_hum"], "db": -8.0, "unit": 2.5, "maxd": 12.0},
	"hum_relay": {"loop": true, "s": ["relay_hum"], "db": -14.0, "unit": 3.0, "maxd": 16.0},
	"hum_drone": {"loop": true, "s": ["drone_hum"], "db": -12.0, "unit": 3.5, "maxd": 18.0},
	"hum_machine": {"loop": true, "s": ["magnet_hum", "patch_hum"], "db": -15.0, "unit": 3.0, "maxd": 16.0},
	# one-shots (bursts): random gap range in seconds, max distance the hero must be within
	"birds": {"s": ["os_bird1", "os_bird2"], "db": -4.0, "every": Vector2(5.0, 12.0), "maxd": 34.0, "pitch_var": 0.12},
	"flock": {"s": ["os_flock", "os_pigeons"], "db": -6.0, "every": Vector2(12.0, 26.0), "maxd": 40.0, "pitch_var": 0.08},
	"gulls": {"s": ["gull_call", "docks_skybirds"], "db": -12.0, "every": Vector2(8.0, 18.0), "maxd": 60.0, "pitch_var": 0.1},
	"gust": {"s": ["os_gust"], "db": -7.0, "every": Vector2(9.0, 20.0), "maxd": 36.0, "pitch_var": 0.1},
	"hull_creak": {"s": ["s50_hull_creak", "docks_rope_creak"], "db": -4.0, "every": Vector2(6.0, 14.0), "maxd": 30.0, "pitch_var": 0.1},
	"chain_clank": {"s": ["os_clank"], "db": -10.0, "every": Vector2(8.0, 18.0), "maxd": 30.0, "pitch_var": 0.1},
	"chimes": {"s": ["os_chime", "mk_lantern_jingle"], "db": -8.0, "every": Vector2(8.0, 20.0), "maxd": 28.0, "pitch_var": 0.08},
}

static func on() -> bool:
	var a := OS.get_cmdline_user_args()
	return not a.has("--no-snd50") and not a.has("--no-audio-space")

static func of(level: Node = null) -> Node:
	var L: Node = level if level != null else Game.level
	if L == null or not is_instance_valid(L) or not on(): return null
	var e: Node = L.get_node_or_null("AmbientEmitters")
	if e == null:
		e = (load("res://scripts/systems/ambient_emitters.gd") as GDScript).new()
		e.name = "AmbientEmitters"
		L.add_child(e)
	return e

static func tier_pick(phone: int, web: int, pc: int) -> int:
	var t: String = preload("res://scripts/device.gd").tier()
	return phone if t == "phone" else (web if t == "web" else pc)

static func bed_budget() -> int: return tier_pick(3, 5, 8)

## one-shot at a spot with a fixed base pitch and a little random one (Snd.at has no base pitch); false when it did not play
static func play3(n: String, pos: Vector3, db := 0.0, pitch := 1.0, pitch_var := 0.08, gap := 0.05) -> bool:
	if preload("res://scripts/level/wrench455/wrench455_probe.gd").LOG: preload("res://scripts/level/wrench455/wrench455_probe.gd").hear3("ae", n)   # wrench455 probe (whiff486)
	if not on(): return false
	var al := S83.alias(n, db); n = al[0]; db = al[1]   # snd83: new sounds for names that did not fit
	if not Snd.has_sound(n): return false
	if not Snd._ok(n, gap): return false
	var c: String = Snd.pick(n)
	var db2 := db + randf_range(-1.0, 0.4)
	Snd._play3(c, pos, db2, pitch + randf_range(-pitch_var, pitch_var), n)
	return true

# ------------------------------------------------------------------ state
var beds: Array = []        # {sound(s), pos, db, unit, maxd, pitch, tag, on, f (fade 0..1), want, p (player or null)}
var bursts: Array = []      # {s, pos, db, every, maxd, pitch_var, t, tag, on, calm, r, h}
var pool: Array = []        # AudioStreamPlayer3D, bed_budget() of them
var _tick := 0.0
var _burst_gap_t := 0.0
var _lp := Vector3.ZERO     # where the hero is listening from
var _debug := OS.get_cmdline_user_args().has("--snd50-log")
var _dbg_t := 4.0
var _combat := false
var flyby_player: AudioStreamPlayer3D
var _fly_t := 20.0
var _fly_from := Vector3.ZERO
var _fly_to := Vector3.ZERO
var _fly_left := 0.0
var _fly_len := 1.0
var _vis := OS.get_cmdline_user_args().has("--snd50-vis")   # dev: little spheres where the emitters are (blue beds, orange one-shots)
var _vis_mesh: SphereMesh
var stats := {"fired": 0, "bursts_skipped": 0, "flybys": 0}

func _ready() -> void:
	name = "AmbientEmitters"
	_fly_t = randf_range(18.0, 40.0)

## the sounds a spec asks for that exist (a group `x` also counts when `x_1`... exist); [] when none do
func _have(ss: Array) -> Array:
	var out := []
	for s in ss: if Snd.has_sound(s): out.append(s)
	return out

func add_bed(sound, pos: Vector3, db := -10.0, unit := 5.0, maxd := 30.0, opts := {}) -> Dictionary:
	var ss: Array = sound if sound is Array else [sound]
	ss = _have(ss)
	if ss.is_empty(): return {}
	var b := {s = ss, pos = pos, db = db, unit = unit, maxd = maxd, pitch = float(opts.get("pitch", 1.0)),
		tag = String(opts.get("tag", "")), on = true, f = 0.0, want = 0.0, p = null, d = INF,
		calm = bool(opts.get("calm", false))}
	beds.append(b)
	if _vis: _vis_at(pos, Color(0.2, 0.6, 1.0))
	return b

func add_burst(sound, pos: Vector3, db := -8.0, every := Vector2(6.0, 14.0), opts := {}) -> Dictionary:
	var ss: Array = sound if sound is Array else [sound]
	ss = _have(ss)
	if ss.is_empty(): return {}
	var b := {s = ss, pos = pos, db = db, every = every, maxd = float(opts.get("maxd", 32.0)), pitch_var = float(opts.get("pitch_var", 0.1)),
		t = randf_range(0.3, 1.0) * every.y, tag = String(opts.get("tag", "")), on = true, calm = bool(opts.get("calm", true)),
		r = float(opts.get("radius", 0.0)), h = float(opts.get("height", 0.0))}
	bursts.append(b)
	if _vis: _vis_at(pos, Color(1.0, 0.6, 0.15))
	return b

## a preset (KINDS) at a spot; `opts` overrides any of its numbers (db, unit, maxd, every, pitch, ...) and may carry tag, radius, height
func add_kind(kind: String, pos: Vector3, opts := {}) -> Dictionary:
	var k: Dictionary = KINDS.get(kind, {})
	if k.is_empty():
		push_warning("AmbientEmitters: unknown kind " + kind)
		return {}
	var o: Dictionary = k.duplicate(); o.merge(opts, true)
	if o.get("loop", false):
		return add_bed(o.s, pos, float(o.db), float(o.unit), float(o.maxd), o)
	return add_burst(o.s, pos, float(o.db), o.every, o)

func add_ring(kind: String, centre: Vector3, r: float, n: int, opts := {}) -> Array:
	var out := []
	for i in n:
		var a := TAU * (float(i) + randf() * 0.6) / float(n)
		var d := r * sqrt(randf_range(0.15, 1.0))
		var o: Dictionary = opts.duplicate()
		var h := float(o.get("height", 0.0))
		var b := add_kind(kind, centre + Vector3(cos(a) * d, h, sin(a) * d), o)
		if not b.is_empty(): out.append(b)
	return out

func set_tag(tag: String, on_: bool) -> void:
	for b in beds: if b.tag == tag: b.on = on_
	for b in bursts: if b.tag == tag: b.on = on_

func clear_tag(tag: String) -> void:
	for b in beds: if b.tag == tag: b.on = false; b.dead = true
	for b in bursts: if b.tag == tag: b.on = false; b.dead = true
	bursts = bursts.filter(func(b): return not b.get("dead", false))

# ------------------------------------------------------------------ per frame
func _listener() -> Vector3:
	var pl = Game.player
	var pos: Vector3 = pl.global_position if pl != null and is_instance_valid(pl) else global_position
	var cam := get_viewport().get_camera_3d()
	if Game.input_locked and cam and cam.global_position.distance_to(pos) > 15.0: pos = cam.global_position   # a cutscene shot
	return pos

func _process(dt: float) -> void:
	_fade(dt)
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.25
	if Game.player == null or not is_instance_valid(Game.player): return
	_lp = _listener()
	var d := Snd.director if Snd.director != null and is_instance_valid(Snd.director) else null
	_combat = d != null and d.combat
	_assign()
	_bursts(0.25)
	_flyby_tick(0.25)
	if _debug:
		_dbg_t -= 0.25
		if _dbg_t <= 0.0:
			_dbg_t = 4.0
			var act := 0
			for b in beds: if b.p != null: act += 1
			print("[snd50] beds %d (playing %d/%d) bursts %d fired=%d skipped=%d flybys=%d" % [beds.size(), act, bed_budget(), bursts.size(), stats.fired, stats.bursts_skipped, stats.flybys])

func _assign() -> void:
	var cands := []
	for b in beds:
		var dd: float = _lp.distance_to(b.pos)
		b.d = dd
		if b.on and dd < b.maxd: cands.append(b)
	cands.sort_custom(func(a, c): return a.d / a.maxd < c.d / c.maxd)
	var budget := bed_budget()
	for b in beds: b.want = 0.0
	for i in mini(cands.size(), budget): cands[i].want = 1.0
	# give players to the ones that want one (and take them from those that faded out)
	for b in beds:
		if b.p != null and b.want == 0.0 and b.f <= 0.0: _release(b)
	for b in beds:
		if b.want > 0.0 and b.p == null:
			var p := _free_player()
			if p == null: break
			_give(b, p)

func _free_player() -> AudioStreamPlayer3D:
	for p in pool: if not p.has_meta("bed") or p.get_meta("bed") == null: return p
	if pool.size() < bed_budget():
		var p := AudioStreamPlayer3D.new()
		p.bus = "Amb"; p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.attenuation_filter_cutoff_hz = 9000.0; p.attenuation_filter_db = -14.0
		p.volume_db = -60.0
		add_child(p); pool.append(p)
		return p
	return null

func _give(b: Dictionary, p: AudioStreamPlayer3D) -> void:
	var n: String = Snd.pick(b.s[randi() % b.s.size()])
	var s: AudioStream = Snd.stream(n)
	if s == null: b.on = false; return
	s = s.duplicate()
	if "loop" in s: s.loop = true
	p.stream = s; p.unit_size = b.unit; p.max_distance = b.maxd; p.pitch_scale = b.pitch
	p.volume_db = -60.0; p.global_position = b.pos
	p.set_meta("bed", b); b.p = p; b.f = 0.0
	p.play(randf() * maxf(s.get_length() - 1.0, 0.0))

func _release(b: Dictionary) -> void:
	var p: AudioStreamPlayer3D = b.p
	if p != null and is_instance_valid(p):
		p.stop(); p.set_meta("bed", null)
	b.p = null; b.f = 0.0

func _fade(dt: float) -> void:
	var quiet := 0.35 if _combat else 0.0
	for b in beds:
		if b.p == null: continue
		b.f = move_toward(b.f, b.want * (1.0 - quiet), dt * 0.5)
		var p: AudioStreamPlayer3D = b.p
		Snd.set_db(p, b.db + linear_to_db(maxf(b.f, 0.001)))

func _bursts(dt: float) -> void:
	_burst_gap_t -= dt
	for b in bursts:
		if not b.on: continue
		b.t -= dt
		if b.t > 0.0: continue
		b.t = randf_range(b.every.x, b.every.y) * (1.8 if tier_pick(1, 0, 0) == 1 else 1.0)
		if _lp.distance_to(b.pos) > b.maxd: continue
		if b.calm and _combat: stats.bursts_skipped += 1; continue
		if _burst_gap_t > 0.0: stats.bursts_skipped += 1; b.t = minf(b.t, randf_range(0.5, 1.5)); continue
		var pos: Vector3 = b.pos
		if b.r > 0.0:
			var a := randf() * TAU
			pos += Vector3(cos(a), 0, sin(a)) * randf() * b.r + Vector3(0, randf() * b.h, 0)
		var n: String = b.s[randi() % b.s.size()]
		Snd.at(n, pos, b.db, b.pitch_var, 0.4)
		_burst_gap_t = tier_pick(1.6, 0.9, 0.5)
		stats.fired += 1
		if _debug: print("[snd50] ", n, " at ", pos.snapped(Vector3.ONE))

## a distant airship crossing the sky now and then (not in fights; rarer on phones)
func _flyby_tick(dt: float) -> void:
	if flyby_player != null and _fly_left > 0.0:
		_fly_left -= dt
		var k := 1.0 - _fly_left / _fly_len
		flyby_player.global_position = _fly_from.lerp(_fly_to, k)
		if _fly_left <= 0.0: flyby_player.stop()
		return
	_fly_t -= dt
	if _fly_t > 0.0: return
	_fly_t = randf_range(40.0, 75.0) * (2.2 if tier_pick(1, 0, 0) == 1 else 1.0)
	if _combat or Game.input_locked or not Snd.has_sound("s50_air_traffic"): return
	flyby(_lp)

func flyby(around: Vector3, db := -10.0) -> void:
	var s: AudioStream = Snd.stream("s50_air_traffic")
	if s == null: return
	if flyby_player == null:
		flyby_player = AudioStreamPlayer3D.new()
		flyby_player.bus = "Amb"; flyby_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		flyby_player.unit_size = 45.0; flyby_player.max_distance = 700.0
		add_child(flyby_player)
	var a := randf() * TAU
	var dir := Vector3(cos(a), 0, sin(a))
	var side := Vector3(-dir.z, 0, dir.x) * randf_range(-120.0, 120.0)
	var y := around.y + randf_range(90.0, 140.0)
	_fly_from = around + side - dir * 260.0; _fly_from.y = y
	_fly_to = around + side + dir * 260.0; _fly_to.y = y
	_fly_len = s.get_length() * 1.0; _fly_left = _fly_len
	flyby_player.stream = s; flyby_player.volume_db = db; flyby_player.pitch_scale = randf_range(0.92, 1.05)
	flyby_player.global_position = _fly_from
	flyby_player.play()
	stats.flybys += 1
	if _debug: print("[snd50] flyby from ", _fly_from.snapped(Vector3.ONE))

func _vis_at(pos: Vector3, c: Color) -> void:
	if _vis_mesh == null: _vis_mesh = SphereMesh.new(); _vis_mesh.radius = 0.35; _vis_mesh.height = 0.7; _vis_mesh.radial_segments = 8; _vis_mesh.rings = 4
	var m := MeshInstance3D.new(); m.mesh = _vis_mesh
	var mat := StandardMaterial3D.new(); mat.albedo_color = c; mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override = mat; add_child(m); m.global_position = pos
