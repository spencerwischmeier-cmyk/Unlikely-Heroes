extends RefCounted
## Sign pass: every painted, printed or lit sign in Skyharbor gets lettering that belongs where it hangs.
## Runs after every area is built (zz_), before the draw-distance pass. For each Label3D it
##  - picks a sign style from the district it stands in and what the sign is (lit shopfront, street
##    lettering painted on the floor, wayfinding, poster, small print, Grudd's yard paint ...),
##  - swaps the default UI font for a sign face (all OFL, in res://fonts) rendered as MSDF so the edges
##    stay crisp from across a plaza,
##  - drops the thick cartoon outline painted signs used to carry, and lets the scene light the lettering
##    (shaded) so it sits on the board instead of glowing on top of it; lit signs stay unshaded and bloom,
##  - finds the board behind the lettering and fits the text inside it (wraps and shrinks it, and centres
##    it when it is the only lettering on that board), so nothing spills past a sign's edge.
## A label can force a style with set_meta("sign", "<style>") or opt out with set_meta("sign_skip", true).
## `--no-sign-look` keeps the old lettering, `--sign-dump` lists every sign, `--sign-log` prints the choices,
## `--sign-tour=<dir>` photographs every sign (scripts/level/sign_tour.gd).

const Dress := preload("res://scripts/level/sign_dress.gd")

const FONTS := {
	"zilla": "res://fonts/ZillaSlab-Bold.ttf",
	"alfa": "res://fonts/AlfaSlabOne-Regular.ttf",
	"oswald": "res://fonts/Oswald-Variable.ttf",
	"roboto": "res://fonts/RobotoCondensed-Variable.ttf",
	"bebas": "res://fonts/BebasNeue-Regular.ttf",
	"stencil": "res://fonts/SairaStencilOne-Regular.ttf",
	"blackops": "res://fonts/BlackOpsOne-Regular.ttf",
	"archivo": "res://fonts/ArchivoBlack-Regular.ttf",
	"teko": "res://fonts/Teko-Variable.ttf",
	"righteous": "res://fonts/Righteous-Regular.ttf",
}

## style -> [header font, header weight, body font, body weight, outline px, shaded]
##   header = big lettering (cap height >= 0.28 m), body = everything smaller
const STYLES := {
	"painted":    ["zilla", 0, "zilla", 0, 2, true],          # market, gardens, bridges: sign-writer's slab serif on wood
	"enamel":     ["oswald", 600, "oswald", 500, 0, true],     # wayfinding and hint boards: municipal enamel
	"industrial": ["stencil", 0, "oswald", 600, 0, true],      # Crane Yard, docks, freight: stencil and condensed sans
	"junk":       ["blackops", 0, "oswald", 600, 0, true],     # Junkyard: hand-cut stencil
	"radio":      ["teko", 600, "teko", 500, 0, true],         # Signal Mast district: broadcast-era condensed
	"plaza":      ["archivo", 0, "oswald", 500, 0, true],      # Dock Plaza civic lettering
	"neon":       ["righteous", 0, "righteous", 0, 5, false],  # lit shopfronts: bent-tube lettering
	"lit":        ["stencil", 0, "oswald", 600, 8, false],    # lit lettering out in the works (counters, gate boards)
	"poster":     ["bebas", 0, "oswald", 500, 0, true],        # Grudd's motivational posters
	"floor":      ["bebas", 0, "bebas", 0, 0, true],           # street lettering painted on the ground
	"print":      ["roboto", 700, "roboto", 600, 0, true],     # dark small print on pale card/plaque
}

const REGION_STYLE := {
	"junkyard": "junk", "yard_site": "industrial", "arena": "industrial", "docks": "industrial",
	"freight": "industrial", "market": "painted", "gardens": "painted", "viaduct": "painted",
	"lantern_bridge": "painted", "mast": "radio", "cableway": "radio", "balloon_line": "radio",
	"dish_rail": "radio",
}

static var _fonts := {}
static var _dbg := ""
static var stats := {}

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--sign-dump"): _dump(L)
	for a in args:
		if a.begins_with("--sign-tour="):
			var t := Node.new(); t.set_script(load("res://scripts/level/sign_tour.gd")); L.add_child(t)
	if args.has("--no-sign-look"): return
	var log := args.has("--sign-log")
	for a in args: if a.begins_with("--sign-debug="): _dbg = a.substr(13).to_upper()
	var labels: Array = L.find_children("*", "Label3D", true, false)
	if labels.is_empty(): return
	var grid := _mesh_grid(L)
	# which board each label sits on, so lone lettering can be centred on its board
	var board_of := {}
	var count := {}
	for l: Label3D in labels:
		if l.has_meta("sign_skip"): continue
		var b = _board(l, grid)
		if b != null:
			board_of[l] = b
			var key: String = str(b[0].get_instance_id()) + ("+" if b[3] >= 0.0 else "-")
			count[key] = count.get(key, 0) + 1
			b.append(key)   # b[5]
	stats = {}
	var dress := Dress.on()
	Dress.reset()
	for l: Label3D in labels:
		if l.has_meta("sign_skip"): continue
		var was_lit := l.has_meta("lit_behind")   # lettering in a light box or on a screen never gets a board over it
		var style := _style(l, L)
		stats[style] = stats.get(style, 0) + 1
		_apply(l, style)
		var dbg := _dbg != "" and l.text.to_upper().contains(_dbg)
		if dbg: print("[sign-debug] ", l.text, " pos ", l.position, " gpos ", l.global_position, " board ", board_of.get(l, null))
		var dinfo = null
		if l.has_meta("sign_board_rect"):
			# a builder that batches its boards said where this one is
			var r: Rect2 = l.get_meta("sign_board_rect")
			var zf: float = l.get_meta("sign_board_z", -0.04)
			# the builder guessed the width from the letter count; the sign face may run wider, so the board grows
			# to fit with a backing panel behind the old one
			var tw := l.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size
			if tw + r.size.y * 0.7 > r.size.x:
				var nw := tw + r.size.y * 0.7
				r = Rect2(r.get_center().x - nw / 2.0, r.position.y, nw, r.size.y)
				l.set_meta("sign_backing", true)
			dinfo = [r, zf, false, "meta%d" % l.get_instance_id(), null]
		elif board_of.has(l):
			var b: Array = board_of[l]
			if b[3] > 0.0:
				# remember where the board face is, so the dressing can find it after the lettering moves
				var sc0 := l.global_basis.get_scale().x
				var face: Rect2 = b[1]
				var wc: Vector3 = l.global_transform * (Vector3(face.get_center().x, face.get_center().y, -b[2]) / sc0)
				_fit(l, b, count[b[5]] == 1)
				var lc: Vector3 = (l.global_transform.affine_inverse() * wc) * sc0
				if b[4] < 0.45 and not was_lit and not l.has_meta("lit_behind"):
					dinfo = [Rect2(Vector2(lc.x, lc.y) - face.size / 2.0, face.size), lc.z, false, b[5], Dress.board_mat(b[0])]
		elif not was_lit and style in ["painted", "enamel", "industrial", "junk", "radio", "plaza"] and not args.has("--no-sign-boards"):
			if l.has_meta("hint"): _strip_hint_kit(l)
			var ab = _auto_board(l, style)
			if ab != null: dinfo = [Rect2(-ab[0] / 2.0, -ab[1] / 2.0, ab[0], ab[1]), -0.012, true, "auto%d" % l.get_instance_id(), ab[2]]
		if dbg: print("[sign-debug]   -> pos ", l.position, " px ", l.pixel_size, " w ", l.width, " style ", style, " vis ", l.visible)
		if _is_grudd(l): _logo_beside(l)
		if dress and dinfo != null and not l.has_meta("hint"):
			Dress.dress(l, style, dinfo[0], dinfo[1], dinfo[2], dinfo[3], l.get_meta("sign_header", false), dinfo[4])
		if log: print("[signs] %-10s %s" % [style, l.text.replace("\n", " / ").left(50)])
	if log: print("[signs] ", labels.size(), " labels ", stats, " dress ", Dress.stats)
	if dress and not Dress.mounts.is_empty():
		var mn := Node.new(); mn.name = "SignMounts"; mn.set_script(load("res://scripts/level/sign_mounts.gd")); L.add_child(mn)

## ---- style ---------------------------------------------------------------------------------------

static func _style(l: Label3D, L) -> String:
	if l.has_meta("sign"): return l.get_meta("sign")
	var z := l.global_basis.z.normalized()
	if absf(z.dot(Vector3.UP)) > 0.8: return "floor"
	var region := _region(l.global_position)
	var base: String = REGION_STYLE.get(region, "plaza")
	var c := l.modulate
	var lum := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	if lum < 0.35: return "print"
	if l.outline_size >= 16 and not l.shaded: return "neon" if base == "plaza" else "lit"
	# Grudd's motivational posters: two lines of small print on a sheet, in yard colours
	if base == "industrial" and l.outline_size == 14 and l.pixel_size < 0.003: return "poster"
	if l.has_meta("hint"): return "enamel"
	return base

## Dock Plaza has no mood region of its own (it is the default look); its square and shopfronts
const PLAZA := Rect2(-30, 8, 60, 44)

static func _region(p: Vector3) -> String:
	if PLAZA.has_point(Vector2(p.x, p.z)): return "plaza"
	var Mood = load("res://scripts/systems/area_mood.gd")
	var best := ""
	var best_d := 15.0   # metres outside a region that still counts as in it
	for k in Mood.MOODS:
		var r: Rect2 = Mood.MOODS[k]["rect"]
		var d := _rect_dist(r, Vector2(p.x, p.z))
		if d < best_d: best_d = d; best = k
	for r in [Mood.FREIGHT_GANGWAY["rect"], Mood.FREIGHT_APPROACH["rect"]]:
		var d := _rect_dist(r, Vector2(p.x, p.z))
		if d < best_d: best_d = d; best = "freight"
	return best

static func _rect_dist(r: Rect2, q: Vector2) -> float:
	var dx := maxf(maxf(r.position.x - q.x, 0.0), q.x - r.end.x)
	var dy := maxf(maxf(r.position.y - q.y, 0.0), q.y - r.end.y)
	return Vector2(dx, dy).length()

static func font(key: String, weight := 0) -> Font:
	var id := key + str(weight)
	if _fonts.has(id): return _fonts[id]
	var ff: FontFile = preload("res://scripts/level/load246/load246_fonts.gd").cached(key, FONTS[key])   # load246: glyphs drawn on an earlier run
	if ff == null:
		var base: FontFile = load(FONTS[key])
		ff = base.duplicate()
		ff.multichannel_signed_distance_field = true
		ff.msdf_pixel_range = 14
		ff.msdf_size = 64
		ff.generate_mipmaps = true
		preload("res://scripts/level/load246/load246_fonts.gd").made(key, FONTS[key], ff)
	var f: Font = ff
	if weight > 0:
		var fv := FontVariation.new(); fv.base_font = ff
		fv.variation_opentype = { TextServerManager.get_primary_interface().name_to_tag("wght"): weight }
		f = fv
	_fonts[id] = f
	return f

static func _apply(l: Label3D, style: String) -> void:
	var s: Array = STYLES[style]
	var cap := l.pixel_size * l.font_size * 0.7
	var header := cap >= 0.28 or (l.text.length() <= 16 and cap >= 0.2)
	var fk: String = s[0] if header else s[2]
	var fw: int = s[1] if header else s[3]
	l.font = font(fk, fw)
	l.set_meta("sign_header", header)
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	var c := l.modulate
	match style:
		"neon":
			# the tube is the colour; a soft darker halo of the same hue instead of a black cartoon outline
			l.shaded = false
			l.outline_size = s[4]
			l.outline_modulate = Color(c.r * 0.45, c.g * 0.45, c.b * 0.45, 0.9)
			l.modulate = Color(minf(c.r * 1.35, 1.6), minf(c.g * 1.35, 1.6), minf(c.b * 1.35, 1.6), c.a)
		"lit":
			l.shaded = false
			l.outline_size = s[4]
			l.outline_modulate = Color(c.r * 0.3, c.g * 0.25, c.b * 0.2, 0.85)
		"floor":
			# road paint: flat, slightly worn, lit by the sun like the paving around it
			l.shaded = true
			l.outline_size = 0
			l.modulate = Color(c.r * 0.95, c.g * 0.93, c.b * 0.88, minf(c.a, 0.62))
		"print":
			l.shaded = true
			l.outline_size = 0
			l.modulate = Color(c.r, c.g, c.b, c.a)
		_:
			l.shaded = s[5] and not l.has_meta("lit_behind")
			# lettering that used to lean on a heavy outline for contrast: lift it a touch now it is lit
			if l.outline_size > 0 and s[4] > 0:
				l.outline_size = s[4]
				l.outline_modulate = Color(0.08, 0.05, 0.03, 0.55)
			else:
				l.outline_size = 0
			if s[5]:
				l.modulate = Color(minf(c.r * 1.08, 1.0), minf(c.g * 1.08, 1.0), minf(c.b * 1.08, 1.0), c.a)
	if l.font_size < 64:
		# more texels per letter for the small print; same size in metres
		l.pixel_size *= float(l.font_size) / 64.0
		l.outline_size = roundi(l.outline_size * 64.0 / l.font_size)
		l.font_size = 64
	l.set_meta("sign_style", style)

## ---- fitting text to its board ---------------------------------------------------------------------

## every mesh in the level bucketed by 4 m cells of its world centre
static func _mesh_grid(L) -> Dictionary:
	var g := {}
	for m in L.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null: continue
		var ab := mi.get_aabb()
		var c := mi.global_transform * ab.get_center()
		if (ab.size * mi.global_basis.get_scale()).length() > 40.0:
			if not g.has("big"): g["big"] = []
			g["big"].append(mi)
			continue
		var k := Vector3i(floori(c.x / 4.0), floori(c.y / 4.0), floori(c.z / 4.0))
		if not g.has(k): g[k] = []
		g[k].append(mi)
	return g

## [mesh, Rect2 of its face in the label's plane (label-local metres), depth behind, side] or null
static func _board(l: Label3D, grid: Dictionary):
	var inv := l.global_transform.affine_inverse()
	var p := l.global_position
	var k0 := Vector3i(floori(p.x / 4.0), floori(p.y / 4.0), floori(p.z / 4.0))
	var best = null
	var best_area := INF
	var sc := l.global_basis.get_scale()
	var pools: Array = []
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var k := k0 + Vector3i(dx, dy, dz)
				if grid.has(k): pools.append(grid[k])
	if grid.has("big"): pools.append(grid["big"])
	for pool in pools:
		for mi: MeshInstance3D in pool:
			var ab := mi.get_aabb()
			var lo := Vector3(INF, INF, INF); var hi := -lo
			for i in 8:
				var q: Vector3 = inv * (mi.global_transform * ab.get_endpoint(i))
				lo = lo.min(q); hi = hi.max(q)
			# label-local units are pre-scale; bring them to metres
			lo *= sc; hi *= sc
			if hi.z > 0.06 or hi.z < -0.4: continue        # its face must sit just behind the lettering
			if lo.x > 0.0 or hi.x < 0.0 or lo.y > 0.0 or hi.y < 0.0: continue
			if _emissive(mi): l.set_meta("lit_behind", true)
			var w := hi.x - lo.x; var h := hi.y - lo.y
			if w < 0.45 or h < 0.18: continue
			var area := w * h
			if area > 80.0 or hi.z - lo.z > 0.7:
				if best == null: best = [mi, Rect2(lo.x, lo.y, w, h), -hi.z, -1.0, hi.z - lo.z]   # a wall: lettering painted on it
				continue
			# the nearest face wins (a board right behind the lettering, not a bigger one further back)
			var score := -hi.z * 40.0 + area
			if score < best_area:
				best_area = score
				best = [mi, Rect2(lo.x, lo.y, w, h), -hi.z, 1.0, hi.z - lo.z]
	return best

static func _emissive(mi: MeshInstance3D) -> bool:
	var m := mi.material_override
	if m == null and mi.mesh != null and mi.mesh.get_surface_count() > 0: m = mi.mesh.surface_get_material(0)
	return m is StandardMaterial3D and (m as StandardMaterial3D).emission_enabled

static func _fit(l: Label3D, b: Array, alone: bool) -> void:
	var face: Rect2 = b[1]
	var sc := l.global_basis.get_scale().x
	var W := face.size.x * 0.88
	var H := face.size.y * (0.8 if alone else 2.0)   # shared boards (title + strapline): fit the width only
	var f: Font = l.font
	var px := l.pixel_size * sc
	var fs := l.font_size
	# lettering laid out as fixed lines keeps its lines and shrinks; only wrapped copy re-wraps
	var single := l.autowrap_mode == TextServer.AUTOWRAP_OFF
	if not single and l.width > 0.0: W = minf(W, l.width * px)
	var size := _measure(l.text, f, fs, -1.0 if single else W / px, l.line_spacing)
	var tries := 0
	while (size.x * px > W or size.y * px > H) and tries < 14:
		var k := minf(W / (size.x * px), H / (size.y * px))
		px *= clampf(k, 0.82, 0.97) if single else clampf(sqrt(k), 0.85, 0.97)
		size = _measure(l.text, f, fs, -1.0 if single else W / px, l.line_spacing)
		tries += 1
	l.pixel_size = px / sc
	if not single:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.width = W / px
	if alone:
		# centre it on its board (in the board's plane, at the label's own depth)
		var c := face.get_center() / sc
		var off := l.transform.basis * Vector3(c.x, c.y, 0.0)
		l.position += off

static func _measure(text: String, f: Font, fs: int, width_px: float, spacing: float) -> Vector2:
	var s := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width_px, fs)
	var lines := maxi(1, roundi(s.y / maxf(f.get_height(fs), 1.0)))
	s.y += spacing * (lines - 1)
	return s

## ---- a board for lettering that had nothing behind it ---------------------------------------------------

static var _mats := {}

static func _mat(key: String) -> Material:
	if _mats.has(key): return _mats[key]
	var M = load("res://scripts/mats.gd")
	var m: Material
	match key:
		"wood_dark": m = M.surface("wood", Color(0.36, 0.24, 0.16), 0.0, 0.7, 0.9)
		"wood_trim": m = M.surface("wood", Color(0.62, 0.45, 0.28), 0.0, 0.6, 0.9)
		"cream": m = M.surface("paint", Color(0.93, 0.89, 0.8), 0.05, 0.55, 0.8)
		"enamel": m = M.surface("paint", Color(0.1, 0.2, 0.26), 0.2, 0.35, 0.8)
		"enamel_trim": m = M.surface("paint", Color(0.9, 0.88, 0.8), 0.2, 0.35, 0.8)
		"steel": m = M.surface("paint", Color(0.2, 0.21, 0.22), 0.6, 0.5, 0.8)
		"steel_trim": m = M.surface("hazard", Color.WHITE, 0.3, 0.5, 2.0)
		"rust": m = M.surface("paint", Color(0.36, 0.2, 0.12), 0.5, 0.75, 0.8)
		"bolt": m = M.std(Color(0.55, 0.5, 0.42), 0.8, 0.35)
		"post": m = M.surface("paint", Color(0.16, 0.18, 0.2), 0.5, 0.5, 0.8)
	_mats[key] = m
	return m

## returns [width, height] of the board it built, or null
static func _auto_board(l: Label3D, style: String):
	var px := l.pixel_size
	var wpx := l.width if l.autowrap_mode != TextServer.AUTOWRAP_OFF else -1.0
	var sz := _measure(l.text, l.font, l.font_size, wpx, l.line_spacing) * px
	if sz.x < 0.2 or sz.x > 14.0 or sz.y > 4.0: return null
	var lh := l.font.get_height(l.font_size) * px
	var m := lh * 0.38
	var W := sz.x + m * 2.6
	var H := sz.y + m * 1.6
	var dark := l.modulate.r * 0.3 + l.modulate.g * 0.59 + l.modulate.b * 0.11 > 0.45
	var panel := "cream"
	var trim := "wood_trim"
	match style:
		"painted": panel = "wood_dark" if dark else "cream"; trim = "wood_trim"
		"enamel", "radio", "plaza": panel = "enamel" if dark else "cream"; trim = "enamel_trim"
		"industrial": panel = "steel" if dark else "cream"; trim = "steel_trim"
		"junk": panel = "rust" if dark else "cream"; trim = "steel"
	var n := Node3D.new(); n.name = "SignBoard"
	l.add_child(n)
	var sc := l.global_basis.get_scale().x
	n.scale = Vector3.ONE / sc
	var d := 0.05
	_box(n, Vector3(W, H, d), Vector3(0, 0, -0.012 - d / 2), _mat(panel))
	var t := minf(0.06, H * 0.12)
	for y in [-1, 1]: _box(n, Vector3(W + t, t, d * 1.5), Vector3(0, y * (H / 2), -0.012 - d * 0.5), _mat(trim))
	for x in [-1, 1]: _box(n, Vector3(t, H + t, d * 1.5), Vector3(x * (W / 2), 0, -0.012 - d * 0.5), _mat(trim))
	if style != "painted":
		for x in [-1, 1]:
			for y in [-1, 1]:
				var b := MeshInstance3D.new(); var cm := CylinderMesh.new()
				cm.top_radius = t * 0.28; cm.bottom_radius = t * 0.28; cm.height = 0.02; cm.radial_segments = 8
				b.mesh = cm; b.material_override = _mat("bolt")
				b.rotation.x = PI / 2; b.position = Vector3(x * (W / 2 - t * 1.6), y * (H / 2 - t * 1.6), -0.006)
				b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.add_child(b)
	l.set_meta("sign_board_added", true)
	if l.has_meta("hint_posts_for"): _posts(l, W, H)
	return [W, H, _mat(panel)]

## hint signs stood on a kit board with somebody else's lettering baked into it; hide it and stand the
## new enamel board on a pair of posts instead (the kit's collider stays)
static func _strip_hint_kit(l: Label3D) -> void:
	var n := l.get_parent() as Node3D
	if n == null or n.has_meta("hint_posts"): return
	n.set_meta("hint_posts", true)
	for c in n.get_children():
		if c is Label3D: continue
		for v in c.find_children("*", "VisualInstance3D", true, false): (v as VisualInstance3D).visible = false
		if c is VisualInstance3D: (c as VisualInstance3D).visible = false
	l.set_meta("hint_posts_for", n)

static func _posts(l: Label3D, W: float, H: float) -> void:
	var n: Node3D = l.get_meta("hint_posts_for")
	var bottom := l.position.y - H / 2.0
	for x in [-1, 1]:
		var p := MeshInstance3D.new(); var cm := CylinderMesh.new()
		cm.top_radius = 0.045; cm.bottom_radius = 0.05; cm.height = bottom + H * 0.9; cm.radial_segments = 10
		p.mesh = cm; p.material_override = _mat("post")
		p.position = Vector3(l.position.x + x * W * 0.36, cm.height / 2.0, 0.0)
		n.add_child(p)
	var base := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(W * 0.9, 0.12, 0.3)
	base.mesh = bm; base.material_override = _mat("post"); base.position = Vector3(l.position.x, 0.06, 0)
	n.add_child(base)

static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm; mi.material_override = mat; mi.position = pos
	parent.add_child(mi)
	return mi

## ---- Grudd Industries mark ------------------------------------------------------------------------------

const ICON := "res://textures/signs/grudd_icon.png"

## the company's own lettering (gate, billboard, gantry, freight sheds) carries the hard hat mark
static func _is_grudd(l: Label3D) -> bool:
	if args_has("--no-grudd-logo"): return false
	var t := l.text.to_upper()
	if t.begins_with("GRUDD INDUSTRIES") or t.begins_with("GRUDD WORKS") or t.begins_with("GRUDDCO FREIGHT"): return true
	return t == "GRUDD" and l.pixel_size * l.font_size > 0.6

static func args_has(a: String) -> bool:
	return OS.get_cmdline_user_args().has(a)

## the mark to the left of the first line; the lettering shifts right to make room
static func _logo_beside(l: Label3D) -> void:
	var f: Font = l.font
	var first := l.text.split("\n")[0]
	var px := l.pixel_size
	var tw := f.get_string_size(first, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * px
	var lines := l.text.split("\n").size()
	var lh := f.get_height(l.font_size) * px
	var s := lh * (1.6 if lines == 1 else 2.0)  # square texture; the hard hat fills its width, about half its height
	var shift := s * 0.6
	l.position += l.transform.basis * Vector3(shift, 0, 0) / l.scale.x
	var sp := Sprite3D.new()
	sp.texture = load(ICON)
	sp.pixel_size = s / 512.0
	sp.shaded = l.shaded
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	sp.double_sided = false
	sp.name = "GruddMark"
	var wide := tw
	if lines > 1:
		for line in l.text.split("\n"): wide = maxf(wide, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * px)
	sp.position = Vector3(-(wide / 2.0 + s * 0.6), 0, 0.004) / px * px
	sp.position /= l.global_basis.get_scale().x
	l.add_child(sp)
	if not l.shaded: sp.modulate = Color(1.15, 1.15, 1.15)

## ---- debug ------------------------------------------------------------------------------------------

static func _dump(L) -> void:
	var n := 0
	for l: Label3D in L.find_children("*", "Label3D", true, false):
		n += 1
		var p := l.global_position
		print("[sign] %s | (%.0f,%.1f,%.0f) fs=%d px=%.4f ol=%d sh=%s col=%s" % [l.text.replace("\n", " / ").left(48), p.x, p.y, p.z, l.font_size, l.pixel_size, l.outline_size, l.shaded, l.modulate.to_html(false)])
	print("[sign] total ", n)
