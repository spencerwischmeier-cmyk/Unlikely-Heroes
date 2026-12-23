extends Node
## music497: the music around City Runs (roam496) and the timed side jobs (`--no-music497`; PC only). Existing tracks only.
##   count   an area theme that is due (he only just got here) comes in under the 3-2-1, not in the middle of the run; a fight
##           theme still hanging on after the last bot lets go there too
##   go      no area theme swap until TAIL s after the end: the Long Line rides out of the mast's area into the yard's
##   jingle  the finish jingles are tunes of their own in the effects mix: the music dips under them
## A run called off by a fight needs nothing here: the hold is for area themes only, so the fight's music starts as anywhere else.
## Hook: one line in music239.gd pick. roam496.gd is looked up, not preloaded: a build without City Runs still has the side jobs.
const Device := preload("res://scripts/device.gd")
const R496 := "res://scripts/level/roam496/roam496.gd"
const TAIL := 4.0
const COUNT_IN := 0.9        # s into the count: a last-second area from the way here has gone by then
const JINGLES := ["job_finish", "job_gold"]
const DUCK := 5.0

static var ON := not OS.get_cmdline_user_args().has("--no-music497")
static var inst: Node = null

var R: Script = load(R496) if ResourceLoader.exists(R496) else null
var J: Node = null
var phase := ""             # "count" | "go" | "" of the run or job that is on
var count_t := 0.0
var tail := 0.0
var last := {}              # jingle -> Snd.last

static func usable() -> bool:
	return ON and not Device.phone()

func _ready() -> void:
	inst = self
	for n in JINGLES: last[n] = Snd.last.get(n, -9.0)

func _exit_tree() -> void:
	if inst == self: inst = null

## music239.pick, area theme `cur` to the theme `t` of another area: "hold", "now" (hardly any waiting) or ""
static func swap(cur: String, t: String) -> String:
	if inst == null or not is_instance_valid(inst) or not cur.begins_with("area_") or not t.begins_with("area_"): return ""
	if t.trim_suffix("_calm") == cur.trim_suffix("_calm"): return ""
	if inst.phase == "count": return "now" if inst.count_t >= COUNT_IN else ""
	return "hold" if inst.phase == "go" or inst.tail > 0.0 else ""

func _phase() -> String:
	if R != null and R.inst != null and is_instance_valid(R.inst) and not R.inst.run.is_empty(): return R.inst.run.phase
	if J == null or not is_instance_valid(J): J = Game.main.get_node_or_null("SideJobs") if Game.main else null
	return String(J.run.get("phase", "")) if J != null else ""

func _process(dt: float) -> void:
	var was := phase
	phase = _phase()
	count_t = count_t + dt if phase == "count" else 0.0
	tail = TAIL if was == "go" and phase == "" else maxf(tail - dt, 0.0)
	var d = Snd.director
	# combat_t counts up from the last bot's end while the fight theme holds on
	if phase == "count" and d != null and is_instance_valid(d) and d.combat and d.combat_t > 0.0 and not (Game.story != null and Game.story.get("active")):
		d.combat_t = 60.0; d.last_clear_t = preload("res://scripts/level/f939/f939.gd").sec()     # (and no "phew" sting under the 3-2-1)
	for n in JINGLES:
		var at: float = Snd.last.get(n, -9.0)
		if at == last[n]: continue
		last[n] = at
		if Snd.stream(n) != null: Snd.sting_t = maxf(Snd.sting_t, Snd.stream(n).get_length() - 0.4); Snd.sting_depth = DUCK
