extends Node
## jobs498 probe, on a copy of a finished save (roam495_probe.gd `--roam495-make`), in a build with roam496:
##   `--auto-continue --no-cutscenes --no-capture --save=X --jobs498-probe`      about half a minute with --fixed-fps 60
##   MAP      how near each City Run's course and pad come to the side jobs' pads, courses and cameras
##   START    a job pad, a stamp stepped on in a City Run (3-2-1 and running); a City Run pad stepped on in a job
##   CARDS    a result card left over when the other kind starts; the last snoop cam smashed on a run
##   TALK     landmark chat, a Ping's trail and the job introductions while a City Run goes
const RP := "res://scripts/level/roam496/roam496.gd"
var J: Node
var R: Node
var S: Script
var t := 0.0
var fails := 0

func _ready() -> void:
	process_physics_priority = -55
	_run.call_deferred()

func _physics_process(dt: float) -> void: t += dt
func _row(s: String) -> void: print("[jobs498-probe] ", s)
func _check(ok: bool, s: String) -> void:
	if not ok: fails += 1
	_row("%s %s" % ["PASS" if ok else "FAIL", s])
func _wait(s: float) -> void:
	var e := t + s
	while t < e: await get_tree().physics_frame

func _run() -> void:
	await _wait(5.0)
	J = Game.main.get_node_or_null("SideJobs")
	S = load(RP) if ResourceLoader.exists(RP) else null
	R = S.inst if S else null
	if R == null or R.pads.is_empty(): _row("not in free roam, or no City Runs in this build"); get_tree().quit(1); return
	_map(); await _start(); await _cards(); await _talk()
	_row("%s (%d failed)" % ["ALL PASS" if fails == 0 else "FAILED", fails])
	get_tree().quit()

static func _near(p: Vector3, line: Array) -> float:
	var d := p.distance_to(line[0])
	for i in line.size() - 1: d = minf(d, Geometry3D.get_closest_point_to_segment(p, line[i], line[i + 1]).distance_to(p))
	return d

func _map() -> void:
	var L: Dictionary = J.lay
	var jobs := { "sprint pad" = [L.sprint.pad], "courier pad" = [L.courier.pad] }
	for i in L.stamps.plates.size(): jobs["stamp %d" % i] = [L.stamps.plates[i]]
	var courses := { "sprint course" = [L.sprint.pad] + L.sprint.rings.map(func(r): return r.pos), "courier course" = L.courier.path }
	for r in S.RUNS:
		var line: Array = [r.pad] + S.course(r).map(func(g): return g.pos)
		var best := ["", INF]
		for k in jobs:
			var d := _near(jobs[k][0], line)
			if d < best[1]: best = [k, d]
		var pad := ["", INF]
		for k in courses:
			var d := _near(r.pad, courses[k])
			if d < pad[1]: pad = [k, d]
		var fin := minf((r.pad as Vector3).distance_to(L.sprint.rings[-1].pos), (r.pad as Vector3).distance_to(L.courier.finish.pos))
		var cams: Array = J.cams.map(func(c): return snappedf(_near(c.center(), line), 0.1))
		_row("map %-8s nearest job start to its course: %s %.0f m; its pad to a job course: %s %.0f m, to a job's finish %.0f m; cams %s" % [r.id, best[0], best[1], pad[0], pad[1], fin, cams])

func _reset() -> void:
	R._clear(); R.card = {}; J.run = {}; J.result = {}
	for id in J.pads: J.pads[id].armed = true
	await _wait(0.3)

func _city(phase: String) -> void:
	J._tp((R.pads.plaza.node as Node3D).global_position + Vector3(0, 0.1, 0), 0.0); await _wait(0.4)
	if R.run.is_empty(): R._start("plaza")
	if phase == "go": R.run.t = 0.02; await _wait(0.2)

func _start() -> void:
	for phase in ["count", "go"]:
		for id in ["sprint", "courier", "stamps"]:
			await _reset(); await _city(phase)
			var at: Vector3 = J.lay.stamps.plates[0] if id == "stamps" else J.pads[id].pos
			if phase == "count": R.pads.plaza.node.global_position = at      # (its own pad under him, or the 3-2-1 ends)
			for g in R.gates: g.pos = at + Vector3(0, 30, 0)                  # (within reach, or the run is off the course)
			J._tp(at + Vector3(0, 0.1, 0), 0.0); await _wait(0.4)
			if id == "stamps": Game.slam_landed.emit(false); await _wait(0.1)
			_check(not R.run.is_empty() and J.run.is_empty(), "%s stepped on in a City Run (%s): run going %s, job started %s" % [id, phase, not R.run.is_empty(), not J.run.is_empty()])
			R.pads.plaza.node.global_position = S.def("plaza").pad
	for id in ["plaza", "mast"]:
		await _reset()
		J.set_physics_process(false); J.run = { id = "stamps", phase = "go", t = 1.0, lit = 1, next = 0 }
		R.pads[id].armed = true
		J._tp((R.pads[id].node as Node3D).global_position + Vector3(0, 0.1, 0), 0.0); await _wait(0.5)
		_check(R.run.is_empty(), "the %s pad stepped on in a side job: run started %s" % [id, not R.run.is_empty()])
		J.run = {}; J.set_physics_process(true)

func _cards() -> void:
	await _reset()
	J._result("SCRAPLINE SPRINT: DONE!", "0:06.37", J.GREEN); await _wait(0.5)
	await _city("count"); await _wait(0.4)
	_check(float(J.result.get("t", 0.0)) <= 0.0, "job card left over a City Run's 3-2-1: %.1f s" % float(J.result.get("t", 0.0)))
	await _reset()
	R.card = { title = "PLAZA LAP: DONE!", sub = "0:10.30", col = J.GREEN, t = 3.6 }
	J._start("sprint"); J.set_physics_process(false); await _wait(0.6)
	_check(float(R.card.get("t", 0.0)) <= 0.0, "City Run card left over a job's 3-2-1: %.1f s" % float(R.card.get("t", 0.0)))
	J.run = {}; J.set_physics_process(true)
	await _reset(); await _city("go")
	J._result("SNOOP CAMS: DONE!", "All six cameras smashed", J.GREEN); await _wait(0.5)
	_check(float(J.result.get("t", 0.0)) <= 0.0, "snoop cams card over a running course: %.1f s" % float(J.result.get("t", 0.0)))
	R._off("OUT OF TIME"); await _wait(1.0)
	_check(float(J.result.get("t", 0.0)) <= 0.0 and float(R.card.get("t", 0.0)) > 0.0, "the run's own card is up alone")
	await _wait(3.2)
	_check(J.result.get("title", "") == "SNOOP CAMS: DONE!" and float(J.result.t) > 1.0, "then the snoop cams card: \"%s\"" % J.result.get("title", ""))
	await _wait(3.5)

func _talk() -> void:
	await _reset(); await _city("go")
	var B := load("res://scripts/level/roam245/roam245.gd")
	Game.player.global_position = Vector3(-150, 4, -150)
	_check(not B.trail_ok(), "a Ping in a City Run lays a trail elsewhere: %s" % B.trail_ok())
	J._tp((R.pads.plaza.node as Node3D).global_position, 0.0)
	_check(load("res://scripts/level/jobs496/jobs496.gd").hush(), "landmark chat waits for a City Run")
	Game.data.collected.erase("hint:job_cams")
	var T: Node = load("res://scripts/systems/teach.gd").inst
	J._near_lines(J.lay.cams.npc)
	var said: bool = Game.data.collected.get("hint:job_cams", false) or (T != null and T.queue.any(func(q): return q.key == "job_cams"))
	_check(not said, "Mabbet's introduction asked for on a run: %s" % said)
	Game.data.collected["hint:job_cams"] = true
	R._off("")
	await _wait(1.0)
	_check(load("res://scripts/level/jobs496/jobs496.gd").hush(), "and for 4 s after it")
	await _wait(4.0)
	_check(not load("res://scripts/level/jobs496/jobs496.gd").hush(), "then chat is free again")
