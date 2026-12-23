extends RefCounted
## g754 (`--no-g754`, PC only): citizens at talking distance. Pale and dark hairlines ran over skin and clothes where the paint of
## one texture patch spilled into the next, the goat's ears wore the shirt's print, the mole had a red smudge at the temple, recolored
## coat cuffs had chalky rims, pupils were staircases and the hard hats had corners. art/citizens/g754.py cleans the color textures
## (same size, one for one, so no more memory) and lays round pupils on the eyeballs (500 to 750 triangles, only at the
## nearest distance level). The hats just get more sides. No new nodes, materials or draw calls, nothing per frame.
## Called by close499.gd, whose bodies the eyes are made for; without it only the paint and the hats change.
const PIC := "res://models/citizens/looks/g754_%s_%d.webp"
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g754") and preload("res://scripts/device.gd").tier() == "pc"

## the texture an outfit wears, or "" to keep the old one
static func paint(kind: String, outfit: int) -> String:
	var p := PIC % [kind, outfit]
	return p if ON and ResourceLoader.exists(p) else ""

static func finish(kind: String, m: ArrayMesh) -> void:
	if not ON: return
	var mat := m.surface_get_material(0) as BaseMaterial3D
	var p := paint(kind, 0)
	if mat and p != "": mat.albedo_texture = load(p)
	_eyes(m, preload("res://scripts/level/g754/g754_eyes.gd").EYES[kind])

static func _eyes(m: ArrayMesh, e: Dictionary) -> void:
	var arr := m.surface_get_arrays(0)
	var off := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	if arr[Mesh.ARRAY_TANGENT] == null or (arr[Mesh.ARRAY_BONES] as PackedInt32Array).size() != off * 4: return
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var tg := PackedFloat32Array()
	var bs := PackedInt32Array(); var ws := PackedFloat32Array()
	for i in range(0, e.v.size(), 3):
		var nn := Vector3(e.n[i], e.n[i + 1], e.n[i + 2]).normalized(); var t := nn.cross(Vector3.UP).normalized()
		v.append(Vector3(e.v[i], e.v[i + 1], e.v[i + 2])); n.append(nn); tg.append_array([t.x, t.y, t.z, 1.0])
		uv.append(Vector2(e.uv[i / 3 * 2], e.uv[i / 3 * 2 + 1]))
	var b0: PackedInt32Array = arr[Mesh.ARRAY_BONES]; var w0: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var add := PackedInt32Array()
	for i in range(0, e.at.size(), 3):             # it moves as the spot of eyeball under it does
		var sum := {}
		for k in 3: for j in 4:
			var o: int = int(e.at[i + k]) * 4 + j
			sum[b0[o]] = sum.get(b0[o], 0.0) + w0[o] * maxf(e.part[i + k], 0.0)
		var ks: Array = sum.keys(); ks.sort_custom(func(a, b): return sum[a] > sum[b]); ks.resize(4)
		var tot := 0.0
		for b in ks: tot += sum.get(b, 0.0)
		for b in ks: bs.append(b if b != null else 0); ws.append(sum.get(b, 0.0) / tot)
	for i in e.i: add.append(int(i) + off)
	for k in [[Mesh.ARRAY_VERTEX, v], [Mesh.ARRAY_NORMAL, n], [Mesh.ARRAY_TEX_UV, uv], [Mesh.ARRAY_TANGENT, tg], [Mesh.ARRAY_BONES, bs], [Mesh.ARRAY_WEIGHTS, ws], [Mesh.ARRAY_INDEX, add]]: arr[k[0]] = arr[k[0]] + k[1]
	preload("res://scripts/level/close499/smooth499.gd").replace(m, 0, arr)      # (the farther distance levels keep the painted eyes)
