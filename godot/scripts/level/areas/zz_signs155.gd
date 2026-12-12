extends RefCounted
## sign155: brings below-standard signs up to the sign-pass standard (Spencer 2026-12-08).
##  - Plaza fountain plaque ("CAPT. ODO BRANNIGAN-FLOOP"): the sign pass swapped in a wider font and the text spilled
##    over its little brass box and onto the fountain wall. It now sits on a proper cast plaque: dark patina plate, raised
##    brass border, four bolts and a pedestal lip, lettering fitted to the plate (plaza styles: Archivo Black / Oswald).
## Runs last of the late passes so it sees the sign pass's result. No lights, no instance uniforms (static meshes only).
## `--no-sign155` keeps the old plaque.
const Signs := preload("res://scripts/level/areas/zz_signs.gd")

static var _mats := {}

static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-sign155"): return
	var labels: Array = L.find_children("*", "Label3D", true, false)
	_fountain_plaque(L)
	for l: Label3D in labels:
		if not is_instance_valid(l) or l.has_meta("sign155"): continue
		var t := l.text
		if t.begins_with("TEA  ·  COFFEE") or t.begins_with("NO REFUNDS  ·") or t.begins_with("CHARMS & SPARE"): _tagline_strip(l)
		elif t == "REVERSE\nLINE 2" or t == "OPEN\nBAY 3": _billboard_plate(l)
		elif t == "NOTICES": _notices(l)
		elif t.begins_with("DAYS WITHOUT A"): _incident_board(l)
		elif t.begins_with("LUCKY CLANK"): _clank(l)
		elif t.begins_with("GRUDDCO FREIGHT"): _freight_billboard(l)
		elif t == "GRUDDCO: WE NEVER STOP" or t == "MOVE IT OR BOX IT" or t == "SMILE. YOU'RE ON SHIFT.": _banner_ink(l)
		elif t.begins_with("OFF-WORLD"): _offworld(l)

static func _m(key: String) -> StandardMaterial3D:
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	match key:
		"plate":
			m.albedo_color = Color(0.13, 0.095, 0.065); m.metallic = 0.5; m.roughness = 0.55
		"brass":
			m.albedo_color = Color(0.86, 0.66, 0.3); m.metallic = 0.75; m.roughness = 0.38
		"teal":
			m.albedo_color = Color(0.14, 0.46, 0.5); m.roughness = 0.7
		"stone":
			m.albedo_color = Color(0.62, 0.58, 0.52); m.roughness = 0.9
	_mats[key] = m
	return m

static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size
	mi.mesh = b; mi.material_override = mat; mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## a Label3D sized so the string is exactly `width` m wide (or `max_h` m tall at most)
static func _line(parent: Node3D, text: String, f: Font, width: float, max_h: float, col: Color, pos: Vector3) -> void:
	var fs := 64
	var w_px := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var px := minf(width / maxf(w_px, 1.0), max_h / (fs * 0.95))
	var l := Label3D.new(); l.text = text; l.font = f; l.font_size = fs; l.pixel_size = px
	l.modulate = col; l.outline_size = 0; l.shaded = true; l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	l.position = pos; l.set_meta("sign155", true)
	parent.add_child(l)

static func _fountain_plaque(L) -> void:
	var old: Label3D = null
	for l: Label3D in L.find_children("*", "Label3D", true, false):
		if l.text.begins_with("CAPT. ODO BRANNIGAN"): old = l; break
	if old == null: return
	var holder := old.get_parent() as Node3D
	var at := holder.global_position
	var yaw := holder.global_rotation.y
	var host := holder.get_parent() as Node3D
	var kill: Node = holder
	holder.visible = false          # hides the old brass box and spilling lettering
	kill.queue_free()
	var W := 2.1; var H := 0.74; var Z := 0.0
	var root := Node3D.new(); root.name = "FountainPlaque155"
	host.add_child(root)
	root.global_position = Vector3(at.x, at.y, at.z); root.rotation.y = yaw
	var br := _m("brass"); var pl := _m("plate")
	# pedestal lip under the plate (its back is buried in the rim wall) and the plate itself, set proud of the wall
	_box(root, Vector3(W + 0.2, 0.08, 0.3), Vector3(0, -H / 2 - 0.04, -0.05), _m("stone"))
	_box(root, Vector3(W + 0.1, H + 0.1, 0.3), Vector3(0, 0, -0.07), br)           # raised border
	_box(root, Vector3(W - 0.04, H - 0.04, 0.3), Vector3(0, 0, -0.055), pl)       # recessed field
	Z = 0.1
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var b := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.035; s.height = 0.05
			s.radial_segments = 8; s.rings = 4
			b.mesh = s; b.material_override = br
			b.position = Vector3(sx * (W / 2 - 0.1), sy * (H / 2 - 0.1), Z); b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(b)
	# thin inner rule between title and subtitle
	_box(root, Vector3(W * 0.78, 0.012, 0.02), Vector3(0, -0.02, Z - 0.005), br)
	var gold := Color(0.97, 0.8, 0.42)
	_line(root, "CAPT. ODO BRANNIGAN-FLOOP", Signs.font("archivo"), W * 0.84, 0.17, gold, Vector3(0, 0.17, Z + 0.005))
	_line(root, "FOUNDER OF SKYHARBOR. PROBABLY.", Signs.font("oswald", 500), W * 0.7, 0.1, Color(0.93, 0.86, 0.7), Vector3(0, -0.2, Z + 0.005))

## ---- shop taglines: the line straddled the bottom edge of the neon board and the awning hid half of it; it now sits
## inside the board's lower edge, under the title, small and fully on the dark face
static func _tagline_strip(l: Label3D) -> void:
	var h := l.font.get_height(l.font_size) * l.pixel_size
	if h > 0.13: l.pixel_size *= 0.13 / h
	var tw := l.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size
	if tw > 2.6: l.pixel_size *= 2.6 / tw
	l.position.y = 2.69
	l.position.z = maxf(l.position.z, 0.26)
	l.modulate = Color(1.0, 0.93, 0.74); l.outline_size = 0; l.shaded = false

## ---- billboard prompts on the Depot buttons: the board was fixed but the lettering turns to face you, so the first
## line slid off it. A camera-facing plate sits under the lettering instead.
static var _plate_mat: StandardMaterial3D
static var _rim_mat: StandardMaterial3D

static func _billboard_plate(l: Label3D) -> void:
	for ch in l.get_children():
		if ch.name == "SignBoard" or ch.name == "SignDress" or ch.name.begins_with("Raise") or ch.name == "SignMount": (ch as Node3D).visible = false
	if _plate_mat == null:
		_plate_mat = StandardMaterial3D.new(); _plate_mat.albedo_color = Color(0.07, 0.1, 0.14, 0.9)
		_plate_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _plate_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_plate_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; _plate_mat.render_priority = -2
		_rim_mat = _plate_mat.duplicate(); _rim_mat.albedo_color = Color(0.95, 0.72, 0.2, 1.0); _rim_mat.render_priority = -3
	var sz := l.font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size) * l.pixel_size
	var W := sz.x + 0.3; var H := sz.y + 0.2
	l.outline_size = 0; l.shaded = false; l.modulate = Color(1.0, 0.93, 0.7); l.render_priority = 1
	for pass_i in 2:
		var q := QuadMesh.new(); q.size = Vector2(W + (0.08 if pass_i == 0 else 0.0), H + (0.08 if pass_i == 0 else 0.0))
		var mi := MeshInstance3D.new(); mi.mesh = q; mi.material_override = _rim_mat if pass_i == 0 else _plate_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.name = "Plate155"
		l.add_child(mi)
		preload("res://scripts/level/sort335/sort335.gd").prompt(l, mi, pass_i == 0)   # sort335: sorting offsets, not priorities

## ---- plaza notice board: the heading sat on top of the pinned notes
static func _notices(l: Label3D) -> void:
	var nb := l.get_parent() as Node3D
	l.visible = false; l.set_meta("sign155", true)
	var hdr_y := 2.45
	_box(nb, Vector3(2.9, 0.44, 0.5), Vector3(0, hdr_y, 0.0), _m("teal"))
	_box(nb, Vector3(2.96, 0.05, 0.52), Vector3(0, hdr_y + 0.22, 0.0), _m("brass"))
	_line(nb, "NOTICES", Signs.font("archivo"), 1.5, 0.26, Color(1.0, 0.94, 0.74), Vector3(0, hdr_y, 0.255))
	# the pinned notes: lettering fitted inside its paper (papers are 0.66 m wide)
	for n in nb.find_children("*", "Label3D", false, false):
		var q := n as Label3D
		if q.has_meta("sign155") or q == l or not q.visible: continue
		var wpx := q.font.get_multiline_string_size(q.text, HORIZONTAL_ALIGNMENT_CENTER, -1, q.font_size).x
		var tw := wpx * q.pixel_size
		if tw > 0.58: q.pixel_size *= 0.58 / tw

static func _incident_board(l: Label3D) -> void:
	var board := l.get_parent() as Node3D
	l.position.y += 0.6; l.set_meta("sign155", true)
	for n in board.find_children("*", "Label3D", false, false):
		var q := n as Label3D
		if q.text.is_valid_int():
			q.position.y = 1.6; q.pixel_size *= 0.72

static func _clank(l: Label3D) -> void:
	var tw := l.font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size).x * l.pixel_size
	if tw > 0.58: l.pixel_size *= 0.58 / tw
	l.position.y = 0.76; l.position.x = 0.0
	for c in l.get_parent().get_children():   # the crank sat right behind the lettering: move it beside the chute
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is CylinderMesh and absf(c.position.y - 0.72) < 0.02:
			c.position = Vector3(0.26, 0.42, c.position.z)
	l.outline_size = maxi(l.outline_size, 8)

static func _freight_billboard(l: Label3D) -> void:
	var mark := l.get_node_or_null("GruddMark") as Sprite3D
	var tw := 0.0
	for line in l.text.split("\n"): tw = maxf(tw, l.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size)
	var total := tw + (mark.pixel_size * 512.0 * 1.1 if mark else 0.0)
	if total <= 12.0: return
	var k := 12.0 / total
	l.pixel_size *= k
	l.position.x *= k
	if mark:
		mark.pixel_size *= k; mark.position.x *= k
	l.set_meta("sign155", true)

static func _banner_ink(l: Label3D) -> void:
	l.modulate = Color(0.1, 0.07, 0.04); l.outline_size = 0
	if l.text.begins_with("MOVE IT") or l.text.begins_with("GRUDDCO:"): l.shaded = true

static func _offworld(l: Label3D) -> void:
	l.font = Signs.font("archivo"); l.outline_size = 0; l.shaded = true
	l.modulate = Color(1.0, 0.86, 0.4)
	var tw := l.font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size).x * l.pixel_size
	if tw > 2.4: l.pixel_size *= 2.4 / tw
	var sz := l.font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size) * l.pixel_size
	var par := l.get_parent() as Node3D
	var W := sz.x + 0.5; var H := sz.y + 0.35
	var back := Vector3(0, 0, -0.07)   # just behind the lettering
	var b := Node3D.new(); b.position = l.position + l.transform.basis * back; b.rotation = l.rotation; par.add_child(b)
	_box(b, Vector3(W + 0.1, H + 0.1, 0.06), Vector3.ZERO, _m("brass"))
	_box(b, Vector3(W, H, 0.08), Vector3(0, 0, 0.0), _m("plate"))
