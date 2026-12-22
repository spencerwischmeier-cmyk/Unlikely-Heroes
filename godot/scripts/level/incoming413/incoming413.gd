extends Node
## incoming413: enemy shots are easy to see coming and fair to dodge (`--no-incoming413`; PC only).
## Readability only: no shot's damage, speed, fire rate, aim or hit test changes. From the shot logger
## (incoming413_log.gd, `--incoming413-log=<file>`) over every level 1 fight:
##   in flight   the HUD's amber "!" chevron for an off-screen bot (hud.gd _winding_up) stopped the moment the bot fired,
##               while its shot was still on the way: 6 hornet hits came from shots never on screen. The chevron now
##               stays on while a shot that bot fired is still flying at Vesk (hook: one line in hud._winding_up).
## (The logger's 3 "through cover" hornet hits were bolts grazing the floor: the line from the bolt to Vesk's chest
## clipped the ground (Level, Spread_yard, a floor batch), not a wall. combat's hit test is left as it is.)

static var ON := not OS.get_cmdline_user_args().has("--no-incoming413")
static var inst: Node = null
const Device := preload("res://scripts/device.gd")

const SHOOTER_R := 3.5     # a new shot belongs to the nearest bot within this of where it starts
const WARN_R := 40.0       # the HUD's threat ring reach

var owner_of := {}         # shot node id -> shooter instance id
var flying := {}           # shooter instance id -> true while one of its shots flies at Vesk
var us_sum := 0.0
var frames := 0
var warn_frames := 0           # physics frames with a shot in flight that keeps a bot's warning up past its wind-up

static func usable() -> bool:
	return ON and not Device.phone()

func _ready() -> void:
	inst = self
	process_priority = -10
	process_physics_priority = 10   # after combat moved and spawned this tick's shots

func _exit_tree() -> void:
	if inst == self: inst = null
	print("[incoming413] in-flight warn frames %d, cost %.1f us/frame" % [warn_frames, us_sum / maxf(frames, 1)])

## hud._winding_up: the bot's shot is still on its way to Vesk
static func in_flight(b: Node) -> bool:
	if inst == null or not is_instance_valid(inst) or b == null: return false
	return (inst as Node).flying.has(b.get_instance_id())

func _physics_process(_dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	var cb = Game.combat
	var pl = Game.player
	flying.clear()
	if owner_of.is_empty() and cb != null and is_instance_valid(cb) and cb.shots.is_empty() and preload("res://scripts/level/o696/o696.gd").ON: frames += 1; return      # o696: no shot in the air
	if cb == null or not is_instance_valid(cb) or pl == null or not is_instance_valid(pl): return
	var hero: Vector3 = (pl as Node3D).global_position + Vector3(0, 0.9, 0)
	var live := {}
	for s in cb.shots:
		var n = s.get("node")
		if n == null or not is_instance_valid(n): continue
		var id: int = (n as Node).get_instance_id()
		live[id] = true
		if not owner_of.has(id): owner_of[id] = _shooter((n as Node3D).global_position)
		if s.get("reflected", false) or s.get("dodged", false): continue
		var p: Vector3 = (n as Node3D).global_position
		var v: Vector3 = s.vel
		if p.distance_to(hero) > WARN_R or v.dot(hero - p) <= 0.0: continue
		if int(owner_of[id]) != 0: flying[int(owner_of[id])] = true
	for id in owner_of.keys(): if not live.has(id): owner_of.erase(id)
	for id in flying:
		var b = instance_from_id(id)
		if b != null and not cb.is_aiming(b): warn_frames += 1; break
	us_sum += float(Time.get_ticks_usec() - t0); frames += 1

func _shooter(at: Vector3) -> int:
	var best := 0
	var bd := SHOOTER_R
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.get("dead") == true: continue
		var c: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position
		var d := c.distance_to(at)
		if d < bd: bd = d; best = b.get_instance_id()
	return best
