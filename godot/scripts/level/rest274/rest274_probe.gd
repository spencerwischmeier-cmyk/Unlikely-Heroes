extends Node
## rest274 probe (`--rest274-probe[=<secs per spot>]`, default 90; with `--no-title --no-cutscenes --no-bots`; quits at the
## end). Vesk stands still at one story spot per area (and, with `--rest274-fights`, a fight is spawned by him at three of
## them, cleared, and then the same watch runs). While he stands there it samples, every 0.25 s, the world transform of
## every visible piece within R m (meshes, multimeshes, decals, bodies), skipping things that are meant to move
## (bots, citizens and their rigs, Vesk, Dodger, FX, particles, the camera). Per piece it keeps:
##   path    the distance its origin travelled, and the rotation it turned
##   dev     the farthest it got from where it started
##   creep   where it ended vs where it started (> CREEP m and more than half its farthest point: it drifted, not swung)
##   sink    it ended lower than it started by > SINK m
##   micro   it moved, but never more than MICRO m from its start (jitter, not a sway)
## Grouped per area and per owner (owner script / node name), with how many of the owner's nodes were processing
## (awake) at mid-watch. `--rest274-each` prints the moving pieces themselves.

const R := 45.0
const MICRO := 0.01
const CREEP := 0.02
const SINK := 0.02
const SETTLE := 8.0
const Spread := preload("res://scripts/level/layout/spread.gd")

var secs := 90.0
var _a := OS.get_cmdline_user_args()
var each := _a.has("--rest274-each")
var fights := _a.has("--rest274-fights")
var spots: Array = []         # [area, pos, fight]
var si := -1
var t := 0.0
var phase := ""
var watch: Array = []         # [node, start Transform3D, last Transform3D, path, turn, maxdev, owner]
var acc := 0.0
var results := {}             # area -> owner -> stats
var awake := {}               # area -> owner -> count
var _bots: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in _a: if a.begins_with("--rest274-probe="): secs = float(a.substr(16))
	await get_tree().create_timer(20.0).timeout          # the level settles, look passes run
	var zs: Array = Game.level.get("zones") if Game.level and Game.level.get("zones") != null else []
	var seen := {}
	if true:
		for z in zs:
			if not (z is Dictionary) or not z.has("rect"): continue
			var c: Vector2 = (z.rect as Rect2).get_center()
			var p := Vector3(c.x, float(z.get("y", 0.0)) + 0.3, c.y)
			var ar := Spread.group_at(p)
			if seen.has(ar): continue
			seen[ar] = true
			spots.append([ar, p, false])
	if fights:
		for s in spots.slice(0, 3): spots.append([s[0] + "+fight", s[1], true])
	print("[rest274] %d spots: %s" % [spots.size(), spots.map(func(s): return s[0])])
	_next()

func _next() -> void:
	si += 1
	if si >= spots.size(): _finish(); return
	var s: Array = spots[si]
	Game.player.global_position = s[1]; Game.player.velocity = Vector3.ZERO
	t = 0.0
	phase = "fight" if s[2] else "settle"
	if s[2]:
		_bots.clear()
		for i in 3:
			var b: Node3D = Game.main.spawn_bot("hornet" if i == 2 else "roller", s[1] + Vector3(randf_range(-7, 7), 0.5, randf_range(-7, 7)))
			if b: _bots.append(b)

func _process(dt: float) -> void:
	if spots.is_empty() or si < 0 or si >= spots.size(): return
	t += dt
	var s: Array = spots[si]
	if Game.player: Game.player.velocity = Vector3.ZERO
	if Game.player and Game.player.global_position.distance_to(s[1]) > 2.0 and phase != "fight": Game.player.global_position = s[1]
	match phase:
		"fight":
			if t > 25.0:
				for b in _bots: if is_instance_valid(b) and not b.get("dead") and b.has_method("die"): b.die(true)
				_bots.clear(); phase = "settle"; t = 0.0
				Game.player.global_position = s[1]
		"settle":
			if t > SETTLE: _start_watch(); phase = "watch"; t = 0.0
		"watch":
			acc += dt
			if acc >= 0.25: acc = 0.0; _sample()
			if t > secs * 0.5 and not awake.has(s[0]): _awake(s[0])
			if t > secs: _end_watch(s[0]); _next()

func _skip(n: Node) -> bool:
	if n.is_in_group("bots") or n.is_in_group("crowd") or n == Game.player: return true
	if n is Camera3D or n is GPUParticles3D or n is CPUParticles3D: return true
	var nm := String(n.name)
	if nm == "FX" or nm == "Crowd" or nm == "Dodger" or nm.begins_with("cit_") or String(n.scene_file_path).get_file().begins_with("cit_"): return true
	return false

func _owner(n: Node) -> String:
	# nearest scripted ancestor below the level, else the top node under the level and the parent's name
	var p := n.get_parent()
	var top := ""
	var depth := 0
	while p and p != Game.level and depth < 14:
		var sc: Script = p.get_script()
		if sc: return String(sc.resource_path).get_file().get_basename() + ">" + _nm(n)
		top = _nm(p)
		p = p.get_parent(); depth += 1
	return "%s>%s>%s" % [top, _nm(n.get_parent()), n.get_class()]

func _nm(n: Node) -> String:
	if n == null: return ""
	var s := String(n.name).rstrip("0123456789_")
	return s.replace("@", "") if s.begins_with("@") else s

func _start_watch() -> void:
	watch.clear()
	var c: Vector3 = Game.player.global_position
	var st: Array = [Game.level]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if _skip(n): continue
		for ch in n.get_children(): st.append(ch)
		if not (n is GeometryInstance3D or n is Decal or n is PhysicsBody3D): continue
		var n3 := n as Node3D
		if not n3.is_visible_in_tree(): continue
		var xf := n3.global_transform
		if xf.origin.distance_to(c) > R: continue
		watch.append([n3, xf, xf, 0.0, 0.0, 0.0, ""])

func _sample() -> void:
	for w in watch:
		var n: Node3D = w[0]
		if not is_instance_valid(n) or not n.is_inside_tree(): continue
		var xf := n.global_transform
		var last: Transform3D = w[2]
		w[3] += xf.origin.distance_to(last.origin)
		# basis change (columns, scale-normalised): an unchanged basis reads exactly 0; quaternion angles of scaled
		# bases came back as ~0.0007 noise on every sample
		var bd := 0.0
		for i in 3:
			var l0 := last.basis[i].length(); var l1 := xf.basis[i].length()
			if l0 > 1e-6 and l1 > 1e-6: bd += (last.basis[i] / l0).distance_to(xf.basis[i] / l1)
		if bd > 0.0003: w[4] += bd
		var dd := xf.origin.distance_to(last.origin)
		if dd < 0.0001: w[3] -= dd         # (and on an unchanged origin)
		w[5] = maxf(w[5], xf.origin.distance_to((w[1] as Transform3D).origin))
		w[2] = xf

func _end_watch(area: String) -> void:
	var r: Dictionary = results.get(area, {})
	for w in watch:
		var n: Node3D = w[0]
		if not is_instance_valid(n): continue
		var path: float = w[3]; var turn: float = w[4]
		if path < 0.0005 and turn < 0.002: continue
		var own := _owner(n)
		var e: Dictionary = r.get(own, { moving = 0, micro = 0, creep = 0, sink = 0, creep_m = 0.0, path = 0.0, maxdev = 0.0 })
		var start: Transform3D = w[1]; var end: Transform3D = w[2]
		var disp := end.origin.distance_to(start.origin)
		e.moving += 1
		e.path += path
		e.maxdev = maxf(e.maxdev, w[5])
		if w[5] < MICRO: e.micro += 1
		if disp > CREEP and disp > 0.5 * float(w[5]): e.creep += 1; e.creep_m += disp
		if end.origin.y < start.origin.y - SINK: e.sink += 1
		r[own] = e
		if each: print("[rest274]   %s %s path %.3f turn %.3f dev %.3f disp %.3f dy %.3f  [%s] mesh %s size %s at %s" % [area, String(n.get_path()).replace("/root/Main/Level/", ""), path, turn, w[5], disp, end.origin.y - start.origin.y, own, _mesh_name(n), _size(n), start.origin.snapped(Vector3.ONE * 0.1)])
	results[area] = r
	print("[rest274] %s: watched %d pieces for %.0f s, %d moved" % [area, watch.size(), secs, r.values().reduce(func(s, e): return s + e.moving, 0)])

func _awake(area: String) -> void:
	var c: Vector3 = Game.player.global_position
	var aw := {}
	var st: Array = [Game.level]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if _skip(n): continue
		for ch in n.get_children(): st.append(ch)
		if n.get_script() == null: continue
		if not (n.is_processing() or n.is_physics_processing()): continue
		if n is Node3D and (n as Node3D).global_position.distance_to(c) > R: continue
		var k := String((n.get_script() as Script).resource_path).get_file().get_basename()
		aw[k] = int(aw.get(k, 0)) + 1
	awake[area] = aw

func _finish() -> void:
	print("[rest274] RESULT area | owner | moving | micro (<1 cm) | creep (n, m) | sink | path m | max dev m | awake scripts of that owner")
	for area in results:
		var r: Dictionary = results[area]
		var ks := r.keys()
		ks.sort_custom(func(a, b): return r[a].moving > r[b].moving)
		var tot_m := 0; var tot_micro := 0; var tot_c := 0; var tot_s := 0; var tot_cm := 0.0
		for k in ks:
			var e: Dictionary = r[k]
			tot_m += e.moving; tot_micro += e.micro; tot_c += e.creep; tot_s += e.sink; tot_cm += e.creep_m
			var aw: Dictionary = awake.get(area, {})
			print("[rest274] RESULT %s | %s | %d | %d | %d, %.2f | %d | %.2f | %.3f | %d" % [area, k, e.moving, e.micro, e.creep, e.creep_m, e.sink, e.path, e.maxdev, int(aw.get(String(k).get_slice("/", 0), 0))])
		var aw_tot := 0
		for v in (awake.get(area, {}) as Dictionary).values(): aw_tot += v
		print("[rest274] AREA %s: moving %d, micro %d, creep %d (%.2f m), sink %d, awake scripted nodes %d" % [area, tot_m, tot_micro, tot_c, tot_cm, tot_s, aw_tot])
	for area in awake:
		var aw: Dictionary = awake[area]
		var ks := aw.keys(); ks.sort_custom(func(a, b): return aw[a] > aw[b])
		print("[rest274] AWAKE %s: %s" % [area, ", ".join(ks.slice(0, 15).map(func(k): return "%s %d" % [k, aw[k]]))])
	get_tree().quit()

func _mesh_name(n: Node) -> String:
	var m = n.get("mesh")
	if m == null and n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh: m = (n as MultiMeshInstance3D).multimesh.mesh
	if m == null: return "-"
	var r := m as Resource
	return r.resource_path.get_file() if r.resource_path != "" else (r.resource_name if r.resource_name != "" else r.get_class())

func _size(n: Node) -> String:
	if n is VisualInstance3D: return str(((n as VisualInstance3D).get_aabb().size * (n as Node3D).global_transform.basis.get_scale()).snapped(Vector3.ONE * 0.01))
	return "-"
