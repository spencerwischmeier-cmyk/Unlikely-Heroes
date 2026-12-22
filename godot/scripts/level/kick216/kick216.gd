extends Node
## kick216: the ground answers Vesk's feet with what it is made of (level 1). Existing FX (FX's pooled one-shot particles, its
## soft puff texture and chunk mesh, in matte mixed materials: nothing glows) and existing sounds only; no new props.
##
## What was there: player.gd throws the same sandy dust puff on every hard landing, slide, skid and run start whatever the floor
## (deck steel, cobbles, planks, grass), a dash on the ground threw nothing, and running through grass was silent outside the
## Roof Gardens' upper tier (react73's leaf zones). Puddles already splash (react44 / react73) and the fountain pools are H25's.
##
## Here, on a hard landing, a dash from the ground, a slide (every 0.14 s) and, on grass, every stride, the floor's own set
## (audio_director.surface(), which asks step204's surface lookup first) picks a layer on top of the dust:
##   gravel  (junkyard scrap, dirt)  brown grit chunks kicked out low, a darker dust tint
##   stone / concrete / tile         a small pale cloud in the floor's colour (grey, cement, terracotta)
##   wood    (planks, timber decks)  a few splinters
##   metal   (decks, treads)         a little dark grit, no cloud
##   grass   (lawns, leaf beds)      grass and leaf bits thrown up and the leaf rustle (quiet, every few strides)
## and player.gd's own dust puffs take the floor's colour (FX.dust_tint, set just around the player's physics step;
## `--no-kick216-tint`): grey on steel decks, pale on stone, brown on scrap, sage on grass.
## A dash leaves a low streak behind him; a big landing throws more and further. Budget: at most 8 bursts a second and 64 live
## particles from here; phones get half the particles and no stride rustles; nothing during cutscenes or the boss fight's intro.
## `--no-kick216` turns it off (areas/zzz..._kick216.gd); `--no-kick216-land|dash|slide|grass` one at a time; `--kick216-log`
## prints counts per surface; `--kick216-shots=<prefix>` saves stills of each layer (kick216_shots.gd).
const Device := preload("res://scripts/device.gd")
const I657 := preload("res://scripts/level/i657/i657.gd")
static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
var do_land := not a("--no-kick216-land")
var do_dash := not a("--no-kick216-dash")
var do_slide := not a("--no-kick216-slide")
var do_grass := not a("--no-kick216-grass")
var do_tint := not a("--no-kick216-tint")
var _log := a("--kick216-log")
var phone := Device.phone()
var stats := {}
var _air_vy := 0.0
var _was_grounded := true
var _was_dash := false
var _slide_t := 0.0
var _stride := 0.0
var _strides := 0
var _last := Vector3.INF
var _budget := 8.0
var _live: Array = []        # [expires, count]

## per surface: dust tint, chunk colour, chunk count (landing), cloud (bool)
const LOOK := {
	"gravel": { dust = Color(0.6, 0.5, 0.39), chunk = Color(0.36, 0.29, 0.22), n = 10, cloud = true },
	"stone": { dust = Color(0.74, 0.72, 0.68), chunk = Color(0.55, 0.53, 0.5), n = 0, cloud = true },
	"concrete": { dust = Color(0.72, 0.72, 0.7), chunk = Color(0.5, 0.5, 0.5), n = 0, cloud = true },
	"tile": { dust = Color(0.78, 0.55, 0.42), chunk = Color(0.62, 0.36, 0.26), n = 2, cloud = true },
	"wood": { dust = Color(0.72, 0.64, 0.52), chunk = Color(0.5, 0.36, 0.22), n = 6, cloud = false },
	"metal": { dust = Color(0.55, 0.56, 0.58), chunk = Color(0.24, 0.24, 0.26), n = 4, cloud = false },
	"grass": { dust = Color(0.66, 0.72, 0.52), chunk = Color(0.3, 0.52, 0.22), n = 10, cloud = false },
	# i657: looks the footstep lookup has no name for
	"sand": { dust = Color(0.82, 0.68, 0.52), chunk = Color(0.6, 0.46, 0.33), n = 2, cloud = true },          # sandstone
	"sack": { dust = Color(0.8, 0.71, 0.53), chunk = Color(0.66, 0.56, 0.38), n = 0, cloud = true },          # sandbags, market sacks
	"cloth": { dust = Color(0.8, 0.77, 0.72), chunk = Color(0.7, 0.66, 0.6), n = 0, cloud = true },           # awnings, tarps
	"scrap": { dust = Color(0.56, 0.44, 0.36), chunk = Color(0.32, 0.19, 0.12), n = 8, cloud = true },        # rusty plates and bales
	"rubber": { dust = Color(0.42, 0.41, 0.4), chunk = Color(0.13, 0.13, 0.13), n = 2, cloud = false },       # tyres
	"glass": { dust = Color(0.84, 0.88, 0.9), chunk = Color(0.8, 0.85, 0.88), n = 0, cloud = false },         # greenhouse, domes
}
var _chunk_small: BoxMesh
var _blade: BoxMesh

const DUST := Color(0.8, 0.74, 0.64)    # FX.dust's own colour
var _tint_s := ""
var _tint_t := 0.0
var _pre: Node

## player.gd's own dust (landings, slides, skids, run starts) takes the floor's colour: a node that runs just before the
## player sets FX.dust_tint, and this one (after the player) puts it back, so nothing else's dust changes
class Pre extends Node:
	var k: Node
	func _physics_process(dt: float) -> void:
		k._pre_step(dt)

func _pre_step(dt: float) -> void:
	_tint_t -= dt
	if _tint_t <= 0.0:
		_tint_t = 0.25
		var pl = Game.player
		_tint_s = _surface() if pl != null and is_instance_valid(pl) and bool(pl.grounded) else _tint_s
	var fl = Game.player      # i657: about to land: the floor he comes down on, not the one he left (his own puff goes up in this step)
	if I657.inst != null and fl != null and is_instance_valid(fl) and not fl.grounded and fl.velocity.y < -6.0:
		var to := I657.landing(fl)
		if to != Vector3.INF: _tint_s = _surface(to); _tint_t = 0.25
	if do_tint and LOOK.has(_tint_s): FX.dust_tint = (LOOK[_tint_s] as Dictionary).dust

func _ready() -> void:
	process_physics_priority = 150     # after the player has moved and set grounded / sliding / dash
	_pre = Pre.new(); _pre.k = self; _pre.name = "Kick216Pre"; _pre.process_physics_priority = -150
	add_child.call_deferred(_pre)
	_chunk_small = BoxMesh.new(); _chunk_small.size = Vector3(0.11, 0.07, 0.12)
	_blade = BoxMesh.new(); _blade.size = Vector3(0.05, 0.2, 0.02)
	if _log: get_tree().root.tree_exiting.connect(func(): print("[kick216] ", stats))

func _count(k: String) -> void:
	stats[k] = int(stats.get(k, 0)) + 1

func _surface(at := Vector3.INF) -> String:
	if preload("res://scripts/level/water351/water351.gd").wet(): return "water"   # water351: feet in water: no grit / dust layer
	var i657: String = I657.at(Game.player.global_position if at == Vector3.INF else at)     # i657: what is drawn under his feet (`--no-i657`)
	if LOOK.has(i657): return i657
	var d = Snd.get("director")
	if d == null or not is_instance_valid(d) or not d.has_method("surface"): return ""
	var s: String = d.surface()
	if s.begins_with("gravel") or s in ["dirt", "junk", "scrap", "sand"]: return "gravel"
	if s in ["stone", "cobble", "brick"]: return "stone"
	if s in ["grass", "leaf", "leaves", "foliage"]: return "grass"
	if s in ["wood", "plank", "planks"]: return "wood"
	if s in ["tile", "concrete"]: return s
	return "metal"

func _quiet() -> bool:
	return Game.input_locked or get_tree().paused

func _physics_process(dt: float) -> void:
	FX.dust_tint = DUST
	var pl = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_physics_processing(): return
	_budget = minf(_budget + dt * 8.0, 8.0)
	var t := Time.get_ticks_msec() / 1000.0
	while not _live.is_empty() and float(_live[0][0]) < t: _live.pop_front()
	var g: bool = pl.grounded
	var pp: Vector3 = pl.global_position
	var vel: Vector3 = pl.velocity
	var hs := Vector2(vel.x, vel.z).length()
	var riding: bool = bool(pl.get("riding")) or pl.get("swing_hook") != null
	if not g: _air_vy = minf(_air_vy, vel.y) if not _was_grounded else vel.y
	# landing (player.gd throws its own dust from -7 m/s)
	if do_land and g and not _was_grounded and _air_vy < -7.0 and not riding:
		var imp := clampf(-_air_vy / 20.0, 0.4, 1.0)
		_layer("land", pp, Vector3.ZERO, imp)
	# a dash from the ground
	var dashing: bool = float(pl.dash_t) > 0.0
	if do_dash and dashing and not _was_dash and g and not riding:
		var back := -Vector3(vel.x, 0, vel.z).normalized() if hs > 1.0 else -Vector3(sin(pl.face_yaw), 0, cos(pl.face_yaw))
		_layer("dash", pp + back * 0.3, back, 0.7)
	_was_dash = dashing
	# slides
	if do_slide and bool(pl.get("sliding")) and g and hs > 3.0:
		_slide_t -= dt
		if _slide_t <= 0.0:
			_slide_t = 0.14
			var back2 := -Vector3(vel.x, 0, vel.z).normalized()
			_layer("slide", pp + back2 * 0.2, back2, 0.45)
	else: _slide_t = 0.0
	# strides through grass
	if do_grass and g and hs > 4.0 and _last != Vector3.INF and not riding:
		_stride += Vector2(pp.x - _last.x, pp.z - _last.z).length()
		if _stride > (2.0 if hs > 7.0 else 1.4):
			_stride = 0.0; _strides += 1
			if not phone and _surface() == "grass":
				var fwd := Vector3(vel.x, 0, vel.z) / hs
				_grass(pp - fwd * 0.25, -fwd, 0.35, _strides % 3 == 0)
	_last = pp
	_was_grounded = g
	if g: _air_vy = 0.0

func _room(n: int) -> int:
	var live := 0
	for e in _live: live += int(e[1])
	n = Device.scale(n, 1) if phone else n
	return clampi(64 - live, 0, n)

func _emit(pos: Vector3, mesh: Mesh, c: Color, n: int, life: float, speed: Vector2, grav: float, scale: Vector2, spread: float, dir: Vector3, spin := false) -> void:
	n = _room(n)
	if n <= 0: return
	var p: CPUParticles3D = FX._emit(pos, mesh, FX._bill(c, 1.0, false, true), n, life, speed, Vector3(0, -grav, 0), scale, spread, dir)
	if spin:
		p.angular_velocity_min = -540.0; p.angular_velocity_max = 540.0
	p.damping_min = 2.0; p.damping_max = 4.0
	_live.append([Time.get_ticks_msec() / 1000.0 + life, n])

func _layer(ev: String, pos: Vector3, dir: Vector3, imp: float) -> void:
	if _budget < 1.0 or _quiet(): return
	var s := _surface()
	if not LOOK.has(s): return
	_budget -= 1.0
	_count("%s:%s" % [ev, s])
	var lk: Dictionary = LOOK[s]
	var up := Vector3.UP if dir == Vector3.ZERO else (dir * 0.7 + Vector3.UP * 0.5).normalized()
	var spread := 80.0 if dir == Vector3.ZERO else 35.0
	var k := 1.0 if ev == "land" else (0.7 if ev == "dash" else 0.45)
	if s == "grass":
		_grass(pos, dir, imp * k, ev != "slide")
		return
	if lk.cloud:
		# a low cloud in the floor's colour (matte, mixed, fades)
		_emit(pos + Vector3(0, 0.1, 0), FX._smoke_mesh, lk.dust, int(round((3 + 4 * imp) * k)), 0.6, Vector2(0.8, 2.4) * (0.6 + imp * 0.5), -0.4,
			Vector2(0.3, 0.7) * (0.7 + 0.5 * imp), spread + 20.0, up)
	var n := int(round(int(lk.n) * imp * k * (1.3 if ev == "land" else 1.0)))
	if n > 0:
		var mesh: Mesh = _chunk_small if s != "wood" else _blade
		_emit(pos + Vector3(0, 0.08, 0), mesh, lk.chunk, n, 0.55, Vector2(1.5, 3.6) * (0.7 + 0.4 * imp), 14.0, Vector2(0.7, 1.4), spread, up, true)

func _grass(pos: Vector3, dir: Vector3, imp: float, rustle: bool) -> void:
	if _budget < 1.0 or _quiet(): return
	_budget -= 1.0
	_count("grass")
	var lk: Dictionary = LOOK.grass
	var up := Vector3.UP if dir == Vector3.ZERO else (dir * 0.5 + Vector3.UP * 0.8).normalized()
	_emit(pos + Vector3(0, 0.1, 0), _blade, lk.chunk, int(round(6 + 8 * imp)), 0.7, Vector2(1.2, 2.8) * (0.6 + 0.5 * imp), 6.0, Vector2(0.8, 1.3), 50.0, up, true)
	_emit(pos + Vector3(0, 0.12, 0), _chunk_small, Color(0.42, 0.62, 0.26), int(round(2 + 3 * imp)), 0.8, Vector2(1.0, 2.2), 4.0, Vector2(0.6, 1.0), 60.0, up, true)
	if rustle and Snd.has_sound("os_leaves"): Snd.at("os_leaves", pos, -18.0 + 4.0 * imp, 0.15, 0.35)
