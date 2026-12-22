extends Node
## `--f713-probe` (dev, with --no-title --no-bots --no-cutscenes, headless --fixed-fps 60): for cam187 units with a key of their
## own, the lens is put behind each (FAR m off its broad side), looking at its middle, and held still for STAY frames. Counts how
## often cam187 lets it go and takes it again, and how often its pieces are really drawn again (other camera scripts hide
## crates too). `--f713-list` prints every unit, `--f713-kind=<start of the name>` takes only those.
const WAIT := 900                  # frames before it begins
const STAY := 130                  # frames per place
const FAR := [0.3, 1.0, 2.0]
const MOST := 40                   # units a kind
var _f := 0
var _cam: Camera3D
var _todo: Array = []              # [unit, m]
var _u: Dictionary = {}
var _m := 0.0
var _t := 0
var _was := false
var _drawn := false
var _hides := 0
var _back := 0                     # cam187 lets go, the lens still
var _seen := 0                     # drawn again after it was gone
var _gone := false
var _kinds := {}                   # kind -> [places, hidden by cam187, let go again, drawn again]
var _said := 0
var _all := OS.get_cmdline_user_args().has("--f713-list")

func _pieces(u: Dictionary) -> bool:
	for m in u.get("ms", []): if is_instance_valid(m) and m.is_visible_in_tree() and m.layers != 0: return true
	for e in u.get("mm", []): if is_instance_valid(e.n) and (e.n as MultiMeshInstance3D).multimesh.get_instance_transform(e.i).basis.get_scale().x > 0.01: return true
	return false

func _process(_dt: float) -> void:
	_f += 1
	if _f < WAIT: return
	var c := get_parent()
	if _cam == null: _begin(c)
	if _u.is_empty() or _t >= STAY:
		_close()
		if _todo.is_empty():
			print("[f713-probe] RESULT kind: places, hidden, let go with the lens still, drawn again: ", _kinds)
			get_tree().quit(); return
		_u = _todo[0][0]; _m = _todo[0][1]; _todo.pop_front()
		_t = 0; _was = false; _hides = 0; _back = 0; _seen = 0; _gone = false; _drawn = false
	if not _cam.current: _cam.make_current()
	var bx: AABB = _u.box
	var thin_x := bx.size.x < bx.size.z      # its broad side fills the picture
	var side := Vector3(1, 0, 0) if thin_x else Vector3(0, 0, 1)
	_cam.global_position = bx.get_center() + side * ((bx.size.x if thin_x else bx.size.z) * 0.5 + _m)
	_cam.look_at(bx.get_center(), Vector3.UP)
	_t += 1
	var now: bool = c.hid.has(_u.key)
	var drawn := _pieces(_u)
	if now and not _was: _hides += 1
	if _was and not now: _back += 1
	if not drawn: _gone = true
	elif _gone and not _drawn:
		_seen += 1; _said += 1
		if _said < 15: print("[f713-probe] %s drawn again at frame %d of %d, lens still, %.1f m off" % [_u.name, _t, STAY, _m])
	_was = now; _drawn = drawn

func _begin(c: Node) -> void:
	_cam = Camera3D.new(); _cam.fov = 75.0; _cam.top_level = true; add_child(_cam)
	var by := {}
	var got := {}
	var only := ""
	for q in OS.get_cmdline_user_args(): if q.begins_with("--f713-kind="): only = q.get_slice("=", 1)
	for u in c._units:
		if not u.has("key") or u.has("c495") or got.has(u.key) or (u.box as AABB).size == Vector3.ZERO: continue
		if not String(u.name).begins_with(only): continue
		got[u.key] = true
		var k := String(u.name).get_slice(":", 0)
		if not by.has(k): by[k] = []
		by[k].append(u)
	for k in by:
		var l: Array = by[k]
		print("[f713-probe] %s: %d units" % [k, l.size()])
		var n := mini(MOST, l.size())
		for i in n: _todo.append([l[i * l.size() / n], FAR[i % 3]])
		_kinds[k] = [0, 0, 0, 0]

func _close() -> void:
	if _u.is_empty(): return
	var k: Array = _kinds[String(_u.name).get_slice(":", 0)]
	k[0] += 1
	if _hides > 0: k[1] += 1
	if _back > 0: k[2] += 1
	if _seen > 0: k[3] += 1
	if _all: print("[f713-list] %s %s %.1f m: hidden %d let go %d drawn again %d" % [_u.name, (_u.box as AABB).size.snapped(Vector3.ONE * 0.1), _m, _hides, _back, _seen])
