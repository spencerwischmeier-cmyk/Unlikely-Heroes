extends Node
## a674 (2026-12-22): height and openness in the sound. windsnd365 made the wind bed follow walls, roofs and height; two
## things stayed the same everywhere: an open drop beside you did not count (a pier's end sounded like its middle), and the
## street (area beds, city hum, crowd beds) was as full on a sky route or the Mast as on the square below. Now one reading:
##   air      0..1, how exposed Vesk stands: a drop beside him (8 directions, REACH m out, nothing within DROP m under his
##            feet) or height (y 6..20), times open sides, times no roof
##   closed   0..1, how closed in: a roof (audio_space's cover), or tall walls close on both sides (space386's alley: ALLEY)
## and what follows it:
##   wind     wind_loop up to WIND dB up with `air`; the route wind bed up to ROUTE dB (it is loud already); the Mast's own bed,
##            which is wind, rises from the landing to the top (MAST: it was as loud at the foot as at the dish)
##   street   the area bed sinks up to THIN dB with `air` (STREET: how much of an area's bed is street) and CLOSE dB with `closed`; the city hum HUM dB
##            either way; the freight routes' far machinery FREIGHT dB with `air`
##   crowd    the crowd beds (walla376) thin by up to CROWD dB with `air`, only those further off than NEAR m: people beside
##            Vesk stay as they are
##   alley    the ambience's low-pass (audio_space: until now only under a roof) closes partly between walls
## Slow on purpose (RATE a second): a jump or a passing post does not pump the mix. Fights: the wind's lift goes out and the street
## holds still (a693; `--no-a693`: the wind's share is halved). Cutscenes and the pause menu: everything eases back to 0. Under a cast line the wind gives its whole lift
## back at once (`clear`), so the voice stands over the ambience as far as before.
## Existing sounds only. PC only. `--no-a674` = off; `--a674-log`; `--a674-probe=<dir>` = a674_probe.gd.
const Device := preload("res://scripts/device.gd")
const S386 := preload("res://scripts/level/space386/space386.gd")
const A693 := preload("res://scripts/level/a693/a693.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-a674")
static var inst: Node = null

const REACH := 4.5
const DROP := 7.0
const SIDE := 14.0
const WIND := 8.0
const ROUTE := 3.0
const FREIGHT := 5.0
const THIN := 7.0
const CLOSE := 5.0
const HUM := 5.0
const CROWD := 6.0
const NEAR := 14.0
const ALLEY := 0.45
const RATE := 0.45
const STREET := {"plaza": 1.0, "terrace": 1.0, "yard": 0.8, "junkyard": 0.8, "docks": 0.7, "gardens": 0.6}
const MAST := Vector2(-3.0, 2.0)   # the Mast's own bed is wind: dB with no exposure .. at the top

var log_on := OS.get_cmdline_user_args().has("--a674-log")
var air := 0.0
var closed := 0.0
var wind := 0.0               # `air`, halved in a fight
var clear := 1.0              # what the wind keeps of its lift: 0 while the cast talks
var mast := 0.0               # dB on the Mast's bed
var side: Array[bool] = []    # per direction: a wall within SIDE m
var drop: Array[bool] = []    # per direction: open air with nothing under it
var _i := 0
var _log_t := 0.0

static func usable() -> bool:
	return ON and not Device.phone()

# ------------------------------------------------------------------ one-line hooks (0 without this node)
## windsnd365: dB on the wind bed (after its own clamp)
static func wind_db() -> float:
	return WIND * inst.wind * inst.clear if inst != null else 0.0

## audio_space: dB on a route bed: the wind up, the freight's far machinery down
static func route_db(bed: String) -> float:
	if inst == null: return 0.0
	return ROUTE * inst.wind * inst.clear if bed == "amb_route_wind" else -FREIGHT * inst.air

## audio_director _update_beds: dB on an area's bed
static func bed_db(area: String) -> float:
	if inst == null: return 0.0
	if area == "mast": return minf(inst.mast, inst.mast * inst.clear)
	return -(THIN * inst.air + CLOSE * inst.closed) * float(STREET.get(area, 1.0))

## audio_director _update_world: dB on the city's hum
static func hum_db() -> float:
	return -HUM * maxf(inst.air, inst.closed) if inst != null else 0.0

## walla376: dB on a crowd bed at p
static func crowd_db(p: Node) -> float:
	if inst == null or inst.air < 0.01: return 0.0
	var far := 1.0
	if p is Node3D and Game.player != null and is_instance_valid(Game.player):
		far = clampf(((p as Node3D).global_position.distance_to((Game.player as Node3D).global_position) - NEAR) / NEAR, 0.0, 1.0)
	return -CROWD * inst.air * far

## audio_space: how far the ambience's low-pass is closed (0..1)
static func muffle(cover: float) -> float:
	return maxf(cover, inst.closed) if inst != null else cover

# ------------------------------------------------------------------
func _ready() -> void:
	inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	side.resize(8); drop.resize(8)

func _exit_tree() -> void:
	if inst == self: inst = null

func _process(dt: float) -> void:
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	var a := 0.0
	var c := 0.0
	var m := 0.0
	var w := 0.0
	var fight := false
	if not Game.input_locked and not get_tree().paused:
		_look(pl, _i); _i = (_i + 1) % 8
		var d: Node = Snd.director
		var cover: float = float(d.get("cover")) if d != null and is_instance_valid(d) else 0.0
		fight = d != null and is_instance_valid(d) and bool(d.get("combat"))
		a = air_of(side, drop, pl.global_position.y, cover)
		w = a * (0.5 if fight else 1.0)
		m = lerpf(MAST.x, MAST.y, w)
		c = closed_of(S386.boom_space() == "alley", cover)
		if A693.fight():      # a693: no wind lift in a fight, and the street stays where it was
			w = 0.0; m = minf(m, 0.0); a = air; c = closed
	air = move_toward(air, a, RATE * dt)
	closed = move_toward(closed, c, RATE * 2.0 * dt)
	wind = move_toward(wind, w, RATE * dt)
	clear = move_toward(clear, 0.0 if Snd.talking() else 1.0, dt * (5.0 if Snd.talking() else 0.4))
	mast = move_toward(mast, m, 2.5 * dt)
	if log_on:
		_log_t -= dt
		if _log_t <= 0.0:
			_log_t = 1.0
			print("[a674] %s air %.2f closed %.2f wind %.2f drops %d walls %d" % [pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)), air, closed, wind, drop.count(true), side.count(true)])

## one of the 8 directions around him: a wall, and if not, a drop
func _look(pl: Node3D, i: int) -> void:
	var ss := pl.get_world_3d().direct_space_state
	var ex: Array[RID] = []
	if pl is CollisionObject3D: ex.append((pl as CollisionObject3D).get_rid())
	var dir := Vector3(cos(i * TAU / 8.0), 0.0, sin(i * TAU / 8.0))
	var from := pl.global_position + Vector3(0, 1.6, 0)
	var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * SIDE, 1, ex))
	side[i] = not h.is_empty()
	drop[i] = false
	if side[i] and from.distance_to(h.position) < REACH + 0.5: return
	var out := from + dir * REACH
	drop[i] = ss.intersect_ray(PhysicsRayQueryParameters3D.create(out, out + Vector3.DOWN * (DROP + 1.6), 1, ex)).is_empty()

static func air_of(walls: Array[bool], drops: Array[bool], y: float, cover: float) -> float:
	var open := 1.0 - walls.count(true) / 8.0
	var edge := clampf(drops.count(true) / 3.0, 0.0, 1.0)
	return (1.0 - cover) * open * maxf(edge, clampf((y - 6.0) / 14.0, 0.0, 1.0))

static func closed_of(alley: bool, cover: float) -> float:
	return maxf(cover, ALLEY if alley else 0.0)
