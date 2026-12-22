extends Node
## jobs498 (`--no-jobs498` = off): side jobs and City Runs (roam496) keep out of each other's way. roam496 already waits for a job; this
## is the other half. All of it is idle in a build without roam496. Probe: jobs498_probe.gd (`--jobs498-probe`).
##  - START    a job pad or stamp could start its job in the middle of a City Run: two clocks, two cards in one place. It waits, and
##             a small toast says why (side_jobs.gd _can_start, jobs251.gd).
##  - CARDS    the plaza run's pad is a few steps from the sprint's finish: a job's result card stood over the run's 3-2-1. It clears as a
##             run starts, and a City Run's card clears as a job starts.
##  - CAMS     smashing the last snoop cam on a run put its card over the course. It is shown once the run and its own card are over.
##  - TALK     landmark chat, a job's introduction, a citizen's tip and a Ping's trail to somewhere else wait for a City Run, as they do for a job.
const PATH := "res://scripts/level/roam496/roam496.gd"
const CLEAR := 0.2
static var ON: bool = not OS.get_cmdline_user_args().has("--no-jobs498")
static var R496: Script = load(PATH) if ON and ResourceLoader.exists(PATH) else null     # (null: this build has no City Runs)

var J: Node
var held := {}             # the snoop cams' card, waiting

# ---------------------------------------------------------------- hooks
## side_jobs.gd, jobs251.gd, jobs496.gd, liberation.gd: a City Run is going
static func city() -> bool:
	return R496 != null and R496.running()

# ---------------------------------------------------------------- the cards
func _ready() -> void:
	if R496 == null: set_physics_process(false)

func _physics_process(_dt: float) -> void:
	if J == null:
		J = Game.main.get_node_or_null("SideJobs") if Game.main else null
		return
	if R496.inst == null or R496.inst.J == null: return
	var res: Dictionary = J.result
	var card: Dictionary = R496.inst.card
	if city():
		if float(res.get("t", 0.0)) > CLEAR:
			if String(res.title).begins_with("SNOOP CAMS"): held = res.duplicate(); J.result = {}; J.card.queue_redraw()
			else: res.t = CLEAR
	elif not J.run.is_empty():
		if float(card.get("t", 0.0)) > CLEAR: card.t = CLEAR
	elif not held.is_empty() and float(card.get("t", 0.0)) <= 0.0 and float(res.get("t", 0.0)) <= 0.0:
		J.result = held; held = {}
