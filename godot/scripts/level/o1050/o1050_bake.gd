extends SceneTree
# o1050: bakes the stone grain's relief beside its height. For each of the two scales pave_grain() reads macro.png's blue at,
# R = that blue, G and B = its change 2.5 mm further along the floor's two axes (0.5 = none), so one read does for three.
# Every mip is worked out from the level's own mip of macro.png (as the import wrote it): mips made afresh here come out sharper
# than those, and the floor would look grainier from a few metres away. Hence a .res with its mips inside, not a PNG.
const D := 0.0025
func _init():
	var src: Image = load("res://textures/ground/macro.png").get_image()   # keeps the import's mips
	src.decompress(); src.convert(Image.FORMAT_RGBA8)
	var d := src.get_data(); var w := src.get_width()
	for s in [["31", 0.31, Vector2(D, 0), Vector2(0, D)], ["97", 0.97, Vector2(0.8, 0.6) * D, Vector2(-0.6, 0.8) * D]]:
		var o := PackedByteArray(); var note := ""
		for mip in src.get_mipmap_count() + 1:
			var n := maxi(w >> mip, 1); var at := src.get_mipmap_offset(mip); var b := PackedFloat32Array(); b.resize(n * n); var sum := 0.0; var sq := 0.0
			for i in n * n: b[i] = d[at + i * 4 + 2] / 255.0; sum += b[i]; sq += b[i] * b[i]
			note += " %.2f" % (255.0 * sqrt(maxf(0.0, sq / n / n - pow(sum / n / n, 2.0))))
			var sx: Vector2 = s[2] / s[1] * n; var sy: Vector2 = s[3] / s[1] * n
			for y in n: for x in n:
				var h := b[y * n + x]; o.append(roundi(h * 255.0))
				for q: Vector2 in [Vector2(x, y) + sx, Vector2(x, y) + sy]:
					var f := q.floor(); var k := q - f
					var x0 := posmod(int(f.x), n); var y0 := posmod(int(f.y), n); var x1 := (x0 + 1) % n; var y1 := (y0 + 1) % n
					var e := lerpf(lerpf(b[y0 * n + x0], b[y0 * n + x1], k.x), lerpf(b[y1 * n + x0], b[y1 * n + x1], k.x), k.y) - h
					o.append(clampi(roundi((0.5 + e) * 254.0), 0, 254))
		var t := ImageTexture.create_from_image(Image.create_from_data(w, w, true, Image.FORMAT_RGB8, o))
		print(s[0], " saved ", ResourceSaver.save(t, "res://textures/ground/o1050_grain%s.res" % s[0], ResourceSaver.FLAG_COMPRESS), " mips' spread:", note)
	quit()
