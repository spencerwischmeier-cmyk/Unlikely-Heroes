extends Node
## afk301 (`--no-afk301` = off): when the player puts the controller down. The idle logger (afk301_log.gd) left Vesk standing for
## 10 minutes in each calm area, at a job pad, near Gizmart and with the window unfocused. What kept going with nobody there:
##  - CHEERS   liberated citizens walking past kept stopping to wave and thank him (liberation._cheers: "as Vesk walks through"), so
##             a standing Vesk heard lib_*_thanks lines every 30-60 s for the whole 10 minutes, the same few voices over and over.
##             After AFK_CHEER s with no input the cheers stop; they come back the moment he moves.
##  - BANTER   lines61's idle banter (48 s quiet, then every ~80-150 s) ran 6-8 exchanges in 10 minutes. After AFK_TALK s with
##             no input, at most one exchange per BANTER_GAP s.
##  - STUCK    a crowd walker whose route ran through the spot where Vesk stood kept walking into him (rails31 / crowd209 steering holds
##             them off), 1 m from him, facing him, for the whole 10 minutes (plaza, gardens). After STUCK_S s with Vesk still and
##             the walker not getting anywhere, it picks a new destination (crowd._go), like anyone who gives up on a blocked way.
##  - GLANCE   Dodger's "over there!" bob toward the goal (wayfinding._glance, after 3.5 s still) looped for the whole time. After
##             AFK_GLANCE s it rests and only looks again for GLANCE_ON s in every GLANCE_EVERY s.
## Input = any key / button / stick / mouse event, a held action, or Vesk actually moving (bot drivers press actions, so tests aren't AFK).
const AFK_CHEER := 45.0
const AFK_TALK := 120.0
const BANTER_GAP := 300.0
const AFK_GLANCE := 30.0
const GLANCE_EVERY := 60.0
const GLANCE_ON := 6.0
const STUCK_S := 6.0
const STUCK_R := 1.8
static var ON: bool = not OS.get_cmdline_user_args().has("--no-afk301") and not _test_driver()
## a test driver (`--life107-test`, `--enemy-test=...`, ...) moves things itself with no input: the idle gates stay off for it
## (life107's head-turn check failed once under load, when the run went past the 45 s gate)
static func _test_driver() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.ends_with("-test") or a.contains("-test="): return true
	return false
static var last_input := 0.0
static var _banter_t := -1e9
static var inst: Node = null

static func now() -> float:
	return Time.get_ticks_msec() / 1000.0

## seconds with no input (0 when off)
static func afk() -> float:
	if not ON or inst == null: return 0.0
	return now() - last_input

static func no_cheers() -> bool:
	return afk() > AFK_CHEER

## lines61 asks before an idle exchange: hushed while AFK except one per BANTER_GAP
static func hush_banter() -> bool:
	if afk() <= AFK_TALK: return false
	if now() - _banter_t < BANTER_GAP: return true
	_banter_t = now()
	return false

## wayfinding asks whether Dodger may keep glancing at the goal
static func glance_rest() -> bool:
	var a := afk()
	if a <= AFK_GLANCE: return false
	return fmod(a - AFK_GLANCE, GLANCE_EVERY) > GLANCE_ON

func _ready() -> void:
	inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	last_input = now()

func _exit_tree() -> void:
	if inst == self: inst = null

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) < 0.3: return
	if e is InputEventMouseMotion and (e as InputEventMouseMotion).relative.length() < 2.0: return
	_reset(e.get_class())

var _pos := Vector3.INF
var _moved := 0.0
func _process(dt: float) -> void:
	var pl = Game.player
	if pl and pl is Node3D:
		# moved over a second (not one frame's velocity: pressed against a wall or settling on a slope reads as moving)
		var p: Vector3 = (pl as Node3D).global_position
		if _pos != Vector3.INF: _moved = _moved * exp(-dt) + Vector2(p.x - _pos.x, p.z - _pos.z).length()
		_pos = p
		if _moved > 0.5: _reset("moved")
	if Input.is_anything_pressed(): _reset("held")
	_scan_t -= dt
	if _scan_t <= 0.0:
		_scan_t = 1.0
		_unstick()

var _scan_t := 1.0
var _crowd: Node = null
var _stuck := {}       # person node id -> [seconds, last pos]
var unstuck := 0
## walkers held up right next to a still Vesk get a new destination
func _unstick() -> void:
	if not ON or afk() < 10.0 or Game.player == null or Game.level == null: _stuck.clear(); return
	if _crowd == null or not is_instance_valid(_crowd): _crowd = preload("res://scripts/level/spike532/spike532.gd").named(Game.level, "Crowd")     # spike532
	if _crowd == null or _crowd.get("people") == null: return
	var pp: Vector3 = Game.player.global_position
	var seen := {}
	for p in _crowd.people:
		if not (p is Dictionary) or not p.get("active", false) or p.get("state", "") != "walk" or p.get("role", "") == "evac": continue
		var q: Vector3 = p.pos
		if Vector2(q.x - pp.x, q.z - pp.z).length() > STUCK_R or absf(q.y - pp.y) > 1.5: continue
		var k: int = (p.node as Node).get_instance_id() if is_instance_valid(p.get("node")) else hash(q)
		seen[k] = true
		var e: Array = _stuck.get(k, [0.0, q])
		e[0] = (e[0] + 1.0) if (e[1] as Vector3).distance_to(q) < 1.0 else 0.0
		if (e[1] as Vector3).distance_to(q) >= 1.0: e[1] = q
		_stuck[k] = e
		if e[0] >= STUCK_S and _crowd.has_method("_go"):
			_crowd._go(p, false); _stuck.erase(k); unstuck += 1
			if _dbg: print("[afk301] walker unstuck at %s" % q)
	for k in _stuck.keys(): if not seen.has(k): _stuck.erase(k)

var _dbg := OS.get_cmdline_user_args().has("--afk301-debug")
func _reset(why: String) -> void:
	if _dbg and now() - last_input > 5.0: print("[afk301] input again (%s) after %.0f s idle" % [why, now() - last_input])
	last_input = now()
