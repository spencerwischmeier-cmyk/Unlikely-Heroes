extends Node
## dodger498 logger (`--dodger498-log=<file>`): how Dodger keeps company in free roam, on City Runs and on rails, every frame after he has
## moved. By what Vesk is doing (cityrun | rail<its number> | swing | air | run | idle; "cityrun" is the running clock):
##   dist   mean m from Vesk's head; far4, far8: frames past 4 and 8 m; dmax the furthest
##   off    outside a 16:9 picture          big   over a quarter of its height     lens   nearer than 1.2 m to the lens
##   vesk   between the lens and Vesk       ring  over the middle of the City Run's next gate, or a rail ahead / a landing spot (dodger497.marks)
##   hid    in the picture but behind something solid
##   wall   his body in a collider          deco  in scenery without one (fly339's map)     thru  a frame's move went through a collider
##   pop    he was put somewhere else (over 3 m in a frame Vesk moved under 2 m)
## LINE rows: what was said, by whom and doing what. `--dodger498-trace` prints each spell of wall, deco, thru, pop, hid and far4. Dev only.
const P := preload("res://scripts/level/dodger497/dodger497.gd")
const Fix354 := preload("res://scripts/level/fix354/fix354.gd")
const R := 0.2
static func arg() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dodger498-log="): return a.substr(16)
	return ""

var t := 0.0
var fr := {}
var eps := {}
var lines: Array = []
var _run := {}
var _w := 0.0
var _lw := Vector3.INF
var _lv := Vector3.INF
var _skip := 0.0
var _act_now := ""
var trace := OS.get_cmdline_user_args().has("--dodger498-trace")
var launch := OS.get_cmdline_user_args().has("--dodger497-launch")
var _sq := PhysicsShapeQueryParameters3D.new()
var _rq := PhysicsRayQueryParameters3D.new()
var _city: Script = null

func _ready() -> void:
	process_priority = 1003
	var s := SphereShape3D.new(); s.radius = R
	_sq.shape = s; _sq.collision_mask = 1; _rq.collision_mask = 1
	const C := "res://scripts/level/roam496/roam496.gd"
	if ResourceLoader.exists(C): _city = load(C)
	Snd.line_started.connect(func(id, sp, tx): lines.append([snappedf(t, 0.1), _act_now, String(id), String(sp), String(tx)]))

func _city_run() -> Dictionary:
	if _city == null or _city.inst == null or not is_instance_valid(_city.inst): return {}
	var r: Dictionary = _city.inst.run
	return r if r.get("phase", "") == "go" else {}

func rail_no(pl: Node3D) -> int:
	for i in Game.level.rails.size(): if Game.level.rails[i].path == pl.rail.get("path"): return i
	return -1

func _act(pl: Node3D) -> String:
	if pl.riding == true: return "rail%d" % rail_no(pl)
	if pl.swing_hook != null: return "swing"
	if not _city_run().is_empty(): return "cityrun"
	if not pl.grounded: return "air"
	return "run" if Vector2(pl.velocity.x, pl.velocity.z).length() > 1.0 else "idle"

func _add(f: Dictionary, k: String, n := 1.0) -> void: f[k] = float(f.get(k, 0.0)) + n

func _process(dt: float) -> void:
	t += dt; _w += dt
	if _w > 10.0: _w = 0.0; write()
	var dg: Node = Game.main.get_node_or_null("Dodger") if Game.main else null
	var cam := get_viewport().get_camera_3d()
	var pl: Node3D = Game.player
	if dg == null or cam == null or pl == null: return
	if launch and t > 2.0 and dg.state != "follow" and dg.drone:
		if not Game.is_complete("dodger_launch"): Game.complete("dodger_launch")
		dg.state = "follow"
	if dg.state != "follow" or Game.input_locked or dg.life == null or not (dg.drone as Node3D).is_visible_in_tree(): _close([]); _lw = Vector3.INF; return
	var act := _act(pl); _act_now = act
	var v := pl.global_position; var w: Vector3 = dg.drone.global_position
	var head := v + Vector3(0, 1.55, 0)
	if _lv == Vector3.INF or v.distance_to(_lv) > 4.0: _skip = t + 1.5       # a probe's teleport or a respawn
	var lv := _lv; var lw := _lw; _lv = v; _lw = w
	if t < _skip and w.distance_to(head) > 2.5: _close([]); return
	if lw == Vector3.INF: return
	_skip = 0.0
	if not fr.has(act): fr[act] = {}
	var f: Dictionary = fr[act]
	var dist := w.distance_to(head)
	_add(f, "n"); _add(f, "dist", dist); f["dmax"] = maxf(float(f.get("dmax", 0.0)), dist)
	var on: Array = []
	if dist > 4.0: on.append("far4")
	if dist > 8.0: on.append("far8")
	var inv := cam.global_transform.affine_inverse()
	var ty := tan(deg_to_rad(cam.fov) * 0.5); var tx := ty * 16.0 / 9.0
	var l := inv * w; var z := -l.z
	var shown := z > 0.05 and absf(l.x) - 0.3 < tx * z and absf(l.y) - 0.3 < ty * z
	if z < 0.05 or absf(l.x) > tx * z or absf(l.y) > ty * z: on.append("off")
	if shown and w.distance_to(cam.global_position) < 1.2: on.append("lens")
	if shown and 0.3 / z / ty > 0.25: on.append("big")
	for y in [0.9, 1.5]:
		if P.covers(inv, w, [v + Vector3(0, y, 0), 0.1]) > 0.0: on.append("vesk"); break
	var ms: Array = P.marks(pl).duplicate()
	var cr := _city_run()
	if not cr.is_empty():
		var c: Array = _city.course(_city.def(cr.id))
		if int(cr.next) < c.size(): ms.append([c[int(cr.next)].pos, 0.8, "gate"])
	for m in ms:
		var ml := inv * (m[0] as Vector3)
		if -ml.z < 0.5 or absf(ml.x) > tx * -ml.z or absf(ml.y) > ty * -ml.z: continue
		_add(f, "ring_n")
		if P.covers(inv, w, m) > 0.0 and not "ring" in on: on.append("ring")
	var sp := pl.get_world_3d().direct_space_state
	var ex: Array[RID] = [(pl as CollisionObject3D).get_rid()]
	_rq.exclude = ex; _sq.exclude = ex
	if shown and not "off" in on:
		_rq.from = cam.global_position; _rq.to = w
		if not sp.intersect_ray(_rq).is_empty(): on.append("hid")
	_sq.transform = Transform3D(Basis(), w)
	var hit := sp.intersect_shape(_sq, 2)
	if not hit.is_empty(): on.append("wall")
	if Fix354.on() and Fix354._ready_map() and Fix354._taken(preload("res://scripts/level/fly339/fly339.gd").me, w): on.append("deco")
	if lw.distance_to(w) > 0.02:
		if lw.distance_to(w) > 3.0 and lv.distance_to(v) < 2.0: on.append("pop")
		else:
			_rq.from = lw; _rq.to = w
			if not sp.intersect_ray(_rq).is_empty(): on.append("thru")
	for k in on: _add(f, k)
	_close(on)
	for k in on:
		if not _run.has(k): _run[k] = [t, act, w, v, hit[0].collider.get_path() if k == "wall" else ""]

func _close(on: Array) -> void:
	for k in _run.keys():
		if k in on: continue
		var r: Array = _run[k]; _run.erase(k)
		var s: float = t - float(r[0]); var key: String = "%s %s" % [r[1], k]
		if not eps.has(key): eps[key] = [0, 0.0, 0.0]
		eps[key][0] += 1; eps[key][1] += s; eps[key][2] = maxf(eps[key][2], s)
		if trace and k in ["wall", "deco", "thru", "pop", "hid", "far4"]: print("[d498] %.2f %s %.2f s dodger %s vesk %s %s" % [r[0], key, s, (r[2] as Vector3).snapped(Vector3.ONE * 0.1), (r[3] as Vector3).snapped(Vector3.ONE * 0.1), str(r[4]).right(70)])

func write() -> void:
	var h := FileAccess.open(arg(), FileAccess.WRITE)
	if h: h.store_string(JSON.stringify({ t = t, frames = fr, eps = eps, lines = lines }))

func _exit_tree() -> void: _close([]); write()
