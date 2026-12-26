extends Node3D
## Particle effects: sparks, explosions with flying scrap, dust puffs, shock rings, muzzle flashes,
## death bursts, and telegraphs (ground warning rings that fill up before an attack lands).
## Autoloaded as FX. Short-lived one-shot CPUParticles3D, pooled and reused (see _emit).

const G1061 := preload("res://scripts/level/g1061/g1061.gd")
const X59 := preload("res://scripts/systems/fx59.gd")
const G1155 := preload("res://scripts/level/g1155/g1155.gd")   # g1155: flames on burning bots, plates, first flash (PC, `--no-g1155`)
const X129 := preload("res://scripts/level/fix129/fix129.gd")
const X482 := preload("res://scripts/level/fx482/fx482.gd")   # fx482: dead/unborn burst particles drawn at the burst point
const F399 := preload("res://scripts/level/fix399/fix399.gd")   # fix399: chunks / flashes at the lens (`--no-fix399`)
const X135 := preload("res://scripts/level/fix135/fix135.gd")
const X495 := preload("res://scripts/level/fx495/fx495.gd")   # fx495: streak sparks, swelling smoke, blasts sized to their scale (PC, `--no-fx495`)
const I267 := preload("res://scripts/level/impact267/impact267.gd")
const X498 := preload("res://scripts/level/fx498/fx498.gd")   # fx498: bursts of one look asked for together leave as one (PC, `--no-fx498`)
var shake_request := 0.0
var hitstop := 0.0
## brief slow motion (scale, real seconds left), e.g. a close-call dodge
var slow_scale := 1.0
var slow_t := 0.0
var stop_total := 0.0   # hit-stop and slow-mo requested so far (seconds; slow-mo weighted by how slow), for tests
var slow_total := 0.0
var _spark_mesh: Mesh
var _fire_mesh: Mesh
var _smoke_mesh: Mesh
var _chunk_mesh: Mesh
var _fade_curve: Curve
## web/phone: one-shot bursts use fewer particles (Device.scale) and phones skip the explosion flash light;
## `--no-lite-extra` turns that off
var _lite_fx: bool = preload("res://scripts/device.gd").tier() != "pc" and not OS.get_cmdline_user_args().has("--no-lite-extra")

const L614 := preload("res://scripts/level/load614/load614.gd")   # mem616: probes are not loaded in a plain launch
static var SI433P = L614.dev("res://scripts/level/shotid433/shotid433_probe.gd")
static var FX498P = L614.dev("res://scripts/level/fx498/fx498_probe.gd")
func _ready() -> void:
	var q := QuadMesh.new(); q.size = Vector2(0.12, 0.12)
	_spark_mesh = q
	var f := QuadMesh.new(); f.size = Vector2(1, 1)
	_fire_mesh = f
	_smoke_mesh = f
	var c := BoxMesh.new(); c.size = Vector3(0.18, 0.12, 0.22)
	_chunk_mesh = c

## Particle materials are shared per look (colour, strength, blend, alpha): a fresh material per burst
## costs a material setup each time and hitches on busy frames.
const C269 := preload("res://scripts/level/cam269/cam269.gd")
var _bills := {}
func _bill(color: Color, energy: float, tex := false, mix := false, alpha := 1.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%s|%.2f" % [color.to_html(), energy, mix, alpha]
	if _bills.has(key): return _bills[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = color * energy
	m.albedo_color.a = 1.0
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_tex()
	if mix: m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	m.albedo_color.a = alpha
	C269.soft_near(m, not mix)   # cam269: puffs fade out as they reach the lens, on every tier (`--no-cam269`)
	_bills[key] = m
	return m

var _soft: GradientTexture2D
func _soft_tex() -> GradientTexture2D:
	if _soft: return _soft
	_soft = GradientTexture2D.new()
	_soft.fill = GradientTexture2D.FILL_RADIAL
	_soft.fill_from = Vector2(0.5, 0.5); _soft.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0))
	_soft.gradient = g
	_soft.width = 64; _soft.height = 64
	return _soft

## One-shot emitters are pooled: a finished one goes back to the pool (hidden) and the next burst reuses it
## (a fresh CPUParticles3D per burst was a node, a multimesh and an instance made and freed each time;
## a busy fight fires dozens a second). `--no-fx-pool` makes a new one each time, as before.
var _pool: Array[CPUParticles3D] = []
const POOL_MAX := 96
var _pool_on: bool = not OS.get_cmdline_user_args().has("--no-fx-pool")
func _emit(pos: Vector3, mesh: Mesh, mat: Material, amount: int, life: float, speed: Vector2, gravity: Vector3, scale: Vector2, spread := 180.0, dir := Vector3.UP, fade := true) -> CPUParticles3D:
	var p: CPUParticles3D = null
	while _pool_on and p == null and not _pool.is_empty():
		p = _pool.pop_back()
		if not is_instance_valid(p): p = null
	var fresh := p == null
	if fresh: p = CPUParticles3D.new()
	if SI433P and SI433P.LOG and not fresh: SI433P.emitted(p, mat)   # shotid433 probe: pooled emitters aren't added again
	p.mesh = mesh
	p.material_override = mat
	p.amount = preload("res://scripts/device.gd").scale(amount, 1) if _lite_fx else amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = X482.explosiveness(mat, 0.95)   # fx482: billboard bursts born at once, before they start (`--no-fx482`)
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = speed.x; p.initial_velocity_max = speed.y
	p.gravity = gravity
	p.scale_amount_min = scale.x; p.scale_amount_max = scale.y
	p.damping_min = 1.0; p.damping_max = 3.0
	X495.style(p, mesh, mat)   # fx495
	F399.emit(p, pos, mesh == _chunk_mesh)   # fix399: chunks dither out at the lens and fly away from it; glows fade out near it
	if not fresh:
		p.angular_velocity_min = 0.0; p.angular_velocity_max = 0.0
		p.particle_flag_rotate_y = false
	if fade:
		if _fade_curve == null:
			_fade_curve = Curve.new(); _fade_curve.add_point(Vector2(0, 1)); _fade_curve.add_point(Vector2(1, 0))
		p.scale_amount_curve = _fade_curve   # one shared curve, not a new one per burst
	else:
		p.scale_amount_curve = null
	preload("res://scripts/level/keep494/keep494.gd").fx(p)   # keep494: keep-scale on, never-meant sizes retuned (`--no-keep494`)
	X495.shape(p, mesh)   # fx495
	X498.shape(p, pos)   # fx498
	pos = preload("res://scripts/level/fx497/fx497.gd").far(p, pos, mesh)   # fx497: thin bits hold their width far off (`--no-fx497`)
	if FX498P: FX498P.note(p)   # fx498 probe: whose burst this is
	p.local_coords = false
	if fresh: add_child(p)
	p.global_position = pos
	X482.placed(p)   # fx482: born where it is now, not where the pooled emitter last was (`--no-fx482`)
	p.visible = true
	if fresh: p.emitting = true
	else: p.restart()
	preload("res://scripts/level/smoke383/smoke383.gd").fx(p, mat, life)   # smoke383: smoke/dust bursts drift with wind225 (`--no-smoke383`)
	X482.watch(p)   # fx482: hidden on the frame its particles die (dead billboard particles are drawn full size)
	get_tree().create_timer(life + 0.2, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(_done.bind(p))
	return p

func _done(p: CPUParticles3D) -> void:
	if not is_instance_valid(p): return
	if not _pool_on or _pool.size() >= POOL_MAX: p.queue_free(); return
	p.emitting = false
	p.visible = false
	_pool.append(p)

func sparks(pos: Vector3, color := Color(0.7, 0.98, 1.0), n := 12, speed := 6.0) -> void:
	S430.at(pos)   # shake430: where a shake in the same moment came from
	if X498.join("sparks", pos, [color, n, speed]): return   # fx498
	_emit(pos, _spark_mesh, _bill(color, 3.0), n, 0.35, Vector2(speed * 0.3, speed), Vector3(0, -12, 0), Vector2(0.6, 1.4))
	X495.real()   # fx495: the glow at its own 0.6 m
	var at := G1061.off_wall(self, pos); G1061.shift = at - pos
	_emit(at, _fire_mesh, G1061.halo(_bill(color, 2.0)), 1, 0.12, Vector2.ZERO, Vector3.ZERO, Vector2(0.6, 0.6))
	G1061.shift = Vector3.ZERO

func puff(pos: Vector3, color := Color(0.85, 0.9, 1.0)) -> void:
	S430.at(pos)   # shake430: where a shake in the same moment came from
	if X498.join("puff", pos, [color]): return   # fx498
	var m := _bill(color, 0.6, false, true)
	_emit(pos, _smoke_mesh, m, 8, 0.6, Vector2(0.5, 2.0), Vector3(0, 0.5, 0), Vector2(0.3, 0.7), 80, Vector3.UP)

## Ground dust: a low, soft ring kicked up by feet (landings, skids, run starts). `size` scales spread and puffs.
const DUST := Color(0.8, 0.74, 0.64)
var dust_tint := DUST   # kick216 sets the colour of the floor under Vesk around his own physics step
var floor_tint := Callable()   # i856: (place, colour) -> the colour of the floor there, for everybody else's dust
func dust(pos: Vector3, n := 7, size := 1.0, dir := Vector3.UP, spread := 88.0) -> void:
	S430.at(pos)   # shake430: where a shake in the same moment came from
	var tint: Color = dust_tint if dust_tint != DUST or not floor_tint.is_valid() else floor_tint.call(pos, DUST)
	var m := _bill(tint, 0.75, false, true, 0.6)
	var p := _emit(pos + Vector3(0, 0.08, 0), _smoke_mesh, m, n, 0.55, Vector2(1.2, 3.2) * size, Vector3(0, 0.6, 0), Vector2(0.35, 0.8) * size, spread, dir)
	p.damping_min = 5.0; p.damping_max = 8.0

var _x495_bot := false   # fx495: the blast is a bot's death
func explosion(pos: Vector3, scale := 1.0, chunk_mats: Array = []) -> void:
	preload("res://scripts/level/rumble424/rumble424.gd").at(pos)   # rumble424
	S430.at(pos)   # shake430: where a shake in the same moment came from
	X498.blast(pos, scale)   # fx498
	X59.boom(pos, scale)   # fx59: ground shockwave, scorch, embers, smoke by size
	preload("res://scripts/level/danger364/danger364.gd").boom(pos, scale)   # danger364: people react to blasts
	preload("res://scripts/level/blast393/blast393.gd").boom(pos, scale)   # blast393: the air round a blast is pushed
	if X495.ON: X495.explosion(pos, scale, chunk_mats, _x495_bot); return   # fx495
	var hk := X129.heat(); var sk := X129.size(); var k399 := F399.core(pos, scale, sk); sk *= k399; hk *= k399    # fix399: cores smaller and dimmer near the lens; fix129: dimmer, smaller cores (the old ones stacked into a solid white cloud)
	_emit(pos, _fire_mesh, _bill(Color(1.0, 0.55, 0.16), 3.0 * hk), 14, 0.55, Vector2(1, 4) * scale, Vector3(0, 1.5, 0), Vector2(1.2, 2.6) * scale * sk)
	_emit(pos, _fire_mesh, _bill(Color(1.0, 0.85, 0.55), 4.0 * hk), 3, 0.18, Vector2(0, 1), Vector3.ZERO, Vector2(2.5, 3.5) * scale * sk)
	var sm := _bill(Color(0.42, 0.44, 0.5), 1.0, false, true, 0.55)
	_emit(pos, _smoke_mesh, sm, 10, 1.6, Vector2(0.5, 2) * scale, Vector3(0, 1.2, 0), Vector2(1.2, 3.0) * scale)
	_emit(pos, _spark_mesh, _bill(Color(1, 0.7, 0.25), 3.0), 24, 0.6, Vector2(4, 12) * scale, Vector3(0, -9, 0), Vector2(0.6, 1.6))
	# scrap chunks with real lighting that tumble and bounce
	var chunk_mat: Material = chunk_mats[0] if chunk_mats.size() > 0 else load_chunk_mat()
	var c := _emit(pos, _chunk_mesh, chunk_mat, 12, 1.4, Vector2(4, 9) * scale, Vector3(0, -18, 0), Vector2(0.6, 1.8) * scale, 70, Vector3.UP, false)
	c.angular_velocity_min = -720; c.angular_velocity_max = 720
	c.particle_flag_rotate_y = true
	var rs := scale if X135.off else scale * 0.45     # fix135: a smaller shock ring (it filled the lower half of the screen)
	if _lite_fx and preload("res://scripts/device.gd").phone(): ring(pos, Color(1, 0.7, 0.3), rs); return   # no flash light on phones
	if Game.calm(): ring(pos, Color(1, 0.7, 0.3), rs); return   # intro37: reduced flashing has no flash light either
	var light := OmniLight3D.new(); light.light_color = Color(1, 0.6, 0.25); light.light_energy = 8.0 * scale * k399; light.omni_range = 9 * scale
	add_child(light); light.global_position = pos
	var tw := create_tween(); tw.tween_property(light, "light_energy", 0.0, 0.35); tw.tween_callback(light.queue_free)
	ring(pos, Color(1, 0.7, 0.3), scale)

var _chunk_default: StandardMaterial3D
func load_chunk_mat() -> StandardMaterial3D:
	if not _chunk_default:
		_chunk_default = StandardMaterial3D.new(); _chunk_default.albedo_color = Color(0.3, 0.33, 0.38); _chunk_default.metallic = 0.8; _chunk_default.roughness = 0.4
	return _chunk_default

## The torus and its material are built once (per colour) and shared: building a fresh torus and
## material for every ring cost ~25 ms a time on the PC (the mast's broadcast pulse hitched every 3.2 s).
var _ring_mesh: Mesh
var _ring_mats := {}
const G997 := preload("res://scripts/level/g997/g997.gd")
func ring(pos: Vector3, color: Color, scale := 1.0) -> void:
	S430.at(pos)   # shake430: where a shake in the same moment came from
	scale = F399.ring_r(pos, 4.0 * scale) / 4.0   # fix399b: a ground ring stops short of a low lens
	if _ring_mesh == null:
		var tm := TorusMesh.new(); tm.inner_radius = 0.9; tm.outer_radius = 1.0; tm.rings = 32; tm.ring_segments = 8
		_ring_mesh = preload("res://scripts/level/wave513/wave513.gd").mesh(0.3, 0.06) if preload("res://scripts/level/wave513/wave513.gd").ON else tm     # wave513: a low wave
	var h := G997.height(self, pos) if G997.ON else 0.0     # g997: a ring on a deck stops at the deck's edge
	var key := color.to_html() + ("" if not G997.ON else " %.2f" % h)
	var m: Material = _ring_mats.get(key)
	if m == null and G997.ON and preload("res://scripts/level/wave513/wave513.gd").ON:
		m = G997.ring(color * 2.0, h, preload("res://scripts/level/wave513/wave513.gd")._streaks()); _ring_mats[key] = m
	if m == null:
		m = StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_color = color * 2.0
		if preload("res://scripts/level/wave513/wave513.gd").ON: preload("res://scripts/level/wave513/wave513.gd").dress(m)     # wave513
		_ring_mats[key] = m
	var mi := MeshInstance3D.new(); mi.mesh = _ring_mesh; mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); mi.global_position = pos; mi.scale = Vector3.ONE * 0.4; mi.transparency = 1.0 - F399.ring_k   # fix399b: capped = dimmer
	var tw := create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3(4, 1, 4) * scale, 0.35)
	tw.tween_property(mi, "transparency", 1.0, 0.35)
	tw.chain().tween_callback(mi.queue_free)

const S430 = preload("res://scripts/level/shake430/shake430.gd")
func shake(n: float) -> void:
	n = I267.shake(n)     # impact267: hit feedback ladder + per-frame cap (`--no-impact267`)
	preload("res://scripts/level/rumble424/rumble424.gd").shake(n)   # rumble424: the pad feels it at full size, by distance, whatever the shake setting
	shake_request = maxf(shake_request, S430.req(n * Game.shake_scale))   # shake430: the shake budget

func stop(t: float) -> void:
	t = I267.stop(t)      # impact267
	if Game.hitstop_reduced: t *= 0.35
	stop_total += t
	hitstop = maxf(hitstop, t)

func slow(scale: float, t: float) -> void:
	if Game.hitstop_reduced: scale = lerpf(scale, 1.0, 0.6); t *= 0.5
	slow_total += t * (1.0 - scale)
	slow_scale = scale; slow_t = maxf(slow_t, t)

## Directional spark spray (hit reactions): sparks fly back along `dir` (the way the hit came from).
func hit_sparks(pos: Vector3, dir: Vector3, color := Color(1, 0.85, 0.5), n := 10) -> void:
	S430.at(pos)   # shake430: where a shake in the same moment came from
	var d := -dir.normalized() if dir.length() > 0.01 else Vector3.UP
	_emit(pos, _spark_mesh, _bill(color, 3.0), n, 0.3, Vector2(3, 8), Vector3(0, -14, 0), Vector2(0.5, 1.2), 45, (d + Vector3(0, 0.4, 0)).normalized())

## A bot's death: a bright flash, a fireball, scrap chunks in its own colours, a second ring of sparks
## in `color` and a couple of small pops just after.
func death_burst(pos: Vector3, scale := 1.0, chunk_mats: Array = [], color := Color(1, 0.55, 0.2)) -> void:
	preload("res://scripts/level/rumble424/rumble424.gd").at(pos)   # rumble424
	S430.at(pos)   # shake430: where a shake in the same moment came from
	_x495_bot = true; explosion(pos, scale, chunk_mats); _x495_bot = false
	if X495.ON: X495.death_sparks(pos, scale, color)   # fx495
	elif not Game.calm(): _emit(pos, _fire_mesh, _bill(Color(1, 0.9, 0.7) if X135.off else Color(1, 0.68, 0.36), 5.0 * X129.heat()), 1, 0.1, Vector2.ZERO, Vector3.ZERO, Vector2.ONE * maxf(0.002, minf(4.0 * scale * X129.size(), F399.cap(pos))))   # (the white pop: not with reduced flashing)
	if not X495.ON: _emit(pos, _spark_mesh, _bill(color, 4.0), 30, 0.5, Vector2(6, 14) * scale, Vector3(0, -6, 0), Vector2(0.8, 1.8), 100, Vector3.UP)
	if not X495.ON: ring(pos + Vector3(0, -0.3, 0), color, scale * (1.4 if X135.off else 0.55))
	for i in 2:
		var off := Vector3(randf_range(-0.6, 0.6), randf_range(0.1, 0.7), randf_range(-0.6, 0.6)) * scale
		get_tree().create_timer(0.12 + i * 0.13, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func(): sparks(pos + off, Color(1, 0.7, 0.3), 10, 5.0 * scale))

## A trail puff for something falling in flames.
func smoke_trail(pos: Vector3, scale := 1.0) -> void:
	if not X498.sending() and preload("res://scripts/level/vfx255/vfx255.gd").smoke_full(): return   # vfx255: fight smoke cap (PC)
	if X498.join("smoke_trail", pos, [scale]): return   # fx498
	var m := _bill(Color(0.3, 0.3, 0.34), 1.0, false, true, 0.6)
	X495.real()   # fx495: puffs at their own size
	_emit(pos, _smoke_mesh, m, 2, 0.9, Vector2(0.2, 0.8), Vector3(0, 1.0, 0), Vector2(0.5, 1.1) * scale, 60)
	if X495.ON and G1155.on("flame"): G1155.flame(pos, scale); return   # g1155: small tongues, not a round card
	X495.real()
	_emit(pos, _fire_mesh, _bill(Color(1, 0.5, 0.15), 2.5), 1, 0.2, Vector2.ZERO, Vector3.ZERO, Vector2(0.5, 0.8) * scale)

## A thin rising smoke wisp (a damaged bot smouldering). Smoke only, no flame.
func wisp(pos: Vector3, scale := 1.0) -> void:
	if not X498.sending() and preload("res://scripts/level/vfx255/vfx255.gd").smoke_full(): return   # vfx255: fight smoke cap (PC)
	if X498.join("wisp", pos, [scale]): return   # fx498
	var m := _bill(Color(0.32, 0.32, 0.36), 1.0, false, true, 0.5)
	X495.real(1.5)   # fx495: a thin wisp (it drew 1 m puffs over the bot)
	_emit(pos, _smoke_mesh, m, 2, 1.0, Vector2(0.3, 0.9), Vector3(0, 1.6, 0), Vector2(0.35, 0.8) * scale, 25)

## Telegraph: a flat ring on the ground with a disc that fills it over `time` seconds, then vanishes.
## Read it as "this circle gets hit when the disc is full". Returns the node (free it to cancel early).
var _warn_meshes := {}
func warn_ring(pos: Vector3, radius: float, time: float, color := Color(1, 0.2, 0.12)) -> Node3D:
	var root := Node3D.new()
	add_child(root); root.global_position = pos + Vector3(0, 0.06, 0)
	if preload("res://scripts/level/tell508/tell508.gd").ON: preload("res://scripts/level/tell508/tell508.gd").build(root, radius, time, color); return root     # tell508: smooth danger circle
	var rm := StandardMaterial3D.new(); rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; rm.albedo_color = Color(color.r, color.g, color.b, 0.85)
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	# the ring and disc meshes are cached per radius (building them was a mesh build every telegraph)
	var mk := snappedf(radius, 0.05)
	if not _warn_meshes.has(mk):
		var t0 := TorusMesh.new(); t0.inner_radius = mk - 0.12; t0.outer_radius = mk; t0.rings = 48; t0.ring_segments = 4
		var d0 := CylinderMesh.new(); d0.top_radius = mk; d0.bottom_radius = mk; d0.height = 0.02; d0.radial_segments = 40; d0.rings = 1
		_warn_meshes[mk] = [t0, d0]
	var tr: TorusMesh = _warn_meshes[mk][0]
	var ring_mi := MeshInstance3D.new(); ring_mi.mesh = tr; ring_mi.material_override = rm; ring_mi.scale = Vector3(1, 0.05, 1)
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring_mi)
	var dm := rm.duplicate() as StandardMaterial3D; dm.albedo_color = Color(color.r, color.g, color.b, 0.28)
	var disc: CylinderMesh = _warn_meshes[mk][1]
	var disc_mi := MeshInstance3D.new(); disc_mi.mesh = disc; disc_mi.material_override = dm; disc_mi.scale = Vector3(0.05, 1, 0.05)
	disc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc_mi)
	var tw := root.create_tween().set_parallel()
	tw.tween_property(disc_mi, "scale", Vector3.ONE, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(dm, "albedo_color:a", 0.5, time)
	tw.chain().tween_callback(root.queue_free)
	return root
