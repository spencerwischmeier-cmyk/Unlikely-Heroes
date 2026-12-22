extends Node
## way495 test (`--way495-test` with --no-title --no-cutscenes --story-from=docks, headless; the story must run, so no --no-bots): the LOST? card's Ping.
## Vesk has not got closer for 26 s and the card is up: a Ping must lay the trail (`--no-way495`: it lays none, the old bug).
## Then the plain case: not lost, a Ping still lays none. Then a find's worth of grace: the card gone 5 s ago.
## Also checks the marker keeps its switch, and drops the yard gate's beacon spot on its floor. Prints [way495-test] PASS/FAIL lines, quits.
const W := preload("res://scripts/level/way495/way495.gd")
var _gt := 0.0
var fails := 0

func _physics_process(dt: float) -> void: _gt += dt
func _ready() -> void: _run.call_deferred()

func _ok(name: String, good: bool, note: String) -> void:
	if not good: fails += 1
	print("[way495-test] %s %s (%s)" % ["PASS" if good else "FAIL", name, note])

func _ping(pg: Node) -> int:
	for m in pg.trail: m.visible = false
	pg.trail_n = 0; pg.charge = pg.MAX
	pg.try_ping()
	var t0 := _gt
	while not (pg.pend as Dictionary).is_empty() and _gt - t0 < 8.0:
		pg._poll_route(1.0 / 120.0)     # (its _process is held)
		await get_tree().physics_frame
	return pg.trail_n

func _run() -> void:
	while _gt < 12.0 or Game.input_locked: await get_tree().physics_frame
	var pg: Node = Game.main.get_node_or_null("DodgerPing")
	var wf: Node = Game.main.get_node_or_null("Wayfinding")
	var g: Node = load("res://scripts/level/ping273/ping273.gd").inst
	g.bake_now()
	pg.set_process(false); wf.set_process(false); wf.hud_latch = false; wf.stall_t = 0.0     # the clocks are set by hand
	pg.unlocked = true
	pg.stall_t = 5.0; pg.nudged = false
	var n: int = await _ping(pg)
	_ok("not lost: no trail", n == 0, "%d dots" % n)
	pg.stall_t = 26.0; pg.nudged = true
	n = await _ping(pg)
	_ok("LOST? card up: trail", n > 0, "%d dots" % n)
	pg.stall_t = 2.0; pg.nudged = false; W.card()
	n = await _ping(pg)
	_ok("just after the card: trail", n > 0, "%d dots" % n)
	W._card_at = -100.0; pg.stall_t = 12.0; pg.nudged = false; wf.hud_latch = true; wf.stall_t = 12.0
	n = await _ping(pg)
	_ok("lost marker up: trail", n > 0, "%d dots" % n)
	var y := W.stand(Vector3(20.0, 20.5, -50.6)).y
	_ok("dish rail beacon on its floor", absf(y - 20.0) < 0.15, "y %.2f" % y)
	var a := Vector3(0, 0, 0); var b := Vector3(20, 0, 0)
	var s1: Vector3 = W.pick([a, b], Vector3(9, 0, 0), a)
	var s2: Vector3 = W.pick([a, b], Vector3(11, 0, 0), b)
	var s3: Vector3 = W.pick([a, b], Vector3(14, 0, 0), b)
	var s4: Vector3 = W.pick([a], Vector3(14, 0, 0), a)
	_ok("marker does not hop between two switches", s1 == a and s2 == a and s3 == b and s4 == a, "%s %s %s %s" % [s1, s2, s3, s4])
	print("[way495-test] %s, %d failed" % ["ALL PASS" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails > 0 else 0)
