extends RefCounted
## Sign dressing: turns the flat boards that carry Skyharbor's lettering into made objects that belong where
## they hang. Called by zz_signs.gd for each sign once its lettering is styled and fitted.
##  - a moulded frame round the board (brass in the plaza, wood in the market and gardens, painted steel with a
##    hazard band in the works, rusty offcuts in the junkyard, cream enamel round the mast),
##  - district shapes: rounded "pill" ends on plaza shop boards, a crest on market boards, an antenna with a
##    blinking tip on radio-district boards,
##  - raised lettering: big titles stand off the board with a few darker layers behind (letters cut from board),
##  - a round pictogram badge on the side of shop and place-name boards (cup for the cafe, fish for the fish
##    stall ...), from res://textures/signs/pictos.png (source art/sign_pictos.py),
##  - marquee bulbs and goose-neck lamps over plaza shopfronts, with a soft wash of lamp light on the board,
##  - boards that floated get fixed to the world: standoff brackets to the wall behind them, hanging rods to
##    whatever is overhead, or posts to the floor (sign_mounts.gd, after the first physics frame).
## Each sign's dressing is merged into one mesh per material, so it costs a draw call or three.
## `--no-sign-dress` leaves it all out; `--no-sign-raise`, `--no-sign-pictos`, `--no-sign-lamps`,
## `--no-sign-mounts` turn single parts off.

const Device := preload("res://scripts/device.gd")
const M := preload("res://scripts/mats.gd")
const LookTrim := preload("res://scripts/level/look_trim.gd")
const PICTOS := "res://textures/signs/pictos.png"
## the cells of pictos.png, 8 to a row (same order as art/sign_pictos.py)
const PICTO_NAMES := ["cup", "gear", "nut", "fish", "bread", "dumpling", "hat", "lantern", "kite", "fruit", "leaf",
	"wrench", "bolt", "cog_tea", "arrow", "bot", "radio", "hook", "flower", "coin", "box", "clock", "bird", "balloon",
	"ticket", "coffee_bag", "warning", "crane", "vault", "music", "sail"]
## first match wins; checked against the label's first line
const PICTO_WORDS := [
	["KETTLE", "cup"], ["TEA", "cup"], ["COFFEE", "cup"], ["BROTH", "cup"], ["GIZMART", "bot"], ["LUG NUT", "nut"],
	["CHARMS", "nut"], ["FISH", "fish"], ["BREAD", "bread"], ["PANTRY", "bread"], ["DUMPLING", "dumpling"],
	["HATS", "hat"], ["LANTERN", "lantern"], ["KITE", "kite"], ["SAIL", "sail"], ["FRUIT", "fruit"],
	["SPICE", "leaf"], ["SPROCKET", "gear"], ["GEARS", "gear"], ["FAN PARTS", "gear"], ["SORTING WORKS", "gear"],
	["REPAIR", "wrench"], ["SALVAGE", "wrench"], ["JUNKYARD", "wrench"], ["SCRAP", "wrench"], ["RADIO", "radio"],
	["SIGNAL MAST", "radio"], ["SAVINGS", "vault"], ["CLOCK", "clock"], ["PIGEON", "bird"], ["BALLOON", "balloon"],
	["TICKETS", "ticket"], ["CRANE YARD", "crane"], ["BLOSSOM", "flower"], ["GARDEN", "flower"],
	["CONSERVATORY", "flower"], ["HIVE", "flower"], ["COLD STORE", "box"], ["CARGO", "box"], ["DEPOT", "box"],
	["LOST & FOUND", "box"], ["CONTAINER", "box"], ["CABLEWAY", "hook"], ["CABLE LINE", "hook"],
	["SKY-FRUIT", "fruit"], ["PROP-POPS", "fruit"], ["MARKET TERRACE", "lantern"], ["TERRACE MARKET", "lantern"],
	["GULLWING", "bird"], ["PIER", "sail"], ["SKY BERTH", "sail"], ["SKY FREIGHT", "box"],
	["SCRAPLINE", "wrench"], ["LANTERN BRIDGE", "lantern"], ["BOLT", "bolt"],
]
## per style: [frame material key, badge disc colour, badge icon colour]
const FRAME := {
	"plaza": ["brass", Color(0.12, 0.2, 0.24), Color(1.0, 0.86, 0.5)],
	"neon": ["brass", Color(0.086, 0.137, 0.169), Color(1.0, 0.86, 0.5)],
	"enamel": ["enamel_trim", Color(0.1, 0.2, 0.26), Color(0.93, 0.89, 0.8)],
	"painted": ["wood_trim", Color(0.93, 0.89, 0.8), Color(0.3, 0.2, 0.12)],
	"industrial": ["steel", Color(0.95, 0.72, 0.1), Color(0.12, 0.12, 0.13)],
	"junk": ["rust", Color(0.2, 0.21, 0.22), Color(0.95, 0.62, 0.25)],
	"radio": ["enamel_trim", Color(0.85, 0.3, 0.22), Color(0.98, 0.95, 0.88)],
}

static var _mats := {}
static var _boards_done := {}
static var mounts: Array = []   # [label, root, W, H, style] for sign_mounts.gd
static var stats := {}
static var _flags := {}

static func reset() -> void:
	_boards_done = {}; mounts = []; stats = {}
	var a := OS.get_cmdline_user_args()
	for k in ["raise", "pictos", "lamps", "mounts"]: _flags[k] = not a.has("--no-sign-" + k)

static func _flag(k: String) -> bool:
	return _flags.get(k, true)

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-sign-dress")

static func _stat(k: String) -> void:
	stats[k] = stats.get(k, 0) + 1

static func mat(key: String) -> Material:
	if _mats.has(key): return _mats[key]
	var m: Material
	match key:
		"brass": m = M.brass()
		"wood_trim": m = M.surface("wood", Color(0.55, 0.38, 0.22), 0.0, 0.6, 0.9)
		"wood_dark": m = M.surface("wood", Color(0.32, 0.21, 0.13), 0.0, 0.7, 0.9)
		"enamel_trim": m = M.surface("paint", Color(0.9, 0.87, 0.78), 0.2, 0.35, 0.8)
		"steel": m = M.surface("paint", Color(0.2, 0.21, 0.22), 0.6, 0.5, 0.8)
		"dark": m = M.surface("paint", Color(0.11, 0.12, 0.13), 0.5, 0.45, 0.8)
		"rust": m = M.surface("paint", Color(0.42, 0.22, 0.12), 0.5, 0.8, 0.8)
		"hazard": m = M.hazard()
		"bolt": m = M.std(Color(0.55, 0.5, 0.42), 0.8, 0.35)
		"bulb": m = M.glow(Color(1.0, 0.8, 0.5), 2.6)
		"bulb_red": m = M.glow(Color(1.0, 0.2, 0.15), 3.5)
		"lamp_in": m = M.glow(Color(1.0, 0.85, 0.6), 2.0)
		"wash":
			var s := StandardMaterial3D.new()
			s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			s.albedo_color = Color(1.0, 0.78, 0.5, 0.22)
			var g := GradientTexture2D.new()
			g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.0); g.fill_to = Vector2(0.5, 1.0)
			var gr := Gradient.new(); gr.set_color(0, Color.WHITE); gr.set_color(1, Color(1, 1, 1, 0)); g.gradient = gr
			g.width = 64; g.height = 64
			s.albedo_texture = g
			s.cull_mode = BaseMaterial3D.CULL_BACK
			m = s
		_:
			if key.begins_with("disc_"):
				m = M.surface("paint", Color.html(key.substr(5)), 0.2, 0.4, 0.8)
	_mats[key] = m
	return m

## ---- one sign ---------------------------------------------------------------------------------------------

## face: the board's face in label-local metres (x right, y up); z: the face plane (metres, label-local, +z out);
## auto: zz_signs built this board itself (it already has a trim and bolts); key: shared-board id
static func dress(l: Label3D, style: String, face: Rect2, z: float, auto: bool, key: String, header: bool, bmat: Material) -> void:
	if not FRAME.has(style): return
	var W := face.size.x; var H := face.size.y
	if W < 0.5 or H < 0.2 or W > 16.0 or H > 6.0: return
	var sc := l.global_basis.get_scale().x
	var root := Node3D.new(); root.name = "SignDress"
	l.add_child(root)
	root.scale = Vector3.ONE / sc
	var P: Array = []   # [mesh, transform, material key]
	var first_on_board := not _boards_done.has(key)
	_boards_done[key] = true
	var c := face.get_center()
	var fx: String = FRAME[style][0]
	if first_on_board:
		var t := clampf(minf(W, H) * 0.07, 0.035, 0.12)
		if l.has_meta("sign_backing"):
			P.append([_boxm(Vector3(W, H, 0.06)), Transform3D(Basis(), Vector3(c.x, c.y, z - 0.04)), "disc_16232b"])
		if not auto and style != "junk":
			# moulded frame (junkyard boards stay raw: patches and bolts only): a deep back lip and a lighter, slimmer front bead
			_frame(P, c, W, H, z, t, fx, 0.07)
			_stat("frame")
		match style:
			"plaza", "neon":
				if H < W * 0.4 and H < 1.4:
					var bm: Material = bmat if bmat else (mat("disc_16232b") if style == "neon" else mat("dark"))
					for s in [-1, 1]: _pill_end(P, bm, c + Vector2(s * W / 2.0, 0), H, z, fx)
					_stat("pill")
				if W >= 2.2 and header and l.text.length() <= 24 and _flag("lamps"): _marquee(P, c, W, H, z, t)
			"painted":
				_crest(P, c, W, H, z, t)
			"industrial":
				if H >= 0.35:
					var bh := clampf(H * 0.12, 0.05, 0.16)
					P.append([_boxm(Vector3(W, bh, 0.03)), Transform3D(Basis(), Vector3(c.x, c.y - H / 2.0 + bh / 2.0 + t, z + 0.015)), "hazard"])
				_bolts(P, c, W, H, z + 0.075, t)
			"junk":
				_junk_patches(P, l, c, W, H, z, t)
				_bolts(P, c, W, H, z + 0.075, t)
			"radio":
				_antenna(P, c, W, H, z)
		if _flag("lamps") and header and style in ["plaza", "painted"] and W >= 2.4 and H <= 2.0 and _vertical(l):
			_goosenecks(P, root, c, W, H, z)
	# badges only go on boards that were already part of a building or stall (a board zz_signs had to add can sit
	# half inside a wall, and a badge sticking out of the masonry looks wrong)
	if header and _flag("pictos") and first_on_board and not auto and not l.has_meta("sign_no_badge"):
		var icon := _picto_for(l.text)
		if icon != "": _badge(P, root, l, c, W, H, z, style, icon)
	_merge(root, P)
	if header and _flag("raise") and not Device.phone() and not l.has_meta("lit_behind"):
		_raise(l)
	if auto and _flag("mounts") and not l.has_meta("hint_posts_for"): mounts.append([l, root, face, z, style])

static func _vertical(l: Label3D) -> bool:
	return absf(l.global_basis.z.normalized().dot(Vector3.UP)) < 0.3

static func _boxm(s: Vector3) -> Mesh:
	var b := BoxMesh.new(); b.size = s; return b

static func _cylm(r: float, h: float, seg := 16) -> Mesh:
	var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = h; cm.radial_segments = seg; cm.rings = 1
	return cm

static func _frame(P: Array, c: Vector2, W: float, H: float, z: float, t: float, fx: String, depth: float) -> void:
	# back lip (dark), proud of the face, then a front bead in the frame material
	for y in [-1, 1]:
		P.append([_boxm(Vector3(W + t * 2.0, t * 1.4, depth)), Transform3D(Basis(), Vector3(c.x, c.y + y * (H / 2.0 + t * 0.3), z + depth / 2.0 - 0.01)), "dark"])
		P.append([_boxm(Vector3(W + t * 1.2, t * 0.8, depth * 0.5)), Transform3D(Basis(), Vector3(c.x, c.y + y * (H / 2.0 + t * 0.25), z + depth + 0.005)), fx])
	for x in [-1, 1]:
		P.append([_boxm(Vector3(t * 1.4, H + t * 2.0, depth)), Transform3D(Basis(), Vector3(c.x + x * (W / 2.0 + t * 0.3), c.y, z + depth / 2.0 - 0.01)), "dark"])
		P.append([_boxm(Vector3(t * 0.8, H + t * 1.2, depth * 0.5)), Transform3D(Basis(), Vector3(c.x + x * (W / 2.0 + t * 0.25), c.y, z + depth + 0.005)), fx])

static func board_mat(mi: MeshInstance3D) -> Material:
	var m := mi.material_override
	if m == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
		m = mi.get_surface_override_material(0)
		if m == null: m = mi.mesh.surface_get_material(0)
	return m if m else mat("dark")

static func _pill_end(P: Array, bm, at: Vector2, H: float, z: float, fx: String) -> void:
	# a half-round end cap the height of the board (its inner half buried in the board, behind the face) with
	# a rim, so the board reads as a rounded sign
	var r := H / 2.0
	var b := Basis(Vector3.RIGHT, PI / 2.0)
	P.append([_cylm(r, 0.06, 20), Transform3D(b, Vector3(at.x, at.y, z - 0.035)), bm])
	P.append([_cylm(r + 0.04, 0.05, 20), Transform3D(b, Vector3(at.x, at.y, z - 0.07)), fx])

static func _marquee(P: Array, c: Vector2, W: float, H: float, z: float, t: float) -> void:
	var n := int(W / 0.32)
	var sp := SphereMesh.new(); sp.radius = 0.04; sp.height = 0.08; sp.radial_segments = 8; sp.rings = 4
	for y in [1]:   # top edge only: straplines often hang just under a shop board
		for i in n:
			var x := c.x - W / 2.0 + (i + 0.5) * W / n
			P.append([sp, Transform3D(Basis(), Vector3(x, c.y + y * (H / 2.0 + t * 0.25), z + 0.11)), "bulb"])
	_stat("marquee")

static func _crest(P: Array, c: Vector2, W: float, H: float, z: float, t: float) -> void:
	# a shallow carved pediment on top, with a little finial at each end
	var pw := minf(W * 0.45, 2.2); var ph := clampf(H * 0.28, 0.1, 0.45)
	var pr := PrismMesh.new(); pr.size = Vector3(pw, ph, 0.06)
	P.append([pr, Transform3D(Basis(), Vector3(c.x, c.y + H / 2.0 + t * 0.6 + ph / 2.0, z + 0.03)), "wood_trim"])
	var sp := SphereMesh.new(); sp.radius = t * 0.9; sp.height = t * 1.8; sp.radial_segments = 8; sp.rings = 4
	for s in [-1, 1]:
		P.append([sp, Transform3D(Basis(), Vector3(c.x + s * (W / 2.0 + t * 0.3), c.y + H / 2.0 + t * 1.2, z + 0.04)), "wood_trim"])
	_stat("crest")

static func _bolts(P: Array, c: Vector2, W: float, H: float, z: float, t: float) -> void:
	var cm := _cylm(t * 0.3, 0.025, 6)
	for x in [-1, 1]:
		for y in [-1, 1]:
			P.append([cm, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(c.x + x * (W / 2.0 + t * 0.25), c.y + y * (H / 2.0 + t * 0.25), z)), "bolt"])

static func _junk_patches(P: Array, l: Label3D, c: Vector2, W: float, H: float, z: float, t: float) -> void:
	# a welded-on offcut over one corner and a strap across the other: knocked together from scrap
	var h := absi(hash(l.text)) % 4
	var sx := -1 if h % 2 == 0 else 1
	var pw := minf(W * 0.18, 0.6); var ph := minf(H * 0.35, 0.4)
	var b := Basis(Vector3.BACK, 0.18 * sx)
	P.append([_boxm(Vector3(pw, ph, 0.02)), Transform3D(b, Vector3(c.x + sx * (W / 2.0 - pw * 0.3), c.y + H / 2.0 - ph * 0.3, z + 0.085)), "rust"])
	var b2 := Basis(Vector3.BACK, -0.5 * sx)
	P.append([_boxm(Vector3(t * 0.7, minf(H * 0.7, 0.6), 0.02)), Transform3D(b2, Vector3(c.x - sx * (W / 2.0 - t), c.y - H / 2.0 + t * 1.5, z + 0.085)), "steel"])
	_stat("junk")

static func _antenna(P: Array, c: Vector2, W: float, H: float, z: float) -> void:
	var x := c.x + W / 2.0 - 0.12
	var h := clampf(H * 0.8, 0.35, 0.9)
	P.append([_cylm(0.012, h, 6), Transform3D(Basis(), Vector3(x, c.y + H / 2.0 + h / 2.0, z + 0.03)), "steel"])
	var sp := SphereMesh.new(); sp.radius = 0.035; sp.height = 0.07; sp.radial_segments = 8; sp.rings = 4
	P.append([sp, Transform3D(Basis(), Vector3(x, c.y + H / 2.0 + h, z + 0.03)), "bulb_red"])
	_stat("antenna")

static func _goosenecks(P: Array, root: Node3D, c: Vector2, W: float, H: float, z: float) -> void:
	# two shaded lamps on curved arms over the top edge, leaning out to light the lettering
	var xs := [c.x - W * 0.3, c.x + W * 0.3]
	for x in xs:
		var top := c.y + H / 2.0
		P.append([_cylm(0.018, 0.35, 6), Transform3D(Basis(), Vector3(x, top + 0.17, z + 0.03)), "dark"])
		P.append([_cylm(0.018, 0.5, 6), Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - 0.5), Vector3(x, top + 0.42, z + 0.25)), "dark"])
		var shade := CylinderMesh.new(); shade.top_radius = 0.04; shade.bottom_radius = 0.13; shade.height = 0.14; shade.radial_segments = 12; shade.rings = 1
		var lb := Basis(Vector3.RIGHT, -0.55)
		P.append([shade, Transform3D(lb, Vector3(x, top + 0.5, z + 0.48)), "dark"])
		var bulb := _cylm(0.1, 0.01, 12)
		P.append([bulb, Transform3D(lb, Vector3(x, top + 0.5, z + 0.48) + lb * Vector3(0, -0.07, 0)), "lamp_in"])
		if not Device.lite():
			# a soft pool of lamp light on the board under each lamp
			var q := QuadMesh.new(); q.size = Vector2(minf(W * 0.5, 1.6), H * 1.0)
			var mi := MeshInstance3D.new(); mi.mesh = q; mi.material_override = mat("wash")
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3(x, c.y + H * 0.0, z + 0.075)
			root.add_child(mi)
	_stat("lamps")

## big lettering stands proud of its board: the label moves out and a few darker copies fill the depth.
## Everything already hung on the label (its board, frame, logo) moves back by the same amount.
static func _raise(l: Label3D) -> void:
	var sc := l.global_basis.get_scale().x
	var cap := l.pixel_size * l.font_size * 0.7 * sc
	if cap < 0.3: return
	var depth := clampf(cap * 0.12, 0.03, 0.12)
	var d := depth / sc
	l.position += l.transform.basis * Vector3(0, 0, d)
	for ch in l.get_children():
		if ch is Node3D: (ch as Node3D).position.z -= d
	var layers := 3 if cap < 0.8 else 4
	var base := l.modulate
	for i in layers:
		var k := float(i + 1) / float(layers + 1)
		var c := Label3D.new()
		for prop in ["text", "font", "font_size", "pixel_size", "width", "autowrap_mode", "horizontal_alignment",
				"vertical_alignment", "line_spacing", "shaded", "texture_filter", "double_sided", "uppercase", "offset",
				"justification_flags"]:
			c.set(prop, l.get(prop))
		c.name = "Raise%d" % i
		c.set_meta("sign_skip", true)
		var dk := 0.3 + 0.12 * k
		c.modulate = Color(base.r * dk, base.g * dk * 0.95, base.b * dk * 0.9, 1.0)
		c.outline_size = 0
		c.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.position = Vector3(0, 0, -d * k)
		l.add_child(c)
	_stat("raise")

static func _picto_for(text: String) -> String:
	var first := text.split("\n")[0].to_upper()
	if first.length() > 26: return ""
	if first.begins_with("GRUDD"): return ""
	for p in PICTO_WORDS:
		if first.contains(p[0]): return p[1]
	return ""

static var _picto_tex: Texture2D

static func _badge(P: Array, root: Node3D, l: Label3D, c: Vector2, W: float, H: float, z: float, style: String, icon: String) -> void:
	# a round badge clipped to the left end of the board, its pictogram painted on
	var r := clampf(H * 0.62, 0.16, 0.9)
	var x := c.x - W / 2.0 - r * 0.75
	if style in ["plaza", "neon"] and H < W * 0.4 and H < 1.4: x = c.x - W / 2.0 - H / 2.0 - r * 0.55
	var f: Array = FRAME[style]
	var disc_key := "disc_" + (f[1] as Color).to_html(false)
	var b := Basis(Vector3.RIGHT, PI / 2.0)
	P.append([_cylm(r + 0.04, 0.08, 24), Transform3D(b, Vector3(x, c.y, z + 0.04)), f[0]])
	P.append([_cylm(r * 0.9, 0.04, 24), Transform3D(b, Vector3(x, c.y, z + 0.09)), disc_key])
	if _picto_tex == null: _picto_tex = load(PICTOS)
	var idx := PICTO_NAMES.find(icon)
	if idx < 0 or _picto_tex == null: return
	var sp := Sprite3D.new()
	sp.texture = _picto_tex
	sp.region_enabled = true
	sp.region_rect = Rect2((idx % 8) * 128, (idx / 8) * 128, 128, 128)
	sp.pixel_size = (r * 1.5) / 128.0
	sp.modulate = f[2]
	sp.shaded = l.shaded
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	sp.double_sided = false
	sp.position = Vector3(x, c.y, z + 0.115)
	sp.name = "Picto"
	root.add_child(sp)
	_stat("picto")

## ---- merge -------------------------------------------------------------------------------------------------

static func _merge(root: Node3D, P: Array) -> void:
	if P.is_empty(): return
	var by := {}
	var ms := {}
	for p in P:
		var k: String = p[2] if p[2] is String else "m%d" % (p[2] as Material).get_instance_id()
		if not by.has(k): by[k] = []; ms[k] = mat(k) if p[2] is String else p[2]
		by[k].append(p)
	var am := ArrayMesh.new()
	for k in by:
		var st := SurfaceTool.new()
		for p in by[k]:
			st.append_from(p[0], 0, p[1])
		st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, ms[k])
	var mi := MeshInstance3D.new(); mi.mesh = am; mi.name = "Dress"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if Device.lite() else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.visibility_range_end = 140.0
	root.add_child(mi)
	LookTrim.tune(mi, false)   # phones: drawn within 70 m, no shadow
