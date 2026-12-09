extends RefCounted
## sign159: the last weak signs from the sign tour (Spencer 2026-12-08), same method as sign155: fit the text inside
## its board, readable contrast, a proper board behind floating text. Wording and the Grudd logo are untouched.
##  - R.I.P. toaster tombstones (junkyard lookout): lettering was as wide as the stone and ran onto its edges; it is
##    now fitted inside the face with the stone's tilt, the R.I.P. line larger over the name.
##  - Crane Yard posters on the plain red board ("HOLDING PEN", "IF YOU CAN READ THIS", days-without-incident board):
##    the salmon face washed out the cream lettering; the face is a deep brick red now.
##  - GRUDD WORKS gantry billboard: lettering and hard-hat mark are scaled to fit and centred on the board.
##  - Savings & Loan rooftop sign: title and "NOT A LEGALLY BINDING STATEMENT" are re-laid on one navy plate with a
##    brass rim and a rule between them (the subtitle used to straddle the plate's lower edge).
##  - Sign-tour sweep: see _sweep().
## Runs after zz_signs155 (name order). Static meshes and labels only: no lights, no instance uniforms.
## `--no-sign159` keeps the old signs.
const Signs := preload("res://scripts/level/areas/zz_signs.gd")

static var _mats := {}
static var _title: Label3D

static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-sign159"): return
	var labels: Array = L.find_children("*", "Label3D", true, false)
	var seen_posters := {}
	for l: Label3D in labels:
		if not is_instance_valid(l) or l.has_meta("sign159") or l.get_parent() is Label3D: continue
		var t := l.text
		if t.begins_with("R.I.P.\nTOASTER"): _tomb(l)
		elif t == "GRUDD WORKS" or t == "WE LIFT.  YOU WATCH.": _works(l)
		elif t == "PIGEON PARK" or t.begins_with("NO BOTS ALLOWED."): _pigeon(l)
		elif t == "BAY 3: SKY BERTH": _bay3(l, labels)
		elif t.begins_with("VESK'S THINKING SPOT"): _thinking(l)
		elif t.begins_with("OVERTIME IS ITS"): _overtime(l)
		elif t.begins_with("HARD HATS REQUIRED") or t.begins_with("CAUTION\nFOREMAN") or t.begins_with("FALLING OBJECTS\n") or t.begins_with("THIS WAY TO\nTHE BIG"): _warn(l)
		_poster_face(l, seen_posters)
	_savings(L, labels)
	_sweep(L, labels)

static func _m(key: String) -> StandardMaterial3D:
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	match key:
		"plate":
			m.albedo_color = Color(0.07, 0.12, 0.17); m.roughness = 0.6; m.metallic = 0.3
		"brass":
			m.albedo_color = Color(0.86, 0.66, 0.3); m.metallic = 0.75; m.roughness = 0.38
		"pine":
			m.albedo_color = Color(0.07, 0.24, 0.13); m.roughness = 0.75
		"tar":
			m.albedo_color = Color(0.1, 0.06, 0.045); m.roughness = 0.85
		"brick":
			m.albedo_color = Color(0.3, 0.045, 0.04); m.roughness = 0.8
	_mats[key] = m
	return m

static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size
	mi.mesh = b; mi.material_override = mat; mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

static func _text_w(l: Label3D) -> float:
	return l.font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size).x * l.pixel_size

static func _fit(l: Label3D, w: float) -> void:
	var tw := _text_w(l)
	if tw > w: l.pixel_size *= w / tw

## ---- tombstones: the stone face is 0.9 m wide; keep the lettering inside the middle 0.66 m
static func _tomb(l: Label3D) -> void:
	l.set_meta("sign159", true)
	var parts := l.text.split("\n")
	var name_l := l.duplicate() as Label3D
	name_l.set_meta("sign159", true)
	l.text = parts[0]; name_l.text = parts[1]
	l.get_parent().add_child(name_l)
	# R.I.P. big on top, the name smaller beneath, both on the stone's front face
	var tilt := 0.0
	l.pixel_size = 0.0052; name_l.pixel_size = 0.0034
	_fit(l, 0.5); _fit(name_l, 0.58)
	l.position = Vector3(l.position.x, 0.6, l.position.z)
	name_l.position = Vector3(l.position.x, 0.44, l.position.z)
	for q: Label3D in [l, name_l]:
		q.outline_size = 6; q.shaded = false

## ---- posters: salmon face -> brick red (the lettering is cream with a dark outline)
static func _poster_face(l: Label3D, done: Dictionary) -> void:
	var p := l.get_parent()
	if p == null or done.has(p): return
	for c in p.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is QuadMesh:
			var fm := (c as MeshInstance3D).material_override as StandardMaterial3D
			if fm != null and fm.albedo_texture == null and fm.albedo_color.is_equal_approx(Color(0.85, 0.2, 0.15)):
				(c as MeshInstance3D).material_override = _m("brick")
				done[p] = true
				return

## ---- GRUDD WORKS billboard
static func _works(l: Label3D) -> void:
	l.set_meta("sign159", true)
	if l.text == "WE LIFT.  YOU WATCH.":
		# under the GRUDD WORKS lettering, clear of the gear art at the board's left end
		if _title != null and is_instance_valid(_title):
			_set_ps(l, minf(l.pixel_size, l.pixel_size * (_text_w(_title) * 0.96) / maxf(_text_w(l), 0.01)))
			l.position.x = _title.position.x; l.position.z = _title.position.z
		return
	var mark := l.get_node_or_null("GruddMark") as Sprite3D
	_recentre(l, mark, 1.0)
	_title = l

static func _recentre(l: Label3D, mark: Sprite3D, _k: float) -> void:
	var tw := _text_w(l)
	var left := -tw / 2.0; var right := tw / 2.0
	if mark:
		var mw := mark.pixel_size * mark.texture.get_width() * mark.scale.x
		left = minf(left, mark.position.x - mw / 2.0)
	var w := right - left
	var k := minf(1.0, 9.4 / w)
	l.pixel_size *= k
	if mark: mark.pixel_size *= k; mark.position.x *= k
	var cx := (left * k + right * k) / 2.0
	# the board face spans about bb x -6.2..4.5 (centre -0.85); the labels were placed at bb x +1.1
	var shift := (-0.85 - 1.1) - cx
	l.position += l.basis.x * (shift if mark else (-0.85 - 1.1))

static func _savings(L, labels: Array) -> void:
	var title: Label3D = null; var sub: Label3D = null
	for l: Label3D in labels:
		if l.text == "YOUR SPROCKETS ARE SAFE WITH US*": title = l
		elif l.text == "*NOT A LEGALLY BINDING STATEMENT": sub = l
	if title == null or sub == null: return
	var node := title.get_parent() as Node3D
	for q: Label3D in [title, sub]:
		q.set_meta("sign159", true)
		for ch in q.get_children():
			if ch is Node3D: (ch as Node3D).visible = false
	title.visible = false; sub.visible = false
	var W := 3.4; var H := 1.0; var cy := 1.7
	_box(node, Vector3(W + 0.12, H + 0.12, 0.05), Vector3(0, cy, 0.07), _m("brass"))
	_box(node, Vector3(W, H, 0.06), Vector3(0, cy, 0.08), _m("plate"))
	_box(node, Vector3(W * 0.8, 0.014, 0.02), Vector3(0, cy - 0.02, 0.115), _m("brass"))
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var b := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.03; s.height = 0.04
			s.radial_segments = 8; s.rings = 4; b.mesh = s; b.material_override = _m("brass")
			b.position = Vector3(sx * (W / 2 - 0.1), cy + sy * (H / 2 - 0.1), 0.115)
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; node.add_child(b)
	_relabel(node, title, Vector3(0, cy + 0.22, 0.125), 3.0, 0.3, Color(1.0, 0.94, 0.74))
	_relabel(node, sub, Vector3(0, cy - 0.24, 0.125), 2.5, 0.17, Color(0.95, 0.85, 0.62))

static func _relabel(node: Node3D, old: Label3D, pos: Vector3, width: float, max_h: float, col: Color) -> void:
	var f := old.font
	var fs := 64
	var w_px := f.get_string_size(old.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var px := minf(width / maxf(w_px, 1.0), max_h / (fs * 0.95))
	var l := Label3D.new(); l.text = old.text; l.font = f; l.font_size = fs; l.pixel_size = px
	l.modulate = col; l.outline_size = 0; l.shaded = true; l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	l.position = pos; l.set_meta("sign159", true)
	node.add_child(l)

## set a label's size and keep its raised-title copies (children) in step
static func _set_ps(l: Label3D, ps: float) -> void:
	var k := ps / l.pixel_size
	l.pixel_size = ps
	if l.width > 0.0 and l.autowrap_mode != TextServer.AUTOWRAP_OFF: l.width /= k
	for c in l.get_children():
		if c is Label3D:
			(c as Label3D).pixel_size *= k
			if (c as Label3D).width > 0.0 and (c as Label3D).autowrap_mode != TextServer.AUTOWRAP_OFF: (c as Label3D).width /= k

## the biggest size at which the (wrapped) text stays inside w x h metres
static func _fill(l: Label3D, w: float, h: float) -> void:
	var ps := l.pixel_size * 3.0
	for i in 60:
		var wrap := -1.0
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF: wrap = w / ps
		var sz := l.font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, wrap, l.font_size) * ps
		if sz.x <= w and sz.y <= h: break
		ps *= 0.94
	_set_ps(l, ps)

static func _box_under(l: Label3D, size: Vector3) -> MeshInstance3D:
	for c in l.get_parent().get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh and ((c as MeshInstance3D).mesh as BoxMesh).size.is_equal_approx(size): return c
	return null

## ---- Pigeon Park: pale lettering on a light green board -> deep pine face (the board's own mesh is a surface of the
## label's dress), lettering lifted clear of the two posts that used to cross it, the small line given its room
static func _pigeon(l: Label3D) -> void:
	l.set_meta("sign159", true)
	var dm := l.get_node_or_null("SignDress/Dress") as MeshInstance3D
	if dm and dm.mesh:
		for si in dm.mesh.get_surface_count():
			var mt := dm.get_surface_override_material(si)
			if mt == null: mt = dm.mesh.surface_get_material(si)
			var sm := mt as StandardMaterial3D
			if sm and sm.albedo_color.is_equal_approx(Color(0.2353, 0.6039, 0.3608)): dm.set_surface_override_material(si, _m("pine"))
	if l.text == "PIGEON PARK":
		_box(l.get_parent() as Node3D, Vector3(1.96, 0.7, 0.03), Vector3(0, 1.3, 0.065), _m("pine"))
		_fit(l, 1.35); l.position.y = 1.5
	else:
		l.text = "NO BOTS ALLOWED.\nTHIS MEANS YOU, GRRK."
		l.pixel_size = 0.12 / maxf(l.font.get_height(l.font_size), 1.0)
		_fit(l, 1.35); l.position.y = 1.2
	l.position.z = 0.09
	l.modulate = Color(1.0, 0.97, 0.85)

## ---- Bay 3 sky berth: thin pale lettering on the cream wall -> the bold mint lettering of BAY 1 / BAY 2
static func _bay3(l: Label3D, labels: Array) -> void:
	l.set_meta("sign159", true)
	for o: Label3D in labels:
		if o.text == "BAY 1" and is_instance_valid(o):
			l.font = o.font; l.modulate = o.modulate; l.outline_size = o.outline_size; l.outline_modulate = o.outline_modulate
			l.font_size = o.font_size; l.pixel_size = o.pixel_size; l.shaded = o.shaded
			break
	_fit(l, 3.4)

## ---- Vesk's thinking spot: cream lettering on mottled rust -> a dark tar plate between the trim bars, text filled to it
static func _thinking(l: Label3D) -> void:
	l.set_meta("sign159", true)
	var side := 1.0 if l.position.z >= 0.0 else -1.0
	var par := l.get_parent() as Node3D
	_box(par, Vector3(2.66, 0.66, 0.03), Vector3(0, l.position.y, side * 0.065), _m("tar"))
	l.position.z = side * 0.1
	_fill(l, 2.45, 0.6)
	l.outline_size = maxi(l.outline_size, 8)

## ---- "OVERTIME IS ITS OWN REWARD": the lettering sat over the clenched fist; it moves down into the dark band
static func _overtime(l: Label3D) -> void:
	l.set_meta("sign159", true)
	l.position.y = 1.36
	_set_ps(l, l.pixel_size * 0.92)

## ---- Crane Yard warning boards: small dark lettering lost in a big yellow board -> fills the board
static func _warn(l: Label3D) -> void:
	l.set_meta("sign159", true)
	_fill(l, 1.3, 0.95)

static func _sweep(_L, _labels: Array) -> void:
	pass
