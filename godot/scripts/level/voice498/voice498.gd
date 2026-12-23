extends Node
## voice498: no lines stacked on City Runs, or on a run that was called off (`--no-voice498` = off). Existing lines only.
## Found with voice498_probe.gd on a finished save: Vesk and Dodger's sightseeing talk, an area's first-visit lines and Gizmart's
## and Mabbet's first hellos knew the side jobs' runs but not the City Runs, so they started mid-course and queued behind each
## other (Pier Dash: four lines in a 12.6 s run, the last one 9.5 s behind its trigger and after the finish). The free roam PA
## and the citizens did not know about each other, and talked at the same time.
##  - RUN     while a City Run is on, talk that can wait does not start: the pair's chatter, quiet-walk talk and first-visit lines, which
##            stay due for the next visit (jobs498 holds landmark talk, job hellos and tips). Warnings, first-move remarks and the reply
##            to a line already said still play.
##  - ONE     in free roam a citizen does not start over the PA, over another citizen who can be heard, or between two lines of the
##            pair's exchange, and the PA waits for a citizen
##  - FIGHT   the PA ("The emergency is over") does not start in a fight, and idle talk does not carry on into one
## Hooks (one line each): lines61 (2), story496, liberation, side_jobs, docks/anim, terrace_life, bark388, voice176, roam495.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-voice498")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
const R495P := "res://scripts/level/roam495/roam495.gd"
const R496P := "res://scripts/level/roam496/roam496.gd"
const CHIME := 1.6             # s from the PA's chime to its first word
const AFTER := 2.0             # s
const PA_FAR := 80.0           # m: the PA is only a murmur from here on (it fades out at 110)
static var _run_t := -99.0     # a City Run was last on
static var _who := ""          # the citizen's or PA's line that can be heard now
static var _end := -99.0       # and when it is over (V176.now())

func _ready() -> void:
	_who = ""; _end = -99.0; _run_t = -99.0
	Snd.line_started.connect(_on_line)

func _on_line(id: String, _sp: String, _text: String) -> void:
	if not (id.begins_with("lib_") or id.begins_with("panic_") or id.begins_with("free_pa_")) or not Snd.has_voice(id): return
	_who = id; _end = V176.now() + (load(Snd.vpath(id)) as AudioStream).get_length()

func _process(_dt: float) -> void:
	if load(R496P).running(): _run_t = V176.now()

## a City Run's countdown or course, and a breath after it for the result card and its sting: talk that can wait does
static func hush() -> bool:
	return ON and (load(R496P).running() or V176.now() - _run_t < AFTER or preload("res://scripts/level/l858/l858.gd").citizen_talks() or preload("res://scripts/level/l978/l978.gd").pa_talks())     # l858: a citizen near him has the word

## lines61: a pending line that can wait (moments 2: arrivals; chatter 3, idle 4)
static func l61_waits(p: Dictionary) -> bool:
	return hush() and (int(p.prio) >= 3 or String(p.key).begins_with("arrive")) or preload("res://scripts/level/l978/l978.gd").pa_first(p)     # l978: nor a first-move remark over the PA

## lines61: the rest of a chatter exchange, now that a fight has broken out
static func l61_stops(prio: int) -> bool:
	return ON and prio >= 4 and _roam() != null and V176.fight_on()

static func _roam() -> Node:
	var r: Node = load(R495P).inst
	return r if r != null and is_instance_valid(r) and r.get("free") else null

## a citizen may start: nobody else out in the city can be heard, and no PA is about to begin
static func citizen_ok() -> bool:
	if not ON: return true
	var r := _roam()
	if r == null: return true
	if V176.now() < _end or float(r.get("_pa_check")) > 0.0 or _mid_talk() or preload("res://scripts/level/l978/l978.gd").someone_talks(): return false     # l978: a quiet voice too
	var pn: Node = Game.level.get_node_or_null("Panic") if Game.level else null
	var pa: AudioStreamPlayer3D = pn.get("pa_player") if pn else null
	return pa == null or not pa.playing or Game.player == null or pa.global_position.distance_to(Game.player.global_position) > PA_FAR

## Vesk and Dodger are between two lines of an exchange (a citizen who started in that gap was talked over by the reply)
static func _mid_talk() -> bool:
	for n in ["Lines61", "LandmarkBanter"]:
		var s: Node = Game.main.get_node_or_null(n) if Game.main else null
		if s != null and s.get("cur") is Array and not (s.cur as Array).is_empty(): return true
	return false

## the free roam PA may ring its chime
static func pa_ok() -> bool:
	return not ON or (not V176.fight_on() and V176.now() >= _end - CHIME)
