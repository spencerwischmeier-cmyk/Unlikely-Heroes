extends Node
## end242: after the Crane Bot, the end-of-level flow (`--no-end242` = off). Measured with end242_log.gd (`--end242-log`):
## the boss fight driven to defeat, the outro, free roam after it, and Continue on that save. Found:
##  - STALE: fight hints queued behind the phase-2 talk ("The deck's going live! Get on a dark plate...") still played
##    while the Crane Bot was dying, and the victory line ("And... clocked out.") cut them off;
##  - OBJ: after the outro (and after a Continue) the objective still read "Take down the Crane Bot";
##  - PA: Grudd's yard PA ("Morale is mandatory...") kept going in the freed Crane Yard after the boss was scrapped and his
##    "End of message." broadcast;
##  - CALM: after a Continue on a finished level the city was in a panic again: sirens, fleeing crowd, the panic themes
##    (panic.gd and the director only calm down on the live boss_defeated signal); and the pre-boss area arrivals
##    ("Quiet never lasts. Stay close.") played again;
##  - free roam after the outro: Dodger and Vesk's yard idle banter was "That crane up ahead is enormous.", and the panic
##    crowd's barks went on ("Forty years I've lived here and the toasters never did THIS!");
##  - Continue: the panic theme played for a moment and crossfaded (5 s) into the calm one.
## Fixes (no cutscene content touched):
##  - the moment the Crane Bot starts dying, queued fight hints / taunts are dropped from the voice queue;
##  - once the yard is done (live or from the save) the objective becomes a free-roam one, the yard PA is switched off,
##    the director / panic (sirens, crowd) are put in their after-the-boss calm (on Continue before the first music pick),
##    the area arrival lines count as heard, the yard's crane banter is retired and the panic crowd stops barking.
static var FREE_OBJ: String = preload("res://scripts/level/text495/text495.gd").v("Skyharbor is free: explore!", "Skyharbor is free. Explore")   # (one line: a longer one wraps under the PING chip)
const HINT := ["First", "boss_", "bp_grudd", "deck"]

static var on := not OS.get_cmdline_user_args().has("--no-end242")
var _boss: Node = null
var _dropped := false
var _free := false
var _outro := false
var _yl: Node = null
var _crowd: Node = null
var _calm := false
var _l61 := false
const L61 := preload("res://scripts/systems/lines61.gd")
var _down_t := -99.0

static func _now() -> float:
	return preload("res://scripts/level/f939/f939.gd").sec()

func _ready() -> void:
	if not on: set_process(false); return
	Game.cutscene_started.connect(func(id): if id == "outro": _outro = true)
	Game.cutscene_finished.connect(func(id): if id == "outro": _outro = false; _down_t = -99.0)
	# live: the new objective waits for the outro (or 8 s, cutscenes off), so it doesn't pop up under the victory banner
	Game.boss_defeated.connect(func(n): if n == "CRANE BOT": _down_t = _now())
	# Continue on a finished level: calm before the director's first pick (it played the panic theme for a moment)
	Game.progress_restored.connect(func(_z): if Game.is_complete("yard"): _settle(true))

## the city as it is after the boss (panic.gd / the director only calm down on the live boss_defeated signal)
func _settle(snap := false) -> void:
	if _calm: return
	_calm = true
	# Continue: the panic theme was picked a moment ago (cutscene end, before the save was read): straight to its calm theme
	var ct := Snd.track + "_calm"
	if snap and Snd.adaptive and Snd.track.begins_with("area_") and not Snd.track.ends_with("_calm") and Snd.has_music(ct): Snd.set_track(ct, 1.0)
	var d: Node = Snd.director
	if d: d.set("calm", true)
	var pn: Node = Game.level.get_node_or_null("Panic") if Game.level else null
	if pn and not bool(pn.get("calm")) and pn.has_method("_calm"): pn.call("_calm")
	# lines61's once-per-save area arrivals ("Quiet never lasts. Stay close.") are pre-boss mood: spent once the level is done
	for a in ["junkyard", "plaza", "terrace", "gardens", "docks", "mast", "yard"]: Game.data.collected["l61:arrive_" + a] = true

func _hint(id: String) -> bool:
	for h in HINT: if id.contains(h): return true
	return false

func _process(_dt: float) -> void:
	# stale fight hints as the boss goes down
	if not _dropped:
		if _boss == null or not is_instance_valid(_boss):
			var bs := get_tree().get_nodes_in_group("boss")
			_boss = bs[0] if bs.size() > 0 else null
		if _boss and is_instance_valid(_boss) and String(_boss.get("state")) == "dying":
			_dropped = true
			var before: int = Snd.voice_queue.size()
			Snd.voice_queue = Snd.voice_queue.filter(func(id): return not _hint(String(id)))
			if before != Snd.voice_queue.size() and Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--end242-log")):
				print("[end242] dropped %d stale fight lines as the Crane Bot went down" % (before - Snd.voice_queue.size()))
	# the level is done: free roam
	if not Game.is_complete("yard"): return
	if _yl == null or not is_instance_valid(_yl):
		_yl = preload("res://scripts/level/spike532/spike532.gd").named(Game.level, "YardLife") if Game.level else null
		if _yl == null: _yl = self    # (no yard life: look once)
	if _yl != self and float(_yl.get("pa_t")) < 1e8: _yl.set("pa_t", 1e9)
	# the panic crowd's barks ("...the toasters never did THIS!") went on after the boss, calm or not: quiet now
	if _crowd == null or not is_instance_valid(_crowd):
		_crowd = Game.level.get_node_or_null("Panic/Crowd") if Game.level else null
	if _crowd and float(_crowd.get("bark_t")) < 1e8: _crowd.set("bark_t", 1e9)
	if not _calm: _settle()
	if not _l61:
		var l61 = L61.inst
		if l61 != null and is_instance_valid(l61):
			_l61 = true
			# the yard's idle banter is about the crane ("That crane up ahead is enormous."): not after it is scrap
			var man: Dictionary = l61.get("man")
			man.erase("idle_yard")
	if not _free and not _outro and not Game.input_locked and _now() - _down_t > 8.0:
		_free = true
		Game.objective_set.emit("free_roam", FREE_OBJ)
