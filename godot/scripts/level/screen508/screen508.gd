extends Node
## screen508 (2026-12-22): fewer copies of the whole picture on PC (Forward+).
## A material that reads the screen picture (hint_screen_texture) makes the renderer copy the finished picture, and make
## its smaller sizes, in every frame in which any piece with it is inside the view and its draw distance, also when that
## piece is a hundred metres off or behind a wall. A count over the level (57 decks, 16 spots, 8 directions) found one in
## half of all views, mostly the Roof Gardens' falls from 50 m and more.
##   FAR   from FAR_M on, the gardens' falls and water are drawn by a twin whose shader lets the picture show through by
##         its alpha in place of reading it: the same colours and movement, without the few pixels of bending.
##   HEAT  air496's warm air over the dock vents ends at 40 m again (its shader has faded it out by 38 m; the PC draw
##         distance pass had stretched it to 64 m).
## PC only. `--no-screen508` = off. `--screen508-log` prints what was found. Report: /mnt/project-files/manager/screen508/
const Device := preload("res://scripts/device.gd")
const FAR_M := 60.0
const AT := 9.0          # seconds in: after the draw distance pass and the batcher
var L
var t := 0.0
var _codes := {}         # near Shader -> far Shader (null: the text was not as expected, left alone)
var stats := { twins = 0, heat = 0, left = 0 }

static func on() -> bool:
	return Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-screen508")

func _process(dt: float) -> void:
	t += dt
	if t < AT: return
	set_process(false)
	var g: Node = preload("res://scripts/level/o1051/o1051.gd").named(L, "RoofGardens")      # o1051
	if g:
		for m in g.find_children("*", "MeshInstance3D", true, false): _twin(m)
	var a: Node = L.get_node_or_null("Air496")
	if a:
		for h in a.get("heats"):
			if is_instance_valid(h) and h.visibility_range_end > 40.0: h.visibility_range_end = 40.0; stats.heat += 1
	if OS.get_cmdline_user_args().has("--screen508-log"): print("[screen508] ", stats)

func _twin(m: MeshInstance3D) -> void:
	var mat := m.material_override as ShaderMaterial
	if mat == null and m.mesh and m.mesh.get_surface_count() == 1: mat = m.get_active_material(0) as ShaderMaterial
	if mat == null or mat.shader == null or not mat.shader.code.contains("hint_screen_texture"): return
	if m.visibility_range_begin > 0.0 or (m.visibility_range_end > 0.0 and m.visibility_range_end <= FAR_M): return
	if not _codes.has(mat.shader):
		var c := far_code(mat.shader.code)
		var s: Shader = null
		if c != "": s = preload("res://scripts/level/o618/once618.gd").of(c)      # (o631 has drawn it behind the title)
		_codes[mat.shader] = s
	if _codes[mat.shader] == null: stats.left += 1; return
	var fm: ShaderMaterial = mat.duplicate(); fm.shader = _codes[mat.shader]
	var f := MeshInstance3D.new(); f.name = "Far508"; f.mesh = m.mesh; f.material_override = fm
	f.cast_shadow = m.cast_shadow; f.layers = m.layers; f.gi_mode = m.gi_mode; f.sorting_offset = m.sorting_offset
	f.sorting_use_aabb_center = m.sorting_use_aabb_center; f.extra_cull_margin = m.extra_cull_margin
	f.visibility_range_begin = FAR_M; f.visibility_range_end = m.visibility_range_end
	f.visibility_range_end_margin = m.visibility_range_end_margin; f.visibility_range_fade_mode = m.visibility_range_fade_mode
	m.visibility_range_end = FAR_M; m.visibility_range_end_margin = 0.0
	m.add_child(f); stats.twins += 1

## The same shader without the screen picture. What the near shader adds of the picture behind it (`thru`) becomes the
## share that shows through: ALPHA = 1 - thru, and everything else is divided by that alpha so its sum stays the same.
static func far_code(code: String) -> String:
	var edits: Array
	if code.contains("float whiteness"):         # fall_hd.gdshader
		edits = [
			["	vec3 behind = textureLod(screen_tex, SCREEN_UV + off, 0.0).rgb;\n", ""],
			["	vec3 glass = mix(behind, body_col, 0.55);\n", "	vec3 glass = body_col * 0.55;\n"],
			["	vec3 col = mix(glass, white_col, whiteness);\n", "	vec3 col = mix(glass, white_col, whiteness);\n	a = clamp(a, 0.0, 1.0);\n	float thru = 1.0 - a + a * mix(0.85, 0.45, whiteness) * (1.0 - whiteness) * 0.45;\n	float al = max(1.0 - thru, 0.001);\n	float q = a / al;\n"],
			["	ALBEDO = white_col * whiteness * 0.6;\n", "	ALBEDO = min(white_col * whiteness * 0.6 * q, vec3(1.0));\n"],
			["	EMISSION = col * mix(0.85, 0.45, whiteness);\n", "	EMISSION = col * mix(0.85, 0.45, whiteness) * q;\n"],
			["	SPECULAR = 0.55;\n", "	SPECULAR = min(0.55 * q, 1.0);\n"],
			["	BACKLIGHT = vec3(0.4);\n", "	BACKLIGHT = min(vec3(0.4) * q, vec3(1.0));\n"],
			["	ALPHA = clamp(a, 0.0, 1.0);\n", "	ALPHA = al;\n"],
		]
	elif code.contains("float caustic(vec2 p)"):  # water_hd.gdshader (one alpha for the three colours: their mean)
		edits = [
			["	vec3 behind = textureLod(screen_tex, ruv, 0.0).rgb;\n", "	vec3 behind = vec3(1.0);\n"],
			["	vec3 col = mix(behind * mix(vec3(1.0), shallow * 1.6, 0.5), body, clamp(k * 0.92, 0.0, 0.92));\n", "	float bk = clamp(k * 0.92, 0.0, 0.92);\n	vec3 col = body * bk;\n	vec3 th3 = behind * mix(vec3(1.0), shallow * 1.6, 0.5) * (1.0 - bk);\n"],
			["	EMISSION = col * (1.0 - foam * 0.6);\n", "	th3 *= (1.0 - clamp(foam, 0.0, 1.0) * 0.8) * (1.0 - foam * 0.6);\n	float al = clamp(1.0 - dot(th3, vec3(1.0 / 3.0)), 0.05, 1.0);\n	ALBEDO = min(ALBEDO / al, vec3(1.0));\n	EMISSION = col * (1.0 - foam * 0.6) / al;\n"],
			["	SPECULAR = 0.6;\n", "	SPECULAR = min(0.6 / al, 1.0);\n"],
			["	ALPHA = 1.0;\n", "	ALPHA = al;\n"],
		]
	else: return ""
	for e in edits:
		if code.count(e[0]) != 1: return ""
		code = code.replace(e[0], e[1])
	var out := PackedStringArray()
	for l in code.split("\n"): if not l.contains("hint_screen_texture"): out.append(l)
	code = "\n".join(out)
	return "" if code.contains("screen_tex") else code
