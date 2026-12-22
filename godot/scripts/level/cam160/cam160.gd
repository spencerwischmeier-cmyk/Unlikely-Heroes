extends Node
## cam160 (`--no-cam160` = off; `--cam160-log` prints what it hides; PC only): two loose-prop lens problems from beta pass 30.
## 1. Crane Bot arena: the magnet crates (group `magnet_crate`) are bodies cam146 only clears when the lens is within ~1.3 m or a sight
##    line is blocked, so a crate 2-3 m ahead of the lens (often glowing white / salmon while the magnet charges) still filled a third of
##    the picture. A crate whose centre is within 3.3 m of the lens and in front of it (or within 2.0 m anywhere) is taken off the render
##    layers (lens_hide.gd, counted with cam146 / fix142); the collider stays, so the cover still works. Back after 0.5 s once the lens
##    is more than 3.9 m away.
## 2. Docks: the frames with "a big red curve" and "a dark beam" across the lens were knocked react props (React44 / 71 / 73: a red can,
##    a pipe) - decoration with no collider, so cam146's physics tests never saw them. Any small react mesh whose box (grown 0.7 m) holds
##    the lens, and any mesh of those systems that is near and in the middle of the picture, is hidden the same way (at most 12 at once).
## Cost: a cached list (rebuilt every 2.5 s), one box test per cached mesh every other frame; nothing allocated per frame.

const Device := preload("res://scripts/device.gd")
const LH := preload("res://scripts/level/cam146/lens_hide.gd")
const P193 := preload("res://scripts/level/perf193/perf193.gd")
const P500 := preload("res://scripts/level/phase500/phase500.gd")   # phase500: the lists are made a slice a frame
const MAX_HID := 12
const HOLD := 0.5
const CRATE_NEAR := 3.3
const CRATE_FAR := 3.9
const REACT_SYS := ["React44", "React71", "React73"]

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-cam160") and not Device.phone()

var log_on := a("--cam160-log")
var hid: Dictionary = {}              # mesh instance id -> { m, hold, kind }
var stats := {crate_hides = 0, react_hides = 0}
var _st := 0.0
var _sig := 0
const C331 := preload("res://scripts/level/cam331/cam331.gd")
var _crates: Array = []               # { n: Node3D, ms: Array }
var _react: Array = []                # MeshInstance3D
var _seen: Dictionary = {}
var _rt := 0.0
var _job: P500.Props                # phase500: the next lists, in the making
var _now := false                   # (a new boss crate: list at once, as before)
var _f := 0

func _ready() -> void:
	if not on(): set_process(false); return
	process_priority = 134            # after cam146 / cam149

## both lists at once (phase500: the pieces below, which it otherwise takes a slice a frame)
func _refresh() -> void:
	var l := P500.Props.new()
	while not l.step(self): pass
	_crates.assign(l.crates); _react.assign(l.react)

func list_crates(to: Array) -> void:
	for n in get_tree().get_nodes_in_group("magnet_crate"):
		if not is_instance_valid(n) or not (n is Node3D) or bool(n.get("dead")): continue
		var ms: Array = []
		for m in (n as Node).find_children("*", "MeshInstance3D", true, false): ms.append(m)
		if not ms.is_empty(): to.append({ n = n, ms = ms })

func react_roots() -> Array:
	var L = Game.level
	if L == null: return []
	return REACT_SYS.map(func(nm): return L.get_node_or_null(nm)).filter(func(r): return r != null)

func list_react(n: Node, to: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null: to.append(n)
	for m in n.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).mesh != null: to.append(m)

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	_rt -= dt
	_st -= dt
	if C331.ON and _st <= 0.0:            # cam331: a crate the boss just dropped in is listed within 0.25 s, not up to 2.5 s later
		_st = 0.25
		var sig := 0
		for n in get_tree().get_nodes_in_group("magnet_crate"): sig = hash([sig, n.get_instance_id()])
		if sig != _sig: _sig = sig; _rt = 0.0; _now = true
	if _rt <= 0.0:
		_rt = P500.EVERY160 if P500.ON else 2.5
		if P500.ON and not _react.is_empty() and _now == false: _job = P500.Props.new()
		else: _refresh(); _job = null
		_now = false
	if _job != null and _job.step(self):
		if P500.CHECK: P500.check_props(self, _job)
		_crates.assign(_job.crates); _react.assign(_job.react); _job = null
	_f += 1
	if _f % 2 == 1 and hid.is_empty(): return
	var lens := cam.global_position
	if cam.get_parent() is SpringArm3D:
		var arm := cam.get_parent() as SpringArm3D
		lens = arm.global_transform * Vector3(0, 0, arm.spring_length)
	var fwd := -cam.global_transform.basis.z
	_seen.clear()
	for e in _crates:
		var n = e.n
		if not is_instance_valid(n) or bool(n.get("dead")): continue
		var c: Vector3 = (n as Node3D).global_position + Vector3(0, 0.8, 0)
		var d := c.distance_to(lens)
		var near: bool = d < 2.0 or (d < CRATE_NEAR and fwd.dot((c - lens) / maxf(d, 0.01)) > 0.3)
		var held: bool = d < CRATE_FAR and e.ms.size() > 0 and hid.has((e.ms[0] as Object).get_instance_id())
		if near or held:
			for m in e.ms: if is_instance_valid(m): _want(m, "crate", near)
	for m in (P193.near("cam160", _react, lens, 16.0) if P193.ON else _react):   # perf193: only the props near the lens
		if not is_instance_valid(m): continue
		var mi := m as MeshInstance3D
		if mi.layers == 0 and not hid.has(mi.get_instance_id()): continue
		if not mi.is_visible_in_tree() and not hid.has(mi.get_instance_id()): continue
		var bx: AABB = mi.global_transform * mi.get_aabb()
		if bx.size.length() > 3.5: continue
		var inside := bx.grow(0.7).has_point(lens)
		var ahead := false
		if not inside and bx.grow(1.3).has_point(lens):
			ahead = fwd.dot((bx.get_center() - lens).normalized()) > 0.5
		if inside or ahead or (hid.has(mi.get_instance_id()) and bx.grow(1.2).has_point(lens)):
			_want(mi, "react", inside or ahead)
	if hid.is_empty(): return
	var drop: Array = []
	for id in hid:
		if _seen.has(id): continue
		hid[id].hold -= dt
		if hid[id].hold <= 0.0 or not is_instance_valid(hid[id].m): drop.append(id)
	for id in drop:
		if is_instance_valid(hid[id].m): LH.show(hid[id].m)
		hid.erase(id)

func _want(m: MeshInstance3D, kind: String, start: bool) -> void:
	var id := m.get_instance_id()
	_seen[id] = true
	if hid.has(id):
		hid[id].hold = HOLD
		return
	if not start or hid.size() >= MAX_HID or m.layers == 0: return
	LH.hide(m)
	hid[id] = { m = m, hold = HOLD, kind = kind }
	if kind == "crate": stats.crate_hides += 1
	else: stats.react_hides += 1
	if log_on: print("[cam160] hides ", kind, " ", m.get_path())
