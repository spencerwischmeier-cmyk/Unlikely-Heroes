extends SceneTree
## Makes textures/stain504/*.png: the floor and wall marks of look46, look64 and look68 at 512 px instead of 64.
##   godot --headless --path . -s res://scripts/level/stain504/stain504_gen.gd
## Each is the same formula with the same noise and seed, sampled 8 times finer, so every mark keeps its shape, size and strength;
## a fine noise breaks up the soft ones' edges and mottles them. Prints the mean alpha of the old and the new.
const N := 64
const Q := 8
const LIST := [["look46", 46, 0.06, ["blot"]], ["look46", 47, 0.2, ["streak"]],
	["look64", 64, 0.07, ["blot", "slab", "crack", "grate", "tide"]], ["look64", 64, 0.2, ["streak"]],
	["look68", 68, 0.07, ["blot", "speck", "crack", "track", "path", "seam"]], ["look68", 68, 0.2, ["streak"]]]
var nz: FastNoiseLite
var fine: FastNoiseLite

func _initialize() -> void:
	fine = FastNoiseLite.new(); fine.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; fine.seed = 504; fine.frequency = 0.45
	fine.fractal_type = FastNoiseLite.FRACTAL_FBM; fine.fractal_octaves = 3
	for e in LIST:
		nz = FastNoiseLite.new(); nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; nz.seed = e[1]; nz.frequency = e[2]
		for kind in e[3]:
			var old := 0.0
			for y in N: for x in N: old += clampf(_a(kind, x, y, false), 0.0, 1.0)
			var img := Image.create(N * Q, N * Q, false, Image.FORMAT_RGBA8); var new := 0.0
			for y in N * Q:
				for x in N * Q:
					var a := clampf(_a(kind, (x + 0.5) / Q - 0.5, (y + 0.5) / Q - 0.5, true), 0.0, 1.0)
					new += a; img.set_pixel(x, y, Color(1, 1, 1, a))
			img.save_png("res://textures/stain504/%s_%s.png" % [e[0], kind])
			print("%s_%s mean alpha %.3f -> %.3f" % [e[0], kind, old / (N * N), new / (N * N * Q * Q)])
	quit()

func _edge(v: float, w: float, hd: bool) -> float:      # a hard line `w` texels wide: sharp, but with a little ramp
	return clampf((w - v) * 3.0 + 0.5, 0.0, 1.0) if hd else (1.0 if v < w else 0.0)

func _a(kind: String, x: float, y: float, hd: bool) -> float:
	var h := N / 2.0
	var d := Vector2(x - h, y - h).length() / h
	var f := fine.get_noise_2d(x, y) if hd else 0.0
	match kind:
		"blot":
			var v := (1.0 - d) * 2.2 + nz.get_noise_2d(x, y) * 1.1 - 0.25
			v = clampf(v + f * 0.24 * clampf(1.4 - v, 0.0, 1.0), 0.0, 1.0) * (1.0 + minf(f, 0.0) * 0.2)
			return v * (clampf(minf(minf(x, N - 1 - x), minf(y, N - 1 - y)) / 4.0, 0.0, 1.0) if hd else 1.0)      # (some ran into the quad's edge and were cut straight)
		"speck":
			return clampf((nz.get_noise_2d(x * 3.1, y * 3.1) - (0.18 if hd else 0.15) + f * 0.08) * (6.0 if hd else 4.0), 0.0, 1.0) * clampf(1.4 - d * 1.3, 0.0, 1.0)
		"streak":
			var col := 0.55 + 0.45 * nz.get_noise_2d(x * 3.0, 3.0)
			var fade := clampf(1.0 - (y / float(N)) * (0.9 + 0.5 * (1.0 - col)), 0.0, 1.0)
			var edge := clampf(1.0 - absf(x - h) / (h * (0.35 + 0.65 * col)), 0.0, 1.0)
			return fade * fade * edge * (0.7 + 0.3 * nz.get_noise_2d(x, y)) * (1.0 + 0.5 * (fine.get_noise_2d(x * 2.0, y * 0.25) if hd else 0.0))
		"slab":
			var g := minf(h / 2.0 - absf(fposmod(x + 0.5, h) - h / 2.0), h / 2.0 - absf(fposmod(y + 0.5, h) - h / 2.0))
			var a := 0.5 + 0.2 * nz.get_noise_2d(x * 2.0, y * 2.0) + f * 0.12
			a = lerpf(a, 0.95, _edge(g + f * 0.6, 2.0, hd))
			return a * clampf(minf(minf(x, N - 1 - x), minf(y, N - 1 - y)) / 3.0, 0.0, 1.0)
		"crack":
			return clampf(1.0 - absf(nz.get_noise_2d(x * 1.6, y * 1.6) + f * 0.01) * 40.0, 0.0, 1.0) * clampf(1.0 - d, 0.0, 1.0) * 1.8
		"grate":
			var ex := minf(x, N - 1 - x); var ey := minf(y, N - 1 - y)
			var a := 0.0
			if x > 2 and x < N - 3 and y > 3 and y < N - 4: a = 0.8
			if fposmod(x + 0.5, 6.0) < 2.5 and x > 4 and x < N - 5 and y > 5 and y < N - 6: a = 0.9
			if ex <= 2 or ey <= 3: a = 0.0 if (ex < 1 or ey < 2) else 0.6
			return a
		"tide":
			var e2 := 0.4 + 0.1 * nz.get_noise_2d(x * 2.0, 8.0)
			return clampf(1.0 - absf(y / float(N) - e2 + f * 0.03) * 4.0, 0.0, 1.0) * (0.6 + 0.4 * nz.get_noise_2d(x * 1.5, y * 3.0)) * (1.0 + f * 0.4)
		"track":
			var u := absf(x - h + 0.5) / h
			var t := fposmod(y + absf(x - h) * 0.8, 10.0)
			var on_ := _edge(absf(t - 2.5), 2.5, hd)
			return clampf((1.0 - u) * 5.0, 0.0, 1.0) * (0.55 + 0.45 * on_) * (0.7 + 0.3 * nz.get_noise_2d(x * 2.0, y * 2.0)) * (1.0 + f * 0.5)
		"path":
			var u2 := absf(x - h + 0.5) / h
			return clampf(1.0 - u2 * u2, 0.0, 1.0) * (0.75 + 0.25 * nz.get_noise_2d(x * 2.0, y * 2.0)) * (1.0 + f * 0.4)
		"seam":
			var line := 0.8 * _edge(absf(y - h), 1.4, hd)
			var r := Vector2(fposmod(x + 0.5, 8.0) - 1.5, y - h + 5.0)
			var rivet := 0.9 * (_edge(r.length(), 1.7, true) if hd else (1.0 if absf(r.y) < 2.0 and absf(r.x) < 1.5 else 0.0))
			return maxf(line, rivet) * clampf(minf(x, N - 1 - x) / 3.0, 0.0, 1.0)
	return 0.0
