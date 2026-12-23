extends Node
## o741 (2026-12-23, PC only, `--no-o741` = off): dust, ash and embers rest once the lens is too far off to see them.
## Census (o741_probe.gd): the gardens' ash (220 flakes) and motes (5 x 140), the boss stage's ember field (260) and the fires' embers are
## half of all the particles the graphics card steps and draws in level 1, and most of that time it draws them from another area: specks
## of 3 to 6 cm, kept until 140 m off, when Godot's own rule measures to the middle of a box up to 120 m long.
## Here the distance is to the nearest side of the space its specks really fill. From `fade` to `gone` m it thins out, then the renderer lets it be, which
## also stops the stepping (as when it is behind the camera). The distances come from o741_bench.gd: what they take away is a few
## one-pixel glints of a 1080p picture. Bigger puffs, flames and smoke are not touched.
## `--o741-log` prints the list and, every 10 s, how many rest.
const Device := preload("res://scripts/device.gd")
const LensHide := preload("res://scripts/level/cam146/lens_hide.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o741") and Device.tier() == "pc"
const KINDS := {               # what: [fade from, gone at] in metres to the box
	ash = [2.0, 8.0], mote = [22.0, 32.0], field = [50.0, 65.0], ember = [70.0, 90.0] }
const LATE := 6.0              # game seconds: vfx255 has grown the boxes and faded the edges by then
const A_FRAME := 8
const JUMP := 6.0              # m in one frame: a cut or a teleport, look at all of them at once

class E:
	var p: GPUParticles3D
	var box: AABB
	var a: float
	var b: float
	var rest := false
	var thin := 0.0

var list: Array[E] = []
var _t := 0.0
var _i := 0
var _cam := Vector3.INF
var _log := OS.get_cmdline_user_args().has("--o741-log")
var _next := 10.0
var _looking := false
var _found := false

func _ready() -> void:
	process_priority = 900            # after the camera has moved
	process_mode = Node.PROCESS_MODE_ALWAYS      # the camera can move while the game is paused

func _process(dt: float) -> void:
	_t += dt
	if not _found:
		if _t >= LATE and not _looking: _looking = true; _find()
		return
	if list.is_empty(): return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var c := cam.global_position
	var all := c.distance_squared_to(_cam) > JUMP * JUMP
	_cam = c
	for k in (list.size() if all else mini(A_FRAME, list.size())):
		_i = (_i + 1) % list.size()
		_look(list[_i], c)
	if _log and _t > _next:
		_next = _t + 10.0
		print("[o741] %d of %d rest" % [list.filter(func(e): return e.rest).size(), list.size()])

func _find() -> void:
	var L := get_parent()
	var g := L.get_node_or_null("GardenAir")
	if g: for p in g.get_children(): if p is GPUParticles3D: _take(p, "ash" if p.amount == 220 else "mote")
	var sparks: Material = preload("res://scripts/level/layout/chaos.gd")._smoke_mats.get("ember")
	var all = await preload("res://scripts/level/load501/load501.gd").all(L, "GPUParticles3D", self)      # (sliced over frames)
	if all == null: return
	for p in all:
		if not is_instance_valid(p) or not p.is_inside_tree(): continue
		if p.has_meta(&"o741_field"): _take(p, "field")
		elif sparks and p.draw_pass_1 and p.draw_pass_1.surface_get_material(0) == sparks: _take(p, "ember")
	_found = true
	if _log: print("[o741] %d emitters" % list.size())

func _take(p: GPUParticles3D, kind: String) -> void:
	var e := E.new(); e.p = p; e.a = KINDS[kind][0]; e.b = KINDS[kind][1]
	e.box = p.global_transform * _reach(p)
	list.append(e)
	if _log: print("[o741]  %s %s x%d box %s" % [kind, p.global_position.snapped(Vector3.ONE * 0.1), p.amount, e.box])

## the space the specks fill, from the emitter's own numbers (its visibility_aabb is grown by vfx255 to be safe for culling, up to 45 m too far)
static func _reach(p: GPUParticles3D) -> AABB:
	var pm := p.process_material as ParticleProcessMaterial
	if pm == null: return p.visibility_aabb
	var ext := pm.emission_box_extents if pm.emission_shape == ParticleProcessMaterial.EMISSION_SHAPE_BOX else Vector3.ONE * pm.emission_sphere_radius
	var d := pm.direction.normalized(); var a := deg_to_rad(minf(pm.spread, 180.0)); var run := pm.initial_velocity_max * p.lifetime
	var lo := -ext - Vector3.ONE; var hi := ext + Vector3.ONE             # (1 m for the swirl)
	for i in 3:
		var at := acos(clampf(d[i], -1.0, 1.0)); var fall := pm.gravity[i] * 0.5 * p.lifetime * p.lifetime
		hi[i] += maxf(0.0, cos(maxf(0.0, at - a)) * run + fall)          # the cone's farthest speck each way
		lo[i] += minf(0.0, cos(minf(PI, at + a)) * run + fall)
	return AABB(lo, hi - lo)

func _look(e: E, c: Vector3) -> void:
	if not is_instance_valid(e.p) or not e.p.is_inside_tree(): return
	var d := c.distance_to(c.clamp(e.box.position, e.box.end))
	var thin := snappedf(clampf((d - e.a) / (e.b - e.a), 0.0, 1.0), 0.05)
	if thin != e.thin: e.thin = thin; e.p.transparency = thin
	var rest := thin >= 1.0
	if rest == e.rest: return
	e.rest = rest
	if rest: LensHide.hide(e.p)
	else: LensHide.show(e.p)
