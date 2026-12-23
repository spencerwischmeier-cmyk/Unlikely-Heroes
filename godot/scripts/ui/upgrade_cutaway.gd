extends CanvasLayer
## The full-screen weapon upgrade cutaway (2026-12-09). Spencer sent a phone video of the classic series' level-up
## as the target feel; we keep its rhythm and build our own look:
##   0.00  the fight freezes and an iris of the gun's colour closes in to a dark forge-void
##   0.15  the held gun floats alone at centre, turning slowly, in its OLD look, wrapped in crackling energy
##         tendrils of a cool tone (the gun's colour pulled toward violet), scrap bits orbiting in ("lvup_gather")
##   1.20  WHITE-OUT: the screen flashes white ("lvup_build" / "lvup_v5")
##   1.35  the gun is back in its NEW look (brighter glow parts; V5 gold and bigger), spinning faster then settling,
##         tendrils now warm (the gun's colour pulled toward gold), the name and "V3" stamp in under it
##   2.65  the iris opens back onto the fight (the caller then plays the in-world burst and the HUD card runs)
## Fire, jump or interact skips it after 0.7 s. The game is paused underneath (nothing can hit you), and this layer
## draws over the HUD. Its own 3D world in a SubViewport (own_world_3d), so the level isn't touched.
## Not a class with state that lasts: levelup_show.gd makes one per level-up and frees it at the end.

signal done

const G784 := preload("res://scripts/level/g784/g784.gd")
const F569 := preload("res://scripts/level/forge569/forge569.gd")       # finer bolts, scrap, backdrop on PC

const WEAPON_MODELS := { arc_lancer = "res://models/wpn_lancer.glb", scatter_bloom = "res://models/wpn_scatter.glb",
	thump_lobber = "res://models/wpn_lobber.glb", seeker_hive = "res://models/wpn_seeker.glb" }
const GOLD := Color(1.0, 0.82, 0.3)
const T_FLASH := 1.2
const T_END := 2.65
const T_OUT := 0.3
const TENDRILS := 13

var id := ""
var lv := 2
var col := Color.WHITE
var t := 0.0
var hold := -1.0               # freeze at this time (screenshots)
var _swapped := false
var _ended := false

var vp: SubViewport
var cont: SubViewportContainer
var over: Control              # 2D layer on top: iris, flash, text
var pivot: Node3D
var gun: Node3D
var tendril_mi: MeshInstance3D
var tendril_mat: StandardMaterial3D
var halo: MeshInstance3D
var halo_mat: StandardMaterial3D
var bits: Array = []
var _regen := 0.0
var _fit := 1.0
var font: Font
var _edge: ColorRect             # forge569's screen-edge colour

func setup(weapon: String, level: int, color: Color) -> void:
	id = weapon; lv = level; col = color

func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = load("res://scripts/ui/hud_draw.gd").head_font()
	cont = SubViewportContainer.new(); cont.stretch = true
	cont.set_anchors_preset(Control.PRESET_FULL_RECT)
	cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cont)
	vp = SubViewport.new(); vp.own_world_3d = true; vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_4X
	cont.add_child(vp)
	_build_world()
	over = Control.new(); over.set_anchors_preset(Control.PRESET_FULL_RECT); over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.draw.connect(_draw_over)
	add_child(over)
	if F569.on(): _edge = F569.edge(over); vp.use_debanding = true
	_set_gun_look(lv - 1)
	Snd.play("lvup_gather", -1, 0.0, 0.0)

# ---------------------------------------------------------------- the void, the gun, the energy
func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.015, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.52, 0.6); env.ambient_light_energy = 0.6
	env.glow_enabled = true; env.glow_intensity = 0.7; env.glow_bloom = 0.0; env.glow_hdr_threshold = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	if F569.on(): F569.studio(env)
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	var cam := Camera3D.new(); cam.fov = 32; cam.position = Vector3(0, 0, 4.2); cam.current = true; vp.add_child(cam)
	var key := DirectionalLight3D.new(); key.light_energy = 1.6; key.rotation_degrees = Vector3(-35, 30, 0); vp.add_child(key)
	var rim := OmniLight3D.new(); rim.position = Vector3(-1.2, 0.8, -1.2); rim.light_energy = 3.0; rim.omni_range = 4.0
	rim.light_color = col.lightened(0.3); rim.name = "Rim"; vp.add_child(rim)
	# soft halo disc behind the gun
	halo = MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(2.4, 2.4); halo.mesh = q
	halo_mat = StandardMaterial3D.new(); halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var gt := GradientTexture2D.new(); gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new(); gr.set_color(0, Color(1, 1, 1, 1)); gr.set_color(1, Color(1, 1, 1, 0)); gr.add_point(0.25, Color(1, 1, 1, 0.45))
	gt.gradient = gr; gt.width = 256; gt.height = 256
	halo_mat.albedo_texture = F569.halo() if F569.on() else gt
	halo.material_override = halo_mat; halo.position = Vector3(0, 0, -0.6); vp.add_child(halo)
	# tendrils: one mesh rebuilt a few times a second
	tendril_mi = MeshInstance3D.new()
	tendril_mat = StandardMaterial3D.new(); tendril_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tendril_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; tendril_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tendril_mat.vertex_color_use_as_albedo = true; tendril_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tendril_mi.material_override = tendril_mat; tendril_mi.position = Vector3(0, 0, -0.3); vp.add_child(tendril_mi)
	# the gun
	pivot = Node3D.new(); vp.add_child(pivot)
	var path: String = WEAPON_MODELS.get(id, "")
	if path != "" and ResourceLoader.exists(path):
		gun = load(path).instantiate()
		preload("res://scripts/level/gun506/gun506.gd").finish(gun)     # gun506: the same finish as in Vesk's hands
		gun = G784.copy(gun, id)     # g840: the handle and the joined parts he holds in play
		pivot.add_child(gun)
		var ab := _aabb(gun)
		_fit = 1.9 / maxf(0.01, maxf(ab.size.x, maxf(ab.size.y, ab.size.z)))
		gun.scale = Vector3.ONE * _fit
		gun.position = -ab.get_center() * _fit
	# orbiting scrap bits
	var mats := StandardMaterial3D.new(); mats.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mats.albedo_color = col.lightened(0.4)
	var meshes := [BoxMesh.new(), TorusMesh.new(), PrismMesh.new()]
	(meshes[0] as BoxMesh).size = Vector3(0.07, 0.04, 0.1)
	(meshes[1] as TorusMesh).inner_radius = 0.025; (meshes[1] as TorusMesh).outer_radius = 0.05
	(meshes[2] as PrismMesh).size = Vector3(0.07, 0.07, 0.04)
	if F569.on(): mats = F569.scrap_mat(col.lightened(0.4)); meshes = [F569.scrap(0), F569.scrap(1), F569.scrap(2)]
	for i in 18:
		var mi := MeshInstance3D.new(); mi.mesh = meshes[i % 3]; mi.material_override = mats; vp.add_child(mi)
		bits.append({ node = mi, a = TAU * i / 18.0 + randf() * 0.3, r = randf_range(1.6, 2.2), y = randf_range(-0.9, 0.9), d = randf() * 0.25,
			spin = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8)) })

func _aabb(n: Node) -> AABB:
	var out := AABB(); var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var xf := (n as Node3D).global_transform.affine_inverse() * m.global_transform if m.is_inside_tree() else _local_xf(m, n)
		var b := xf * m.mesh.get_aabb()
		if first: out = b; first = false
		else: out = out.merge(b)
	return out

func _local_xf(m: Node3D, root: Node) -> Transform3D:
	var xf := m.transform
	var p := m.get_parent()
	while p != null and p != root:
		if p is Node3D: xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf

## Paint the floating gun for a level the way the hero's held gun is painted (player.gd _weapon_look).
func _set_gun_look(level: int) -> void:
	if gun == null: return
	var c := col if level < 5 else GOLD
	var m := StandardMaterial3D.new(); m.albedo_color = Color.BLACK; m.emission_enabled = true
	m.emission = c; m.emission_energy_multiplier = 2.0 + level * 1.2
	var held := gun.has_node("g784_hand")     # g840
	for mi in gun.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		if n.contains("glow") or n.begins_with("petal") or n.begins_with("tip_") or n.begins_with("bomb_") or (level >= 5 and (n.begins_with("shell") or n == "drum_band" or n == "pod_ring")):
			mi.material_override = G784.glow(c, 2.0 + level * 1.2) if held else m
	if held: G784.copy_look(gun, c, level, 1.1 if level >= 5 else 1.0)
	gun.scale = Vector3.ONE * _fit * (1.0 + (0.1 if level >= 5 else 0.0))

func _tone() -> Color:
	# before the flash: cool (toward violet); after: warm (toward gold, V5 pure gold)
	if not _swapped: return col.lerp(Color(0.35, 0.4, 1.0), 0.55)
	return GOLD if lv >= 5 else col.lerp(Color(1.0, 0.3, 0.55), 0.75)

func _build_tendrils(power: float) -> void:
	if F569.on(): tendril_mi.mesh = F569.bolts(TENDRILS, power, _tone()); return
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := _tone()
	for k in TENDRILS:
		var a := TAU * k / TENDRILS + randf_range(-0.25, 0.25)
		var length := randf_range(0.9, 1.9) * power
		_bolt(st, Vector2(cos(a), sin(a)) * 0.35, a, length, 0.045 * power, c, 0)
	tendril_mi.mesh = st.commit()

func _bolt(st: SurfaceTool, from: Vector2, ang: float, length: float, w: float, c: Color, depth: int) -> void:
	var segs := 9
	var p := from
	var dir := Vector2(cos(ang), sin(ang))
	for i in segs:
		var f := float(i) / segs
		var step := length / segs
		var np := p + dir.rotated(randf_range(-0.6, 0.6)) * step
		var w0 := w * (1.0 - f); var w1 := w * (1.0 - (f + 1.0 / segs))
		var n0 := (np - p).orthogonal().normalized()
		var ca := Color(c, 0.75 * (1.0 - f * 0.9)); var cb := Color(c, 0.75 * (1.0 - (f + 1.0 / segs) * 0.9))
		var v := [Vector3(p.x + n0.x * w0, p.y + n0.y * w0, 0), Vector3(p.x - n0.x * w0, p.y - n0.y * w0, 0),
			Vector3(np.x + n0.x * w1, np.y + n0.y * w1, 0), Vector3(np.x - n0.x * w1, np.y - n0.y * w1, 0)]
		for idx in [0, 1, 2, 2, 1, 3]:
			st.set_color(ca if idx < 2 else cb); st.add_vertex(v[idx])
		# a thin white-hot core
		var cw := w0 * 0.22; var cw1 := w1 * 0.22
		var core := [Vector3(p.x + n0.x * cw, p.y + n0.y * cw, 0.01), Vector3(p.x - n0.x * cw, p.y - n0.y * cw, 0.01),
			Vector3(np.x + n0.x * cw1, np.y + n0.y * cw1, 0.01), Vector3(np.x - n0.x * cw1, np.y - n0.y * cw1, 0.01)]
		for idx in [0, 1, 2, 2, 1, 3]:
			st.set_color(Color(1, 1, 1, 0.55 * (1.0 - f))); st.add_vertex(core[idx])
		if depth == 0 and i == 3 and randf() < 0.6:
			_bolt(st, np, ang + randf_range(-0.9, 0.9), length * 0.45, w1 * 0.7, c, 1)
		p = np

# ---------------------------------------------------------------- timeline
func _process(dt: float) -> void:
	if _ended: return
	var rdt := minf(dt / maxf(Engine.time_scale, 0.05), 0.05)   # real seconds, whatever the slow-mo is doing
	if hold < 0.0 or t < hold: t += rdt
	if hold >= 0.0: t = minf(t, hold)
	# skip after 0.7 s
	if hold < 0.0 and t > 0.7 and t < T_END - T_OUT and (Input.is_action_just_pressed("fire") or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("melee")):
		if not _swapped: _swap()
		t = T_END - T_OUT
	if not _swapped and t >= T_FLASH: _swap()
	# gun: spin, a gentle bob, faster spin just after the swap
	if pivot:
		var spd := 1.1 if not _swapped else lerpf(6.0, 1.2, clampf((t - T_FLASH) / 0.9, 0.0, 1.0))
		pivot.rotation.y += spd * rdt
		pivot.rotation.z = sin(t * 1.7) * 0.08
		pivot.position.y = sin(t * 2.3) * 0.05 + (0.18 if _swapped else 0.0) * clampf((t - T_FLASH) / 0.3, 0.0, 1.0)
		var pop := 1.0
		if _swapped:
			var q := clampf((t - T_FLASH) / 0.6, 0.0, 1.0)
			pop = 1.0 + 0.3 * exp(-6.0 * q) * cos(q * 16.0)
		else:
			pop = 1.0 + 0.04 * sin(t * 30.0) * clampf((t - 0.6) / 0.6, 0.0, 1.0)   # the old gun starts to shake
		pivot.scale = Vector3.ONE * pop
	# energy: grows toward the flash, bursts after it, fades at the end
	var power := clampf(t / 0.5, 0.0, 1.0) * (0.8 + 0.4 * clampf((t - 0.4) / 0.8, 0.0, 1.0))
	if _swapped: power = 1.25 - 0.45 * clampf((t - T_FLASH) / 1.0, 0.0, 1.0)
	_regen -= rdt
	if _regen <= 0.0: _regen = 0.055; _build_tendrils(power)
	halo_mat.albedo_color = Color(_tone(), 0.22 + 0.08 * sin(t * 18.0))
	halo.scale = Vector3.ONE * (0.6 + 0.6 * power)
	# scrap orbits in before the flash, flies out after it
	for b in bits:
		var q := clampf((t - b.d) / (T_FLASH - b.d), 0.0, 1.0)
		var r: float
		if not _swapped: r = lerpf(b.r, 0.25, q * q)
		else: r = lerpf(0.25, b.r * 1.8, clampf((t - T_FLASH) / 0.5, 0.0, 1.0))
		var a: float = b.a + t * (2.2 + q * 3.0)
		b.node.position = Vector3(cos(a) * r, b.y * (r / b.r), sin(a) * r * 0.5)
		b.node.rotation += b.spin * rdt
		b.node.visible = not _swapped or t < T_FLASH + 0.5
	over.queue_redraw()
	if t >= T_END and hold < 0.0: _finish()

func _swap() -> void:
	_swapped = true
	_set_gun_look(lv)
	Snd.play("lvup_v5" if lv >= 5 else "lvup_build", 0, 0.0, 0.0)
	var rim := vp.get_node_or_null("Rim") as OmniLight3D
	if rim: rim.light_color = _tone(); rim.light_energy = 5.0

func _finish() -> void:
	_ended = true
	done.emit()

# ---------------------------------------------------------------- 2D: iris, flash, words
func _draw_over() -> void:
	var sz := over.size
	var c := sz * 0.5
	var HD = load("res://scripts/ui/hud_draw.gd")
	# white-out
	var fa := 0.0
	if t >= T_FLASH - 0.08 and t < T_FLASH + 0.3:
		fa = clampf((t - (T_FLASH - 0.08)) / 0.08, 0.0, 1.0) if t < T_FLASH else 1.0 - clampf((t - T_FLASH) / 0.3, 0.0, 1.0)
	# vignette in the gun's colour
	var vr := sz.length() * 0.5
	if _edge: F569.tint(_edge, _tone().darkened(0.6))
	for k in (0 if _edge else 6):
		var rr := vr * (1.0 - k * 0.06)
		over.draw_arc(c, rr, 0, TAU, 64, Color(_tone().darkened(0.6), 0.12), vr * 0.12, true)
	# words after the swap: name and the level stamp
	if _swapped:
		var q := clampf((t - T_FLASH - 0.15) / 0.3, 0.0, 1.0)
		var s := (1.0 + 0.3 * sin(q * PI)) * q
		var nm: String = Game.combat.weapon_name(id) if Game.combat else id.to_upper()
		var stamp := "EVOLVED!" if lv >= 5 else "V%d!" % lv
		var tc := GOLD if lv >= 5 else _tone().lightened(0.3)
		over.draw_set_transform(Vector2(c.x, sz.y * 0.8), -0.04, Vector2(s, s))
		HD.text(over, font, Vector2(0, 0), stamp, 84, tc, 1, 12, q)
		over.draw_set_transform(Vector2.ZERO)
		var q2 := clampf((t - T_FLASH - 0.35) / 0.3, 0.0, 1.0)
		HD.text(over, font, Vector2(c.x, sz.y * 0.8 + 58), nm, 36, Color(1, 1, 1), 1, 8, q2)
		var sub := ""
		var Tune = load("res://scripts/systems/tuneup.gd")
		sub = Tune.slot_text(id, lv)
		if sub != "": HD.text(over, load("res://scripts/ui/hud_draw.gd").body_font(), Vector2(c.x, sz.y * 0.8 + 92), sub, 20, Color(0.8, 0.9, 1.0), 1, 5, q2)
	else:
		var q0 := clampf((t - 0.2) / 0.3, 0.0, 1.0)
		HD.text(over, font, Vector2(c.x, sz.y * 0.16), "WEAPON UPGRADE", 40, Color(1, 1, 1, 0.9), 1, 8, q0)
	if hold < 0.0 and t > 0.7 and t < T_FLASH:
		HD.text(over, load("res://scripts/ui/hud_draw.gd").body_font(), Vector2(sz.x - 30, sz.y - 30), "skip", 16, Color(1, 1, 1, 0.5), 2, 4)
	# the iris: a ring of the gun's colour closing in at the start, opening at the end
	var iris := 0.0
	if t < 0.18: iris = 1.0 - t / 0.18
	elif t > T_END - T_OUT: iris = clampf((t - (T_END - T_OUT)) / T_OUT, 0.0, 1.0)
	if iris > 0.0:
		var R := sz.length() * 0.55
		var hole := R * (1.0 - iris)
		over.draw_arc(c, hole + (R - hole) * 0.5 + 2, 0, TAU, 96, Color(0, 0, 0, 1) if t < 0.18 else Color(0, 0, 0, 0), R - hole + 4, true)
	if fa > 0.0: over.draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, preload("res://scripts/level/a11y495/a11y495.gd").whiteout(fa)))
