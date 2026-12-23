extends Node3D
## g664 (level 1, PC, `--no-g664` = off): nothing ends in a flat cut above the cloud sea, or in a hard line where it goes in.
##   feet     the docks' lattice piers, the two garden trunks and the mast's pylon stop in mid-air. under500 stood eight flat puffs
##            round each: the base plate still showed between and in front of them, and the cards had outlines of their own.
##            Now one bank of cloud with real thickness (shaders/g664_mist.gdshader) stands round each foot, so the steel
##            sinks away into it from every side. The old puffs are hidden
##   poles    the thin poles under the Market Terrace and the yard gate ended in nothing: a small wisp each
##   layers   the pylon and the far district whose rock goes through a flat cloud layer: a bank heaped round the line
##            (tower514 does the same for the 150 far towers)
## One multimesh, one draw. No light, no script per frame, nothing collides, the grade and the fog are not touched.
## `--g664-log` lists every bank, `--g664-probe` checks the built level and quits.

const MIST := preload("res://shaders/g664_mist.gdshader")
const O1017 := preload("res://scripts/level/o1017/o1017.gd")
const LAYERS := [-62.0, -95.0]            # docks/sky.gd's thin cloud layers

var _log := OS.get_cmdline_user_args().has("--g664-log")
var banks: Array = []                     # [middle, radii, how dense]

func build(L: Node3D, u5: Node) -> void:
	for f in u5.get_meta("feet", []): _foot(f[0], f[1])       # under500 has looked up every foot already
	_poles(L)
	var sky := L.get_node_or_null("SkyWorld") as Node3D
	if sky: _rocks(sky)
	if banks.is_empty(): return
	var old := u5.get_node_or_null("Under500Puffs") as Node3D
	if old: old.visible = false
	var box := BoxMesh.new(); box.size = Vector3.ONE * 2.0
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = box; mm.instance_count = banks.size()
	for i in banks.size():
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(banks[i][1]), banks[i][0]))
		mm.set_instance_custom_data(i, Color(banks[i][2], 0, 0, 0))
	var m := ShaderMaterial.new(); m.shader = MIST
	var mi := MultiMeshInstance3D.new(); mi.name = "G664Mist"; mi.multimesh = mm; mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.sorting_offset = 40.0              # after the cloud layers, as tower514's
	add_child(mi)
	print("[g664] cloud banks %d" % banks.size())
	if OS.get_cmdline_user_args().has("--g664-probe"): _probe(L, mm, old)

func _bank(c: Vector3, r: Vector3, what: String) -> void:
	banks.append([c, r, 5.0 if what == "pole" else 15.0])      # a pole's wisp stays thin, or it looks like cotton wool on a stick
	if _log: print("[g664] %s at %s radii %s" % [what, c.snapped(Vector3.ONE * 0.1), r.snapped(Vector3.ONE * 0.1)])

## c = middle of the foot, h = half its size
func _foot(c: Vector3, h: Vector3) -> void:
	var w := maxf(h.x, h.z)
	var r := w * 1.8 + 4.0
	var y := clampf(h.y * 0.8, 8.0, 15.0)
	for l: float in LAYERS:
		if c.y < l - y and c.y + h.y * 2.0 > l:      # the pylon goes in at the first layer and doesn't come out of it again
			var half := (l - c.y) * 0.5 + 13.0
			_bank(Vector3(c.x, (l + c.y) * 0.5, c.z), Vector3(r, half, r), "layer"); return
	_bank(c + Vector3(0, y * 0.1, 0), Vector3(r, y, r), "foot")

## thin upright or leaning poles that end in mid-air. Their lower ends, not their boxes: some lean
func _poles(L: Node3D) -> void:
	if O1017.ON: _poles_quick(L); return
	var st: Array = L.get_children()
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n.name in [&"SkyWorld", &"Below84", &"WorldBeyond", &"Under500"] or n is CharacterBody3D: continue
		if n is Node3D and not n.visible: continue
		st.append_array(n.get_children())
		if not (n is MeshInstance3D) or n.mesh == null or n.mesh is QuadMesh: continue
		var ab: AABB = n.global_transform * n.mesh.get_aabb()
		if ab.position.y > -13.0 or ab.size.y < 13.0 or maxf(ab.size.x, ab.size.z) > ab.size.y * 0.45: continue
		var end := AABB(); var first := true
		for s in n.mesh.get_surface_count():
			for v: Vector3 in n.global_transform * (n.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				if v.y > ab.position.y + 0.8: continue
				end = AABB(v, Vector3.ZERO) if first else end.expand(v); first = false
		if first or maxf(end.size.x, end.size.z) > 2.2: continue
		var c := Vector3(end.get_center().x, ab.position.y, end.get_center().z)
		if banks.any(func(b) -> bool: return Vector2(c.x - b[0].x, c.z - b[0].z).length() < maxf(1.5, b[1].x * 0.4)): continue      # a root of a trunk, or the same pole twice
		_bank(c + Vector3(0, 0.8, 0), Vector3(4.5, 5.5, 4.5), "pole")

## o1017: the same poles in the same order
func _poles_quick(L: Node3D) -> void:
	var t0 := Time.get_ticks_usec(); var read := {}
	for n in O1017.meshes(L):
		if n.mesh is QuadMesh: continue
		var ab: AABB = n.global_transform * n.mesh.get_aabb()
		if ab.position.y > -13.0 or ab.size.y < 13.0 or maxf(ab.size.x, ab.size.z) > ab.size.y * 0.45: continue
		var end := O1017.foot(n, ab.position.y + 0.8, 2.2, read)
		if maxf(end.size.x, end.size.z) > 2.2: continue
		var c := Vector3(end.get_center().x, ab.position.y, end.get_center().z)
		if banks.any(func(b) -> bool: return Vector2(c.x - b[0].x, c.z - b[0].z).length() < maxf(1.5, b[1].x * 0.4)): continue
		_bank(c + Vector3(0, 0.8, 0), Vector3(4.5, 5.5, 4.5), "pole")
	if O1017.LOG: print("[o1017] poles %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))

## the far districts' rocks (straight under SkyWorld)
func _rocks(sky: Node3D) -> void:
	for n in sky.get_children():
		if not (n is MeshInstance3D) or n.mesh == null or not n.visible or n.mesh is PlaneMesh: continue
		var mt: Material = n.material_override
		if mt is ShaderMaterial and mt.shader and mt.shader.code.contains("ALPHA"): continue
		var ab: AABB = n.global_transform * n.mesh.get_aabb()
		for l: float in LAYERS:
			if ab.position.y > l or ab.end.y < l: continue
			var cut := _cut(n, l)
			if cut.size == Vector3.ZERO or maxf(cut.size.x, cut.size.z) > 40.0: continue
			var c := cut.get_center()
			_bank(Vector3(c.x, l, c.z), Vector3(cut.size.x * 0.75 + 4.0, 9.0, cut.size.z * 0.75 + 4.0), "rock")

## the box round the line where a level plane cuts a mesh
func _cut(n: MeshInstance3D, y: float) -> AABB:
	var box := AABB(); var first := true
	for s in n.mesh.get_surface_count():
		var arr := n.mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = n.global_transform * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
		for k in ix.size():
			var a := vs[ix[k]]; var b := vs[ix[k - k % 3 + (k + 1) % 3]]
			if (a.y < y) == (b.y < y): continue
			var c := a.lerp(b, (y - a.y) / (b.y - a.y))
			box = AABB(c, Vector3.ZERO) if first else box.expand(c); first = false
	return box

## once everything is built: is there any pole or foot left that ends in mid-air without a bank?
func _probe(L: Node3D, mm: MultiMesh, old: Node3D) -> void:
	await get_tree().create_timer(12.0, false).timeout
	var had := banks.size(); var bad := 0
	_poles(L)
	for i in range(had, banks.size()): print("[g664] FAIL bare end at ", banks[i][0]); bad += 1
	for b in banks:
		if not (b[0] as Vector3).is_finite() or (b[1] as Vector3)[(b[1] as Vector3).min_axis_index()] < 3.0 or b[0].y > -9.0: print("[g664] FAIL odd bank ", b); bad += 1
	if mm.instance_count != had: print("[g664] FAIL drawn ", mm.instance_count, " of ", had); bad += 1
	if old and old.is_visible_in_tree(): print("[g664] FAIL the old puffs still show"); bad += 1
	if _log: print("[g664] checked %d" % had)
	print("[g664] probe ", "ALL PASS" if bad == 0 else "%d FAIL" % bad)
	get_tree().quit(1 if bad else 0)
