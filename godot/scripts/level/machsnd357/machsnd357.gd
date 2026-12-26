extends Node
const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
## machsnd357 (H157, 2026-12-13): moving machines are heard. `--no-machsnd357` = off; `--machsnd357-log` prints each
## machine as it is bound and every start/stop. See /mnt/project-files/manager/machsnd357/report.md.
##
## The census (machsnd357_probe.gd) found 41 machines that move in level 1 and 35 of them silent while moving: the lifts
## (the cargo lift's "lift_move" loop ran at -20 dB with a 2.5 m unit, the same while it held at a stop as while it
## travelled), roof fans and vent-stack fans, the docks jib cranes between their reversal whirs, the Depot 7 crane, the
## yard gantry trolley, forklifts and a slewing dish.
## (Generators, turbines, the gondola and most dishes already had a loop on them: kept.)
## Each one now gets one loop of an existing sound that rides the moving part:
##  - level follows the part's measured speed (from up to 16 tracked points, so a rotor in a still housing counts) and it
##    stops when the part stops; pitch follows speed a little;
##  - stop-and-go machines (lifts, gantry, dishes) also get a start and a stop one-shot when they leave or arrive;
##  - every copy starts at a random point of its loop with its own small pitch offset, so twins never run in step;
##  - World bus, so they duck under voice like every other world sound (duck284/mix233);
##  - only machines within reach of the camera hold a playing loop (the rest are stopped, not paused), and only a
##    few machines are measured each frame.
## Lifts run on every tier: their old always-on loop is stopped and replaced by one that only plays while the lift
## moves near you (no start/stop one-shots there), so the phone plays no more voices than before. Everything else is PC
## only (phone unchanged).
## No new sounds.
const P501 := preload("res://scripts/level/perf501/perf501.gd")
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-machsnd357")
static var LOG := OS.get_cmdline_user_args().has("--machsnd357-log")
static var inst: Node = null
static var TRACE := OS.get_cmdline_user_args().has("--machsnd357-trace")

## kind: [sound, db at full speed, unit size, max distance, full speed (m/s of the fastest point), pitch low, pitch high,
##        start one-shot, stop one-shot, phone too]
const KINDS := {
	"lift":      ["lift_move", -9.0, 3.0, 18.0, 2.0, 0.85, 1.05, "hz_cargo_winch", "os_clank", true],
	"fan":       ["terrace_fan", -15.0, 2.0, 15.0, 4.0, 0.9, 1.05, "", "", false],
	"crane":     ["docks_crane_motor", -17.0, 5.0, 34.0, 0.7, 0.85, 1.0, "", "", false],
	"gantry":    ["docks_crane_motor", -14.0, 4.0, 30.0, 2.0, 0.9, 1.1, "a35_crane_strain", "os_clank", false],
	"trolley":   ["cableway_hum", -15.0, 3.0, 24.0, 3.0, 0.9, 1.15, "", "", false],
	"forklift":  ["s83_forklift_putt", -16.0, 2.5, 20.0, 3.0, 0.85, 1.1, "", "", false],
	"dish":      ["mast_dish_hum", -19.0, 2.0, 14.0, 0.25, 0.9, 1.05, "s83_bot_servo_1", "", false],
}
const MOVE := 0.06          # m/s: under this (as a share of full speed, for slow movers less) the machine counts as stopped
const HOLD := 0.8           # s still before a stop one-shot / moving before a start one-shot can fire again
const PER_FRAME := 4

var L: Node
var M: Array = []           # { n, kind, pts, prev, acc, v, on, still_t, mov_t, p, k }
var _i := 0
var _bound := false
var _t := 0.0
var stats := { starts = 0, stops = 0 }
var _phone := false         # phone: lifts only, and no start/stop one-shots (same or fewer voices than before)

func _ready() -> void:
	inst = self
	L = get_parent()

func _exit_tree() -> void:
	if inst == self: inst = null

func _process(dt: float) -> void:
	_t += dt
	if not _bound:
		# the level builds over its first ~10 s (boot299): bind once it is up, then once more for late pieces
		if _t > 12.0 and S427.ON and not Device.phone():      # spike427: the census walks the tree a slice a frame
			if not _walk(): return
			_bind(); _bound = true
		elif _t > 12.0:
			_bind(); _bound = true
		return
	if M.is_empty(): return
	# nearness from Vesk (the camera rides a few metres behind him; the reach below has 6 m of slack)
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl): return
	var cp := pl.global_position
	if not P501.ON:
		for e in M: e.acc += dt
	for j in mini(PER_FRAME, M.size()):
		_i = (_i + 1) % M.size()
		_tick(M[_i], cp)

func _tick(e: Dictionary, cp: Vector3) -> void:
	var n: Node3D = F1167.here(e.n)
	if not is_instance_valid(n) or not n.is_inside_tree():
		if e.p != null and is_instance_valid(e.p): (e.p as Node).queue_free()
		e.p = null; return
	var k: Array = KINDS[e.kind]
	if e.kind == "lift": _mute_old(n)
	var dt: float = _t - float(e.at) if P501.ON else float(e.acc)      # perf501
	e.acc = 0.0; e.at = _t
	if dt <= 0.0: return
	var cur := _pts(e)
	var v := 0.0
	for i in mini(cur.size(), (e.prev as Array).size()):
		v = maxf(v, ((cur[i] as Vector3) - (e.prev[i] as Vector3)).length() / dt)
	e.prev = cur
	if v > float(k[4]) * 6.0 + 20.0: v = float(e.v)          # a teleport (respawn, level shift): ignore the jump
	e.v = lerpf(float(e.v), v, clampf(dt * 8.0, 0.0, 1.0))
	var full: float = k[4]
	var moving: bool = float(e.v) > minf(MOVE, full * 0.25)
	var near := n.global_position.distance_to(cp) < float(k[3]) + 6.0
	# start / stop one-shots for stop-and-go machines
	if moving:
		e.mov_t += dt
		if not e.on and e.still_t > HOLD and near and String(k[7]) != "" and not _phone:
			Snd.at(k[7], n.global_position, float(k[1]) - 1.0, 0.06); stats.starts += 1
			if LOG: print("[machsnd357] START %s %s" % [e.kind, n.name])
		if e.mov_t > 0.15: e.on = true; e.still_t = 0.0
	else:
		e.still_t += dt
		if e.on and e.still_t > 0.12:
			if e.mov_t > HOLD and near and String(k[8]) != "" and not _phone:
				Snd.at(k[8], n.global_position, float(k[1]) - 3.0, 0.06); stats.stops += 1
				if LOG: print("[machsnd357] STOP %s %s" % [e.kind, n.name])
			e.on = false; e.mov_t = 0.0
	if TRACE: print("[machsnd357] T %.2f %s %s v %.2f on %s near %s p %s %s" % [_t, e.kind, n.name, e.v, e.on, near, e.p != null and is_instance_valid(e.p) and (e.p as AudioStreamPlayer3D).playing, (e.p as AudioStreamPlayer3D).volume_db if e.p != null and is_instance_valid(e.p) else 0.0])
	# the running loop
	var p: AudioStreamPlayer3D = e.p
	if not near or not e.on:
		if p != null and is_instance_valid(p) and preload("res://scripts/level/o737/o737.gd").on(p):     # o737
			var lv: float = Snd.fade_db(p, -60.0, dt * 90.0)
			if lv <= -59.5: p.stop()
		return
	if p == null or not is_instance_valid(p):
		p = _player(e, k)
		if p == null: return
	var u := clampf(float(e.v) / full, 0.08, 1.0)
	# a further 3 dB under talk: a steady drone masks speech more than the one-shots do (mix233/duck284)
	var want: float = float(k[1]) + 20.0 * log(u) / log(10.0) * 0.6 - 3.0 * float(Snd.duck)
	if not preload("res://scripts/level/o737/o737.gd").on(p):     # o737
		p.volume_db = -40.0
		p.play(randf() * maxf(p.stream.get_length() - 0.3, 0.0))
	Snd.fade_db(p, want, dt * 60.0)
	p.pitch_scale = lerpf(float(k[5]), float(k[6]), u) * float(e.pj)

func _player(e: Dictionary, k: Array) -> AudioStreamPlayer3D:
	if not Snd.has_sound(k[0]): return null
	var c: String = Snd.pick(k[0])
	if not Snd.streams.has(c): return null
	var s: AudioStream = Snd.stream(c).duplicate()
	if "loop" in s: s.loop = true
	var p := AudioStreamPlayer3D.new(); p.name = "M357Loop"; p.stream = s; p.bus = "World"; p.volume_db = -40.0
	p.unit_size = k[2]; p.max_distance = k[3]
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.attenuation_filter_cutoff_hz = 9000.0; p.attenuation_filter_db = -18.0
	p.set_meta("n", "m357_" + String(k[0]))
	(e.n as Node).add_child(p)
	if e.off != Vector3.ZERO: p.position = e.off
	e.p = p
	return p

func _pts(e: Dictionary) -> Array:
	var a: Array = []
	for q in e.pts:
		if not is_instance_valid(q): continue
		var t: Transform3D = (q as Node3D).global_transform
		a.append(t.origin); a.append(t * Vector3(1, 0, 0)); a.append(t * Vector3(0, 0, 1))
	return a

# ------------------------------------------------------------------ binding
const SKIP := ["crowd", "bot", "enemy", "traffic", "dodger", "player", "citizen", "walker", "skycar", "ship", "craft",
	"flock", "bird", "cutscene", "pickup", "sign", "label", "decal", "hud", "gate", "shutter", "door"]

## which kind a node is, from its name (top-most match wins; the turbines keep their own driven loop, gates and doors
## their own open/close sounds from hinge352/audio35)
static func kind_of(nm: String) -> String:
	nm = nm.to_lower()
	if nm.contains("forklift"): return "forklift"
	if nm.contains("vent_stack") or nm == "fan" or nm.begins_with("fan"): return "fan"
	if nm.contains("dish"): return "dish"
	if nm == "gantry": return "gantry"
	if nm.contains("trolley") or nm.begins_with("gondola"): return "trolley"
	if nm.contains("jib_crane") or nm == "dockcrane" or nm == "d_dock_crane": return "crane"
	return ""

func _skip(n: Node) -> bool:
	var p := n
	while p != null and p != L:
		var nm := String(p.name).to_lower()
		for s in SKIP: if nm.contains(s): return true
		p = p.get_parent()
	return p == null

func _bind() -> void:
	var seen := {}
	var phone := Device.phone()
	_phone = phone
	# lifts: the director's always-on SndLoop is stopped, ours plays while the lift moves
	for m in L.get("movers") if L.get("movers") != null else []:
		var b: Node3D = F1167.here(m.body)
		if b == null or not is_instance_valid(b): continue
		_mute_old(b)
		_add(b, "lift", seen, Vector3(0, -0.6, 0))
	if not phone:
		var loops: Array = []
		for q in (_w_aps() if _w_done else get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false)):
			var ap := q as AudioStreamPlayer3D
			if (ap.playing or ap.stream_paused) and ap.stream != null and "loop" in ap.stream and ap.stream.loop: loops.append(ap.global_position)
		# the three dockside cranes (docks_look.gd) share one mesh name, so only the first reads as "DockCrane"
		var dl := L.get_node_or_null("DocksLook")
		if dl != null and "cranes" in dl:
			for c in dl.cranes: if c[0] is Node3D and not _has_loop_near((c[0] as Node3D).global_position, loops): _add(c[0], "crane", seen, Vector3.ZERO)
		var _all := _w_cands() if _w_done else L.find_children("*", "Node3D", true, false)
		for n: Node in _all:
			var kd := kind_of(String(n.name))
			if kd == "" or _skip(n): continue
			var p := n.get_parent()
			var dup := false
			while p != null and p != L:
				if seen.has(p.get_instance_id()) or kind_of(String(p.name)) != "": dup = true; break
				p = p.get_parent()
			if dup: continue
			# a machine that already has its own loop on it or within 4 m (turbines, generators, the mast dishes) keeps it
			if not n.find_children("*", "AudioStreamPlayer3D", true, false).is_empty() or _has_loop_near(n.global_position, loops): continue
			_add(n, kd, seen, Vector3.ZERO)
	if LOG:
		var by := {}
		for e in M: by[e.kind] = int(by.get(e.kind, 0)) + 1
		print("[machsnd357] bound %d machines %s" % [M.size(), str(by)])
		for e in M: print("[machsnd357] BIND %s %s %s" % [e.kind, (e.n as Node).get_path(), (e.n as Node3D).global_position.snapped(Vector3.ONE)])

## spike427: what _bind searched for in one frame (every AudioStreamPlayer3D in the tree, every Node3D in the level),
## gathered by a walk over several frames instead, ~2.5 ms a frame, in the order find_children gives (pre-order).
## Only the level's Node3Ds with a machine name are kept (the rest fail kind_of() in _bind anyway); _bind then runs as
## before, in one frame, on these lists (a node gone meanwhile is skipped).
const S427 := preload("res://scripts/level/spike427/spike427.gd")
var _w_stack: Array = []      # [instance id, under L]
var _w_ap: Array = []         # instance ids
var _w_nd: Array = []         # instance ids
var _w_started := false
var _w_done := false
func _walk() -> bool:
	if not _w_started:
		_w_started = true
		var r := get_tree().root
		var ch := r.get_children()
		for k in range(ch.size() - 1, -1, -1): _w_stack.append([ch[k].get_instance_id(), ch[k] == L])
	var until := Time.get_ticks_usec() + S427.SLICE_US
	var n := 0
	while not _w_stack.is_empty():
		var e: Array = _w_stack.pop_back()
		var nd = instance_from_id(int(e[0]))
		if nd == null or not is_instance_valid(nd): continue
		var node: Node = nd
		var in_l: bool = e[1]
		if node is AudioStreamPlayer3D: _w_ap.append(e[0])
		if in_l and node != L and node is Node3D and kind_of(String(node.name)) != "": _w_nd.append(e[0])
		var ch := node.get_children()
		var sub: bool = in_l or node == L
		for k in range(ch.size() - 1, -1, -1): _w_stack.append([ch[k].get_instance_id(), sub])
		n += 1
		if n % 32 == 0 and Time.get_ticks_usec() >= until: return false
	_w_done = true
	if S427.CHECK:
		var a := get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false)
		var b := L.find_children("*", "Node3D", true, false).filter(func(x): return kind_of(String(x.name)) != "")
		var lp := func(q): return (q.playing or q.stream_paused) and q.stream != null and "loop" in q.stream and q.stream.loop
		var la := a.filter(lp); var lb := _w_aps().filter(lp)
		S427.check("machsnd357 looping players", la == lb, "%d vs %d (of %d / %d players)" % [lb.size(), la.size(), _w_ap.size(), a.size()])
		S427.check("machsnd357 machines", b == _w_cands(), "%d vs %d" % [_w_nd.size(), b.size()])
	return true

func _w_aps() -> Array:
	var out: Array = []
	for id in _w_ap:
		var q = instance_from_id(int(id))
		if q != null and is_instance_valid(q) and (q as Node).is_inside_tree(): out.append(q)
	return out

func _w_cands() -> Array:
	var out: Array = []
	for id in _w_nd:
		var q = instance_from_id(int(id))
		if q != null and is_instance_valid(q) and (q as Node).is_inside_tree() and L.is_ancestor_of(q): out.append(q)
	return out

## the director's always-on lift loop (attached, and re-made by snd257, on its own schedule): stopped and emptied, kept by
## name so the director does not attach a new one
func _mute_old(b: Node) -> void:
	var old := b.get_node_or_null("SndLoop") as AudioStreamPlayer3D
	if old != null and old.stream != null: old.stop(); old.stream = null

func _has_loop_near(at: Vector3, loops: Array) -> bool:
	for q in loops: if (q as Vector3).distance_to(at) < 4.0: return true
	return false

func _add(n: Node3D, kind: String, seen: Dictionary, off: Vector3) -> void:
	if seen.has(n.get_instance_id()): return
	# one machine, one loop: a vent stack's fan and its body are two named nodes in one spot
	for e in M:
		if e.kind == kind and (e.n as Node3D).global_position.distance_to(n.global_position) < 2.0: return
	seen[n.get_instance_id()] = true
	var pts: Array = [n]
	for c in n.find_children("*", "Node3D", true, false):
		if c is AudioStreamPlayer3D or c is CollisionShape3D: continue
		pts.append(c)
		if pts.size() >= 16: break
	var e := { n = n, kind = kind, pts = pts, prev = [], acc = 0.0, at = _t, v = 0.0, on = false, still_t = 9.0, mov_t = 0.0,
		p = null, off = off, pj = randf_range(0.96, 1.04) }
	e.prev = _pts(e)
	M.append(e)
