extends RefCounted
## sack607 (`--no-sack607` leaves it out; PC only): the sandbags the panic left stacked (models/chaos/sandbags, given a pillow
## shape by wreck515) become sacks: slumped, creased towards sewn ends that lie flat, in woven sackcloth with stitches and
## dust. Same places, size, colour and colliders. bag() is called from wreck515.dress(), dress() from chaos.gd mesh_of().
static var ON: bool = not OS.get_cmdline_user_args().has("--no-sack607") and preload("res://scripts/device.gd").tier() == "pc"

const N := 24               # points round a sack
const HEM := 0.262          # where the seam runs, from the middle; the shader sews there too

static func dress(name_: String, m: ArrayMesh) -> void:
	if not ON or name_ != "sandbags": return
	for i in m.get_surface_count():
		var old := m.surface_get_material(i) as BaseMaterial3D
		if old == null: continue
		var s := ShaderMaterial.new(); s.shader = load("res://scripts/level/sack607/sack607.gdshader"); s.resource_name = old.resource_name
		s.set_shader_parameter("base", old.albedo_color); m.surface_set_material(i, s)

## one sack, 0.58 long, lying on its flat side. UV: x metres from the middle, y once round, 0 on top
static func bag(seed_: int, hy: float) -> Mesh:
	var xs := []
	for e in [0.0, 0.06, 0.115, 0.16, 0.195, 0.22, 0.24, 0.252, HEM, 0.27, 0.289, 0.29]: xs.append(e); if e > 0.0: xs.push_front(-e)
	var s := float(seed_)
	var at := func(x: float, i: int) -> Vector3:
		var a := TAU * i / N; var e := absf(x); var side := signf(x)
		var full := pow(maxf(0.0, 1.0 - pow(e / HEM, 3.4)), 0.62) if e < HEM else 0.0
		var ry := lerpf(0.0055, hy, full); var rz := lerpf(0.137, 0.163, pow(full, 0.5))
		if e > HEM: rz += 0.012 * smoothstep(HEM, 0.285, e)            # the ends open out a little past the stitches
		if e > 0.2895: ry = 0.0005
		var ca := cos(a); var sa := sin(a)
		var y := signf(ca) * pow(absf(ca), 0.55 if ca < 0.0 else 0.8) * ry
		var z := signf(sa) * pow(absf(sa), 0.8) * rz
		var up := maxf(ca, 0.0)
		# folds run in from the seam and fade towards the middle; the sand has settled in lumps
		var fold := smoothstep(0.11, 0.235, e) * minf(1.0, full * 2.2)
		y += (0.0085 * sin(z * 62.0 + s * 2.1 + side) + 0.005 * sin(z * 118.0 + s * 4.7 - side * 2.0)) * fold * up
		y += (0.009 * sin(x * 15.0 + s * 1.9) * cos(z * 13.0 + s) - 0.006 * exp(-pow((x - 0.05 * sin(s * 3.0)) / 0.05, 2.0))) * full * up
		z += 0.007 * sin(x * 22.0 + s * 2.7 + signf(sa)) * full * absf(sa)
		# the flat end hangs down and waves
		y -= (0.05 * hy / 0.1) * (1.0 - full) * smoothstep(0.19, 0.29, e) - 0.006 * sin(z * 34.0 + s + side) * smoothstep(0.25, 0.28, e)
		return Vector3(x, y, z)
	# every point once, normals from the neighbours on the grid
	var P := PackedVector3Array(); var V := PackedVector3Array(); var W := PackedVector3Array(); var U := PackedVector2Array(); var X := PackedInt32Array()
	for x in xs: for i in N: P.append(at.call(x, i))
	for r in xs.size():
		for i in N + 1:
			var k := i % N
			V.append(P[r * N + k]); U.append(Vector2(xs[r], float(i) / N))
			if r == 0 or r == xs.size() - 1: W.append(Vector3(signf(xs[r]), 0, 0)); continue
			W.append((P[r * N + (k + 1) % N] - P[r * N + (k + N - 1) % N]).cross(P[(r + 1) * N + k] - P[(r - 1) * N + k]).normalized())
	for r in xs.size() - 1:
		for i in N:
			var o := r * (N + 1) + i
			X.append_array([o, o + N + 1, o + N + 2, o, o + N + 2, o + 1])
	var ar := []; ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = V; ar[Mesh.ARRAY_NORMAL] = W; ar[Mesh.ARRAY_TEX_UV] = U; ar[Mesh.ARRAY_INDEX] = X
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	return m
