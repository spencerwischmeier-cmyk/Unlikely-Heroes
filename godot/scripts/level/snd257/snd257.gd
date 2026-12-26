extends Node
## snd257 (2026-12-11): positional sound placement in level 1 (`--no-snd257` = off; `--snd257-log` prints each change;
## `--snd257-audit=out.tsv` is the dev audit, snd257_audit.gd). No new sounds and no new emitters: only where an existing emitter sits,
## its unit size, max distance, volume and whether it keeps running. The audit (every emitter against its visible source, and what the
## story route hears of it, through walls and from other levels) found:
##  - three wind turbines carried EIGHT stacked "turbine_loop" players (the director attaches one to every node whose name matches
##    *wind_turbine*, and the model's child nodes match too: 4 on the first turbine, 3 on the second, 1 on the third, all at one spot),
##    and they hummed at full volume while the turbines stood still. sky_zones.gd only drives the loop that sits directly on the
##    turbine node, so two turbines were never driven at all. Now: one loop per turbine, on the turbine node (so sky_zones drives it),
##    and a stalled turbine (breaker not thrown yet) idles at a faint low hum instead of running.
##  - the cargo lift's "lift_move" loop ran while the lift was still unpowered and standing still: silent until `power()`.
##  - the mast's one-shot pool (gust, crank, beacon) reached 110 m (heard from the plaza and the docks, 100+ m of route through the
##    mast's decks and other levels) and the dish hum 70 m: 48 m / 46 m, unit 6.
##  - the Crane Yard's welding crackle (10 m unit, 80 m) was one of the loudest things in the yard from 78 m away through the
##    crane-row walls: it is a pinpoint (unit 4, 34 m); the yard conveyor / smelter loops 40 -> 32 m.
##  - the docks crane motors (70 m, other decks of the harbour audible), the mast spire / antenna-farm hums, the harbour bed
##    (80 m) and the plaza's crowd bed (60 m) were trimmed to what the source size justifies; the 23 pier-edge water-lap beds sat at
##    0 dB over the harbour bed that already covers the same thing (-3 dB, 18 m); a vending machine's hum went through the wall
##    it stands flush to (12 m -> 9 m).
## Everything here only lowers reach or level, so the phone build is untouched in cost; it runs on PC and phone alike.

const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
const MIN_AFTER := 3.0
var L: Node
var log_on := OS.get_cmdline_user_args().has("--snd257-log")
var changes: Array = []
var _scan_t := MIN_AFTER
var _follow_t := 0.0
var _done := {}               # player instance id -> true
var _sky: Node
var _turb_fixed := false

func _ready() -> void:
	L = get_parent()

func _process(dt: float) -> void:
	_scan_t -= dt
	if S435.ON and _hw_state < 2 and _scan_t > 0.0: _host_walk()    # spike435: the hosts found before the first scan
	if _scan_t <= 0.0:
		_scan_t = 4.0
		_scan()
	_follow_t -= dt
	if _follow_t <= 0.0:
		_follow_t = 0.4
		_follow()

func _note(what: String, p, before: String, after: String) -> void:
	changes.append([what, before, after])
	if log_on: print("[snd257] %s %s -> %s" % [what, before, after])

## set unit / max distance / volume on a player (any of them can be left out with a negative number); logged
func _tune(p: AudioStreamPlayer3D, what: String, unit := -1.0, maxd := -1.0, db_add := 0.0) -> void:
	var b := "u%.1f md%.0f %.1fdB" % [p.unit_size, p.max_distance, p.volume_db]
	if unit > 0.0: p.unit_size = unit
	if maxd > 0.0: p.max_distance = maxd
	if db_add != 0.0: p.volume_db += db_add
	_note(what, p, b, "u%.1f md%.0f %.1fdB" % [p.unit_size, p.max_distance, p.volume_db])

func _scan() -> void:
	if L == null or not is_instance_valid(L): return
	_beds()
	_turbines()
	var root := get_tree().root
	# parent name -> rule per player (matched by what the player is: its unit size / max distance as built)
	for nm in ["PlazaLife", "DocksAnim", "YardLife", "AudioSpace", "MastFX"]:
		var host: Node = _host(root, nm)
		if host == null: continue
		for p in host.get_children():
			if not (p is AudioStreamPlayer3D) or _done.has(p.get_instance_id()): continue
			if _player(nm, p): _done[p.get_instance_id()] = true
	# the mast dish hum rides on the dish pivot
	var fx: Node = _host(root, "MastFX")
	if fx and fx.get("hum") != null and is_instance_valid(fx.hum) and not _done.has(fx.hum.get_instance_id()):
		_done[fx.hum.get_instance_id()] = true
		_tune(fx.hum, "mast dish hum", 6.0, 46.0)

## spike435: the first scan's five whole-tree searches (9-10 ms) done as one walk over the tree, a slice a frame,
## during the 3 s before it: each name's first match in find_child's order (pre-order) goes into _hosts, where the
## spike427 rule below keeps or drops it; a name the walk did not find is searched for as before
const S435 := preload("res://scripts/level/spike435/spike435.gd")
const HOSTS := ["PlazaLife", "DocksAnim", "YardLife", "AudioSpace", "MastFX"]
var _hw: RefCounted = null
var _hw_state := 0          # 0 not started, 1 walking, 2 done
var _hw_found := {}         # name -> instance id
func _host_walk() -> void:
	if not S427.ON: _hw_state = 2; return
	if _hw_state == 0: _hw = S435.Walk.new(get_tree().root); _hw_state = 1
	var visit := func(n: Node):
		var nm := String(n.name)
		if nm in HOSTS and not _hw_found.has(nm): _hw_found[nm] = n.get_instance_id()
	if not _hw.step(Time.get_ticks_usec() + S435.SLICE_US, visit): return
	_hw = null; _hw_state = 2
	for nm in _hw_found:
		if not _hosts.has(nm): _hosts[nm] = _hw_found[nm]
	if S435.CHECK:
		var bad := 0
		for nm in HOSTS:
			var f := get_tree().root.find_child(nm, true, false)
			if (f.get_instance_id() if f else 0) != int(_hw_found.get(nm, 0)): bad += 1
		S435.check("snd257 hosts", bad == 0, "%d of %d differ" % [bad, HOSTS.size()])

## spike427: a host found once is kept (by instance id) while it is still in the tree under that name; the whole-tree
## search runs only until it is found (the first match by name, as before)
const S427 := preload("res://scripts/level/spike427/spike427.gd")
var _hosts := {}       # name -> instance id
func _host(root: Node, nm: String) -> Node:
	if S427.ON and _hosts.has(nm):
		var h = instance_from_id(int(_hosts[nm]))
		if h != null and is_instance_valid(h) and (h as Node).is_inside_tree() and String((h as Node).name) == nm:
			if S427.CHECK: S427.check("snd257 host " + nm, root.find_child(nm, true, false) == h)
			return h
		_hosts.erase(nm)
	var f: Node = root.find_child(nm, true, false)
	if S427.ON and f != null: _hosts[nm] = f.get_instance_id()
	return f

func _near(a: float, b: float) -> bool: return absf(a - b) < 0.5

func _player(host: String, p: AudioStreamPlayer3D) -> bool:
	match host:
		"PlazaLife":
			if _near(p.unit_size, 18.0) and _near(p.max_distance, 60.0): _tune(p, "plaza crowd bed", 14.0, 46.0); return true
		"DocksAnim":
			if _near(p.unit_size, 20.0) and _near(p.max_distance, 80.0): _tune(p, "docks harbour bed", -1.0, 60.0); return true
		"YardLife":
			if _near(p.unit_size, 10.0) and _near(p.max_distance, 80.0): _tune(p, "yard weld crackle", 4.0, 34.0); return true
			if _near(p.unit_size, 6.0) and _near(p.max_distance, 40.0): _tune(p, "yard conveyor / smelter loop", -1.0, 32.0); return true
		"AudioSpace":
			if _near(p.unit_size, 10.0) and _near(p.max_distance, 70.0): _tune(p, "docks crane motor", 8.0, 52.0); return true
			if _near(p.unit_size, 10.0) and _near(p.max_distance, 60.0): _tune(p, "mast spire hum", 8.0, 46.0); return true
			if _near(p.unit_size, 6.0) and _near(p.max_distance, 45.0): _tune(p, "mast antenna-farm hum", -1.0, 38.0); return true
		"MastFX":
			if _near(p.unit_size, 10.0) and _near(p.max_distance, 110.0): _tune(p, "mast one-shot pool", 6.0, 48.0); return true
	return false

## the AmbientEmitters beds are records: edit them before a player is handed out (or the next time one is)
func _beds() -> void:
	var ae: Node = L.get_node_or_null("AmbientEmitters")
	if ae == null: return
	for b in ae.beds:
		if b.get("s257", false): continue
		var s: String = String(b.s[0])
		var done := true
		if s == "s50_water_lap":
			b.db -= 3.0; b.maxd = minf(b.maxd, 18.0); _note("pier-edge water lap bed", null, "0 dB md22", "-3 dB md18")
		elif s == "vending_hum":
			b.maxd = minf(b.maxd, 9.0); _note("vending machine hum", null, "md12", "md9")
		else: done = false
		if done: b["s257"] = true

## one turbine loop per turbine, on the turbine node; idle (breaker not thrown) = faint and slow
func _turbines() -> void:
	if _turb_fixed or not ("turbines" in L): return
	var tbs: Array = L.turbines
	if tbs.is_empty(): return
	_turb_fixed = true
	var removed := 0
	for t in tbs:
		var n: Node3D = t.node
		var loops: Array = n.find_children("SndLoop", "AudioStreamPlayer3D", true, false)
		if loops.is_empty(): continue
		var keep: AudioStreamPlayer3D = n.get_node_or_null("SndLoop")
		if keep == null:
			keep = loops[0]
			keep.reparent(n, true)
			keep.name = "SndLoop"
		for p in loops:
			if p == keep: continue
			p.stop(); p.queue_free(); removed += 1
	_note("turbine loops", null, "%d players on %d turbines" % [removed + tbs.size(), tbs.size()], "%d" % tbs.size())

func _follow() -> void:
	if L == null or not is_instance_valid(L): return
	# a stalled turbine (its breaker not thrown): the loop idles; sky_zones.gd drives it from the first spin-up on
	if _turb_fixed and "turbines" in L:
		if _sky == null or not is_instance_valid(_sky): _sky = Game.main.get_node_or_null("SkyZones") if Game.main else null
		var tb: Array = _sky.get("tb") if _sky != null and _sky.get("tb") != null else []
		for i in (L.turbines as Array).size():
			var state := "idle"
			if i < tb.size(): state = String(tb[i].state)
			var p: AudioStreamPlayer3D = (L.turbines[i].node as Node3D).get_node_or_null("SndLoop")
			if p == null or state != "idle": continue
			Snd.set_db(p, -24.0); p.pitch_scale = 0.55
	# a lift that is not powered yet does not move: no motor
	if "movers" in L:
		for m in L.movers:
			var b: Node = F1167.here(m.body)
			if b == null or not is_instance_valid(b): continue
			var p: AudioStreamPlayer3D = b.get_node_or_null("SndLoop")
			if p == null: continue
			if not m.powered: Snd.set_db(p, -60.0)
			elif p.volume_db < -50.0: p.volume_db = -20.0
