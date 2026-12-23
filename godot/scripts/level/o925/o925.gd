extends Node
## o925 (`--no-o925` = off, `--o925-log`; PC only): lighter versions for the balls, rings and round posts the engine makes itself. o834b's late
## pass takes ArrayMeshes only, so every SphereMesh, CylinderMesh and TorusMesh was still drawn in full at any distance: about 156,000 triangles
## a view from 15 m on (rivets, buds, knobs, hoops, lamp posts), a third of what was left without a far version and not a bought model.
## Once o834b (or lod500) is through, each of these worth it is filled in again as the same object, one a frame: the shape as it was, and the
## same shape with fewer sides. How far a flat side lies inside the round is known exactly, so each version starts where that is half a pixel
## (1920 wide), and it is made a hair wider, so its flat sides and corners lie as far inside the old outline as outside it. A straight post's rings along its length bend nothing and go first, unless a shader moves its corners.
## A MultiMesh's versions are picked without its copies' own scale (o740), so a group whose shape got versions here takes that as lod_bias.
const Device := preload("res://scripts/device.gd")
const WORTH := 1000        # triangles x copies
const MIN_TRIS := 48
const LEAST := 8           # sides
const HALF := 2.0          # the engine changes over at one pixel: twice the error makes it half a pixel
const MAX_WAIT := 260.0    # s
var log_on := OS.get_cmdline_user_args().has("--o925-log")
var done := false
var stats := {shapes = 0, versions = 0, groups = 0, worst_ms = 0.0}
var _t := 0.0
var _step := 0             # 0 wait, 1 walk, 2 fill in, 3 the groups' scale
var _stack: Array[int] = []      # node ids: nodes may go between frames
var _use := {}             # shape id -> [triangles x copies, [node ids], a shader moves it]
var _todo: Array[int] = []
var _groups: Array[int] = []
var _moves := {}           # shader id -> it moves corners

static func wanted() -> bool: return not OS.get_cmdline_user_args().has("--no-o925") and Device.tier() == "pc" and not Device.lite()

func _process(dt: float) -> void:
	_t += dt
	var t0 := Time.get_ticks_usec()
	match _step:
		0:
			if _t < 30.0 or _t < MAX_WAIT and not _others_done(): return
			_stack = [get_parent().get_instance_id()]; _step = 1
		1:
			while not _stack.is_empty() and Time.get_ticks_usec() - t0 < 700: _look(instance_from_id(_stack.pop_back()) as Node)
			if _stack.is_empty():
				for id: int in _use: if _use[id][0] >= WORTH: _todo.append(id)
				_step = 2
		2:
			if _todo.is_empty(): _step = 3
			else: _fill(_todo.pop_back())
		3:
			if not _groups.is_empty(): _scale(instance_from_id(_groups.pop_back()) as MultiMeshInstance3D)
			else:
				done = true; _use.clear(); set_process(false)
				if log_on: print("[o925] done at %.1f s: %s" % [_t, stats])
	stats.worst_ms = maxf(stats.worst_ms, (Time.get_ticks_usec() - t0) / 1000.0)

func _others_done() -> bool:
	var late := get_parent().get_node_or_null(^"O834Late")
	if late: return late.done
	var l500 := get_parent().get_node_or_null(^"Lod500")
	return l500 == null or l500.done

func _look(n: Node) -> void:
	if n == null: return
	for c in n.get_children(): _stack.append(c.get_instance_id())
	var one := n as MeshInstance3D
	var mm := n as MultiMeshInstance3D
	var m: PrimitiveMesh = null; var k := 1
	if one: m = one.mesh as PrimitiveMesh
	elif mm and mm.multimesh:
		m = mm.multimesh.mesh as PrimitiveMesh
		k = mm.multimesh.visible_instance_count if mm.multimesh.visible_instance_count >= 0 else mm.multimesh.instance_count
	if m == null or not (m is SphereMesh or m is CylinderMesh or m is TorusMesh) or m.flip_faces: return
	if not _use.has(m.get_instance_id()): _use[m.get_instance_id()] = [0, [], false]
	var u: Array = _use[m.get_instance_id()]
	u[0] += _tris(m) * k; u[1].append(n.get_instance_id())
	var g := n as GeometryInstance3D
	var own: Material = g.material_override
	if own == null and one: own = one.get_surface_override_material(0)
	if _bends(own if own else m.material): u[2] = true

func _bends(m: Material) -> bool:
	while m:
		if m is BaseMaterial3D and (m as BaseMaterial3D).grow: return true
		var s: Shader = (m as ShaderMaterial).shader if m is ShaderMaterial else null
		if s:
			if not _moves.has(s.get_instance_id()): _moves[s.get_instance_id()] = s.code.contains("void vertex")
			if _moves[s.get_instance_id()]: return true
		m = m.next_pass
	return false

static func _tris(m: PrimitiveMesh) -> int:
	if m is SphereMesh: return 2 * (m as SphereMesh).radial_segments * ((m as SphereMesh).rings + 1)
	if m is TorusMesh: return 2 * (m as TorusMesh).rings * (m as TorusMesh).ring_segments
	var c := m as CylinderMesh
	return 2 * c.radial_segments * (c.rings + 1) + c.radial_segments * (int(c.cap_top) + int(c.cap_bottom))

## the same shape with fewer sides: [shape, how far it lies inside the round one at most], nearest first
static func versions(m: PrimitiveMesh, bends: bool) -> Array:
	var out: Array = []
	if m is CylinderMesh:
		var c := m as CylinderMesh; var r := maxf(c.top_radius, c.bottom_radius)
		if c.rings > 0 and not bends:
			var q := c.duplicate() as CylinderMesh; q.rings = 0; out.append([q, 0.0])
		for s in _fewer(c.radial_segments):
			var q := c.duplicate() as CylinderMesh; q.radial_segments = s
			q.top_radius *= _wider(c.radial_segments, s); q.bottom_radius *= _wider(c.radial_segments, s)
			if not bends: q.rings = 0
			out.append([q, _inside(r, s)])
	elif m is SphereMesh and not bends:
		var b := m as SphereMesh; var r := maxf(b.radius, b.height * (1.0 if b.is_hemisphere else 0.5))
		for s in _fewer(b.radial_segments):
			var q := b.duplicate() as SphereMesh; q.radial_segments = s
			q.radius *= _wider(b.radial_segments, s); q.height *= _wider(b.radial_segments, s)
			q.rings = mini(b.rings, maxi(2, ceili(s * (0.25 if b.is_hemisphere else 0.5)) - 1))
			out.append([q, _inside(r, s)])      # (its rings lie half a turn apart: as many steps as sides)
	elif m is TorusMesh and not bends:
		var o := m as TorusMesh; var r := maxf(o.outer_radius, o.inner_radius); var thick := absf(o.outer_radius - o.inner_radius) * 0.5
		for s in _fewer(o.rings):
			var q := o.duplicate() as TorusMesh; q.rings = s
			q.ring_segments = mini(o.ring_segments, maxi(4, roundi(PI / acos(clampf(1.0 - _inside(r, s) / thick, 0.0, 0.999)))))      # as true as the ring itself
			var mid := (o.outer_radius + o.inner_radius) * 0.5 * _wider(o.rings, s); var half := (o.outer_radius - o.inner_radius) * 0.5 * _wider(o.ring_segments, q.ring_segments)
			q.outer_radius = mid + half; q.inner_radius = mid - half
			out.append([q, _inside(r, s)])
	return out

static func _inside(r: float, sides: int) -> float: return r * (1.0 - cos(PI / sides))

## how much wider a round thing of `s` sides must be to lie on the outline of one with `was` sides on average
static func _wider(was: int, s: int) -> float: return (1.0 + cos(PI / was)) / (1.0 + cos(PI / s))

static func _fewer(sides: int) -> Array[int]:
	var out: Array[int] = []
	var s := sides
	while true:
		s = roundi(s * 0.67)
		if s < LEAST: break
		out.append(s)
	return out

func _fill(id: int) -> void:
	var m := instance_from_id(id) as PrimitiveMesh
	if m == null or _tris(m) < MIN_TRIS: return
	stats.shapes += 1
	var a := m.get_mesh_arrays(); var base: int = a[Mesh.ARRAY_VERTEX].size()
	var lods := {}; var last: int = a[Mesh.ARRAY_INDEX].size(); var at := 0.0
	for e: Array in versions(m, _use[id][2]):
		var b: Array = (e[0] as PrimitiveMesh).get_mesh_arrays()
		var ix: PackedInt32Array = b[Mesh.ARRAY_INDEX]
		if ix.size() > last * 0.8: continue
		last = ix.size(); at = maxf(at + 0.00001, e[1] * HALF)      # (each version needs a distance of its own)
		for i in ix.size(): ix[i] += base
		lods[at] = ix; base += b[Mesh.ARRAY_VERTEX].size()
		for c in a.size(): if a[c] != null and c != Mesh.ARRAY_INDEX: a[c].append_array(b[c])      # its corners go behind the others
	if lods.is_empty() or base > 65535: return
	var rid := m.get_rid()
	RenderingServer.mesh_clear(rid)
	RenderingServer.mesh_add_surface_from_arrays(rid, RenderingServer.PRIMITIVE_TRIANGLES, a, [], lods)
	if m.material: RenderingServer.mesh_surface_set_material(rid, 0, m.material.get_rid())
	stats.versions += 1
	for n: int in _use[id][1]: if instance_from_id(n) is MultiMeshInstance3D: _groups.append(n)

func _scale(g: MultiMeshInstance3D) -> void:
	if g == null or g.lod_bias != 1.0 or g.multimesh == null or g.multimesh.transform_format != MultiMesh.TRANSFORM_3D or g.multimesh.instance_count == 0: return
	var b := g.multimesh.buffer; var st := b.size() / g.multimesh.instance_count; var big := 0.0
	if st < 12: return      # (headless keeps no copies)
	for i in range(0, b.size(), st):
		for c in 3: big = maxf(big, b[i + c] * b[i + c] + b[i + 4 + c] * b[i + 4 + c] + b[i + 8 + c] * b[i + 8 + c])
	if big > 0.0: g.lod_bias = clampf(sqrt(big), 0.05, 40.0); stats.groups += 1
