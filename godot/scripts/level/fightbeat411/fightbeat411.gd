extends RefCounted
## fightbeat411: fight starts and ends feel like events (`--no-fightbeat411` puts back the old timing).
## Logger: fightbeat411_log.gd (`--fightbeat411-log`), summary tools/fightbeat411_sum.py. Only existing cues are moved;
## spawns, waves, damage and the fight itself are untouched.
##   start  In a story fight the area banner and the wave panel come up as Vesk walks in, and the fight's own beat (the
##          alert sting, the combat music and the alarm) waited for bots to be within 30 m for 0.35 s. start_wait() drops
##          that wait while a story zone is running, so the beat lands as the first bots arrive. start_beat() makes the
##          wave panel spring again on that beat, so the sting, music and HUD land in one moment.
##   end    After the last bot of the final wave went down, the zone still counted down the leftover gap meant for a
##          next wave (0.9-2.4 s and more) before it cleared: dead air after the final blow. final_ready() clears it
##          0.6 s after the last kill (the final blow lands first), and only once no live bot is within 30 m of Vesk
##          (the Crew Chief's fleeing squad, a stray). That wait is capped at 2.5 s.
##          clear_line_delay(): the zone's clear line starts 0.7 s after the clear sting instead of on top of it. The order
##          is now: sting (and HUD) -> line -> FIGHT CLEAR stamp (1.3 s, fight_reward) -> music settles -> area report card.
##   final_blow_ok()  the final-blow beat (slow motion, kick, thump, style bonus) plays once per fight and only for a
##          bot Vesk took down; the Crew Chief's fleeing squad set it off three times in 1.2 s after the Chief fell.
## Cost: a static check per story tick while a fight's last bot is down; one float per audio director tick.
const SETTLE := 0.6
const CAP := 2.5
const LINE_DELAY := 0.7
static var ON: bool = not OS.get_cmdline_user_args().has("--no-fightbeat411")
static var _empty_t := -1.0

static func _story_running() -> bool:
	var st = Game.story
	return st != null and is_instance_valid(st) and bool(st.get("active"))

static func start_wait() -> float:
	return 0.0 if ON and _story_running() else 0.35

static func start_beat() -> void:
	if not ON or not _story_running(): return
	var h = Game.hud
	if h and is_instance_valid(h) and h.get("wave_pop") != null: h.wave_pop = 1.0

## story.gd, each tick of a fight zone whose final wave is down (alive empty): true when it may clear now.
static func final_ready(dt: float) -> bool:
	if _empty_t < 0.0: _empty_t = 0.0
	_empty_t += dt
	if _empty_t < SETTLE: return false
	if _empty_t < CAP and _hostile_near(): return false
	_empty_t = -1.0
	return true

static func reset() -> void:
	_empty_t = -1.0; _fb_zone = -99

static func _hostile_near() -> bool:
	var p = Game.player
	if p == null: return false
	for b in p.get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.get("dead"): continue
		var d: Vector3 = (b as Node3D).global_position - (p as Node3D).global_position
		if absf(d.y) < 14.0 and Vector2(d.x, d.z).length() < 30.0: return true
	return false

## systems/final_blow.gd: the final-blow beat (slow motion, kick, thump, and fight_reward's style bonus) fired for every
## bot that went down after the last story bot: the Crew Chief's fleeing squad popping, a fuse blast. On the pylon deck
## that was three final blows in 1.2 s. Now it plays once per fight, and only for a bot Vesk took down.
static var _fb_zone := -99
static func final_blow_ok(bot: Node, zone_index: int) -> bool:
	if not ON: return true
	if is_instance_valid(bot) and bot.has_meta(&"self_destruct"): return false
	if _fb_zone == zone_index: return false
	_fb_zone = zone_index
	return true

static func clear_line_delay() -> float:
	return LINE_DELAY if ON else 0.0
