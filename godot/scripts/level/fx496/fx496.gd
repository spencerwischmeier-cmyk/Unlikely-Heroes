extends RefCounted
## fx496: a shot or a wrench knock leaves what the surface would: its own bits, dust and mark (PC tier, `--no-fx496` = off;
## web and phone keep the old light answers). The surface itself is still impactfx336's and hitsurf381's answer.
## Before: wood threw glowing sparks, stone a few pale glowing dots, glass a sparkle, lawns a puff; every mark was the same
## dark soot spot; and a bolt on metal or stone added a 1 m grey puff on top (weapon138), which hid all of it.
##   metal, scrap  streak sparks             a bare dented dish with a burnt halo
##   wood          splinters, tan dust       a split along the grain
##   stone         chips, pale dust          a chipped pit
##   glass         shards                    a star of cracks
##   grass         clods and torn blades     turned soil (level ground only)
##   gravel        pebbles, dust             turned soil (level ground only)
##   foliage       torn leaves               none
## Water (splash218 / water351), cloth and rubber keep their answers; a thump bomb keeps its soot mark.
## Sounds are the ones these surfaces already had. At most FULL hits a physics tick throw bits, and none past FAR m from
## the lens: a Scatter Bloom volley is 8+ hits. Marks are a ring of CARDS quads, faded out, hidden if their wall moves.
## Hooks: hitsurf381 play / mark / spark_n, impactfx336 wrench, weapon138's grey puff, fx_prewarm.
const Device := preload("res://scripts/device.gd")
const X495 := preload("res://scripts/level/fx495/fx495.gd")
const I336 := preload("res://scripts/level/impactfx336/impactfx336.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-fx496") and Device.tier() == "pc"

const FULL := 3
const FAR := 45.0
const CARDS := 40
const LIFE := 9.0
const FADE := 1.5
## the mark's cells in the 4 x 2 atlas, its size against the old soot spot's, and how shiny it is
const MARK := {
	metal = [[0, 1], 0.85, 0.35, 0.5], scrap = [[0, 1], 0.85, 0.35, 0.5], wood = [[2, 3], 1.15, 0.0, 0.85],
	stone = [[4, 5], 1.25, 0.0, 0.9], glass = [[6], 1.6, 0.0, 0.25], soil = [[7], 1.6, 0.0, 1.0], gravel = [[7], 1.4, 0.0, 1.0] }
const DUST := { wood = Color(0.85, 0.72, 0.53), stone = Color(0.86, 0.83, 0.77), scrap = Color(0.6, 0.55, 0.48),
	grass = Color(0.42, 0.36, 0.25), gravel = Color(0.7, 0.63, 0.53) }

static var stats := { metal = 0, scrap = 0, wood = 0, stone = 0, glass = 0, grass = 0, gravel = 0, foliage = 0, marks = 0, thin = 0, moved = 0 }
static var last := 0.0      # the last mark's size (hitsurf381's logger)
static var _frame := -1
static var _n := 0
static var _kind := ""
static var _bits := {}      # name -> [mesh, material]
static var _cards: Cards = null
static var _mats := {}      # "surface cell" -> material

# ---------------------------------------------------------------- hooks
## hitsurf381.play: true = this surface was answered here
static func play(pos: Vector3, n: Vector3, s: String, kind: String) -> bool:
	_kind = kind
	if not ON or not stats.has(s) or s in ["marks", "thin", "moved"]: return false
	var pel := kind == "pellet"
	var big := kind in ["bomb", "lance"]
	stats[s] += 1
	_sound(pos, s, -8.0 if pel else -4.0, 0.06)
	_burst(pos, n, s, 0.5 if pel else (1.7 if big else 1.0))
	if (s == "grass" or s == "gravel") and kind != "bomb": _soil(pos, n, 0.2 if pel else (0.6 if big else 0.34), s)
	return true

## impactfx336.wrench: a swing that knocks on scenery
static func wrench(pos: Vector3, n: Vector3, s: String, fin: bool, col: Object) -> bool:
	if not ON or not stats.has(s) or s in ["marks", "thin", "moved"]: return false
	_kind = "wrench"
	stats[s] += 1
	_sound(pos, s, -2.0 if fin and s in ["metal", "scrap"] else -4.0, 0.08)
	_burst(pos, n, s, 1.5 if fin else 1.15)
	if not MARK.has(s) or s == "gravel" or not I336.markable(col, s): return true
	var space := FX.get_viewport().world_3d.direct_space_state
	var z := I336.fit(space, pos, n, 0.5 if fin else 0.38)
	const H381 := preload("res://scripts/level/hitsurf381/hitsurf381.gd")
	if z > 0.0: H381.mark(col, pos, n, s, z, space)
	return true

## hitsurf381.mark, once it has settled on a size (flat, not a sign, not glowing): true = the mark is made here
static func mark(col: Object, p: Vector3, n: Vector3, s: String, size: float) -> bool:
	if not ON or _kind == "bomb" or not MARK.has(s) or s == "gravel" or size <= 0.0: return false
	_card(p, n, s, size, col)
	return true

## hitsurf381.spark_n: combat's spray in the gun's colour; only a touch of it, so what the surface throws reads
static func spray(k: int, s: String) -> int:
	return mini(k, 2) if ON and stats.has(s) else k

## fx_prewarm: every look once, out of sight
static func prewarm(at: Vector3) -> void:
	if not ON: return
	for s in ["wood", "stone", "glass", "grass", "foliage"]:
		_frame = -1
		_burst(at, Vector3.UP, s, 1.0, true)
	_frame = -1
	for s in MARK: for c in MARK[s][0]: _mat(c, s)
	_ring()
	for i in _mats.size():
		_cards.slots[i].node.material_override = _mats.values()[i]

# ---------------------------------------------------------------- what flies off
static func _sound(pos: Vector3, s: String, db: float, gap: float) -> void:
	match s:
		"metal": Snd.at("impact_metal", pos, db, 0.12, gap)
		"scrap": Snd.at("impact_metal", pos, db - 2.0, 0.15, gap)
		"wood": Snd.at("impact_wood", pos, db, 0.12, gap)
		"stone": Snd.at("impact_stone", pos, db, 0.12, gap)
		"glass": Snd.at("mk_lantern_clink", pos, -12.0 if db < -5.0 else -7.0, 0.12, gap)
		"grass": Snd.at("step_grass" if Snd.has_sound("step_grass") else "impact_stone", pos, -9, 0.15, 0.08)
		"gravel": Snd.at("impact_stone", pos, -11, 0.15, 0.08)
		"foliage": Snd.at("s50_foliage_rustle", pos, -8.0 if db < -5.0 else -3.0, 0.15, 0.08)

static func _burst(pos: Vector3, n: Vector3, s: String, k: float, always := false) -> void:
	var f := Engine.get_physics_frames()
	if f != _frame: _frame = f; _n = 0
	_n += 1
	if not always:
		var cam := FX.get_viewport().get_camera_3d()
		if _n > FULL or (cam and cam.global_position.distance_to(pos) > FAR): stats.thin += 1; return
	var many := func(a: int) -> int: return maxi(2, roundi(a * k))
	var at := pos + n * 0.04
	match s:
		"metal":
			FX.hit_sparks(pos, -n, Color(1.0, 0.82, 0.45), many.call(8))
		"scrap":
			FX.hit_sparks(pos, -n, Color(1.0, 0.75, 0.4), many.call(5))
			if k >= 1.0: _dust(at, n, s, 2, k)
		"wood":
			_chips(at, n, "splinter", many.call(6), Vector2(1.5, 4.5), Vector2(0.6, 1.4))
			if k >= 1.0: _dust(at, n, s, 3, k)
		"stone":
			_chips(at, n, "stone", many.call(6), Vector2(1.5, 4.5), Vector2(0.5, 1.4))
			_dust(at, n, s, many.call(5), k)
		"glass":
			_chips(at, n, "glass", many.call(6), Vector2(1.0, 3.2), Vector2(0.5, 1.3))
		"grass":
			_chips(at, n, "blade", many.call(5), Vector2(1.5, 3.5), Vector2(0.7, 1.3))
			_chips(at, n, "clod", many.call(4), Vector2(1.5, 3.8), Vector2(0.5, 1.3))
		"gravel":
			_chips(at, n, "stone", many.call(4), Vector2(1.5, 4.0), Vector2(0.4, 1.0))
			if k >= 1.0: _dust(at, n, s, 3, k)
		"foliage":
			_chips(at, n, "leaf", many.call(5), Vector2(0.6, 2.0), Vector2(0.7, 1.4), -4.0, 0.9)

static func _dust(pos: Vector3, n: Vector3, s: String, amount: int, k: float) -> void:
	X495._burst(X495.PUFF, pos + n * 0.18, FX._smoke_mesh, FX._bill(DUST[s], 0.9, false, true, 0.8), amount, 0.65, Vector2(0.4, 1.6), 0.2,
		Vector2(0.28, 0.55) * sqrt(k), 50.0, true, n)

static func _chips(pos: Vector3, n: Vector3, what: String, amount: int, speed: Vector2, size: Vector2, g := -12.0, life := 0.55) -> void:
	var b := _bit(what)
	var p := X495._burst(X495.CHIP, pos, b[0], b[1], amount, life, speed, g, size, 48.0, false, (n + Vector3(0, 0.35, 0)).normalized())
	p.angular_velocity_min = -900.0; p.angular_velocity_max = 900.0
	p.particle_flag_rotate_y = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## the bits are a hand's breadth or less; each leans off the axis it is spun round, so it tumbles
static func _bit(what: String) -> Array:
	if _bits.has(what): return _bits[what]
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	var size := Vector3(0.085, 0.06, 0.07)
	match what:
		"splinter": m.albedo_color = Color(0.86, 0.66, 0.42); size = Vector3(0.032, 0.19, 0.02)
		"stone": m.albedo_color = Color(0.7, 0.66, 0.6)
		"clod": m.albedo_color = Color(0.27, 0.18, 0.11); size = Vector3(0.07, 0.05, 0.06)
		"glass":
			m.albedo_color = Color(0.82, 0.93, 0.97); m.roughness = 0.12; size = Vector3(0.05, 0.08, 0.004)
			m.emission_enabled = true; m.emission = Color(0.55, 0.75, 0.85); m.emission_energy_multiplier = 0.35
		"leaf": m.albedo_color = Color(0.32, 0.5, 0.2); size = Vector3(0.06, 0.1, 0.004)
		"blade": m.albedo_color = Color(0.4, 0.55, 0.22); size = Vector3(0.014, 0.15, 0.003)
	_bits[what] = [_gem(size), m]
	return _bits[what]

## a six-cornered sliver of that size
static func _gem(s: Vector3) -> ArrayMesh:
	var lean := Basis(Vector3(1, 0, 0.35).normalized(), deg_to_rad(58.0))
	var top := Vector3(0.15 * s.x, 0.5 * s.y, 0); var bot := Vector3(-0.1 * s.x, -0.5 * s.y, 0)
	var rim := [Vector3(0.5 * s.x, 0.08 * s.y, 0), Vector3(0.05 * s.x, -0.05 * s.y, 0.5 * s.z), Vector3(-0.5 * s.x, 0.12 * s.y, 0), Vector3(0, 0, -0.5 * s.z)]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	for i in 4:
		var a: Vector3 = rim[i]; var b: Vector3 = rim[(i + 1) % 4]
		for q in [top, a, b, bot, b, a]: st.add_vertex(lean * (q as Vector3))
	st.generate_normals()
	return st.commit()

# ---------------------------------------------------------------- marks
static func _soil(pos: Vector3, n: Vector3, size: float, s: String) -> void:
	if n.y < 0.8: return
	var z := I336.fit(FX.get_viewport().world_3d.direct_space_state, pos, n, size)
	if z > 0.0: _card(pos, n, "gravel" if s == "gravel" else "soil", z, null)

static func _mat(cell: int, s: String) -> StandardMaterial3D:
	var key := "%s %d" % [s, cell]
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/fx/fx496_marks.png")
	m.normal_enabled = true; m.normal_texture = load("res://textures/fx/fx496_marks_n.png")
	m.uv1_scale = Vector3(0.25, 0.5, 1); m.uv1_offset = Vector3((cell % 4) * 0.25, (cell / 4) * 0.5, 0)
	m.texture_repeat = false
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = MARK[s][2]; m.roughness = MARK[s][3]
	if s == "gravel": m.albedo_color = Color(1.4, 1.55, 1.7, 0.7)     # dug pale, not dark loam
	_mats[key] = m
	return m

static func _ring() -> void:
	if _cards and is_instance_valid(_cards): return
	_cards = Cards.new(); _cards.tally = stats; _cards.name = "Fx496Marks"
	FX.add_child(_cards)

static func _card(p: Vector3, n: Vector3, s: String, size: float, col: Object) -> void:
	_ring()
	var cells: Array = MARK[s][0]
	var up := Vector3.UP if absf(n.y) < 0.95 else Vector3.FORWARD
	# wood splits along its grain: up or across, a little off; the rest at any turn
	var turn := (PI * 0.5 * (randi() % 2) + randf_range(-0.12, 0.12)) if s == "wood" else randf() * TAU
	_cards.put(Transform3D((Basis.looking_at(-n, up) * Basis(Vector3.BACK, turn)).scaled_local(Vector3.ONE * size * float(MARK[s][1])), p + n * 0.02),
		_mat(cells[randi() % cells.size()], s), col as Node3D)
	stats.marks += 1; last = size * float(MARK[s][1])

class Cards extends Node3D:
	var slots: Array = []     # { node, t, on: the thing it sits on, at: where that was }
	var next := 0
	var live := 0
	var tick := 0.0
	var level := 0
	var tally: Dictionary     # (stats)
	func _init() -> void:
		var q := QuadMesh.new()
		for i in CARDS:
			var mi := MeshInstance3D.new(); mi.mesh = q; mi.visible = false
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			mi.visibility_range_end = FAR
			add_child(mi)
			slots.append({ node = mi, t = 0.0, on = 0, at = Transform3D() })
		set_process(false)
	func put(x: Transform3D, m: Material, on: Node3D) -> void:
		var s: Dictionary = slots[next]
		next = (next + 1) % slots.size()
		var mi: MeshInstance3D = s.node
		mi.material_override = m; mi.global_transform = x; mi.transparency = 0.0; mi.visible = true
		s.t = 0.0
		s.on = on.get_instance_id() if on else 0
		if on: s.at = on.global_transform
		level = Game.level.get_instance_id() if Game.level else 0
		set_process(true)
	func _process(dt: float) -> void:
		tick += dt
		if tick < 0.05: return
		var gone := (Game.level.get_instance_id() if Game.level else 0) != level
		live = 0
		for s in slots:
			var mi: MeshInstance3D = s.node
			if not mi.visible: continue
			s.t += tick
			if gone or s.t >= LIFE or _moved(s): mi.visible = false; continue
			live += 1
			if s.t > LIFE - FADE: mi.transparency = 1.0 - (LIFE - s.t) / FADE
		tick = 0.0
		if live == 0: set_process(false)
	func _moved(s: Dictionary) -> bool:
		if s.on == 0: return false
		var o := instance_from_id(s.on) as Node3D
		if o == null or not o.is_inside_tree(): return true
		var a: Transform3D = s.at; var b := o.global_transform
		if a.origin.distance_squared_to(b.origin) < 0.0004 and (a.basis.x - b.basis.x).length_squared() < 0.0001 and (a.basis.z - b.basis.z).length_squared() < 0.0001: return false
		tally.moved += 1
		return true
