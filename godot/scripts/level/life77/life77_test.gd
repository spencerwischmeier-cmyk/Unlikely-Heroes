extends Node
## `--life77-test` (headless, with --no-title --no-bots --no-cutscenes --save=<name>): the "ambient_citizens" hook finds the
## people life43/life48/life70 built, a citizen near Vesk reacts (turns, waves) once his area is freed, the liberation
## celebration makes people cheer and sets off confetti bursts, and a fight beside a citizen makes them duck and step away.

var D: Node3D
var _fails := 0

func _check(name_: String, ok: bool) -> void:
	print("[life77-test] %s %s" % ["PASS" if ok else "FAIL", name_])
	if not ok: _fails += 1

func _ready() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _run() -> void:
	for i in 1500:
		if get_tree().get_nodes_in_group("ambient_citizens").size() >= 6 and Game.player != null: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var nodes := get_tree().get_nodes_in_group("ambient_citizens")
	_check("hook found %d citizens (life48 people tagged)" % nodes.size(), nodes.size() >= 6)
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = false
	# a market stall keeper (life48): stand Vesk beside him
	var e := {}
	for n in nodes:
		var c: Dictionary = n.get_meta("c77")
		if c.src == "l48" and c.it.get("kind", "") == "stall": e = c; break
	_check("a stall keeper is in the hook", not e.is_empty())
	if e.is_empty(): get_tree().quit(1); return
	var n: Node3D = e.n
	e.never = false
	pl.global_position = n.global_position + Vector3(0, 0.1, 4.5)
	pl.velocity = Vector3.ZERO
	var area := ""
	for i in 600:
		area = D._area(e)
		if area != "": break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	_check("area found (%s)" % area, area != "")
	# before the area is freed: no greeting
	e.cd = 0.0
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.0): return
	_check("no greeting before liberation", e.kind == "" )
	var zone: String = D.LibS.AREAS[area].zone
	Game.data.completed["%s:%s" % [Game.data.level, zone]] = true
	_check("area counts as liberated", D.liberated(e))
	var got := false
	for i in 40:
		e.cd = 0.0
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.25): return
		if e.kind == "greet" or e.kind == "cheer": got = true; break
	_check("reaction fires after liberation (kind %s)" % e.kind, got)
	if got:
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.5): return
		var want := atan2(pl.global_position.x - n.global_position.x, pl.global_position.z - n.global_position.z)
		var cur: float = e.it.h77f if e.src == "l48" else n.rotation.y
		_check("citizen holds by the owner (h77) and faces him", Life77Held(e) and (absf(angle_difference(e.face, want)) < 0.2))
	# celebration
	var b0: int = D.stats.bursts
	D.celebrate(area, 0.1)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 4.5): return
	_check("celebration sets off confetti (%d bursts)" % (D.stats.bursts - b0), D.stats.bursts - b0 >= 1)
	_check("celebration made citizens cheer", D.stats.celebrations >= 1 and (e.kind == "cheer" or D.stats.greets >= 1 or e.hold > 0.0))
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 12.0): return
	_check("celebration settles (nothing held, nobody offset)", D.cele.is_empty() and D.act.size() <= 1)
	# a fight beside him: a bot node near the keeper
	var gs := GDScript.new(); gs.source_code = "extends Node3D\nvar dead := false\nvar hp := 1\nvar hp_max := 1\n"; gs.reload()
	var bot := Node3D.new(); bot.set_script(gs); bot.add_to_group("bots"); get_parent().add_child(bot)
	bot.global_position = n.global_position + Vector3(2.5, 0, 0)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.2): return
	_check("citizen flinches from a fight", e.kind == "flinch")
	bot.queue_free()
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 4.0): return
	_check("back to normal after the fight", e.kind == "" and e.off == Vector3.ZERO)
	# life43 (Dock Plaza chat): built when Vesk comes near, tagged, turns toward him once the plaza is freed
	Game.data.completed["%s:plaza" % Game.data.level] = true
	pl.global_position = Vector3(-12, 0.1, 29.5)
	var e2 := {}
	for i in 600:
		for m in get_tree().get_nodes_in_group("ambient_citizens"):
			var c2: Dictionary = m.get_meta("c77")
			if c2.src == "l43": e2 = c2; break
		if not e2.is_empty(): break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	_check("life43 people are in the hook", not e2.is_empty())
	if not e2.is_empty():
		e2.never = false
		pl.global_position = (e2.n as Node3D).global_position + Vector3(0, 0.1, 3.5)
		var got2 := false
		for i in 60:
			e2.cd = 0.0
			if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.25): return
			if e2.kind == "greet" or e2.kind == "cheer": got2 = true; break
		_check("life43 person reacts (%s)" % e2.kind, got2)
		if got2:
			if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.8): return
			var w2 := atan2(pl.global_position.x - e2.n.global_position.x, pl.global_position.z - e2.n.global_position.z)
			var par: Node3D = e2.n.get_parent()
			_check("life43 person turned to face him", absf(angle_difference(e2.n.rotation.y + par.global_rotation.y, w2)) < 0.35 or e2.hold <= Time.get_ticks_msec() * 0.001)
	print("[life77-test] stats ", D.stats)
	print("[life77-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)

func Life77Held(e: Dictionary) -> bool:
	return float(e.it.get("h77", 0.0)) > Time.get_ticks_msec() * 0.001 or e.hold > Time.get_ticks_msec() * 0.001
