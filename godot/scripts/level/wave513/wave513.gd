extends RefCounted
## wave513 (`--no-wave513` leaves it out; PC only): the Crane Bot's quake rings and the ground ring of FX.ring were hoops
## of one see-through colour with visible corners. Each is now a low wave: a crisp crest at the same radius as the old
## hoop's outer edge, with streaky dust that thins out behind it. Same radius, speed, colours, fading and hit rule; the
## quake's crest stands 8 to 28 cm (its height still breathes), under the 55 cm Vesk has to clear.
## One mesh each, built once; no new textures on disk.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-wave513") and preload("res://scripts/device.gd").tier() == "pc"
const SIDES := 128
static var _meshes := {}      # "tail crest" -> mesh
static var _streak: ImageTexture

## A wave of outer radius 1: `tail` is how far the dust reaches in behind the crest, `crest` its height.
static func mesh(tail: float, crest: float) -> Mesh:
	var key := "%.2f %.2f" % [tail, crest]
	if not _meshes.has(key):
		# across the wave, from the ground in front over the crest and down behind: radius, height, strength
		var line := [[1.0, 0.0, 0.5], [0.993, 0.72, 1.0], [0.97, 1.0, 1.0], [0.915, 0.72, 0.9], [1.0 - tail * 0.45, 0.36, 0.45], [1.0 - tail * 0.65, 0.12, 0.2], [1.0 - tail, 0.0, 0.0]]
		var vs := PackedVector3Array(); var cs := PackedColorArray(); var us := PackedVector2Array(); var ix := PackedInt32Array()
		var w := line.size()
		for s in SIDES + 1:
			var a := TAU * s / SIDES
			for i in w:
				vs.append(Vector3(sin(a) * line[i][0], crest * line[i][1], cos(a) * line[i][0]))
				cs.append(Color(1, 1, 1, line[i][2])); us.append(Vector2(6.0 * s / SIDES, float(i) / (w - 1)))
				if s < SIDES and i < w - 1:
					var o := s * w + i
					ix.append_array([o, o + 1, o + w, o + 1, o + w + 1, o + w])
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = vs; arr[Mesh.ARRAY_COLOR] = cs; arr[Mesh.ARRAY_TEX_UV] = us; arr[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_meshes[key] = m
	return _meshes[key]

## Lets the caller's own ring material show the wave's falloff and streaks.
static func dress(m: StandardMaterial3D) -> void:
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = _streaks()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

## Streaks that run across the wave and tile round it: solid at the crest, broken up in the tail.
static func _streaks() -> ImageTexture:
	if _streak: return _streak
	var rng := RandomNumberGenerator.new(); rng.seed = 513
	var n := 128
	var a: Array[float] = []; var b: Array[float] = []
	for i in 16: a.append(rng.randf())
	for i in 48: b.append(rng.randf())
	var im := Image.create(n, 32, false, Image.FORMAT_RGBA8)
	for x in n:
		var u := float(x) / n
		var v := _at(a, u) * 0.55 + _at(b, u) * 0.45
		for y in 32:
			var k := smoothstep(0.35, 0.7, y / 31.0)
			im.set_pixel(x, y, Color(1, 1, 1, lerpf(lerpf(0.88, 1.0, v), smoothstep(0.2, 0.75, v), k)))
	im.generate_mipmaps()
	_streak = ImageTexture.create_from_image(im)
	return _streak

static func _at(g: Array[float], u: float) -> float:
	var p := u * g.size(); var i := int(p)
	return lerpf(g[i % g.size()], g[(i + 1) % g.size()], smoothstep(0.0, 1.0, p - i))
