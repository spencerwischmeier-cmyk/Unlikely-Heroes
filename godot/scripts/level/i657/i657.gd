extends Node
## i657 (level 1, PC tier): the dust under Vesk's dashes, landings, slides and run starts fits what is DRAWN under his feet.
## `--no-i657` = off (phones: off). Report: /mnt/project-files/manager/i657/report.md.
## kick216 asked the footstep lookup, which goes by colliders and areas: on the new roofs, sacks, containers, crates, cloth and
## glass that gave the area's floor (wood dust off steel containers, metal dust off roof tiles). Here the drawn pieces are kept
## by place (i657_drawn.gd, built in small slices after the level is up) and named by their look (i657_kind.gd); a spot with no
## clear answer falls back to kick216's own rule. The footstep sounds are not changed.
## His own landing puff took the colour of the floor he had left; now it is the floor he comes down on.
## Hooks: kick216._surface() and _pre_step(). Dev: `--i657-log`, `--i657-probe`, `--i657-test`, `--i657-shots=<prefix>`.
const Device := preload("res://scripts/device.gd")
const I830 := preload("res://scripts/level/i830/i830.gd")
const I879 := preload("res://scripts/level/i879/i879.gd")
const I831 := preload("res://scripts/level/i831/i831.gd")
const D := preload("res://scripts/level/i657/i657_drawn.gd")
const S435 := preload("res://scripts/level/spike435/spike435.gd")
const READY_F := 460             # after the areas, the batcher and the look passes
const SLICE_US := 350

static var inst: Node = null
static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-i657") and not Device.phone()

var L: Node
var drawn := D.new()
var ready_ := false
var stats := { asked = 0, answered = 0, us = 0, worst = 0 }
var _frames := 0
var _walk: RefCounted = null
var _todo: Array = []
var _g: MultiMeshInstance3D = null      # the batch being listed
var _xs: Array = []
var _i := 0
var _joined: MeshInstance3D = null      # i831: the joined mesh being listed
var _at := Vector3.INF
var _kind := ""
var _t := -1

func _ready() -> void: inst = self; I879.ask()
func _exit_tree() -> void:
	if inst == self: inst = null
	if OS.get_cmdline_user_args().has("--i657-log"): print("[i657] ", stats, " pieces ", drawn.ids.size())

func _process(_dt: float) -> void:
	_frames += 1
	if _frames < READY_F: return
	var end := Time.get_ticks_usec() + SLICE_US
	if _frames == READY_F: _walk = S435.Walk.new(L)
	if _walk != null:
		if _walk.step(end, func(n: Node) -> void: if n is MeshInstance3D or n is MultiMeshInstance3D: _todo.append(n.get_instance_id())): _walk = null
		return
	while Time.get_ticks_usec() < end:
		if _i < _xs.size():
			if _joined != null:
				if is_instance_valid(_joined) and _joined.is_inside_tree(): drawn.joined(_joined, _xs[_i]); _i += 1
				else: _xs = []
				continue
			if not is_instance_valid(_g) or not _g.is_inside_tree(): _xs = []; continue
			drawn.copy_in(_g, _i, _xs[_i]); _i += 1; continue
		if _todo.is_empty(): I879.warm(); ready_ = true; _xs = []; set_process(false); return
		var n := instance_from_id(_todo.pop_back()) as Node
		if n == null or not n.is_inside_tree(): continue
		_joined = null
		if n is MeshInstance3D:
			drawn.add(n)
			if n.has_meta(I831.PARTS): _joined = n; _xs = n.get_meta(I831.PARTS); _i = 0; n.set_meta(I831.PARTS, [])      # (taken: only the mark stays)
		else:
			var t0 := Time.get_ticks_usec()
			_g = n; _xs = D.standable(_g); _i = 0
			if Time.get_ticks_usec() - t0 > 150: return          # the card had to be asked where the copies stand: enough for this frame

## the kind of ground drawn at his feet; "" = no opinion
static func at(p: Vector3) -> String:
	return inst._ask(p) if inst != null and inst.ready_ else ""

## where he touches down within the next two steps, or INF
static func landing(pl: CharacterBody3D) -> Vector3:
	var a := pl.global_position + Vector3(0, 0.4, 0)
	var h := pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + pl.velocity / 30.0 - Vector3(0, 0.45, 0), 1, [pl.get_rid()]))
	return h.position if not h.is_empty() and (h.normal as Vector3).y > 0.6 else Vector3.INF

func _ask(p: Vector3) -> String:
	var now := Time.get_ticks_msec()
	if p.distance_squared_to(_at) < 0.01 and now - _t < 1000: return _kind
	var t0 := Time.get_ticks_usec()
	var u := {kind = "metal"} if I830.on_grate(p) else drawn.boxed(p)
	_at = p; _t = now; _kind = "" if u.is_empty() else String(u.kind)
	t0 = Time.get_ticks_usec() - t0
	stats.asked += 1; stats.us += t0; stats.worst = maxi(stats.worst, t0)
	if _kind != "": stats.answered += 1
	return _kind
