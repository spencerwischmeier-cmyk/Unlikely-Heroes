extends RefCounted
## rail554: the dead tram line from the Junkyard to the plaza looks like a track (PC tier only; `--no-rail554` = as before).
## It was two square strips on planks 2 m apart. The strips also ran straight across the collapsed gap in the viaduct, where
## there is nothing to stand on, and the "dangling" ends hung hidden under the deck. Now: a rail with a foot, web and head,
## joint plates, sleepers every metre with chairs and spikes, and at the gap both ends bend out and down over the drop.
## Same places, width and materials; decoration only, nothing collides (nothing did). One mesh per stretch instead of a box
## each.
const T := preload("res://scripts/level/tall532/tall532.gd")
const Device := preload("res://scripts/device.gd")
const M := preload("res://scripts/mats.gd")
const Retro := preload("res://scripts/level/areas/y_junk_retrofit.gd")

const HALF := 0.75            # rail to track centre
## the rail's outline, foot to head, right side (mirrored)
const OUTLINE := [Vector2(0.075, 0.055), Vector2(0.075, 0.063), Vector2(0.016, 0.074), Vector2(0.016, 0.1), Vector2(0.038, 0.108), Vector2(0.038, 0.128), Vector2(0.03, 0.135)]

static var ON := not OS.get_cmdline_user_args().has("--no-rail554")

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

static func build(L: Node3D, steel: Material) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 5540
	#      centre x, from z, to z, broken end (-1 at `from`, 1 at `to`, 0 none), sleepers
	for r: Array in [[0.0, 72.0, 93.0, -1, true], [0.0, 46.0, 67.0, 1, true], [0.0, 93.0, 113.0, 0, true], [9.0, 94.0, 112.0, 0, false]]:
		var b := T.Build.new(ArrayMesh.new())
		b.add(steel); b.add(M.wood(Color(0.5, 0.38, 0.28))); b.add(L.mat_dark)
		_stretch(b, r[1], r[2], r[3], r[4], rng)
		var mi := MeshInstance3D.new(); mi.name = "TramTrack"; mi.mesh = _rusted(b, r[1], r[2]) if r[1] > 93.0 - 0.01 and not OS.get_cmdline_user_args().has("--no-junk-retrofit") else b.done(); mi.position = Vector3(r[0], 0, 0)
		L.add_child(mi)

## the halt stands in the Junkyard, whose plain pieces all get the rusty finish of y_junk_retrofit.gd. That pass only knows
## boxes, so these tracks bring the same material and the measures it reads (kitbash.gdshader: each vertex's place and normal
## in its own piece, and the piece's half extents) themselves.
static func _rusted(b: T.Build, z0: float, z1: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in b.v.size():
		var n := b.v[s].size()
		if n == 0: continue
		var half: Vector3 = [Vector3(0.06, 0.05, (z1 - z0) * 0.5), Vector3(1.1, 0.03, 0.15), Vector3(0.12, 0.05, 0.1)][s]
		var uv := PackedVector2Array(); uv.resize(n); uv.fill(Vector2(half.x, half.y))
		var uv2 := PackedVector2Array(); uv2.resize(n); uv2.fill(Vector2(half.z, 0.0))
		var at := PackedFloat32Array(); at.resize(n * 4); var nr := PackedFloat32Array(); nr.resize(n * 4)
		for i in n:
			var p := b.v[s][i]; var q := Vector3.ZERO
			match s:
				0: q = Vector3(p.x - signf(p.x) * HALF, p.y - 0.095, p.z - (z0 + z1) * 0.5)          # the rail it is on
				1: q = Vector3(p.x, p.y - 0.03, p.z - roundf(p.z))                                    # its sleeper
			for k in 3: at[i * 4 + k] = q[k]; nr[i * 4 + k] = b.n[s][i][k]
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b.v[s]; arr[Mesh.ARRAY_NORMAL] = b.n[s]; arr[Mesh.ARRAY_INDEX] = b.x[s]
		arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_TEX_UV2] = uv2; arr[Mesh.ARRAY_CUSTOM0] = at; arr[Mesh.ARRAY_CUSTOM1] = nr
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		var sm := b.mats[s] as StandardMaterial3D
		out.surface_set_material(out.get_surface_count() - 1, Retro._mat(sm) if sm else b.mats[s])
	return out

static func _stretch(b: T.Build, z0: float, z1: float, broken: int, sleepers: bool, rng: RandomNumberGenerator) -> void:
	for sx: float in [-1.0, 1.0]:
		var x := sx * HALF
		var z := z0
		while z < z1 - 0.01:                                    # 5 m lengths, a hair apart, held by joint plates
			var e := minf(z + 5.0, z1)
			if z1 - e < 1.5: e = z1
			_sweep(b, 0, [Transform3D(Basis.IDENTITY, Vector3(x, 0, z + 0.006)), Transform3D(Basis.IDENTITY, Vector3(x, 0, e - (0.006 if e < z1 else 0.0)))])
			if e < z1:
				for s: float in [-1.0, 1.0]:
					b.box(2, Vector3(x + s * 0.022, 0.087, e), Vector3(0.014, 0.024, 0.5))
					for k in 4: b.bolt(2, Vector3(x + s * 0.029, 0.087, e - 0.18 + k * 0.12), Vector3(s, 0, 0), 0.012)
			z = e
		if broken != 0: _bent(b, x, z0 if broken < 0 else z1, float(broken), 1.7 + rng.randf() * 0.9, rng.randf_range(-0.35, 0.35))
	if not sleepers: return
	var zz := ceilf(z0 / 2.0) * 2.0
	if zz - z0 < 0.3: zz += 1.0
	while zz < z1 - 0.3:
		_sleeper(b, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.03, 0.03)), Vector3(rng.randf_range(-0.05, 0.05), 0, zz)), rng)
		zz += 1.0
	if broken < 0:                                              # one sleeper still hangs on the bent rails
		_sleeper(b, Transform3D(Basis(Vector3.RIGHT, -0.42) * Basis(Vector3.UP, 0.08), Vector3(0.05, -0.07, z0 - 0.85)), rng)

## a rail end past the edge of the deck: straight at first, then bending down and a little to one side
static func _bent(b: T.Build, x: float, z: float, out: float, length: float, lean: float) -> void:
	var path: Array = []
	var p := Vector3(x, 0, z); var steps := 14
	for i in steps + 1:
		var t := float(i) / steps
		var dip := smoothstep(0.12, 1.0, t) * 1.15
		var yaw := lean * t * t
		var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, dip * out)
		if i > 0: p += turn * Vector3(0, 0, out) * (length / steps)
		path.append(Transform3D(turn * Basis(Vector3.BACK, lean * 0.8 * t * t), p))
	if out < 0.0: path.reverse()
	_sweep(b, 0, path)

static func _sleeper(b: T.Build, at: Transform3D, rng: RandomNumberGenerator) -> void:
	var w := rng.randf_range(2.05, 2.25)
	b.box(1, at * Vector3(0, 0.028, 0), Vector3(w, 0.056, 0.27), at.basis)
	b.box(1, at * Vector3(0, 0.03, 0), Vector3(w - 0.03, 0.06, 0.235), at.basis)
	for s: float in [-1.0, 1.0]:
		b.box(2, at * Vector3(s * (w * 0.5 - 0.06), 0.03, 0), Vector3(0.03, 0.066, 0.278), at.basis)
		b.box(2, at * Vector3(s * HALF, 0.061, 0), Vector3(0.25, 0.01, 0.16), at.basis)
		for q: float in [-1.0, 1.0]:
			b.box(2, at * Vector3(s * HALF + q * 0.075, 0.07, 0), Vector3(0.05, 0.014, 0.07), at.basis)
			b.bolt(2, at * Vector3(s * HALF + q * 0.09, 0.076, 0), at.basis.y, 0.017)

## the rail's outline pulled along `path` (frames whose z runs along the rail)
static func _sweep(b: T.Build, s: int, path: Array) -> void:
	var ring: Array = OUTLINE.duplicate()
	for i in range(OUTLINE.size() - 1, -1, -1): ring.append(Vector2(-OUTLINE[i].x, OUTLINE[i].y))
	var n := ring.size()
	for i in n:
		var p: Vector2 = ring[i]; var q: Vector2 = ring[(i + 1) % n]
		var d := (q - p).normalized(); var nr := Vector3(d.y, -d.x, 0)
		var base := b.v[s].size()
		for f: Transform3D in path:
			b.vert(s, f * Vector3(p.x, p.y, 0), f.basis * nr); b.vert(s, f * Vector3(q.x, q.y, 0), f.basis * nr)
		for k in path.size() - 1:
			var c := base + k * 2
			b.tri(s, c, c + 1, c + 3); b.tri(s, c, c + 3, c + 2)
	for e: int in [0, path.size() - 1]:                         # the cut ends: foot, web and head as three plates
		var f: Transform3D = path[e]; var nz := f.basis.z * (-1.0 if e == 0 else 1.0)
		for k: Array in [[0.075, 0.055, 0.068], [0.016, 0.068, 0.104], [0.038, 0.104, 0.13]]:
			b.quad(s, f * Vector3(-k[0], k[1], 0), f * Vector3(k[0], k[1], 0), f * Vector3(k[0], k[2], 0), f * Vector3(-k[0], k[2], 0), nz)
