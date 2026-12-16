extends Node
## fix354 item 1 (beta pass 48, `--no-fix354` = off; PC only): a teal drop crate filled the camera for 5 frames in the Crane Bot fight.
## The magnet crates (group `magnet_crate`: the ones the boss drops in and drags about) are cam160's. Its rule (centre within 2.0 m of the lens,
## or 3.3 m and ahead) is right, but it stops at MAX_HID = 12 hidden MESHES in all, and a crate model is several meshes (box, braces, corner
## caps), so with two or three crates hidden near the lens the next one is simply not hidden. It also tests the crate's centre, and a
## crate is 1.6 m across, so a lens 1 m off its face but 2.1 m off its centre is let through; and a crate sliding at 13 m/s moves 0.2 m a
## frame. This node is cam160's missing piece, counted through lens_hide.gd like cam160 / cam146 / cam331 (a mesh comes back only when
## every hider has let go): a crate whose box, grown by 0.7 m plus the way it will move in the next 0.12 s, holds the lens (and any
## crate within 1.1 m of the lens box) is hidden with no cap, and stays hidden for 0.5 s after the lens is clear of the box grown 1.2 m.
## Nothing is allocated per frame: the crate list is rebuilt when the set of crates changes (checked every 0.25 s).
const LH := preload("res://scripts/level/cam146/lens_hide.gd")
const SIZE := 1.6
const GROW := 0.7
const KEEP := 1.2
const HOLD := 0.5
static var hides := 0                 # frames-independent count of crate hides (logger)
var _list: Array = []                 # { n: Node3D, ms: Array, hid: bool, hold: float, last: Vector3 }
var _sig := 0
var _st := 0.0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-fix354") and not preload("res://scripts/device.gd").phone()

func _ready() -> void:
	process_priority = 137            # after cam160 (134), cam187 (135), cam269 (136)

func _relist() -> void:
	# keep what is hidden now hidden over a relist
	var old := {}
	for e in _list: if e.hid: old[e.n] = e
	_list.clear()
	for n in get_tree().get_nodes_in_group("magnet_crate"):
		if not is_instance_valid(n) or not (n is Node3D) or bool(n.get("dead")): continue
		var ms: Array = []
		for m in (n as Node).find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).mesh != null: ms.append(m)
		if ms.is_empty(): continue
		var e := { n = n, ms = ms, hid = false, hold = 0.0, last = (n as Node3D).global_position }
		if old.has(n): e.hid = true; e.hold = old[n].hold; old.erase(n)
		_list.append(e)
	for e in old.values():              # a crate that is gone: give back what we took
		for m in e.ms: if is_instance_valid(m): LH.show(m)

func _process(dt: float) -> void:
	_st -= dt
	if _st <= 0.0:
		_st = 0.25
		var sig := 0
		for n in get_tree().get_nodes_in_group("magnet_crate"): sig = hash([sig, n.get_instance_id(), bool(n.get("dead"))])
		if sig != _sig: _sig = sig; _relist()
	if _list.is_empty(): return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var lens := cam.global_position
	var dti := maxf(dt, 0.001)
	for e in _list:
		var n = e.n
		if not is_instance_valid(n) or bool(n.get("dead")):
			if e.hid:
				for m in e.ms: if is_instance_valid(m): LH.show(m)
				e.hid = false
			continue
		var c: Vector3 = (n as Node3D).global_position + Vector3(0, SIZE * 0.5, 0)
		var vel: Vector3 = ((n as Node3D).global_position - (e.last as Vector3)) / dti
		e.last = (n as Node3D).global_position
		var box := AABB(c - Vector3.ONE * (SIZE * 0.5 + 0.1), Vector3.ONE * (SIZE + 0.2))
		var ahead := box.expand(c + vel.limit_length(14.0) * 0.12 + Vector3.ONE * 0.0)
		var bad := ahead.grow(GROW).has_point(lens) or box.grow(1.1).has_point(lens) and (c - lens).dot(-cam.global_transform.basis.z) > -0.3
		if not bad and not e.hid: bad = _covers(cam, lens, c)
		if e.hid:
			if bad or box.grow(KEEP).has_point(lens) or _c160(cam, lens, c): e.hold = HOLD     # (never let go while cam160 would hide it: no one-frame show between the two)
			else:
				e.hold -= dt
				if e.hold <= 0.0:
					for m in e.ms: if is_instance_valid(m): LH.show(m)
					e.hid = false
		elif bad:
			for m in e.ms: if is_instance_valid(m): LH.hide(m)
			e.hid = true; e.hold = HOLD; hides += 1

## cam160's own rule (its centre is at +0.8 m, as here): within 2.0 m of the lens, or 3.3 m and ahead
func _c160(cam: Camera3D, lens: Vector3, c: Vector3) -> bool:
	var d := c.distance_to(lens)
	return d < 2.0 or (d < 3.3 and (-cam.global_transform.basis.z).dot((c - lens) / maxf(d, 0.01)) > 0.3)

## the crate fills a third of the picture or more: ahead of the lens, nearer than Vesk, and its 1.0 m ball spans COVER of the width
const COVER := 0.28
func _covers(cam: Camera3D, lens: Vector3, c: Vector3) -> bool:
	var to := c - lens
	var d := to.length()
	if d > 4.2 or d < 0.05: return false
	var fwd := -cam.global_transform.basis.z
	var pl: Node3D = Game.player
	if pl != null and d > lens.distance_to(pl.global_position + Vector3(0, 1.0, 0)) - 0.3: return false     # behind Vesk
	var hf := 2.0 * atan(tan(deg_to_rad(cam.fov) * 0.5) * (get_viewport().get_visible_rect().size.aspect() if cam.keep_aspect == Camera3D.KEEP_HEIGHT else 1.0))
	var off := acos(clampf(fwd.dot(to / d), -1.0, 1.0))
	var span := 2.0 * asin(minf(1.0 / d, 0.99))
	return off < hf * 0.5 + span * 0.25 and span / hf > COVER

func _exit_tree() -> void:
	for e in _list:
		if e.hid:
			for m in e.ms: if is_instance_valid(m): LH.show(m)
