extends Node
## a672 dev probe: does the city's sound follow its lights? `--a672-probe=<tsv>` with --no-title --no-cutscenes --no-bots
## --no-capture --save=<x>. Parks Vesk in each area during the outage, then at the plaza while atmos501's recovery is run
## from 0 to 1 in 60 s, then in each area again with the city back; writes what the lights and the sound do each second and
## prints PASS / FAIL lines, then quits (exit 1 on a FAIL). About 3 minutes. With --auto-continue and a finished save: checks
## the full city is there at once and without events.
const F := preload("res://scripts/level/flake265/flake265.gd")
const P495 := preload("res://scripts/level/sound495/sound495_probe.gd")
const SPOTS := { "junkyard": "junkyard", "plaza": "plaza", "terrace": "terrace", "docks": "pier_a", "gardens": "gardens", "mast": "gallery", "yard": "arena" }
var rows: PackedStringArray = ["phase\tt\tarea\tlights_out\tlocal_dark\tlocal_full\tbed_db\thum_db\tplaza_bed_player_db\thum_player_db\tevents"]
var bad := 0
var A: Node
var N: Node

func _ready() -> void: _run.call_deferred()

func _check(ok: bool, s: String) -> void:
	print("[a672] %s %s" % ["PASS" if ok else "FAIL", s])
	if not ok: bad += 1

func _lights_out() -> float:
	var s := 0.0
	for w in A.get("_w"): s += float(w.out)
	return s

func _row(phase: String, area: String) -> void:
	var hum: AudioStreamPlayer = Snd.loops.get("city_loop")
	var bed: AudioStreamPlayer = Snd.director.beds.get("plaza")
	rows.append("%s\t%.1f\t%s\t%.0f\t%.2f\t%.2f\t%.1f\t%.1f\t%.1f\t%.1f\t%s" % [phase, N._t, area, _lights_out(), N.dark, N.full, N.bed_db(area), N.hum_db(),
		bed.volume_db if bed else -99.0, hum.volume_db if hum else -99.0, str(N.stats)])

func _park(area: String) -> bool:
	var L = Game.level
	var isl: String = SPOTS[area]
	var pl: Node3D = Game.player
	pl.process_mode = Node.PROCESS_MODE_DISABLED
	pl.global_position = P495._floor(L.islands[isl], float(L.heights.get(isl, 0.0))) + Vector3(0, 1.1, 0)
	if Game.cam and Game.cam.has_method("snap"): Game.cam.snap(pl)
	return await F.wait(self, 6.0)

func _run() -> void:
	if not await F.wait(self, 14.0): return
	A = Game.level.get_node_or_null("Atmos501"); N = Game.level.get_node_or_null("A672")
	_check(A != null and N != null, "both nodes are there")
	if bad > 0: get_tree().quit(1); return
	if A.get("_state") == "end":
		_check(N.full == 1.0 and N.dark == 0.0, "finished save: the full city at once (full %.2f dark %.2f)" % [N.full, N.dark])
		_check(N.stats.fail + N.stats.back + N.stats.crackle == 0, "finished save: no outage events")
		_done(); return
	var out_dark := {}
	for a in SPOTS:
		if not await _park(a): return
		_row("out", a)
		out_dark[a] = N.dark
	_check(_lights_out() > 50.0, "the lights are out (%.0f windows)" % _lights_out())
	_check(out_dark.values().min() > 0.1, "it is darker everywhere (%s)" % str(out_dark))
	_check(N.stats.fail == 3, "three districts were heard failing (%d, %d dropped)" % [N.stats.fail, N.stats.dropped])
	if not await _park("plaza"): return
	var d0: float = N.dark
	var hum0: float = N.hum_db()
	var drops := 0                       # the sound going the wrong way while the lights come back
	var last: float = N.hum_db()
	for s in 76:
		A.set("_force", minf(1.0, s / 60.0))
		if not await F.wait(self, 1.0): return
		_row("back", "plaza")
		if N.hum_db() < last - 0.05: drops += 1
		last = N.hum_db()
	_check(A.get("_state") == "end", "all the lights are back (%s)" % A.get("_state"))
	_check(d0 > 0.1 and N.dark == 0.0 and N.full == 1.0, "and the sound with them (dark %.2f -> %.2f, full %.2f)" % [d0, N.dark, N.full])
	_check(drops == 0, "the hum only rose on the way (%.1f -> %.1f dB, %d steps down)" % [hum0, N.hum_db(), drops])
	_check(N.stats.back + N.stats.dropped >= (A.get("_d") as Array).size() and N.stats.back > 0, "districts heard coming back: %s" % str(N.stats))
	for a in SPOTS:
		if not await _park(a): return
		_row("end", a)
	_done()

func _done() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a672-probe="):
			var f := FileAccess.open(a.substr(13), FileAccess.WRITE)
			if f: f.store_string("\n".join(rows) + "\n")
	print("[a672] ", "ALL PASS" if bad == 0 else "%d FAIL" % bad)
	get_tree().quit(0 if bad == 0 else 1)
