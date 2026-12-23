extends "res://scripts/level/g745/g745_gen.gd"
## Makes textures/g783/*.png: the arena's long floor cracks, the brackets round the cover and the grime at the cover's feet.
##   godot --headless --path . -s res://scripts/level/g783/g783_gen.gd

func _initialize() -> void:
	DIR = "res://textures/g783/"
	fine = FastNoiseLite.new(); fine.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; fine.seed = 783; fine.frequency = 0.5
	fine.fractal_type = FastNoiseLite.FRACTAL_FBM; fine.fractal_octaves = 3
	for v in [1, 2, 3]:      # the paths of Tex.crack(v, false): same seed, same order of random numbers
		var rng := RandomNumberGenerator.new(); rng.seed = 9100 + v * 31
		var S := float(Tex.TS); var paths := []
		Tex._walk(paths, rng, Vector2(S * 0.06, S * 0.5 + rng.randf_range(-25, 25)), rng.randf_range(-0.2, 0.2), S * 0.9, 4.6, true)
		_save("afc%d" % v, _afc(paths, 2), Tex.crack(v, false))
	_bracket().save_png(DIR + "bracket.png")
	_foot().save_png(DIR + "foot.png")
	quit()

## an L of floor paint 0.925 m a side, arms 0.15 m wide, corner at the top left; chipped and worn like g745's rings
func _bracket() -> Image:
	const S := 256
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var m := Vector2(x + 0.5, y + 0.5) / S * 0.925
			var f := fine.get_noise_2d(m.x * 16.0, m.y * 16.0) * 0.012
			var inside := maxf(minf(0.145 - m.x, 0.915 - m.y), minf(0.145 - m.y, 0.915 - m.x))      # metres in from the edge
			inside = minf(inside, minf(m.x, m.y) - 0.008) + f
			var a := clampf(inside * S / 0.925 + 0.5, 0.0, 1.0) * (0.85 + 0.3 * fine.get_noise_2d(m.x * 4.0 + 50.0, m.y * 4.0))
			a *= 1.0 - 0.75 * smoothstep(0.3, 0.4, fine.get_noise_2d(m.x * 14.0 + 90.0, m.y * 14.0))
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	return img

## 3.7 m square with a 2.5 m block on it: darkest where the block meets the floor, gone 0.55 m out
func _foot() -> Image:
	const S := 512
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var m := (Vector2(x + 0.5, y + 0.5) / S - Vector2(0.5, 0.5)) * 3.7
			var q := m.abs() - Vector2(1.2, 1.2)
			var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length()
			var f := fine.get_noise_2d(m.x * 9.0, m.y * 9.0); var big := fine.get_noise_2d(m.x * 1.7 + 40.0, m.y * 1.7)
			var a := pow(clampf(1.0 - d / (0.42 + big * 0.3), 0.0, 1.0), 1.7) * 0.85      # a wide, uneven spread of grime
			a = maxf(a, 0.9 * (1.0 - smoothstep(0.0, 0.16, d)))                            # and the tight dark line under the edge
			a *= 1.0 + f * 0.45 * smoothstep(0.03, 0.15, d)
			img.set_pixel(x, y, Color(0.035, 0.028, 0.024, clampf(a, 0.0, 0.92)))
	return img
