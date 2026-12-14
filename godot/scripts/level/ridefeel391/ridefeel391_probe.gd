extends Node
## ridefeel391 probe (`--ridefeel391-probe[=out]`, with --no-title --no-cutscenes --no-bots --no-capture --save=<scratch>):
## how level 1's rides start, run and stop, and how riding one looks. Rides: the level's movers (causeway slider, yard
## pallet, cargo lift, junkyard lookout, mast lift; level_skyharbor.moving_platform). Conveyors (belt295) and swings are out.
## `--ridefeel391-only=a,b` (mover names), `--ridefeel391-fps=N` (Engine.max_fps for part B; default 144),
## `--ridefeel391-cycles=N` (part A, default 2).
##
## A (motion): every mover powered from its first stop, each physics tick its body position -> speed, acceleration and
##   the change of acceleration in one tick (a "jolt": the push you feel jumps at once). Per mover: top speed, top
##   acceleration, its stops (speed under 2 cm/s for 0.1 s+) and how long each is held, and the acceleration jump at
##   each start and each stop. A ride that holds at a stop and then leaves is checked for a tell in the 0.8 s before it
##   moves (a Snd call near the deck: Snd.at/_play3 wrapped while the probe runs) .
## B (riding): Vesk stands on each deck for a whole cycle. In _process (render frames, physics interpolation on):
##   slide      how far he moved over the deck (physics, m)
##   rel_jit    frame-to-frame change of (drawn Vesk - drawn deck): he should sit still on it (cm, max and rms)
##   cam_jit    frame-to-frame change of (lens - drawn Vesk) beyond its smooth trend (cm, max and rms): bob/judder
##   cam_lag    the largest (lens - drawn Vesk) offset change from its value at rest (m): the camera trailing the ride
##   cam_jump   frames whose lens offset moved over 4 cm against the previous frame's trend
## C (`--ridefeel391-park`, runs only C): the Tow Line park (setpieces._park_lift(true)) fired with the cargo lift at
##   phases 0.12/0.25/0.40/0.60/0.75/0.90 of its cycle: largest speed change in one tick, top acceleration, time until it
##   rests at Pier C, where it rests.
## Prints "[ridefeel391]" rows, writes them to out, quits.
var out := "user://ridefeel391.txt"
var rows: PackedStringArray = []
var only: Array = []
var fps := 144
var cycles := 2
var L: Node
var P: CharacterBody3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ridefeel391-probe="): out = a.substr(20)
		elif a.begins_with("--ridefeel391-only="): only = Array(a.substr(19).split(","))
		elif a.begins_with("--ridefeel391-fps="): fps = int(a.substr(18))
		elif a.begins_with("--ridefeel391-cycles="): cycles = int(a.substr(21))
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[ridefeel391] ", s)

func _ticks(n: int) -> void:
	for k in n: await get_tree().physics_frame

static func name_of(m: Dictionary) -> String:
	return str(m.id) if str(m.id) != "" else "causeway_slider"

func _size(m: Dictionary) -> Vector3:
	for c in (m.body as Node).get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D: return ((c as CollisionShape3D).shape as BoxShape3D).size
	return Vector3(4, 0.6, 4)

func _movers() -> Array:
	var o := []
	for m in L.movers:
		if only.is_empty() or name_of(m) in only: o.append(m)
	return o

# ---------------------------------------------------------------- A: motion
var _samp := {}     # mover name -> Array of Vector3 (one per physics tick)
var _sampling := false
var _snd_log: Array = []   # {tick, pos}
var _lip_up := {}          # mover name -> lip energy / its first value, per tick
var _lip0 := {}

func _physics_process(_dt: float) -> void:
	if _sampling:
		for m in _movers():
			var n := name_of(m)
			if not _samp.has(n): _samp[n] = []
			_samp[n].append((m.body as Node3D).global_position)
			var lip: MeshInstance3D = m.get("lip")
			if lip and lip.material_override is StandardMaterial3D:
				if not _lip_up.has(n): _lip_up[n] = []; _lip0[n] = (lip.material_override as StandardMaterial3D).emission_energy_multiplier
				var en: float = (lip.material_override as StandardMaterial3D).emission_energy_multiplier
				_lip0[n] = minf(float(_lip0[n]), en)
				_lip_up[n].append(en)
	if _riding: _phys_tick += 1

func _motion() -> void:
	var hz := float(Engine.physics_ticks_per_second)
	var longest := 0.0
	for m in _movers():
		m.powered = true; m.t = 0.0
		(m.body as Node3D).position = m.a
		longest = maxf(longest, float(m.period) + 4.0)
	await _ticks(4)
	_samp.clear(); _lip_up.clear(); _lip0.clear(); _sampling = true; _snd_log.clear(); _tick0 = Engine.get_physics_frames()
	await _ticks(int(longest * cycles * hz))
	_sampling = false
	for m in _movers():
		var n := name_of(m)
		var ps: Array = _samp.get(n, [])
		if ps.size() < 10: continue
		var dt := 1.0 / hz
		var v: Array = []; var a: Array = []
		for i in range(1, ps.size()): v.append(((ps[i] as Vector3) - (ps[i - 1] as Vector3)) / dt)
		for i in range(1, v.size()): a.append(((v[i] as Vector3) - (v[i - 1] as Vector3)) / dt)
		var vmax := 0.0; var amax := 0.0; var jolt := 0.0
		for x in v: vmax = maxf(vmax, (x as Vector3).length())
		for x in a: amax = maxf(amax, (x as Vector3).length())
		var jolt_at := 0
		for i in range(1, a.size()):
			var dj: float = ((a[i] as Vector3) - (a[i - 1] as Vector3)).length()
			if dj > jolt: jolt = dj; jolt_at = i
		if OS.get_cmdline_user_args().has("--ridefeel391-trace"):
			for i in range(maxi(1, jolt_at - 4), mini(a.size(), jolt_at + 4)):
				print("   %s tick %d phase %.3f v %s a %s" % [n, i, fmod(float(i) / hz / float(m.period), 1.0), str(v[i]), str(a[i])])
		# stops: runs of speed < 0.02 for 0.1 s+
		var stops := []; var run0 := -1
		for i in v.size():
			var still: bool = (v[i] as Vector3).length() < 0.02
			if still and run0 < 0: run0 = i
			if (not still or i == v.size() - 1) and run0 >= 0:
				if i - run0 >= int(0.1 * hz): stops.append([run0, i])
				run0 = -1
		var st := []
		for s in stops:
			var i0: int = s[0]; var i1: int = s[1]
			# acceleration just before the stop and just after it leaves (the jump the rider feels)
			var a_in: float = (a[clampi(i0 - 2, 0, a.size() - 1)] as Vector3).length()
			var a_out: float = (a[clampi(i1 + 1, 0, a.size() - 1)] as Vector3).length()
			var tell := _tell_before(m, i1, int(0.8 * hz))
			if _lip_up.has(n):
				var best := 0.0
				for k in range(maxi(0, i1 - int(0.8 * hz)), mini(i1 + 1, (_lip_up[n] as Array).size())): best = maxf(best, float(_lip_up[n][k]) / maxf(float(_lip0[n]), 0.001))
				if best > 1.05: tell = "lip x%.2f" % best + ("" if tell == "none" else ", " + tell)
			st.append("hold %.2fs in %.1f out %.1f tell %s" % [float(i1 - i0) / hz, a_in, a_out, tell])
		_row("A %-16s period %.1f len %.1f  vmax %.2f amax %.2f jolt %.1f m/s3/tick  stops %d: %s" % [n, float(m.period), (m.b - m.a).length(), vmax, amax, jolt / dt, stops.size(), "; ".join(st)])

var _tick0 := 0
func _tell_before(m: Dictionary, i1: int, win: int) -> String:
	var t_leave := _tick0 + i1
	for e in _snd_log:
		if e.tick >= t_leave - win and e.tick <= t_leave + 2 and (e.pos as Vector3).distance_to((m.body as Node3D).global_position) < 30.0:
			return "%s %.2fs" % [e.name, float(t_leave - e.tick) / Engine.physics_ticks_per_second]
	return "none"

## Snd one-shots near movers (read from machsnd357's start log and Snd's own at() calls through a tap)
func note_sound(nm: String, pos: Vector3) -> void:
	if _sampling: _snd_log.append({"tick": Engine.get_physics_frames(), "pos": pos, "name": nm})

# ---------------------------------------------------------------- B: riding
var _riding := false
var _phys_tick := 0
var _fr: Array = []     # per render frame {vis, deck, lens, t}

func _process(_dt: float) -> void:
	if not _riding or _cur.is_empty(): return
	var cam := get_viewport().get_camera_3d()
	var deckmesh: Node3D = null
	for c in (_cur.body as Node).get_children():
		if c is MeshInstance3D: deckmesh = c; break
	var vis: Vector3 = P.model.global_position if P.get("model") and is_instance_valid(P.model) else P.get_global_transform_interpolated().origin
	_fr.append({"vis": vis, "deck": (deckmesh.global_position if deckmesh else (_cur.body as Node3D).get_global_transform_interpolated().origin),
		"lens": cam.global_position if cam else Vector3.ZERO, "ph": _phys_tick, "phys": P.global_position, "body": (_cur.body as Node3D).global_position})

var _cur := {}
func _ride(m: Dictionary) -> void:
	var n := name_of(m)
	m.powered = false; m.t = 0.0
	(m.body as Node3D).position = m.a
	await _ticks(3)
	P.velocity = Vector3.ZERO
	P.global_position = (m.body as Node3D).global_position + Vector3(0, _size(m).y * 0.5 + 0.05, 0)
	if P.has_method("reset_physics_interpolation"): P.reset_physics_interpolation()
	if P.cam and P.cam.has_method("snap"): P.cam.snap(P)
	await _ticks(150)
	_cur = m; _fr.clear(); _phys_tick = 0; _riding = true
	var p0: Vector3 = P.global_position - (m.body as Node3D).global_position
	m.powered = true
	var hz := float(Engine.physics_ticks_per_second)
	var secs := float(m.period) + 3.0
	var slide := 0.0; var fell := false
	for k in int(secs * hz):
		await get_tree().physics_frame
		var r: Vector3 = P.global_position - (m.body as Node3D).global_position
		slide = maxf(slide, Vector2(r.x - p0.x, r.z - p0.z).length())
		if r.y < -1.0 or r.y > 3.0: fell = true; break
	_riding = false
	if OS.get_cmdline_user_args().has("--ridefeel391-trace"): print("   %s body %s -> %s, vesk %s, t %.2f powered %s" % [n, str(p0), str((m.body as Node3D).global_position), str(P.global_position), float(m.t), str(m.powered)])
	m.powered = true
	# frame metrics
	var rel := []; var off := []
	for f in _fr:
		rel.append((f.vis as Vector3) - (f.deck as Vector3))
		off.append((f.lens as Vector3) - (f.vis as Vector3))
	var rel_max := 0.0; var rel_ss := 0.0; var rn := 0
	for i in range(1, rel.size()):
		var d: float = ((rel[i] as Vector3) - (rel[i - 1] as Vector3)).length(); rel_max = maxf(rel_max, d); rel_ss += d * d; rn += 1
	var cam_max := 0.0; var cam_ss := 0.0; var cn := 0; var jumps := 0
	for i in range(2, off.size()):
		# second difference: change against the previous frame's trend
		var dd: float = ((off[i] as Vector3) - 2.0 * (off[i - 1] as Vector3) + (off[i - 2] as Vector3)).length()
		cam_max = maxf(cam_max, dd); cam_ss += dd * dd; cn += 1
		if dd > 0.04: jumps += 1
	var lag := 0.0
	if not off.is_empty():
		for o in off: lag = maxf(lag, ((o as Vector3) - (off[0] as Vector3)).length())
	_row("B %-16s fps %d frames %d  slide %.3f m%s  rel_jit max %.1f rms %.2f cm  cam_jit max %.1f rms %.2f cm  cam_jump %d  cam_lag %.2f m" % [n, fps, _fr.size(), slide, " FELL" if fell else "",
		rel_max * 100.0, sqrt(rel_ss / maxf(rn, 1)) * 100.0, cam_max * 100.0, sqrt(cam_ss / maxf(cn, 1)) * 100.0, jumps, lag])
	_cur = {}

# ---------------------------------------------------------------- C: the Tow Line park
func _park() -> void:
	var sp: Node = null
	for n in get_tree().root.find_children("*", "", true, false):
		if n.has_method("_park_lift") and "lift_m" in n: sp = n; break
	if sp == null: _row("C no setpieces node"); return
	var m: Dictionary = sp.lift_m
	if m.is_empty(): _row("C no cargo lift"); return
	var hz := float(Engine.physics_ticks_per_second)
	for ph in [0.12, 0.25, 0.40, 0.60, 0.75, 0.90]:
		sp.parked = false
		m.powered = true; m.t = float(m.period) * ph
		await _ticks(30)
		var ps: Array = []
		sp._park_lift(true)
		for k in int(12.0 * hz):
			await get_tree().physics_frame
			ps.append((m.body as Node3D).position)
		var dvmax := 0.0; var amax := 0.0; var rest := -1.0
		var v_prev: Vector3 = (ps[1] - ps[0]) * hz
		for i in range(2, ps.size()):
			var v: Vector3 = (ps[i] - ps[i - 1]) * hz
			if (v - v_prev).length() > dvmax and OS.get_cmdline_user_args().has("--ridefeel391-trace"): print("   park dv %.2f at tick %d v %s prev %s" % [(v - v_prev).length(), i, str(v), str(v_prev)])
			dvmax = maxf(dvmax, (v - v_prev).length()); amax = maxf(amax, (v - v_prev).length() * hz)
			if rest < 0.0 and (ps[i] as Vector3).distance_to(m.a) < 0.01 and v.length() < 0.01: rest = float(i) / hz
			v_prev = v
		_row("C park at phase %.2f: top speed change in one tick %.2f m/s (accel %.1f m/s2), rests at Pier C after %.2f s, %.3f m off" % [ph, dvmax, amax, rest, (ps[ps.size() - 1] as Vector3).distance_to(m.a)])
		sp._park_lift(false)
		await _ticks(10)

# ---------------------------------------------------------------- run
func _run() -> void:
	while Game.player == null or Game.level == null or Game.main == null: await get_tree().physics_frame
	await _ticks(360)
	L = Game.level; P = Game.player
	Game.input_locked = false
	_row("ridefeel391 off=%s movers %d physics %d Hz" % [str(OS.get_cmdline_user_args().has("--no-ridefeel391")), L.movers.size(), Engine.physics_ticks_per_second])
	if OS.get_cmdline_user_args().has("--ridefeel391-park"):
		await _park()
		_row("done")
		var f0 := FileAccess.open(out, FileAccess.WRITE)
		if f0: f0.store_string("\n".join(rows) + "\n")
		get_tree().quit()
		return
	await _motion()
	Engine.max_fps = fps
	for m in _movers():
		await _ride(m)
	Engine.max_fps = 0
	_row("done")
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")
	get_tree().quit()
