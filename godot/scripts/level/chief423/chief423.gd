extends Node
## chief423: the Crew Chief fight reads like a real mid-boss (`--no-chief423`; PC only).
## Readability and feel only: the Chief's health, damage, speed, attack rates, squad and waves are unchanged.
## From the fight logger (chief423_log.gd, `--chief423-log=<file>`) over bot, weak-bot and pad runs:
##   charge tell   the Bulldoze rev (0.9 s, red floor lane) began with the Chief off screen in 11 of 18 charges and had
##                 no off-screen warning: the rivet fan claims the HUD's amber "!" chevron (combat.claim_aim) but the
##                 rev never did. The chevron now shows for a revving Chief too (hook: one line in hud._winding_up).
##   win moment    the boss march (boss_chief) cut to the ordinary fight theme 0.03-0.11 s after the Chief fell in
##                 every run, then the clear sting and the area theme 1-10 s later: three music changes for one win.
##                 The march now carries on while the deck's last bots (the fleeing squad, a first-wave straggler)
##                 are still about and hands straight to the area theme when the fight ends, with the clear sting
##                 over it; the last-stand lift lets go at the Chief's fall (hooks: two lines in audio_director).
##   (a first-wave hornet that outlives the Chief kept some fights going 9-24 s after "Look at them run!"; it stays in
##   view and fights on, so unstick's Dodger call-out for hidden last bots never had a case: left as it is, and the
##   march now says the fight isn't over)

static var ON := not OS.get_cmdline_user_args().has("--no-chief423")
static var inst: Node = null
const Device := preload("res://scripts/device.gd")

const HOLD_MAX := 40.0       # the march holds at most this long after the Chief falls

var down_t := -1.0
var t := 0.0

static func usable() -> bool:
	return ON and not Device.phone()

func _ready() -> void:
	inst = self
	Game.boss_defeated.connect(_on_defeated)
	Game.boss_started.connect(func(n): if n == "CREW CHIEF": down_t = -1.0)

func _exit_tree() -> void:
	if inst == self: inst = null

func _process(dt: float) -> void:
	t += dt

func _on_defeated(n: String) -> void:
	if n != "CREW CHIEF": return
	if down_t < 0.0: down_t = t
	var d = Snd.director
	if d != null and "boss_last" in d: d.boss_last = false     # the last-stand lift lets go at the fall

static func _since_down() -> float:
	if inst == null or not is_instance_valid(inst) or float(inst.down_t) < 0.0: return INF
	return float(inst.t) - float(inst.down_t)

## hud._winding_up: the Chief revving for a charge (its red lane is down) warns like any other wind-up
static func winding(b: Node) -> bool:
	if inst == null or not is_instance_valid(inst) or b == null: return false
	return b.get("brain") == "rev" and b.get("lane") != null and b.get("dead") != true

## audio_director: keep the Chief's march playing while the fight it led is still going (the deck's last bots)
static func hold_march() -> bool:
	var d = Snd.director
	if d == null or not bool(d.get("combat")) or inst == null or not is_instance_valid(inst): return false
	if float(inst.down_t) < 0.0: inst.down_t = inst.t     # (asked at the fall itself, before _on_defeated ran)
	return _since_down() < HOLD_MAX
