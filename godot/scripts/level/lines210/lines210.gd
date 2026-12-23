extends Node
## lines210: story lines land on time after the voice176 budgets (`--no-lines210` = off). Found with the timing
## log (lines210_log.gd) over a fast and a player-paced story-auto run:
##  - FIRST-TIME TIPS WERE LOST. Dodger's "how to beat it" line on a new enemy (dodger_<kind>First_n) and the opening's
##    one-shot teaching / direction lines ("A flyer! ... Shoot it down!", the mast-beam reveal, "The plaza's down the
##    old tram line") were HINT priority: dropped for good when an ambient bark had just played (voice176's 2.5 s gap
##    after the channel's end), and their callers only retry while the voice player is still playing, so they never
##    came back (a paced run lost the Plated Roller, Crew Chief and fried-bot tips and the plaza directions).
##    They now go through as MISSION priority (never dropped by pacing; queued behind the current line), and one that
##    has waited more than STALE seconds in the queue is dropped as stale instead of playing late.
##  - GAMEPLAY LINES IN CUTSCENES. A non-interrupt line asked for while a cutscene plays (every scene line
##    interrupts) slipped in between the scene's own lines (the pit-stop line inside the Crane Bot intro). Now it is
##    not played; a zone's own enter / clear line asked then is said once the cutscene is over (same zone only).
## Hooks: level/voice176/voice176.gd prio_of() and line_ok() call prio() and blocked() below (one line each).

static var on := not OS.get_cmdline_user_args().has("--no-lines210")
static var log_on := OS.get_cmdline_user_args().has("--lines210-log")
const PROMOTE_PRE := ["junk_route", "junk_hornet", "junk_reveal"]
const STALE := 10.0
static var asked := {}          # promoted id -> when it was asked for
static var deferred: Array = [] # [id, zone index] asked during a cutscene, said after it
static var _cs: Node
const F911 := preload("res://scripts/level/f911/f911.gd")   # f911: the lines that wait are in the save too (`--no-f911`)

static func now() -> float:
	return preload("res://scripts/level/f939/f939.gd").sec()

## voice176 priority for this id, or -1 to leave it to voice176
static func prio(id: String) -> int:
	if not on: return -1
	var p := false
	if id.contains("First_"): p = true
	else:
		for pre in PROMOTE_PRE: if id.begins_with(pre): p = true; break
	if not p: return -1
	asked[id] = now()
	return 1

static func _cut_playing() -> bool:
	if _cs == null or not is_instance_valid(_cs):
		var tree := Engine.get_main_loop() as SceneTree
		_cs = preload("res://scripts/level/spike531/spike531.gd").system(tree, "Cutscenes") if tree else null     # spike531
	return _cs != null and "playing" in _cs and str(_cs.playing) != ""

## true: don't play this line now (a non-interrupt line during a cutscene)
static func blocked(id: String, interrupt: bool) -> bool:
	if not on or interrupt or not _cut_playing(): return false
	var V176 = load("res://scripts/level/voice176/voice176.gd")
	var story: bool = V176._story_set().has(id)
	if story and Game.story: deferred.append([id, int(Game.story.index)]); F911.waiting(deferred)
	if log_on: print("[l210] BLOCK %s during cutscene '%s'%s" % [id, _cs.playing, " (said after it)" if story else ""])
	return true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.cutscene_finished.connect(_after_cut)
	F911.fresh(deferred)
	Snd.line_started.connect(func(id, _who, _text): F911.started(id))

func _after_cut(_id: String) -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.6): return
	var due: Array = F911.due(deferred).duplicate(); deferred.clear()
	for d in due:
		if Game.story and int(Game.story.index) == int(d[1]) and not _cut_playing():
			if log_on: print("[l210] AFTER-CUT %s" % d[0])
			F911.asked(d, true); Game.say(d[0])
		elif not _cut_playing(): F911.asked(d, false)

func _process(dt: float) -> void:
	F911.tick(dt)
	if asked.is_empty(): return
	var t := now()
	for id in Snd.voice_queue.duplicate():
		if asked.has(id) and t - float(asked[id]) > STALE:
			Snd.voice_queue.erase(id)
			if log_on: print("[l210] STALE %s (waited %.1f s)" % [id, t - float(asked[id])])
	for id in asked.keys():
		if t - float(asked[id]) > STALE + 5.0: asked.erase(id)
