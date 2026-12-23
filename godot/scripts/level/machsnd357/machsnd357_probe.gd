extends Node
## machsnd357 census (`--machsnd357-probe[=out]`, with --no-title --no-cutscenes --no-bots --no-capture, `--fixed-fps 60`):
## every node in level 1 whose name reads as machinery (mach230's words + gates/doors/vents/trolleys/generators), plus the
## level's movers (lifts, cargo lift powered first) and turbines. Cell by cell (40 m) with Vesk parked in the cell, each
## candidate is sampled for 4 s at 20 Hz (120 Hz physics): how fast its fastest tracked point moves, and which 3D sounds are playing on it
## (a child player, or any playing player within its box radius + 3 m: Snd.at pool one-shots included), with Vesk kept 5 m away
## as it moves.
## Per moving machine: SILENT (moves, never heard), STILLHUM (its own loop plays as loud while it is stopped as while it moves),
## FLAT (its sound never follows its speed although the speed changes), OK. TWIN lines: two copies of one loop within 40 m
## playing within 50 ms of each other in the loop. `--machsnd357-only=word,word` limits candidates by name.
## Run with --no-audio308 (it parks loops by distance to the camera, which stays put while Vesk is moved).
## `--machsnd357-test`: PASS when no lift, fan, jib crane, trolley or forklift that moves is SILENT or STILLHUM, and no twins.
const MS := preload("res://scripts/level/machsnd357/machsnd357.gd")
const FL := preload("res://scripts/level/flake265/flake265.gd")
const WORDS := ["crane", "conveyor", "belt", "turbine", "blade", "rotor", "fan", "gear", "cog", "winch", "pulley", "lift",
	"hoist", "wheel", "propeller", "windmill", "pump", "piston", "spool", "reel", "drum", "flywheel", "jib", "boom",
	"vane", "dish", "antenna", "radar", "spinner", "sprocket", "crank", "engine", "motor", "elevator", "trolley", "gantry",
	"generator", "gate", "shutter", "vent", "press", "mover", "pallet", "platform"]
const SKIP := ["crowd", "bot", "enemy", "traffic", "dodger", "player", "citizen", "walker", "skycar", "ship", "craft", "flock",
	"bird", "cutscene", "pickup", "washer", "page", "sign", "label", "decal", "hud"]
const SAMPLES := 80
const EVERY := 6

var out := ""
var only: PackedStringArray = []
var rows: Array = []

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--machsnd357-probe="): out = a.substr(19)
		if a.begins_with("--machsnd357-only="): only = a.substr(18).split(",")
	_run.call_deferred()

func _hit(n: Node) -> String:
	var nm := String(n.name).to_lower()
	for s in SKIP: if nm.contains(s): return ""
	for w in WORDS:
		if nm.contains(w): return w
	return ""

func _skip_path(n: Node) -> bool:
	var p := n
	while p != null and p != Game.level:
		var nm := String(p.name).to_lower()
		for s in SKIP: if nm.contains(s): return true
		p = p.get_parent()
	return p == null

func _run() -> void:
	while Engine.get_physics_frames() < 16 * Engine.physics_ticks_per_second:      # past machsnd357's bind (12 s in)
		if not await FL.frame(self, true): return
	var L = Game.level
	if L.has_method("power"):
		for m in L.movers: if not m.powered: L.power(m.id)
	var cands: Array = []
	var seen := {}
	for m in L.get("movers") if L.get("movers") != null else []:
		_add(cands, seen, m.body, "lift:" + String(m.id))
	for t in L.get("turbines") if L.get("turbines") != null else []:
		_add(cands, seen, t.node, "turbine")
	var dl = L.get_node_or_null("DocksLook")
	if dl != null and "cranes" in dl:
		for c in dl.cranes: _add(cands, seen, c[0], "crane")
	for n in L.find_children("*", "Node3D", true, false):
		var w := _hit(n)
		if w == "" or _skip_path(n): continue
		var p := n.get_parent()
		var dup := false
		while p != null and p != L:
			if _hit(p) != "" or seen.has(p.get_instance_id()): dup = true; break
			p = p.get_parent()
		if dup: continue
		_add(cands, seen, n, w)
	if not only.is_empty():
		cands = cands.filter(func(c):
			for w in only: if String(c.kind).contains(w) or String(c.n.name).to_lower().contains(w): return true
			return false)
	_all = cands
	if OS.get_cmdline_user_args().has("--machsnd357-kids"):
		for c in cands:
			for q in (c.n as Node).find_children("*", "AudioStreamPlayer3D", true, false):
				var ap := q as AudioStreamPlayer3D
				print("[machsnd357] KID %s %s playing %s paused %s db %.1f stream %s" % [_path(c.n), q.name, ap.playing, ap.stream_paused, ap.volume_db, ap.stream.resource_path if ap.stream else "-"])
	print("[machsnd357] %d candidates" % cands.size())
	Game.player.set_physics_process(false)
	var all3: Array = []
	var k := 0
	for c in cands:
		k += 1
		if not is_instance_valid(c.n): continue
		var at: Vector3 = (c.n as Node3D).global_position
		Game.player.global_position = at + Vector3(5, 1, 0)
		_cam()
		for i in 120:
			if not await FL.frame(self, true): return
		all3 = get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false)   # fresh: loops are made on demand
		_prime(c)
		for s in SAMPLES:
			for i in EVERY:
				if not await FL.frame(self, true): return
			# Vesk keeps beside it (a rider on a lift, someone watching a trolley go by)
			if is_instance_valid(c.n): Game.player.global_position = (c.n as Node3D).global_position + Vector3(5, 1, 0)
			_cam()
			if OS.get_cmdline_user_args().has("--machsnd357-trace") and s % 20 == 0: print("[machsnd357] P %.2f %s at %s vesk %s cam %s" % [Engine.get_physics_frames() / float(Engine.physics_ticks_per_second), _path(c.n), (c.n as Node3D).global_position.snapped(Vector3.ONE * 0.1), Game.player.global_position.snapped(Vector3.ONE * 0.1), get_viewport().get_camera_3d().global_position.snapped(Vector3.ONE) if get_viewport().get_camera_3d() else "-"])
			_sample(c, all3, EVERY / float(Engine.physics_ticks_per_second))
			var nv := 0
			for q in all3: if is_instance_valid(q) and (q as AudioStreamPlayer3D).playing: nv += 1
			voices.append(nv)
		_twins([c], all3)
	_report()
	get_tree().quit(1 if _failed else 0)

## the listener (the camera) does not follow Vesk while his physics is off: put it behind him, as in play
func _cam() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null: cam.global_position = Game.player.global_position + Vector3(0, 2.5, 5.0)

func _add(cands: Array, seen: Dictionary, n: Node, kind: String) -> void:
	if n == null or not is_instance_valid(n) or not (n is Node3D) or seen.has(n.get_instance_id()): return
	seen[n.get_instance_id()] = true
	var pts: Array = [n]
	for c in n.find_children("*", "Node3D", true, false):
		if c is AudioStreamPlayer3D: continue
		pts.append(c)
		if pts.size() >= 16: break
	var r := 2.0
	for c in n.find_children("*", "VisualInstance3D", true, false):
		var bb: AABB = (c as Node3D).global_transform * (c as VisualInstance3D).get_aabb()
		r = maxf(r, bb.size.length() * 0.5)
		if r > 12.0: break
	cands.append({ n = n, kind = kind, pts = pts, r = minf(r, 12.0), prev = [], sp = [], snd = [], lv = [], own = [], names = {} })

func _p(c: Dictionary) -> Array:
	var a: Array = []
	for q in c.pts:
		if not is_instance_valid(q): continue
		var t: Transform3D = (q as Node3D).global_transform
		a.append(t.origin); a.append(t * Vector3(1, 0, 0)); a.append(t * Vector3(0, 0, 1))
	return a

func _prime(c: Dictionary) -> void:
	c.prev = _p(c)

func _sample(c: Dictionary, all3: Array, dt: float) -> void:
	if not is_instance_valid(c.n): return
	var cur := _p(c)
	var v := 0.0
	for i in mini(cur.size(), c.prev.size()):
		v = maxf(v, ((cur[i] as Vector3) - (c.prev[i] as Vector3)).length() / dt)
	c.prev = cur
	c.sp.append(v)
	var at: Vector3 = (c.n as Node3D).global_position
	var hear := ""
	var lv := -80.0
	var own_lv := -80.0
	for p in all3:
		if not is_instance_valid(p): continue
		var ap := p as AudioStreamPlayer3D
		# (a loop audio308 parked as out of range still counts: it plays when the listener comes near)
		if not (ap.playing or ap.stream_paused) or ap.volume_db < -45.0: continue
		var mine: bool = (c.n as Node).is_ancestor_of(ap) or ap.global_position.distance_to(at) < float(c.r) + 3.0
		if not mine: continue
		var nm: String = String(ap.get_meta("n", "")) if ap.has_meta("n") else (ap.stream.resource_path.get_file().get_basename() if ap.stream else "?")
		if nm == "": nm = ap.stream.resource_path.get_file().get_basename() if ap.stream else "?"
		if nm == "": nm = "loop_" + String(ap.name)   # a duplicated stream (director/snd257 loops) has no path
		if not _machine(nm): continue
		c.names[nm] = int(c.names.get(nm, 0)) + 1
		if ap.volume_db > lv: lv = ap.volume_db; hear = nm
		if (c.n as Node).is_ancestor_of(ap) and ap.stream != null and "loop" in ap.stream and ap.stream.loop: own_lv = maxf(own_lv, ap.volume_db)
	c.snd.append(hear)
	c.lv.append(lv)
	c.own.append(own_lv)

## only machine sounds count (gulls, splashes and voices near a crane are not the crane)
const MWORDS := ["crane", "lift", "winch", "motor", "whir", "fan", "turbine", "hum", "conveyor", "putt", "servo", "bar_", "crank",
	"clank", "gear", "trolley", "cableway", "generator", "dish", "unlock", "door", "machine", "engine", "rumble", "hiss", "vent",
	"rattle", "chain", "m357", "loop_"]
func _machine(nm: String) -> bool:
	for w in MWORDS: if nm.contains(w): return true
	return false

func _twins(arr: Array, all3: Array) -> void:
	var loops: Array = all3.filter(func(p): return is_instance_valid(p) and p.playing and p.stream != null \
		and p.stream.get_length() > 1.0 and ("loop" in p.stream and p.stream.loop))
	for i in loops.size():
		for j in range(i + 1, loops.size()):
			var a: AudioStreamPlayer3D = loops[i]; var b: AudioStreamPlayer3D = loops[j]
			if a.stream.resource_path == "" or a.stream.resource_path != b.stream.resource_path: continue
			if a.global_position.distance_to(b.global_position) > 40.0: continue
			var d := absf(a.get_playback_position() - b.get_playback_position())
			if d < 0.05:
				var row := "TWIN %s | %s %s ~ %s %s | %.0f m apart, %.0f ms in step" % [a.stream.resource_path.get_file(), a.get_parent().name,
					a.global_position.snapped(Vector3.ONE), b.get_parent().name, b.global_position.snapped(Vector3.ONE), a.global_position.distance_to(b.global_position), d * 1000.0]
				if not rows.has(row): rows.append(row)

var _failed := false
func _report() -> void:
	var lines: PackedStringArray = []
	var bad: PackedStringArray = []
	var counts := { SILENT = 0, STILLHUM = 0, FLAT = 0, OK = 0, still = 0 }
	var cands: Array = []
	# (cands were sampled cell by cell: gather them back from the closure-free rows list)
	for c in _all: cands.append(c)
	for c in cands:
		if not is_instance_valid(c.n) or (c.sp as Array).is_empty(): continue
		var sp: Array = c.sp
		var mx: float = sp.max()
		var mn: float = sp.min()
		var moving := 0; var mov_h := 0; var still_h := 0; var still := 0
		var lv_mov := []; var lv_still := []
		for i in sp.size():
			var m: bool = float(sp[i]) > 0.05
			var h: bool = String(c.snd[i]) != ""
			if m:
				moving += 1
				if h: mov_h += 1; lv_mov.append(c.lv[i] if float(c.own[i]) < -45.0 else c.own[i])
			else:
				still += 1
				# a hum while stopped: only the machine's own loop counts (a neighbour's hum or a stop clunk is fine)
				if float(c.own[i]) > -45.0: still_h += 1; lv_still.append(c.own[i])
		var area: String = Snd.director._locate((c.n as Node3D).global_position) if Snd.director else "?"
		var verdict := "still"
		if moving >= 8:      # a few frames of jump (a pose snap, a gate set in place) is not a machine running
			verdict = "OK"
			if mov_h == 0: verdict = "SILENT"
			elif still >= 4 and still_h * 2 > still and not lv_still.is_empty() and _avg(lv_still) > _avg(lv_mov) - 3.0: verdict = "STILLHUM"
			elif mx > 0.2 and mn < mx * 0.5 and not lv_mov.is_empty() and lv_mov.max() - lv_mov.min() < 0.5 and still_h > 0: verdict = "FLAT"
		counts[verdict] += 1
		var mk := String(c.kind)
		if (mk.begins_with("lift:") or MS.kind_of(String(c.n.name)) in ["fan", "crane", "trolley", "forklift"]) and verdict in ["SILENT", "STILLHUM"]:
			bad.append("%s %s" % [verdict, _path(c.n)])
		var nm: Array = (c.names as Dictionary).keys()
		lines.append("%-8s %-10s %-14s %-36s moving %2d/%d  speed %.2f-%.2f m/s  heard moving %d still %d  lv %s  sounds %s  @%s" % [
			verdict, area, String(c.kind).left(14), _path(c.n).left(36), moving, sp.size(), mn, mx, mov_h, still_h,
			("%.0f" % _avg(lv_mov)) if not lv_mov.is_empty() else "-", ",".join(nm), (c.n as Node3D).global_position.snapped(Vector3.ONE)])
	lines.sort()
	var summ := "[machsnd357] SUMMARY %s | moving machines %d: OK %d, SILENT %d, STILLHUM %d, FLAT %d | still %d | twins %d" % [
		"ON" if preload("res://scripts/level/machsnd357/machsnd357.gd").ON else "OFF",
		counts.OK + counts.SILENT + counts.STILLHUM + counts.FLAT, counts.OK, counts.SILENT, counts.STILLHUM, counts.FLAT, counts.still, rows.size()]
	summ += " | playing 3D voices mean %.1f max %d" % [_avg(voices), voices.max() if not voices.is_empty() else 0]
	print(summ)
	if OS.get_cmdline_user_args().has("--machsnd357-test"):
		if rows.size() > 0: bad.append("%d twins" % rows.size())
		_failed = not bad.is_empty()
		var res := "[machsnd357] TEST %s %s" % ["PASS" if bad.is_empty() else "FAIL", ", ".join(bad)]
		print(res); summ = res + "\n" + summ
	for l in lines: if not l.begins_with("still"): print("[machsnd357] " + l)
	for r in rows: print("[machsnd357] " + r)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string(summ + "\n" + "\n".join(lines) + "\n" + "\n".join(rows) + "\n")

var _all: Array = []
var voices: Array = []        # playing 3D players at each sample (all of them, not only machines)

func _avg(a: Array) -> float:
	var s := 0.0
	for x in a: s += float(x)
	return s / maxf(1.0, a.size())

func _path(n: Node) -> String:
	var s := []
	for i in 3:
		if n == null or n == Game.level: break
		s.push_front(String(n.name)); n = n.get_parent()
	return "/".join(s)
