extends Node
## g782 (`--no-g782` = off; PC only, Forward+): the Low preset beside High. Three faults:
##   EDGES  a soft shadow edge is a pattern of dots that only TAA (or FSR 2) blends away. Low runs FXAA, so the dots stayed on
##          every shadow edge. Without a temporal pass the edge is drawn narrow, and Low takes one plain sample (cheaper than before).
##   SMALL  the pots, buckets and small barrels of React44/71/73 (0.25-0.4 m) never cast a shadow, on any preset: shadow253 and
##          g639 start at 0.4 m. Contact shadows (AO) hide it on Medium and up; on Low they float. They cast now while the
##          camera is within NEAR m, which is at most some 75 more draws in the plaza, and none far from it.
##   RIBS   Low swaps to simpler models at four times High's error, so a container lost its ribs and forklift pockets from some 6 m
##          on. The containers (one shared mesh) keep their own version RIBS times as far there; everything else stays as it was.
const Device := preload("res://scripts/device.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
const OWNERS := ["React44", "React71", "React73"]
const LOW := 0.25               # m, height; from 0.4 it is g639's
const HIGH := 0.4
const WIDE := 0.2
const NEAR := 30.0
const HYST := 3.0
const RIBS := 2.5
const ON := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
static var _off := OS.get_cmdline_user_args().has("--no-g782")

var _ids := PackedInt64Array()   # instance ids: the props come and go
var _on := PackedByteArray()
var _at := 0
var _cont := PackedInt64Array()  # the containers' instance ids
static var _low := false
static var inst: Node = null

## pc_settings.gd, whenever the graphics rows are applied
static func edges(s: Dictionary, sun: DirectionalLight3D) -> void:
	if _off: return
	var blended := int(s.aa) == 5 or int(s.upscaler) == 2
	sun.shadow_blur = 1.5 if blended else 0.6
	_low = int(s.lod) == 0
	if is_instance_valid(inst): inst._ribs()
	if not blended and int(s.shadows) == 0: RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)

static func wanted() -> bool:
	if _off: return false
	if OS.get_cmdline_user_args().has("--g782-force"): return true
	return Device.tier() == "pc" and not Device.lite() and RenderingServer.get_current_rendering_method() == "forward_plus"

func _ready() -> void:
	set_process(false)
	if not await F.wait(self, 7.0): return      # after g639 (3.5 s) and pop222's copies (5 s)
	var L := get_parent()
	var box: Mesh = preload("res://scripts/level/sharp182/container_mesh.gd").get_mesh()
	var t0 := Time.get_ticks_usec()
	for part in L.get_children():      # a piece of the level at a time: about 1 ms a frame
		if not is_instance_valid(part): continue
		for g: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			if g.mesh == box: _cont.append(g.get_instance_id())
		if Time.get_ticks_usec() - t0 < 1000: continue
		if not await F.frame(self): return
		t0 = Time.get_ticks_usec()
	inst = self
	_ribs()
	for o: String in OWNERS:
		var root := L.get_node_or_null(o)
		if root == null: continue
		for g: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if g.cast_shadow == OFF and _small(g): _ids.append(g.get_instance_id())
	_on.resize(_ids.size())
	if OS.get_cmdline_user_args().has("--g782-log"): print("[g782] %d small props can cast, %d containers, Low %s" % [_ids.size(), _cont.size(), _low])
	set_process(true)

func _exit_tree() -> void:
	if inst == self: inst = null

func _ribs() -> void:
	for id in _cont:
		var g := instance_from_id(id) as MeshInstance3D
		if g: g.lod_bias = RIBS if _low else 1.0

static func _small(g: MeshInstance3D) -> bool:
	if g.mesh == null: return false
	for k in g.get_children(): if k is GeometryInstance3D and (k as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return false
	var b := (g.global_transform * g.mesh.get_aabb()).size
	var s := [b.x, b.y, b.z]; s.sort()
	return b.y >= LOW and b.y < HIGH and s[1] >= WIDE and preload("res://scripts/level/g639/g639.gd")._solid(g, g.mesh)

## a sixteenth of the list a frame
func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var c := cam.global_position
	_at = (_at + 1) % 16
	for i in range(_at, _ids.size(), 16):
		var g := instance_from_id(_ids[i]) as MeshInstance3D
		if g == null or not g.is_inside_tree(): continue
		var near := g.global_position.distance_squared_to(c) < (NEAR + (HYST if _on[i] else 0.0)) ** 2
		if near == (_on[i] == 1): continue
		_on[i] = 1 if near else 0
		g.cast_shadow = ON if near else OFF
