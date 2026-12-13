extends Node
## impact267: hit impact consistency (`--no-impact267` = everything as before).
##
## What was wrong: no hit-stop ever played. main.gd ends a freeze by taking dt / time_scale off it, but in the frame
## the freeze starts dt was measured at full speed, so a 50 ms stop lost 16.7 / 0.06 = 278 ms at once and ended
## before a single physics step ran frozen (a combat lab duel asked for 1.4 s of hit-stop and got 0 frozen steps;
## at 144 Hz anything under 116 ms vanished). So every wrench, finisher, slam, bomb and kill freeze in the game was
## silent, and the values asked for were never felt or tuned against each other: a pellet that didn't kill asked
## for 38 ms while a bolt asked for none, a bolt kill 40 ms, a wrench kill 50, a bomb kill 70, a Crane Bot bolt
## anything from 0 to 50 ms.
## Now (one-line hooks in fx.gd and main.gd): the freeze is timed with the speed its first frame actually ran at,
## and FX.stop() asks go through one ladder, picked from what landed this physics frame:
##   light   bolt / pellet / drone / arc that doesn't kill         no freeze (flash, sparks, sound, as before)
##   medium  wrench swing 1-2, Petal Punch, stomp, parry, a heavy   45 ms
##           blaster hit (foes21)
##   heavy   finisher, air slam, bomb / airburst blast, Vent Lance  70 ms
##   kill    any kill                                               55 ms (75 ms with a heavy hit); a kill that
##           asked for none (a Hornet spiralling down, a bomb kill on a flier) gets it too
##   Crane Bot and set-piece / hazard moments keep the value asked for (hard249's boss tuning), capped at 150 ms.
## A frame gets one freeze (the largest), and freezes share a budget of 150 ms in any 0.6 s of real time, so a
## crowd of kills or a wrench string never piles into a stutter. HIT-STOP: REDUCED still shortens all of it.
## Camera shake and rumble were already one-per-frame (FX takes the largest shake; pad_watch rumbles on a rise)
## and in step with the ladder, so they stay as they are.

static var off := OS.get_cmdline_user_args().has("--no-impact267")
static var logger: Object = null

const LIGHT := 0.0
const MEDIUM := 0.045
const HEAVY := 0.07
const KILL := 0.055
const KILL_HEAVY := 0.075
const CAP := 0.15                 # any single freeze
const BUDGET := 0.15              # freeze time in any WINDOW_MS of real time
const WINDOW_MS := 600
const MEDIUM_SRC := ["wrench", "punch", "stomp", "parry"]
const HEAVY_SRC := ["finisher", "slam", "bomb", "airburst", "lance"]

static var _f := -1               # physics frame of the hits below
static var _tier := -1            # 0 light, 1 medium, 2 heavy
static var _kill := false
static var _boss := false
static var _given := []           # [ms, s] freezes granted (one per frame)
static var _given_f := -1

## Game.bot_hit, in the frame the hit lands (impact267 node connects it)
static func note_hit(bot: Node, amount: float) -> void:
	var f := Engine.get_physics_frames()
	if f != _f: _f = f; _tier = -1; _kill = false; _boss = false
	var src := String(Game.combat.get("src")) if Game.combat and Game.combat.get("src") != null else ""
	var tier := 2 if src in HEAVY_SRC else (1 if src in MEDIUM_SRC or amount >= 1.8 else 0)
	_tier = maxi(_tier, tier)
	if bot.is_in_group("boss"): _boss = true
	elif bot.get("hp") != null and float(bot.get("hp")) - amount <= 0.0: _kill = true

static func ladder(t: float) -> float:
	if Engine.get_physics_frames() != _f or _boss: return minf(t, CAP)    # not a bot hit, or the Crane Bot: as asked
	if _kill: return KILL_HEAVY if _tier >= 2 else KILL
	return [LIGHT, MEDIUM, HEAVY][maxi(_tier, 0)]

static func stop(t: float) -> float:
	if off:
		if logger != null: logger.on_stop(t, t)
		return t
	var want := ladder(t)
	# one freeze per frame, and a shared budget over the last WINDOW_MS
	var now := Time.get_ticks_msec()
	var f := Engine.get_physics_frames()
	var used := 0.0
	var this_frame := 0.0
	var keep := []
	for g in _given:
		if now - int(g[0]) > WINDOW_MS: continue
		keep.append(g)
		if int(g[2]) == f: this_frame = maxf(this_frame, float(g[1]))
		else: used += float(g[1])
	_given = keep
	var give := clampf(want, 0.0, maxf(0.0, BUDGET - used))
	give = maxf(give, 0.0)
	if give > this_frame:
		_given = _given.filter(func(g): return int(g[2]) != f)
		_given.append([now, give, f])
	if logger != null: logger.on_stop(t, give)
	return give

static func shake(n: float) -> float:
	if logger != null: logger.on_shake(n, n)
	return n

static func rumble(weak: float, strong: float, dur: float) -> void:
	if logger != null: logger.on_rumble(weak, strong, dur)

## main.gd: the real seconds a frame took, from the time scale it ran at (not the one just set)
static var _scale_ran := 1.0
static func real_dt(dt: float) -> float:
	if off: return dt / maxf(Engine.time_scale, 0.01)
	return dt / maxf(_scale_ran, 0.01)
static func frame_end() -> void:
	_scale_ran = Engine.time_scale

func _ready() -> void:
	process_physics_priority = 1000      # after combat and the bots have handled this frame's hits
	if not off and not Game.bot_hit.is_connected(note_hit): Game.bot_hit.connect(note_hit)   # padnav348: a static callable outlives QUIT TO TITLE's reload (it errored on every reload)

## A kill that asked for no freeze at all (a Tin Hornet that spirals or drops on its way down, a bomb kill on a
## flier, some blaster kills) gets the kill rung of the ladder too, so every kill lands the same.
func _physics_process(_dt: float) -> void:
	if off or not _kill or Engine.get_physics_frames() != _f or _boss: return
	if _given.any(func(g): return int(g[2]) == _f): return
	FX.stop(KILL)
