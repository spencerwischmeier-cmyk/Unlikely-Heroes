extends Node
## rest274 drift check (`--rest274-drift[=<game minutes>]`, default 10; with `--no-title --no-cutscenes --no-bots`; quits
## at the end; `--rest274-fights` adds a fight at the first three stops; `--rest274-each` lists every shifted piece).
## What should sit still and what is meant to loop can't be told apart from a short watch (a slow sign swing reads like a
## creep), so this one compares the WHOLE level across the session:
##   A   every piece's world transform 20 s after load (meshes, multimeshes, decals, labels, bodies; bots, citizens,
##       Vesk, Dodger, FX, particles and the camera skipped)
##   ... Vesk tours the six areas (holds still at each, `minutes` / 6 apiece, a short fight first at three of them)
##   B   at the end, three snapshots 0.5 s apart
## A piece that is still now (B = B2 = B3) but is not where it was at A has SHIFTED: it settled, crept, sank or never
## went home. A piece moving now is LOOPING (a sway, a fan, a lift, a bob; that is intended motion). Also counted:
## scripted nodes that process every frame while nothing under them moved between the B snapshots (AWAKE IDLE).

const Spread := preload("res://scripts/level/layout/spread.gd")
const Probe := preload("res://scripts/level/rest274/rest274_probe.gd")
const SHIFT := 0.01        # m
const TURN := 0.01         # basis column change (~0.6 deg)

var mins := 10.0
var _a := OS.get_cmdline_user_args()
var each := _a.has("--rest274-each")
var fights := _a.has("--rest274-fights")
var snap_a := {}           # id -> [node, Transform3D]
var stops: Array = []      # [area, pos]
var si := -1
var t := 0.0
var phase := "wait"
var _bots: Array = []
var _probe: Node          # (for its skip / owner helpers)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in _a: if a.begins_with("--rest274-drift="): mins = float(a.substr(16))
	_probe = Probe.new()
	await get_tree().create_timer(20.0).timeout
	var zs: Array = Game.level.get("zones") if Game.level and Game.level.get("zones") != null else []
	var seen := {}
	for z in zs:
		if not (z is Dictionary) or not z.has("rect"): continue
		var c: Vector2 = (z.rect as Rect2).get_center()
		var p := Vector3(c.x, float(z.get("y", 0.0)) + 0.3, c.y)
		var ar := Spread.group_at(p)
		if seen.has(ar): continue
		seen[ar] = true
		stops.append([ar, p])
	snap_a = _snap()
	print("[rest274d] snapshot A: %d pieces; touring %s for %.1f game min" % [snap_a.size(), stops.map(func(s): return s[0]), mins])
	_next()

func _snap() -> Dictionary:
	var out := {}
	var st: Array = [Game.level]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if _probe._skip(n): continue
		for ch in n.get_children(): st.append(ch)
		if not (n is GeometryInstance3D or n is Decal or n is PhysicsBody3D): continue
		var n3 := n as Node3D
		if not n3.is_visible_in_tree(): continue
		out[n3.get_instance_id()] = [n3, n3.global_transform]
	return out

func _next() -> void:
	si += 1
	t = 0.0
	if si >= stops.size(): phase = "end"; return
	var s: Array = stops[si]
	Game.player.global_position = s[1]; Game.player.velocity = Vector3.ZERO
	phase = "hold"
	if fights and si < 3:
		phase = "fight"
		_bots.clear()
		for i in 3:
			var b: Node3D = Game.main.spawn_bot("hornet" if i == 2 else "roller", s[1] + Vector3(randf_range(-7, 7), 0.5, randf_range(-7, 7)))
			if b: _bots.append(b)

var _b: Array = []
func _process(dt: float) -> void:
	if phase == "wait": return
	t += dt
	if phase == "fight":
		if t > 25.0:
			for b in _bots: if is_instance_valid(b) and not b.get("dead") and b.has_method("die"): b.die(true)
			_bots.clear(); phase = "hold"; t = 0.0
		return
	if Game.player: Game.player.velocity = Vector3.ZERO
	if phase == "hold":
		var s: Array = stops[si]
		if Game.player and Game.player.global_position.distance_to(s[1]) > 2.0: Game.player.global_position = s[1]
		if t > mins * 60.0 / maxf(1.0, stops.size()): _next()
		return
	if phase == "end":
		# B, B2, B3: 0.5 s apart
		if _b.size() < 3 and t >= 0.5 * _b.size():
			_b.append(_snap())
		if _b.size() == 3: phase = "done"; _report()

static func _bdiff(x: Basis, y: Basis) -> float:
	var d := 0.0
	for i in 3:
		var l0 := x[i].length(); var l1 := y[i].length()
		if l0 > 1e-6 and l1 > 1e-6: d += (x[i] / l0).distance_to(y[i] / l1)
		d += absf(l0 - l1)
	return d

func _report() -> void:
	var per := {}        # area -> {shifted, shift_m, sink, looping, still}
	var own := {}        # area|owner -> [n, m]
	var moving_ids := {}
	for id in _b[0]:
		var x0: Transform3D = _b[0][id][1]
		var mv := false
		for k in [1, 2]:
			if not (_b[k] as Dictionary).has(id): continue
			var xk: Transform3D = _b[k][id][1]
			if xk.origin.distance_to(x0.origin) > 0.0005 or _bdiff(x0.basis, xk.basis) > 0.0005: mv = true
		if mv: moving_ids[id] = true
	for id in snap_a:
		var n: Node3D = snap_a[id][0]
		var xa: Transform3D = snap_a[id][1]
		var area := Spread.group_at(xa.origin)
		var e: Dictionary = per.get(area, { pieces = 0, shifted = 0, shift_m = 0.0, sink = 0, looping = 0, gone = 0 })
		e.pieces += 1
		if not is_instance_valid(n) or not (_b[2] as Dictionary).has(id):
			e.gone += 1; per[area] = e; continue
		if moving_ids.has(id): e.looping += 1; per[area] = e; continue
		var xb: Transform3D = _b[2][id][1]
		var dp := xb.origin.distance_to(xa.origin)
		var db := _bdiff(xa.basis, xb.basis)
		if dp > SHIFT or db > TURN:
			e.shifted += 1; e.shift_m += dp
			var dy := xb.origin.y - xa.origin.y
			if dy < -0.02: e.sink += 1
			var o: String = _probe._owner(n)
			var key := area + " | " + o
			var oe: Array = own.get(key, [0, 0.0])
			oe[0] += 1; oe[1] += dp
			own[key] = oe
			if each: print("[rest274d]   %s %s moved %.3f m dy %.3f turn %.3f  [%s] %s size %s at %s" % [area, String(n.get_path()).replace("/root/Main/Level/", ""), dp, dy, db, o, _probe._mesh_name(n), _probe._size(n), xa.origin.snapped(Vector3.ONE * 0.1)])
		per[area] = e
	var keys := own.keys(); keys.sort()
	for k in keys: print("[rest274d] SHIFT %s | %d pieces, %.2f m" % [k, own[k][0], own[k][1]])
	for area in per:
		var e: Dictionary = per[area]
		print("[rest274d] AREA %s: pieces %d, shifted (still now, off their start) %d, %.2f m, sunk %d, looping now %d, gone %d" % [area, e.pieces, e.shifted, e.shift_m, e.sink, e.looping, e.gone])
	_awake_idle(moving_ids)
	get_tree().quit()

## scripted nodes that process every frame while nothing under them moved in the last second
func _awake_idle(moving_ids: Dictionary) -> void:
	var per := {}
	var st: Array = [Game.level]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if _probe._skip(n) or n == self: continue
		for ch in n.get_children(): st.append(ch)
		if n.get_script() == null or not (n.is_processing() or n.is_physics_processing()): continue
		var busy := false
		var q: Array = [n]
		var cnt := 0
		while not q.is_empty() and not busy and cnt < 4000:
			var m: Node = q.pop_back(); cnt += 1
			if moving_ids.has(m.get_instance_id()) or m is Light3D or m is Label3D or m is GPUParticles3D or m is AudioStreamPlayer3D: busy = true
			for ch in m.get_children(): q.append(ch)
		var area := Spread.group_at((n as Node3D).global_position) if n is Node3D else "level"
		var k := area + " | " + String((n.get_script() as Script).resource_path).get_file().get_basename() + (" (busy)" if busy else " (idle)")
		per[k] = int(per.get(k, 0)) + 1
	var keys := per.keys(); keys.sort()
	for k in keys: print("[rest274d] AWAKE %s %d" % [k, per[k]])
