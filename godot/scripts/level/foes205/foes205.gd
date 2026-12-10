extends Node
## foes205: hit and kill feedback that still reads at range on the level 1 bots (Roller, Plated Roller, Hornet, Work Crew).
##
## Measured first (`--foes205-probe` in the junkyard, plaza, docks, terrace, yard gate and Container Row fights, 164 hits):
## every hit already flashes the bot (body and plates; only 7 cm rivets and the drop-in cable don't), pops it, knocks it
## back, throws sparks and plays a hit sound plus the 2D hit tick, and every kill plays its break. What doesn't hold up is
## range: the hit pop (fx59, 0.55 m) and the kill pop (0.9 m) are fixed world sizes, so past ~11 m they shrink with the
## bot, and at 25-40 m (the blaster reaches 120 m) a hit is a ~14 px blink for four frames.
##
## So past 11 m this adds a second pop from fx59's own pool that keeps the same size on screen as the near one: hit pops
## grow with distance (capped at 4x), a glance off a Plated Roller's plates gets a smaller cool-white one, and a kill
## gets a bigger, slightly longer one. Placed on the camera side of the bot so its body doesn't hide it. Same colours,
## same texture, same reduce-flash rule (fx59's _pop). Rate-capped so a busy fight can't eat fx59's pop pool.
## Nothing near changes, no sounds added, no health bars. Off with `--no-foes205`; fx59 off (`--no-fx59`) turns it off too.
const X59 := preload("res://scripts/systems/fx59.gd")
const NEAR := 11.0             # metres from the camera where the fixed-size pops start to read small
const HIT := 0.55              # fx59's hit pop size
const KILL := 0.9              # fx59's kill pop size
const MAX_SCALE := 4.0
const KINDS := ["roller", "hornet", "crew_roller"]
const WARM := Color(1.0, 0.92, 0.65)       # fx59's hit pop colour
const COOL := Color(0.85, 0.92, 1.0)       # the plated glance spark colour
var _budget := 0.0
var _last := {}                # bot id -> time of its last far pop (one per bot per 0.06 s)
var _t := 0.0
static var log_on := OS.get_cmdline_user_args().has("--foes205-log")
var n_hit := 0
var n_kill := 0
var enabled := true            # foes205_shots.gd turns it off for the before stills

func _ready() -> void:
	Game.bot_hit.connect(_on_hit)
	Game.bot_killed.connect(_on_kill)
	if log_on: get_tree().root.tree_exiting.connect(func(): print("[foes205] far hit pops %d, far kill pops %d" % [n_hit, n_kill]))

func _process(dt: float) -> void:
	_t += dt
	_budget = minf(_budget + dt * 16.0, 6.0)       # up to 16 far pops a second, bursts of 6

func _ok_kind(bot: Node) -> bool:
	if not is_instance_valid(bot) or not bot is Node3D or not bot.has_method("kind"): return false
	if bot.is_in_group("boss"): return false
	return String(bot.kind()) in KINDS

## The spot to pop on and how far it is from the camera (0 when it shouldn't pop: near, behind or off screen).
func _far(c: Vector3) -> Array:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return [c, 0.0]
	var cp := cam.global_position
	var d := cp.distance_to(c)
	if d < NEAR or cam.is_position_behind(c): return [c, 0.0]
	var s := cam.unproject_position(c); var vs := get_viewport().get_visible_rect().size
	if s.x < 0.0 or s.y < 0.0 or s.x > vs.x or s.y > vs.y: return [c, 0.0]
	return [c + (cp - c).normalized() * 0.6, d]

func _pop(bot: Node, pos: Vector3, col: Color, size: float, life: float, d: float) -> bool:
	if not enabled or X59.off or X59.I == null or _budget < 1.0: return false
	var id := bot.get_instance_id() if is_instance_valid(bot) else 0
	if _t - float(_last.get(id, -9.0)) < 0.06: return false
	_last[id] = _t; _budget -= 1.0
	X59.I._pop(pos, col, size * minf(d / NEAR, MAX_SCALE), life)
	return true

func _on_hit(bot: Node, amount: float) -> void:
	if not _ok_kind(bot) or bool(bot.get("dead")): return
	var f := _far(bot.center())
	if float(f[1]) <= 0.0: return
	# a light hit that will glance off a Plated Roller's plates (enemy_roller.gd damage(): it hasn't been applied yet)
	var armor := float(bot.get("armor")) if bot.get("armor") != null else 0.0
	var glance := armor > 0.0 and amount < 1.5 and armor - amount * 0.3 > 0.0
	if amount >= float(bot.get("hp")) and not glance and armor <= 0.0: return     # the kill pop covers it
	if _pop(bot, f[0], COOL if glance else WARM, HIT * (0.75 if glance else 1.0), 0.08, float(f[1])): n_hit += 1

func _on_kill(bot: Node, pos: Vector3, kind: String) -> void:
	if not kind in KINDS: return
	if is_instance_valid(bot) and bot.is_in_group("boss"): return
	var c: Vector3 = bot.center() if is_instance_valid(bot) and bot.has_method("center") else pos + Vector3(0, 0.55, 0)
	var f := _far(c)
	if float(f[1]) <= 0.0: return
	_last.erase(bot.get_instance_id() if is_instance_valid(bot) else 0)
	if _pop(bot, f[0], WARM, KILL, 0.11, float(f[1])): n_kill += 1
