extends Node
## jobs497 (`--no-jobs497` = off): the side-job card reads clearly at both text sizes, and its fail cards are fair. Measured by
## jobs497_probe.gd (`--jobs497-probe=fit,edge,ends,retry`), which draws every line the cards can show.
##  - LINE     the card's second line ran up to 33 px in under the clock: shorter wording that always ends before it.
##  - CLOCK    the digits have different widths, so the whole clock shook sideways 14 px as it ran. Each digit now keeps its place.
##  - RETRY    going straight again left the last result card behind the 3-2-1. It clears as soon as a new run starts.
##  - EDGE     a run was judged finer than it is shown: "0:07.50" could be TOO SLOW for a PAR of 0:07.50, and a NEW BEST could equal the
##             old one. The time on the card is the time that counts. The courier is no longer beaten "by 0.0 s".
##  - FIGHT    a run ended by a fight said TRY AGAIN in red with the fail sound, and to step back on a pad that can't start during a
##             fight. It now says the run was called off, and when to come back.
##  - FELL     a fall said BACK AT THE CHECKPOINT; the card now says he fell. After that or a knockout the card never says to step off a
##             pad he is no longer on (jobs251.gd).
const HD := preload("res://scripts/ui/hud_draw.gd")
const AMBER := Color(1.0, 0.82, 0.3)
const CLEAR := 0.2         # s an old result card has left once a new run starts
static var ON: bool = not OS.get_cmdline_user_args().has("--no-jobs497")

var J: Node

func _ready() -> void:
	process_physics_priority = -61       # before jobs251 (-60) adds how to go again
	Game.player_fell.connect(_fell)

func _physics_process(_dt: float) -> void:
	if J == null:
		J = Game.main.get_node_or_null("SideJobs") if Game.main else null
		return
	if not J.run.is_empty() and float(J.result.get("t", 0.0)) > CLEAR: J.result.t = CLEAR

## player.gd: respawned in this same tick, which ended the run
func _fell() -> void:
	if J and J.result.get("sub", "") == "BACK AT THE CHECKPOINT": J.result.sub = "YOU FELL"

# ---------------------------------------------------------------- hooks
## jobs495.gd status: the running line, short enough to end before the clock
static func line(j: Node, run: Dictionary, old: String) -> String:
	if not ON or run.phase != "go" or j.J496.missed(run) > 0: return old
	var jb: Dictionary = j.job(run.id)
	match run.id:
		"sprint": return "GATES %d/%d   PAR %.2f   GOLD %.2f" % [int(run.get("next", 0)), j.rings.size(), float(jb.par), float(jb.gold)]
		"stamps": return "STAMPS %d/%d   HORN %d   GOLD %d" % [int(run.get("lit", 0)), j.plates.size(), int(jb.par), int(jb.gold)]
		"courier": return old.replace("YOU LEAD BY", "AHEAD").replace("DRONE LEADS BY", "BEHIND")
	return old

## side_jobs.gd _draw_card: the clock, right-aligned at `pos`, every digit in a slot as wide as the widest one
static func clock(ci: CanvasItem, f: Font, pos: Vector2, s: String, size: int, col: Color, outline: int) -> void:
	if not ON or not s[0].is_valid_int(): HD.text(ci, f, pos, s, size, col, 2, outline); return
	var slot := 0.0
	for d in "0123456789": slot = maxf(slot, _w(f, d, size))
	var xs: Array = []
	var x := 0.0
	for ch in s:
		var own := _w(f, ch, size)
		var w := slot if ch.is_valid_int() else own
		xs.append(x + (w - own) * 0.5); x += w
	var x0 := pos.x - x
	if Engine.has_meta("t264"): Engine.get_meta("t264").txt(ci, f, Vector2(x0, pos.y), s, size)
	outline = HD.capped_outline(size, outline)
	for i in s.length(): ci.draw_string_outline(f, Vector2(x0 + xs[i], pos.y), s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, HD.INK)
	for i in s.length(): ci.draw_string(f, Vector2(x0 + xs[i], pos.y), s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

static func _w(f: Font, s: String, size: int) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## side_jobs.gd _finish_time: judged by the hundredth it shows
static func judged(secs: float) -> float:
	return snappedf(secs, 0.01) if ON else secs

## jobs251.gd: he was moved to a checkpoint
static func moved(why: String) -> bool:
	return ON and why in ["KNOCKED OUT", "YOU FELL"]

static func beat_by(old: String, margin: float) -> String:
	return "Beat the drone by a hair" if ON and margin < 0.05 else old

## side_jobs.gd _abort: not the player's doing, so no fail card
static func called_off(j: Node, why: String) -> bool:
	if not ON or why != "A FIGHT BROKE OUT": return false
	j._result("RUN CALLED OFF", "A FIGHT BROKE OUT  -  COME BACK AFTER IT", AMBER)
	return true
