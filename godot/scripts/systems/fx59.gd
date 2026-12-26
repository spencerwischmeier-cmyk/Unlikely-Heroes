extends Node
## fx59 (2026-12-05): combat visual effects polish for level 1. Visual only: no damage, timing or hitbox changes.
##   enemy shots      each bot shot gets a dark outline shell, a white-hot core and a red-orange tracer tail, so it reads
##                    on bright sky, rust, grass and night blues alike (it was one red capsule). Phones: no light per shot.
##   explosions       scaled by size (FX.explosion calls in): a flat ground shockwave ring, a fading scorch mark, lingering
##                    embers, a smoke column and heavy debris from medium up; a second ring and a fire column when big
##   bot hits         a small white-gold pop and a few sparks where a shot lands on a bot (no health bars)
##   big moments      the clearing kill of a fight (systems/final_blow.gd) and the Crane Bot's death get a triple
##                    shockwave, a white flash, a rolling fireball and a long ember shower
##   weapon fire      a forward spark fan for the Scatter Bloom and Vent Lance and a back-blast puff for the Seeker Hive,
##                    and a glowing smoke tail on thump bombs (the Lancer's, pellets' and drones' tracers: weapon_feel.gd)
## `--no-fx59` turns all of it off. `--fx59-shots=<prefix>` saves a few stills (dev helper, see _shots).
## Nothing is built per shot: meshes, materials and textures are cached, rings, scorch marks and pops are pooled, burst
## particles reuse FX's pooled emitters. Phones: fewer particles (FX scales them), small pools, no flash light.

const X135 := preload("res://scripts/level/fix135/fix135.gd")
const Device := preload("res://scripts/device.gd")
const X495 := preload("res://scripts/level/fx495/fx495.gd")
const V498 := preload("res://scripts/level/vfx498/vfx498.gd")   # vfx498: marks and rings lie on the real floor, soft glows (PC, `--no-vfx498`)
static var I: Node = null
static var off := OS.get_cmdline_user_args().has("--no-fx59")

var phone := Device.phone()
var lite := Device.tier() != "pc"
var _quad: QuadMesh
var _cap: CapsuleMesh
var _cone: CylinderMesh
var _soft: GradientTexture2D
var _ringtex: Texture2D
var _tailtex: GradientTexture2D
var _mats := {}
var _shell_mat: Material
var _core_mat: StandardMaterial3D
var _scorch_mat: StandardMaterial3D

var rings: Array = []     # { node, t, life, r0, r1, delay }
var decals: Array = []    # { node, t, life, size }
var pops: Array = []      # { node, t, life, size }
var ring_i := 0
var decal_i := 0
var pop_i := 0
var booms := 0            # counters for the tests / probes
var shots_dressed := 0

const S433 = preload("res://scripts/level/shotid433/shotid433.gd")
func _ready() -> void:
	if off: set_process(false); return
	I = self
	_quad = QuadMesh.new(); _quad.size = Vector2.ONE
	_cap = CapsuleMesh.new(); _cap.radius = 0.05; _cap.height = 1.0; _cap.radial_segments = 6; _cap.rings = 2
	_cone = CylinderMesh.new(); _cone.top_radius = 1.0; _cone.bottom_radius = 0.0; _cone.height = 1.0
	_cone.radial_segments = 5; _cone.rings = 1; _cone.cap_top = false; _cone.cap_bottom = false
	preload("res://scripts/level/spark516/spark516.gd").smooth(_cap, _cone)     # spark516
	_soft = _grad(Vector2(0.5, 0.5), Vector2(1.0, 0.5), true, [[0.0, Color(1, 1, 1, 1)], [0.4, Color(1, 1, 1, 0.7)], [1.0, Color(1, 1, 1, 0)]])
	_ringtex = _grad(Vector2(0.5, 0.5), Vector2(1.0, 0.5), true, [[0.0, Color(1, 1, 1, 0)], [0.62, Color(1, 1, 1, 0.0)], [0.86, Color(1, 1, 1, 1)], [1.0, Color(1, 1, 1, 0)]])
	_tailtex = _grad(Vector2(0.5, 0.0), Vector2(0.5, 1.0), false, [[0.0, Color(1, 1, 1, 0.95)], [1.0, Color(1, 1, 1, 0)]], 4, 32)
	_shell_mat = _unshaded(Color(0.1, 0.0, 0.03, 0.55), false)
	if preload("res://scripts/level/g997/g997.gd").ON: _shell_mat = preload("res://scripts/level/g997/g997.gd").shell()     # g997: soft at its edge
	_core_mat = _unshaded(Color(1.0, 0.97, 0.88, 1.0), false)
	_core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	_scorch_mat = _unshaded(Color(0.04, 0.03, 0.03, 0.62), false)
	_scorch_mat.albedo_texture = _soft
	var holder := Node3D.new(); holder.name = "Fx59Pool"; add_child(holder)
	_ringtex = preload("res://scripts/level/mark512/mark512.gd").ring(_ringtex)     # mark512: crisp front, dusty tail
	for i in (4 if phone else 8):
		rings.append(_slot(holder, _quad, null))
		if V498.ON: V498.ground(rings[-1].node, _glow(Color(1.0, 0.72, 0.35), 1.3, _ringtex), true)   # vfx498: its shader is built with the level, not at the first blast
	for i in (4 if phone else 10):
		decals.append(_slot(holder, _quad, preload("res://scripts/level/mark512/mark512.gd").soot(_scorch_mat, i)))     # mark512: ragged soot
		V498.ground(decals[-1].node, decals[-1].node.material_override, false)   # vfx498
	for i in (6 if phone else 12): pops.append(_slot(holder, _quad, null))

func _grad(from: Vector2, to: Vector2, radial: bool, stops: Array, w := 64, h := 64) -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.fill = GradientTexture2D.FILL_RADIAL if radial else GradientTexture2D.FILL_LINEAR
	t.fill_from = from; t.fill_to = to; t.width = w; t.height = h
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([stops[0][0]]); g.colors = PackedColorArray([stops[0][1]])
	for i in range(1, stops.size()): g.add_point(stops[i][0], stops[i][1])
	t.gradient = g
	return t

func _unshaded(c: Color, add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = c
	preload("res://scripts/level/cam269/cam269.gd").soft_near(m, add)   # cam269: a pop / ring quad fades out at the lens
	return m

## one additive material per (colour, energy, texture), built once
func _glow(c: Color, e: float, tex: Texture2D, billboard := false) -> StandardMaterial3D:
	var key := "%s|%.1f|%d|%s" % [c.to_html(), e, tex.get_instance_id(), billboard]
	if _mats.has(key): return _mats[key]
	var m := _unshaded(Color(c.r * e, c.g * e, c.b * e, 1.0), true)
	m.albedo_texture = tex
	if billboard: m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_mats[key] = m
	return m

func _slot(parent: Node3D, mesh: Mesh, mat: Material) -> Dictionary:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.visible = false
	if mat: mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return { node = mi, t = 0.0, life = 0.0, size = 1.0, r0 = 0.3, r1 = 3.0, delay = 0.0 }

# ---------------------------------------------------------------- hooks (static: safe when the system is off)
## FX.explosion calls this for every blast.
static func boom(pos: Vector3, scale: float) -> void:
	if I != null and not off: I._boom(pos, scale, false)

## A bot shot out of a bot's gun (combat.enemy_shot): outline, core and tail on the shot node.
static func dress_shot(mi: MeshInstance3D) -> void:
	if I != null and not off: I._dress(mi)

## A player shot landed on a bot.
static func bot_hit(pos: Vector3, dir: Vector3, kill: bool) -> void:
	if I != null and not off: I._bot_hit(pos, dir, kill)

## A bigger-than-life moment: the clearing kill of a fight (scale ~1) or the Crane Bot's end (scale ~2.5, `final`).
static func big_moment(pos: Vector3, scale := 1.0, final := false) -> void:
	if I != null and not off: I._big(pos, scale, final)

## Muzzle extras on top of weapon_feel's flash (`kind` as for weapon_feel.on_fire).
static func muzzle(id: String, pos: Vector3, dir: Vector3, lv: int, kind := "") -> void:
	if I != null and not off: I._muzzle(id, pos, dir, lv, kind)

## A tail on a thump bomb.
static func bomb_trail(mi: Node3D) -> void:
	if I != null and not off: I._bomb_trail(mi)

# ---------------------------------------------------------------- enemy shots
func _dress(mi: MeshInstance3D) -> void:
	if mi.get_child_count() > 0 and mi.has_meta("fx59"): return
	mi.set_meta("fx59", true)
	var ps := mi.scale
	var shell := MeshInstance3D.new(); shell.mesh = _cap; shell.material_override = _shell_mat
	shell.scale = Vector3(2.3, 1.5, 2.3)
	var core := MeshInstance3D.new(); core.mesh = _cap; core.material_override = _core_mat
	core.scale = Vector3(0.55, 1.05, 0.55)
	var tail := MeshInstance3D.new(); tail.mesh = _cone; tail.material_override = preload("res://scripts/level/spark516/spark516.gd").tail(_glow(Color(1.0, 0.38, 0.12), 2.6, _tailtex))     # spark516: a soft tail
	var wl := 2.4; var wr := 0.15            # world length and radius of the tail
	tail.scale = Vector3(wr / maxf(ps.x, 0.01), wl / maxf(ps.y, 0.01), wr / maxf(ps.z, 0.01))
	tail.position = Vector3(0, -0.5 * wl / maxf(ps.y, 0.01), 0)
	for n in [shell, core, tail]:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(n)
	preload("res://scripts/level/g1155/g1155.gd").shot(mi, tail.material_override)     # g1155: no shadow, the tail swells out of the bolt
	shots_dressed += 1

# ---------------------------------------------------------------- bomb tail
func _bomb_trail(mi: Node3D) -> void:
	# the bomb spins, so its tail is a soft glow ball that follows it (one cached material, one quad)
	var glow := MeshInstance3D.new(); glow.mesh = _quad
	glow.material_override = V498.glow(_glow(S433.tint("thump_lobber", Color(0.5, 1.0, 0.4)), 1.6, _soft, true))   # shotid433: gold with the V5 gun
	glow.scale = Vector3.ONE * (1.1 / maxf(mi.scale.x, 0.1))
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(glow)

# ---------------------------------------------------------------- player shots on bots
func _bot_hit(pos: Vector3, dir: Vector3, kill: bool) -> void:
	_pop(pos, Color(1.0, 0.92, 0.65), 0.55 if not kill else 0.9, 0.07)
	if not kill: FX.hit_sparks(pos, dir, Color(1.0, 0.9, 0.55), 3 if lite else 5)

func _pop(pos: Vector3, c: Color, size: float, life: float) -> void:
	size = preload("res://scripts/level/fix399/fix399.gd").pop_size(pos, size)   # fix399: no pop right at the lens
	if size <= 0.0: return
	if Game.reduce_flash and life < 0.1: size *= 0.6
	var p: Dictionary = pops[pop_i]; pop_i = (pop_i + 1) % pops.size()
	var mi: MeshInstance3D = p.node
	size = X495.pop_size(size)   # fx495
	mi.material_override = V498.glow(X495.pop_mat(_glow(c, preload("res://scripts/level/a11y495/a11y495.gd").pop_e(3.0), preload("res://scripts/level/spark516/spark516.gd").burst(_soft), true)))
	mi.global_position = V498.lift(mi, pos); mi.scale = Vector3.ONE * size
	mi.visible = true
	p.t = 0.0; p.life = life; p.size = size

# ---------------------------------------------------------------- explosions
func _floor_at(pos: Vector3) -> Variant:
	if not is_inside_tree(): return null
	var ss := get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.6, 0), pos + Vector3(0, -3.0, 0))
	q.collision_mask = 1
	var h := ss.intersect_ray(q)
	return h if not h.is_empty() else null

func _ring(pos: Vector3, c: Color, r0: float, r1: float, life: float, delay := 0.0, air := false) -> void:
	r1 = preload("res://scripts/level/fix399/fix399.gd").ring_r(pos, r1); r0 = minf(r0, r1)   # fix399b: the shockwave stops short of a low lens
	var r: Dictionary = rings[ring_i]; ring_i = (ring_i + 1) % rings.size()
	var mi: MeshInstance3D = r.node
	V498.ground(mi, _glow(c, 1.3 * preload("res://scripts/level/fix399/fix399.gd").ring_k, _ringtex), true, _quad if air else null)   # fix399b: capped = dimmer
	mi.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), pos)
	mi.scale = Vector3.ONE * r0 * 2.0
	V498.fade(mi, 0.0)   # vfx498
	mi.visible = delay <= 0.0
	if V498.LOG: load("res://scripts/level/vfx498/vfx498_probe.gd").mark("ring in the air" if air else "ring", mi, pos, Vector3.UP, r1)
	r.t = 0.0; r.life = life; r.r0 = r0; r.r1 = r1; r.delay = delay

func _scorch(pos: Vector3, n: Vector3, size: float) -> void:
	var d: Dictionary = decals[decal_i]; decal_i = (decal_i + 1) % decals.size()
	var mi: MeshInstance3D = d.node
	var up := Vector3.UP if absf(n.y) < 0.95 else Vector3.FORWARD
	mi.global_transform = Transform3D(Basis.looking_at(-n, up) * Basis(Vector3.BACK, randf() * TAU), pos + n * 0.03)
	mi.scale = Vector3.ONE * size
	V498.fade(mi, 0.0)   # vfx498
	mi.visible = true
	d.t = 0.0; d.life = 5.0 if phone else 10.0; d.size = size
	if V498.LOG: load("res://scripts/level/vfx498/vfx498_probe.gd").mark("scorch", mi, pos, n, size * 0.5)

func _boom(pos: Vector3, scale: float, forced_big: bool) -> void:
	if scale < 0.35 or pos.y < -1000.0: return
	booms += 1
	var fl = _floor_at(pos)
	var fp: Vector3 = (fl.position as Vector3) if fl else pos
	var fn: Vector3 = (fl.normal as Vector3) if fl else Vector3.UP
	var warm := Color(1.0, 0.72, 0.35)
	# shockwave on the ground, then a scorch mark that outlasts the fire
	_ring(fp + fn * 0.06, warm, 0.3, (1.8 + 2.2 * scale) * (1.0 if X135.off else 0.45), 0.4 + 0.1 * scale, 0.0, fl == null)     # fix135: a smaller shock ring
	if fl and scale >= 0.5: _scorch(fp, fn, 1.3 * scale + 0.6)
	if scale < 0.6: return
	if X495.ON:   # fx495: the same pieces, sized to the blast
		if scale >= 1.4 or forced_big: _ring(fp + fn * 0.08, Color(1.0, 0.85, 0.6), 0.4, (3.0 + 1.5 * scale) * 0.4, 0.7, 0.1, fl == null)
		X495.boom(pos, scale, scale >= 1.4 or forced_big); return
	# embers that hang in the air and a rolling column of smoke
	FX._emit(pos, FX._spark_mesh, FX._bill(Color(1.0, 0.55, 0.18), 3.0), 10 if scale < 1.2 else 18, 1.3, Vector2(1.5, 4.5) * scale, Vector3(0, -1.6, 0), Vector2(0.5, 1.1), 180, Vector3.UP)
	FX._emit(pos + Vector3(0, 0.4, 0), FX._smoke_mesh, FX._bill(Color(0.22, 0.22, 0.26), 1.0, false, true, 0.6), 5 if scale < 1.2 else 8, 2.2, Vector2(0.4, 1.6), Vector3(0, 1.8, 0), Vector2(0.9, 2.0) * scale, 40, Vector3.UP)
	if scale >= 0.9:
		# heavy plates that tumble and drop
		var c := FX._emit(pos, FX._chunk_mesh, FX.load_chunk_mat(), 5 if scale < 1.5 else 9, 1.6, Vector2(5, 10) * scale, Vector3(0, -20, 0), Vector2(1.0, 2.2) * scale, 55, Vector3.UP, false)
		c.angular_velocity_min = -540; c.angular_velocity_max = 540
		c.particle_flag_rotate_y = true
	if scale >= 1.4 or forced_big:
		_ring(fp + fn * 0.08, Color(1.0, 0.85, 0.6), 0.4, (3.0 + 1.5 * scale) * (1.0 if X135.off else 0.4), 0.7, 0.1, fl == null)
		var k399 := preload("res://scripts/level/fix399/fix399.gd").core(pos, scale, 0.8)   # fix399: the rising fire is smaller and dimmer near the lens
		FX._emit(pos, FX._fire_mesh, FX._bill(Color(1.0, 0.5, 0.15), 3.0 * k399), 6, 0.8, Vector2(1.0, 3.0), Vector3(0, 5, 0), Vector2(1.6, 2.8) * scale * k399, 25, Vector3.UP)

func _big(pos: Vector3, scale: float, final: bool) -> void:
	_boom(pos, maxf(scale, 1.0) * 1.2, true)
	var fl = _floor_at(pos)
	var fp: Vector3 = (fl.position as Vector3) if fl else pos
	var gold := Color(1.0, 0.85, 0.45)
	var rk := 1.0 if (X135.off or final) else 0.4      # fix135: a bot's clearing kill ring fills the lower screen; the boss end keeps its size
	_ring(fp + Vector3(0, 0.1, 0), gold, 0.5, (3.0 * scale + 2.0) * rk, 0.8, 0.0, fl == null)
	_ring(fp + Vector3(0, 0.12, 0), Color(1.0, 0.55, 0.2), 0.5, (4.5 * scale + 3.0) * rk, 1.1, 0.15, fl == null)
	if final: _ring(fp + Vector3(0, 0.14, 0), Color(1.0, 0.95, 0.85), 0.5, 6.0 * scale + 3.0, 1.5, 0.35, fl == null)
	if not Game.calm():
		_pop(pos + Vector3(0, 0.5, 0), Color(1.0, 0.95, 0.8), 1.5 * scale + 1.5, 0.14)
	FX._emit(pos, FX._spark_mesh, FX._bill(gold, 4.0), 30 if final else 18, 1.8, Vector2(4, 14) * scale, Vector3(0, -3.0, 0), Vector2(0.8, 1.6), 180, Vector3.UP)
	if final:
		# a rolling fireball and a column of smoke that climbs well after the blast
		if X495.ON: X495.finale(pos, scale)   # fx495
		else: FX._emit(pos + Vector3(0, 0.8, 0), FX._fire_mesh, FX._bill(Color(1.0, 0.45, 0.12), 3.0), 10, 1.1, Vector2(1.0, 4.0), Vector3(0, 3.0, 0), Vector2(2.4, 4.2) * scale, 60, Vector3.UP)
		if not X495.ON: FX._emit(pos + Vector3(0, 1.0, 0), FX._smoke_mesh, FX._bill(Color(0.18, 0.18, 0.22), 1.0, false, true, 0.65), 12, 3.2, Vector2(0.6, 2.4), Vector3(0, 2.4, 0), Vector2(2.0, 4.5) * scale, 50, Vector3.UP)
		for i in 3:
			var off := Vector3(randf_range(-1.8, 1.8), randf_range(0.0, 1.6), randf_range(-1.8, 1.8)) * scale * 0.7
			get_tree().create_timer(0.25 + 0.22 * i, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): if is_inside_tree(): _boom(pos + off, scale * 0.7, false))

# ---------------------------------------------------------------- weapon muzzle extras
func _muzzle(id: String, pos: Vector3, dir: Vector3, lv: int, kind: String) -> void:
	if phone and kind == "": return
	match id:
		"scatter_bloom":
			FX._emit(pos, FX._spark_mesh, FX._bill(S433.tint("scatter_bloom", Color(1.0, 0.6, 0.8)), 3.0), 8 + lv, 0.32, Vector2(5, 12), Vector3(0, -6, 0), Vector2(0.5, 1.0), 28, dir)   # shotid433: gold with the V5 gun
		"arc_lancer":
			if kind == "vent": FX._emit(pos, FX._spark_mesh, FX._bill(Color(0.75, 1.0, 1.0), 4.0), 16, 0.4, Vector2(6, 16), Vector3(0, -4, 0), Vector2(0.6, 1.3), 14, dir)
		"seeker_hive":
			FX._emit(pos - dir * 0.2, FX._smoke_mesh, FX._bill(Color(0.8, 0.85, 0.9), 0.6, false, true, 0.45), 3, 0.45, Vector2(0.8, 2.0), Vector3(0, 0.4, 0), Vector2(0.25, 0.5), 35, -dir)

# ---------------------------------------------------------------- per frame
func _process(dt: float) -> void:
	for r in rings:
		if r.life <= 0.0: continue
		r.t += dt
		var mi: MeshInstance3D = r.node
		if r.t < r.delay: continue
		if not mi.visible: mi.visible = true
		var k: float = clampf((r.t - r.delay) / r.life, 0.0, 1.0)
		if k >= 1.0: mi.visible = false; r.life = 0.0; continue
		var e := 1.0 - (1.0 - k) * (1.0 - k)
		mi.scale = Vector3.ONE * lerpf(r.r0, r.r1, e) * 2.0
		V498.fade(mi, k * k)   # vfx498
	for d in decals:
		if not d.node.visible: continue
		d.t += dt
		if d.t >= d.life: d.node.visible = false
		elif d.t > d.life - 1.5: V498.fade(d.node, 1.0 - (d.life - d.t) / 1.5)   # vfx498
		elif d.t < 0.2: d.node.scale = Vector3.ONE * d.size * lerpf(0.5, 1.0, d.t / 0.2)
	for p in pops:
		if not p.node.visible: continue
		p.t += dt
		var k: float = p.t / p.life
		if k >= 1.0: p.node.visible = false
		else: p.node.scale = Vector3.ONE * p.size * (1.0 + 0.5 * k) * (1.0 - k * k)

# ---------------------------------------------------------------- dev stills
## `--fx59-shots=<prefix>`: fires each effect in front of Vesk and saves <prefix>_<name>.png, then quits.
func _enter_tree() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fx59-shots="): _shots.call_deferred(a.substr(13))

func _wait(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _snap(prefix: String, nm: String) -> void:
	Engine.time_scale = 0.06
	await _wait(8)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, nm])
	Engine.time_scale = 1.0
	print("[fx59-shots] saved ", nm)

func _shots(prefix: String) -> void:
	print("[fx59-shots] start")
	await _wait(60)
	var pl = Game.player
	if pl == null: get_tree().quit(); return
	var cam := get_viewport().get_camera_3d()
	var fwd := -cam.global_transform.basis.z; fwd.y = 0.0; fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP)
	var base: Vector3 = pl.global_position
	var combat = Game.combat
	# 1. enemy shots against this area's colours
	for i in 5:
		var from := base + fwd * 8.0 + right * (-3.0 + i * 1.5) + Vector3(0, 1.0 + (i % 2) * 0.8, 0)
		var to := base + right * (-4.0 + i * 2.0) + Vector3(0, 1.3, 0)
		combat.enemy_shot(from, to)
	await _wait(3)
	await _snap(prefix, "enemy_shots")
	# 2. a medium bot burst and a big blast
	FX.death_burst(base + fwd * 5.0 + right * -2.0 + Vector3(0, 1.0, 0), 1.0, [], Color(1, 0.55, 0.2))
	FX.explosion(base + fwd * 7.0 + right * 2.5 + Vector3(0, 0.5, 0), 1.6)
	await _wait(3)
	await _snap(prefix, "explosions")
	await _wait(60)
	await _snap(prefix, "scorch_embers")
	# 3. the extra-big moment
	_big(base + fwd * 8.0 + Vector3(0, 1.2, 0), 2.5, true)
	await _wait(3)
	await _snap(prefix, "big_moment")
	# 4. weapon fire
	await _wait(60)
	var m: Vector3 = base + Vector3(0, 1.2, 0) + fwd * 0.8
	for id in ["scatter_bloom", "seeker_hive"]:
		combat.equip(id)
	combat.equip("scatter_bloom")
	combat._fire_scatter(m, fwd)
	await _wait(2)
	await _snap(prefix, "scatter_fire")
	get_tree().quit()
