extends Node
## mat362: no surface looks plasticky, flat or stretched. Works on the existing materials of level 1's own meshes
## (not Vesk, bots, crowds, Dodger, cutscene sets or signs), PC tier only; `--no-mat362` turns it off and
## `--mat362-log` prints every change. Only material values change (roughness, specular, albedo tint, UV scale):
## no texture, feature or shader change, so no new shader variants, no compile hitch and no cost.
##  - PLASTIC: flat-colour dielectrics glossier than rough 0.62 (Mats.std's 0.5 default and friends) read as moulded
##    plastic under the sun and SSR. They go to rough 0.74 and specular 0.35, keeping their colour.
##  - BRIGHT: lit surfaces whose average albedo (tint x texture average) is above 0.70 linear luminance clip to white
##    under the sun and the grade (the cvd272 finding for glows, here for paint). The tint scales down to 0.60.
##  - DEFAULT: untouched StandardMaterials in a mid colour (rough 1, metal 0, spec 0.5, nothing else) read as chalk.
##    They get rough 0.86 and specular 0.42 so their shape catches some light.
##  - STRETCH: listed UV-mapped pieces whose texture was smeared along one axis get a matching uv1_scale.
## Glass, water, puddles, screens, lenses and anything that glows are left alone.
const Device := preload("res://scripts/device.gd")
const Tex143 := preload("res://scripts/level/tex143/tex143.gd")
const S504 := preload("res://scripts/level/spike504/spike504.gd")   # spike504: the late look is spread over frames by time (--no-spike504)
const SKIP_NODE := ["SkyWorld", "Traffic", "Player", "Vesk", "Dodger", "Enemy", "Bot", "Crowd", "Citizen", "Cutscene", "MovieSet", "Sign", "sign", "Hud", "Pickup", "Collect"]
const SKIP_MAT := ["glass", "water", "puddle", "wet", "chrome", "window", "screen", "lens", "glow", "lamp_bulb", "neon"]
const BRIGHT_MAX := 0.62
const BRIGHT_TO := 0.54
## [node name contains, uv1_scale] for UV-mapped pieces checked on stills
const UNSTRETCH := []

static var ON := not OS.get_cmdline_user_args().has("--no-mat362")
var log_on := OS.get_cmdline_user_args().has("--mat362-log")
var gtime := 0.0
var done := {}          # Material -> true
var counts := {"plastic": 0, "bright": 0, "default": 0, "stretch": 0}

static func wanted() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

func _physics_process(dt: float) -> void:
	if F789.ON and gtime > 0.5 and get_tree().paused: return      # f789: a long title is not play (24 s of it, and the late look came before tex143's textures)
	gtime += dt

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_added)
	# once the level is built (most of it), then after the late look passes and chaos dressing; each pass walks
	# the level 1,500 nodes a frame. Pieces made later (gardens' late batches, side jobs, reactions) are caught as
	# they are added and looked at once a second.
	for at in [0.5, 24.0]:
		while gtime < at: await get_tree().physics_frame
		if Game.level == null or not is_instance_valid(Game.level): return
		if S504.ON and at > 1.0:      # (the first look is under the title: it stays quick)
			var got = await S504.search(self, Game.level, ["GeometryInstance3D"])
			if got == null: return
			await _pass(got[0], true)
		else:
			_early = F789.ON
			await _pass(Game.level.find_children("*", "GeometryInstance3D", true, false))
			if F789.ON: await _again()
		if at > 1.0 and (preload("res://scripts/level/o801/o801.gd").baking or preload("res://scripts/level/o801/o801.gd").checking): get_tree().quit(preload("res://scripts/level/o801/o801.gd").write(self))
	if log_on: print("[mat362] done: %s (%d materials looked at)" % [counts, done.size()])
	while is_inside_tree():
		await get_tree().create_timer(1.0, false).timeout
		if pending.size():
			var l := pending; pending = []
			await _pass(l)
			if log_on: print("[mat362] late: %s" % [counts])

var pending: Array = []
func _added(n: Node) -> void:
	if (n is MeshInstance3D or n is MultiMeshInstance3D) and (gtime >= 24.0 or _early): pending.append(n)

## f789: what the first look left to tex143 and what was built meanwhile (the reaction props, the batches) is looked at once tex143
## is through, as the title goes. It waited for the 24 s look: 2,000 pale rails went darker in one frame, in front of the player
const F789 := preload("res://scripts/level/f789/f789.gd")
const SETTLE := 1.0           # s of play at least (react44 builds in the first)
var _early := false           # keep what is added
var _left := false            # tex143 is through: nothing is left to it
func _again() -> void:
	var tex: Node = Game.level.get_node_or_null("Tex143")
	while gtime < 0.5 + SETTLE or (is_instance_valid(tex) and tex.is_processing()): await get_tree().physics_frame
	_early = false; _left = true
	var l := pending; pending = []
	await _pass(l, S504.ON)
	if log_on: print("[mat362] again: %d pieces, %s" % [l.size(), counts])

## o863 (`--no-o863` = as before): most of the 18,000 pieces of the 24 s look wear paint that has been looked at. That is asked first now, and whose
## child a piece is only for the others, once per parent. It was asked of every piece by name, 2 ms a frame for 80 frames, often in the first fight.
static var O863 := not OS.get_cmdline_user_args().has("--no-o863")
func _skip_near(n: Node, near: Dictionary) -> bool:      # near: parent's id -> its answer, for one frame's share
	var p := n.get_parent(); var id := p.get_instance_id()
	if not near.has(id): near[id] = p != Game.level and _skip(p)
	return near[id] or _skip_one(n)

func _pass(list: Array, by_time := false) -> void:
	var near := {}
	var t0 := Time.get_ticks_usec()
	for i in list.size():
		if by_time:
			if S504.due(t0):
				if not await S504.F.frame(self): return
				t0 = Time.get_ticks_usec(); near.clear()
		elif i % 1500 == 1499: await get_tree().process_frame; near.clear()
		var n = list[i]
		if O863 and UNSTRETCH.is_empty() and is_instance_valid(n) and n.material_override and done.has(n.material_override): continue      # (most of them)
		if not is_instance_valid(n) or not n.is_inside_tree() or not (n is MeshInstance3D or n is MultiMeshInstance3D): continue
		if Game.level == null or not O863 and not Game.level.is_ancestor_of(n): continue
		if not O863 and _skip(n): continue
		var mesh: Mesh = (n as MeshInstance3D).mesh if n is MeshInstance3D else ((n as MultiMeshInstance3D).multimesh.mesh if (n as MultiMeshInstance3D).multimesh else null)
		if mesh == null: continue
		var mats: Array = []
		if n.material_override: mats.append(n.material_override)
		else:
			for s in mesh.get_surface_count():
				var m: Material = (n as MeshInstance3D).get_active_material(s) if n is MeshInstance3D else mesh.surface_get_material(s)
				if m: mats.append(m)
		if O863:
			var fresh := false
			for m in mats: if not done.has(m): fresh = true; break
			if not fresh or not Game.level.is_ancestor_of(n) or _skip_near(n, near): continue
		for m in mats:
			if done.has(m): continue
			if gtime < 24.0 and not _left and Tex143.waiting(m):      # (tex500: tex143 gives it its texture first)
				if _early: pending.append(n)
				continue
			done[m] = true
			if m is StandardMaterial3D: _fix(m, n)
			elif m is ShaderMaterial: _fix_sh(m, n)
		for e in UNSTRETCH:
			if String(n.name).contains(e[0]) and n is MeshInstance3D:
				for m in mats:
					if m is BaseMaterial3D and not done.has([m, "uv"]):
						done[[m, "uv"]] = true; (m as BaseMaterial3D).uv1_scale = e[1]; counts.stretch += 1
						if log_on: print("[mat362] stretch %s uv1_scale %s" % [n.name, e[1]])

func _skip(n: Node) -> bool:
	var o := n
	while o and o != Game.level:
		if _skip_one(o): return true
		o = o.get_parent()
	return false

func _skip_one(o: Node) -> bool:
	if o is CharacterBody3D or o is Label3D: return true
	var nm := String(o.name)
	for w in SKIP_NODE:
		if nm.contains(w): return true
	var s: Script = o.get_script()
	if s:
		var p := s.resource_path.get_file()
		if p.contains("enemy") or p.contains("player") or p.contains("dodger") or p.contains("crowd") or p.contains("citizen") or p.contains("sign") or p.contains("cutscene"): return true
	return false

func _fix(b: StandardMaterial3D, n: Node) -> void:
	if b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: return
	if b.emission_enabled or b.metallic >= 0.95 and b.roughness < 0.2: return
	var key := (b.resource_name + " " + b.resource_path + " " + String(n.name)).to_lower()
	if F789.ON: key = key.replace("water_tower", "")      # f789: a tank, not water: its cream paint is on 30 barrels too, and which piece came first was chance
	for w in SKIP_MAT:
		if key.contains(w): return
	var plain := b.albedo_texture == null and not b.normal_enabled and not b.detail_enabled and b.roughness_texture == null and not b.vertex_color_use_as_albedo
	var before := "%s r%.2f m%.2f s%.2f" % [b.albedo_color.to_html(false), b.roughness, b.metallic, b.metallic_specular]
	var what := ""
	if plain and b.metallic < 0.2 and b.roughness < 0.62:
		b.roughness = 0.74; b.metallic_specular = 0.35; counts.plastic += 1; what = "plastic"
	elif plain and is_equal_approx(b.roughness, 1.0) and b.metallic == 0.0 and is_equal_approx(b.metallic_specular, 0.5) and b.albedo_color.get_luminance() > 0.12:
		b.roughness = 0.86; b.metallic_specular = 0.42; counts.default += 1; what = "default"
	var c := b.albedo_color
	var avg := _avg(b.albedo_texture) if _may_clip(c) else Color(1, 1, 1)
	var l := 0.2126 * _lin(c.r * avg.r) + 0.7152 * _lin(c.g * avg.g) + 0.0722 * _lin(c.b * avg.b)
	if l > BRIGHT_MAX:
		var k := pow(BRIGHT_TO / l, 1.0 / 2.2)          # scale in sRGB so the hue stays put
		b.albedo_color = Color(c.r * k, c.g * k, c.b * k, c.a); counts.bright += 1; what += " bright(%.2f)" % l
	if log_on and what != "": print("[mat362] %s: %s -> %s r%.2f s%.2f  %s" % [what, before, b.albedo_color.to_html(false), b.roughness, b.metallic_specular, str(n.get_path()).right(56)])

## the shared surface shaders: [code marker, colour parameter, texture parameter multiplied in or ""]
const SH_COLOUR := [["frame_u", "tint", ""], ["paint_rough", "paint", ""], ["base_col", "base_col", ""], ["rough_v", "tint", "albedo_tex"]]
func _fix_sh(m: ShaderMaterial, n: Node) -> void:
	if m.shader == null: return
	var code := m.shader.code
	for e in SH_COLOUR:
		if not code.contains(e[0]): continue
		var c = m.get_shader_parameter(e[1])
		if c == null:
			return
		var col: Color = c if c is Color else Color(c.x, c.y, c.z)
		var avg := _avg(m.get_shader_parameter(e[2]) if e[2] != "" else null) if _may_clip(col) else Color(1, 1, 1)
		var l := 0.2126 * _lin(col.r * avg.r) + 0.7152 * _lin(col.g * avg.g) + 0.0722 * _lin(col.b * avg.b)
		if l > BRIGHT_MAX:
			var k := pow(BRIGHT_TO / l, 1.0 / 2.2)
			var nc := Color(col.r * k, col.g * k, col.b * k, col.a)
			m.set_shader_parameter(e[1], nc if c is Color else Vector3(nc.r, nc.g, nc.b))
			counts.bright += 1
			if log_on: print("[mat362] bright(%.2f) %s %s -> %s  %s" % [l, e[1], col.to_html(false), nc.to_html(false), str(n.get_path()).right(56)])
		return

static func _lin(c: float) -> float: return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)

## o801: a texture only darkens the paint, so a colour that isn't too bright by itself needs no look at its texture
static func _may_clip(c: Color) -> bool:
	return not preload("res://scripts/level/o801/o801.gd").ON or 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b) > BRIGHT_MAX

var tavg := {}
func _avg(t: Texture2D) -> Color:
	if t == null: return Color(1, 1, 1)
	if tavg.has(t): return tavg[t]
	var c := Color(1, 1, 1)
	var img := t.get_image()
	const O801 := preload("res://scripts/level/o801/o801.gd")
	var known: Variant = O801.average(img) if img else null
	if known != null: c = known
	elif img:
		var whole := img
		img = preload("res://scripts/level/mem500/mem500.gd").raw(img)
		img = img.duplicate(); img.resize(16, 16, Image.INTERPOLATE_BILINEAR)
		var acc := Vector3.ZERO
		for y in 16:
			for x in 16:
				var p := img.get_pixel(x, y); acc += Vector3(p.r, p.g, p.b)
		acc /= 256.0; c = Color(acc.x, acc.y, acc.z)
		if O801.baking or O801.checking: O801.note(whole, c, t.resource_path)
	tavg[t] = c
	return c
