extends RefCounted
## wall516: the big brick walls are brick (PC tier only; `--no-wall516` = as before).
## The Signal Flue beside the plaza's north deck (a 9 m wall and a 6 m tower, seen across half the level), the shop row's
## two chimneys and the market roofs' chimneys were plain slabs of one colour. They get a running-bond brick surface in the
## colour they had, and the outside of the Flue gets piers, bands and a corbelled top. The two faces Vesk kicks between
## (and their chalk marks) stay flat. No colliders added or changed.
## The brick picture is 1024 px over 2 m, so a brick is 25 x 8 cm, and is mapped in world space.
## o627: the pictures are files now (textures/wall516, saved from _pictures below), so they reach the graphics card
## compressed (2.7 MB instead of 10.7). `--no-o627` = drawn in code as before. After changing the recipe, save them again.
const Device := preload("res://scripts/device.gd")
const PX := 1024
const COURSES := 24
const PER_ROW := 8

static var ON := not OS.get_cmdline_user_args().has("--no-wall516")
static var O627 := not OS.get_cmdline_user_args().has("--no-o627")
static var _made := {}

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

static func _h(a: float, b: float) -> float:
	return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)

## the picture is a shade around white, so the material's colour stays what it was
static func _pictures() -> void:
	if _made.has("alb"): return
	if O627:
		_made.alb = load("res://textures/wall516/brick_albedo.png"); _made.nor = load("res://textures/wall516/brick_normal.png")
		if _made.alb != null and _made.nor != null:
			for t: Texture2D in [_made.alb, _made.nor]: t.resource_path = ""     # no file name, as when drawn: img496 picks its fine layer by that
			return
	var alb := Image.create(PX, PX, false, Image.FORMAT_RGB8); alb.fill(Color(0.66, 0.64, 0.62))
	var hgt := Image.create(PX, PX, false, Image.FORMAT_RGB8); hgt.fill(Color(0.25, 0.25, 0.25))
	var rh := float(PX) / COURSES; var bw := float(PX) / PER_ROW
	for r in COURSES:
		var y0 := int(round(r * rh)) + 3; var y1 := int(round((r + 1) * rh)) - 3
		for b in PER_ROW:
			var x0 := int(round((b + (0.5 if r % 2 else 0.0)) * bw)) + 3; var x1 := x0 + int(bw) - 6
			var k := _h(b, r)
			var s := 0.86 + 0.2 * _h(r + 3.0, b)
			var c := Color(s, s * (0.93 + 0.09 * k), s * (0.9 + 0.12 * k))
			if k > 0.95: c = Color(0.77, 0.73, 0.74)       # an over-burnt one now and then
			var up := 0.72 + 0.28 * _h(b + 9.0, r)
			for ox: int in [0, -PX]:                              # bricks across the seam are drawn on both sides
				if x1 + ox < 0 or x0 + ox >= PX: continue
				var q := Rect2i(x0 + ox, y0, x1 - x0, y1 - y0)
				alb.fill_rect(q, c)
				alb.fill_rect(Rect2i(q.position, Vector2i(q.size.x, 2)), c.lightened(0.18))                             # lit upper edge
				alb.fill_rect(Rect2i(q.position + Vector2i(0, q.size.y - 3), Vector2i(q.size.x, 3)), c.darkened(0.16))
				for g: int in 5:                                  # a few pits and scuffs, so a brick is not one flat colour
					var px := x0 + ox + 4 + int(_h(b * 7.0 + g, r) * (bw - 26.0)); var py := y0 + 5 + int(_h(g, b + r * 5.0) * (rh - 20.0))
					alb.fill_rect(Rect2i(px, py, 6 + int(9.0 * _h(g, r)), 3), c.darkened(0.1) if g % 2 else c.lightened(0.09))
				hgt.fill_rect(q, Color(up, up, up) * 0.8)
				hgt.fill_rect(q.grow(-2), Color(up, up, up))
	hgt.bump_map_to_normal_map(5.0)
	hgt.generate_mipmaps(true); alb.generate_mipmaps()
	_made.alb = ImageTexture.create_from_image(alb); _made.nor = ImageTexture.create_from_image(hgt)

static func brick(col: Color, rough := 0.88) -> StandardMaterial3D:
	var key := "b" + col.to_html(false)
	if _made.has(key): return _made[key]
	_pictures()
	var m := StandardMaterial3D.new(); m.resource_name = "wall516_brick"
	m.albedo_color = col; m.albedo_texture = _made.alb
	m.normal_enabled = true; m.normal_texture = _made.nor; m.normal_scale = 0.9
	m.roughness = rough; m.metallic_specular = 0.3
	m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE * 0.5; m.uv1_triplanar_sharpness = 8.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_made[key] = m
	return m

## the outside of the Signal Flue (w_secrets _flue: wall z -21.8..-21.3 x 0.5..5.5 to y 9, tower z -28.7..-23.7 to y 6.2).
## Nothing goes on the faces at z -21.8 and -23.7, between which Vesk climbs, or above either top.
static func flue(L, col: Color) -> void:
	var m := brick(col); var trim := brick(col.lerp(Color(0.86, 0.78, 0.66), 0.55))
	var S := -21.3
	for x in [0.72, 3.0, 5.28]: L.box(Vector3(x, 4.4, S + 0.07), Vector3(0.44, 8.8, 0.14), m, false)          # piers on the wall's outer face
	L.box(Vector3(3.0, 0.3, S + 0.1), Vector3(5.0, 0.6, 0.2), trim, false)
	L.box(Vector3(3.0, 4.6, S + 0.06), Vector3(4.98, 0.25, 0.18), trim, false)
	L.box(Vector3(3.0, 8.62, S + 0.07), Vector3(5.0, 0.17, 0.16), m, false)                                      # three courses stepping out under the top
	L.box(Vector3(3.0, 8.79, S + 0.1), Vector3(5.0, 0.17, 0.22), m, false)
	L.box(Vector3(3.0, 8.93, S + 0.13), Vector3(5.0, 0.12, 0.28), trim, false)
	for side: float in [-1.0, 1.0]:                                                                            # the tower's west and east faces
		var x := 3.0 + side * 2.5
		for z in [-28.5, -26.2, -23.95]: L.box(Vector3(x + side * 0.06, 3.05, z), Vector3(0.12, 6.1, 0.42), m, false)
		L.box(Vector3(x + side * 0.08, 0.3, -26.2), Vector3(0.16, 0.6, 4.98), trim, false)
		L.box(Vector3(x + side * 0.05, 3.3, -26.2), Vector3(0.14, 0.22, 4.96), trim, false)
		L.box(Vector3(x + side * 0.08, 5.93, -26.2), Vector3(0.18, 0.17, 4.98), m, false)
		L.box(Vector3(x + side * 0.1, 6.1, -26.2), Vector3(0.24, 0.17, 4.98), trim, false)
	var N := -28.7
	for x in [0.72, 3.0, 5.28]: L.box(Vector3(x, 3.05, N - 0.06), Vector3(0.44, 6.1, 0.12), m, false)
	L.box(Vector3(3.0, 0.3, N - 0.08), Vector3(5.0, 0.6, 0.16), trim, false)
	L.box(Vector3(3.0, 3.3, N - 0.05), Vector3(4.98, 0.22, 0.14), trim, false)
	L.box(Vector3(3.0, 5.93, N - 0.08), Vector3(5.0, 0.17, 0.18), m, false)
	L.box(Vector3(3.0, 6.1, N - 0.1), Vector3(5.2, 0.17, 0.24), trim, false)
