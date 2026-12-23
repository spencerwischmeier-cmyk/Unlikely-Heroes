extends Node3D
## rod557 (level 1, PC): the thin steel rods under the grind rails (level_skyharbor.gd rail()) were 30 m long and cut off
## flat in mid-air below the decks. Their upper part stays exactly as it was; the lower part is a separate
## piece that thins out into the haze. Nothing collides, nothing runs per frame. `--no-rod557`, `--rod557-log`.

const KEEP := 0.45      # how much of the length stays solid
const RINGS := 6
const G1057 := preload("res://scripts/level/g1057/g1057.gd")
const FLAKE := preload("res://scripts/level/flake265/flake265.gd")

var _pairs: Array = []      # [upper part, lower part]

func build(L: Node3D) -> void:
	var st: Array = L.get_children()
	var n := 0
	while not st.is_empty():
		var o: Node = st.pop_back()
		if o == self or o.name == "SkyWorld" or o.name == "WorldBeyond" or o is CharacterBody3D: continue
		st.append_array(o.get_children())
		if o is MeshInstance3D and (o as MeshInstance3D).visible and (o.get_child_count() == 0 or _saddled(o)) and _is_rod(o): _cut(o); n += 1
	# half of the rods are hidden by other passes (17 of 34 on 12-22), some only after this one: their
	# lower part must go too. Still behind the load screen
	while Game.level == null or Game.player == null:
		if not await FLAKE.frame(self): return
	for i in 16:
		if not await FLAKE.frame(self): return
	var hid := 0; var shown: Array = []
	for q: Array in _pairs:
		if is_instance_valid(q[0]) and (q[0] as Node3D).is_visible_in_tree(): shown.append(q[0]); continue
		if is_instance_valid(q[1]): (q[1] as Node).queue_free()
		hid += 1
	_pairs.clear()
	G1057.collars(self, shown)      # g1057: a collar where one goes through a floor
	print("[rod557] rods %d, hidden by another pass %d" % [n, hid])

## g1057: rail507 hung a saddle and a cap on every rod, and rods with children were passed over: all ended flat in the air again
func _saddled(m: Node) -> bool:
	return G1057.ON and m.get_children().all(func(c: Node) -> bool: return c is MeshInstance3D and c.has_meta("rail507"))

func _is_rod(m: MeshInstance3D) -> bool:
	if not (m.material_override is StandardMaterial3D) or m.global_basis.y.normalized().y < 0.99: return false
	var h := 0.0; var w := 0.0
	if m.mesh is CylinderMesh: h = (m.mesh as CylinderMesh).height; w = maxf((m.mesh as CylinderMesh).bottom_radius, (m.mesh as CylinderMesh).top_radius) * 2.0
	elif m.mesh is BoxMesh: h = (m.mesh as BoxMesh).size.y; w = maxf((m.mesh as BoxMesh).size.x, (m.mesh as BoxMesh).size.z)
	return h > 14.0 and w < 0.6 and m.global_position.y - h * 0.5 < -14.0

func _cut(m: MeshInstance3D) -> void:
	var h := 0.0; var top := Vector2.ZERO; var bot := Vector2.ZERO; var sides := 4
	var up: PrimitiveMesh = m.mesh.duplicate()
	if up is CylinderMesh:
		var c := up as CylinderMesh
		h = c.height; sides = c.radial_segments
		var mid := lerpf(c.top_radius, c.bottom_radius, KEEP)
		top = Vector2(mid, mid); bot = Vector2(c.bottom_radius, c.bottom_radius)
		c.height = h * KEEP; c.bottom_radius = mid
	else:
		var b := up as BoxMesh
		h = b.size.y; top = Vector2(b.size.x, b.size.z) * 0.5; bot = top
		b.size.y = h * KEEP
	var low := MeshInstance3D.new(); low.name = "Rod557"; low.mesh = _haze(top, bot, h * (1.0 - KEEP), sides)
	low.material_override = _mat(m.material_override); low.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(low)
	low.global_transform = m.global_transform.translated_local(Vector3(0, h * 0.5 - h * KEEP, 0))
	_pairs.append([m, low])
	m.mesh = up; m.translate_object_local(Vector3(0, h * 0.5 * (1.0 - KEEP), 0))
	for c in m.get_children(): (c as Node3D).position.y -= h * 0.5 * (1.0 - KEEP)
	if OS.get_cmdline_user_args().has("--rod557-log"): print("[rod557] %s h %.1f ends %.1f" % [m.global_position.snapped(Vector3.ONE * 0.1), h, low.global_position.y - h * (1.0 - KEEP)])

## the lower part, its top at the origin, see-through toward the end (vertex alpha)
func _haze(top: Vector2, bot: Vector2, h: float, sides: int) -> ArrayMesh:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := sides == 4
	for i in sides:
		var a := TAU * (i + (0.5 if box else 0.0)) / sides; var b := TAU * (i + (1.5 if box else 1.0)) / sides
		for r in RINGS:
			for q: Vector2 in [Vector2(a, r), Vector2(b, r), Vector2(b, r + 1), Vector2(a, r), Vector2(b, r + 1), Vector2(a, r + 1)]:
				var t := q.y / RINGS; var e := top.lerp(bot, t) * (sqrt(2.0) if box else 1.0)
				var m := (a + b) * 0.5 if box else q.x
				s.set_normal(Vector3(sin(m), 0, cos(m)))
				s.set_uv(Vector2(q.x / TAU, t))
				s.set_color(Color(1, 1, 1, 1.0 - smoothstep(0.0, 1.0, t)))
				s.add_vertex(Vector3(sin(q.x) * e.x, -h * t, cos(q.x) * e.y))
	return s.commit()

var _mats := {}
func _mat(src: StandardMaterial3D) -> StandardMaterial3D:
	var id := src.get_instance_id()
	if not _mats.has(id):
		var m := src.duplicate() as StandardMaterial3D
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.vertex_color_use_as_albedo = true
		_mats[id] = m
	return _mats[id]
