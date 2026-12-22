extends Node
## jobs496 (`--no-jobs496` = off): the side jobs in free roam, after the Crane Bot. Every job started, finished and paid once there
## (jobs496_probe.gd on a finished save); no person, ship or bot gets in the way. What did not read right:
##  - DONE     Continue drew finished pads as still to do: they are built before the save is read, and only the snoop cams were
##             matched to it afterwards. The stamps kept their arrows for good. A cleared job's pad and stamps now show it, after
##             Continue and New Game too; the arrows come back while a run is on.
##  - PINS     Ping kept pinning the courier drone after its gold was won.
##  - TRAIL    in free roam a Ping during a job laid its trail to some other find: none while a job runs (roam245.gd trail_ok).
##  - BANTER   landmark chat started over a race, and the courier's own line was dropped for it: it waits (landmark_banter.gd).
##  - GATE     the sprint never said a gate was missed; the run just died with OUT OF TIME or OFF THE COURSE. The card now says
##             which gate to go back for, and so does the fail card.
##  - COURIER  "OFF THE COURSE" was measured from the drone, so a slow start could end 60 m behind it while still on the
##             platform. Now Vesk must also be 25 m off the drone's line (side_jobs.gd).
const J495 := preload("res://scripts/level/jobs495/jobs495.gd")
const HUSH := 4.0          # s after a run before chat may start
const PAST := 4.0          # m past a gate, along the course, that count as missing it
const OFF_LINE := 25.0

static var inst: Node = null
var J: Node
var last := {}
var last_res_t := 0.0
var quiet := 0.0
var look := 0.0

func _ready() -> void:
	inst = self
	process_physics_priority = 12      # after SideJobs (-50) and jobs495 (10)

func _exit_tree() -> void:
	if inst == self: inst = null

# ---------------------------------------------------------------- hooks
## roam245.gd trail_ok: a job is running
static func busy() -> bool:
	return preload("res://scripts/level/jobs498/jobs498.gd").city() or (inst != null and inst.J != null and not (inst.J.run as Dictionary).is_empty())     # (jobs498: a City Run counts)

## landmark_banter.gd: a job is running or has just ended
static func hush() -> bool:
	return busy() or (inst != null and inst.quiet > 0.0)

## side_jobs.gd, courier: too far from the race
static func off_course(p: Vector3, drone: Vector3, path: Array) -> bool:
	if p.distance_to(drone) <= 60.0: return false
	if inst == null: return true
	var d := INF
	for i in path.size() - 1: d = minf(d, Geometry3D.get_closest_point_to_segment(p, path[i], path[i + 1]).distance_to(p))
	return d > OFF_LINE

## jobs495.gd _status: the missed gate (1..n) of a running sprint, or 0
static func missed(run: Dictionary) -> int:
	return int(run.get("missed", 0)) if inst != null else 0

# ---------------------------------------------------------------- each tick
func _physics_process(dt: float) -> void:
	if J == null:
		J = Game.main.get_node_or_null("SideJobs") if Game.main else null
		if J == null: return
	if J.get("off") or J.get("root") == null or Game.player == null: return
	var run: Dictionary = J.run
	quiet = HUSH if busy() else maxf(quiet - dt, 0.0)
	if run.get("id", "") == "sprint" and run.phase == "go": _gate(run)
	_card()
	last = run.duplicate() if not run.is_empty() else {}
	look -= dt
	if look <= 0.0 or run.get("id", "") == "stamps":
		look = 0.5
		_show_done(run)

func _gate(run: Dictionary) -> void:
	var pts: Array = J.lay.sprint.rings.map(func(r): return r.pos)
	var i := int(run.next)
	var gone := 0.0
	for k in i: gone += Vector2(pts[k].x, pts[k].z).distance_to(Vector2(pts[k + 1].x, pts[k + 1].z))
	var past: bool = J495._along(pts, Game.player.global_position) > gone + PAST
	if past and not run.has("missed"):
		run.missed = i + 1
		Snd.play("shop_deny", -8, 0.0, 0.0)
	elif not past and run.has("missed"): run.erase("missed")

## the fail card names the gate (jobs251 adds how to go again on the next tick)
func _card() -> void:
	var res: Dictionary = J.result
	var rt := float(res.get("t", 0.0))
	var fresh := rt > last_res_t + 0.01
	last_res_t = rt
	if fresh and last.has("missed") and res.title == "TRY AGAIN" and String(res.sub) in ["OUT OF TIME", "OFF THE COURSE"]:
		res.sub = "MISSED GATE %d" % int(last.missed)

## pads, stamps and the drone's pin say whether their job is still to do
func _show_done(run: Dictionary) -> void:
	for id in J.pads:
		var want: Material = J.mats.pad_done if J.record(id).get("done", false) else J.mats.pad
		var face: MeshInstance3D = J.pads[id].face
		if face.material_override != want: face.material_override = want
	var on: bool = run.get("id", "") == "stamps"
	var rest: bool = J.record("stamps").get("done", false) and not on
	for pl in J.plates:
		var ring: Material = J.mats.pad_done if rest or pl.lit else J.mats.pad
		if pl.ring.material_override != ring: pl.ring.material_override = ring
		var arrow: bool = not pl.lit and not rest
		if pl.arrow.visible != arrow: pl.arrow.visible = arrow
	if J.drone:
		var pin: bool = not J.record("courier").get("gold", false)
		if pin != J.drone.is_in_group("ping_reveal"):
			if pin: J.drone.add_to_group("ping_reveal")
			else: J.drone.remove_from_group("ping_reveal")
