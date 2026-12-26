extends RefCounted
## Crane Bot arena look pass (built by areas/y_yard_arena.gd, in final coordinates, after the floors).
## Chases the Junkyard look target (art/lookdev/junkyard_look.py) on the boss stage and the foundry behind it:
##   - weathered paint-over-steel on the Crane Yard's structure (shaders/painted_steel.gdshader): rounded
##     edges, chipped paint, rust streaks and grime, instead of flat clean colours
##   - a darker, oilier, scorched stage floor
##   - the foundry's stacks become flare stacks with tall volumetric smoke columns; burning scrap heaps,
##     bales and drums fill the foundry floor and the corners; embers drift over the whole stage
##   - the floodlights become volumetric spotlights cutting through the haze
##   - hanging chains and hooks under the crane runways
## The grade (darker smoky golden hour) is the "arena" entry in systems/area_mood.gd.
## Shared pieces come from the Junkyard pass: junk_kit.gd (bevelled scrap + bales) and layout/chaos.gd (fire,
## smoke, embers, scorch, heat haze, FogVolume columns).

const G1030 := preload("res://scripts/level/g1030/g1030.gd")
const G1026 := preload("res://scripts/level/g1026/g1026.gd")
const G1170 := preload("res://scripts/level/g1170/g1170.gd")
const G1077 := preload("res://scripts/level/g1077/g1077.gd")
const C94 := preload("res://scripts/level/card94/card94.gd")
const K := preload("res://scripts/level/yard/yard_kit.gd")
const JK := preload("res://scripts/level/junkyard/junk_kit.gd")
const Chaos := preload("res://scripts/level/layout/chaos.gd")
const STEEL_SHADER := "res://shaders/painted_steel.gdshader"

## yard_kit material key -> [paint colour, paint metallic, paint roughness, chip, rust, streaks, hazard]
const PAINTS := {
	"yellow": [Color(0.9, 0.6, 0.1), 0.1, 0.42, 1.15, 0.75, 1.0, 0.0],
	"red": [Color(0.66, 0.16, 0.11), 0.1, 0.45, 1.0, 0.65, 0.9, 0.0],
	"cream": [Color(0.84, 0.79, 0.68), 0.05, 0.5, 0.9, 0.5, 0.8, 0.0],
	"steel": [Color(0.3, 0.31, 0.33), 0.55, 0.42, 0.7, 0.6, 0.8, 0.0],
	"dark": [Color(0.15, 0.155, 0.17), 0.45, 0.48, 0.65, 0.55, 0.7, 0.0],
	"hazard": [Color(0.93, 0.64, 0.1), 0.1, 0.45, 0.9, 0.45, 0.5, 1.0],
}

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-arena-look")

static func build(L) -> void:
	# the arena's centre, taken from the crane bridge yard.gd hangs over it (so it follows any layout spread)
	var br: Node3D = L.find_child("ArenaBridge", true, false)
	if br == null: return
	var c := Vector3(br.global_position.x, 0, br.global_position.z)
	var c2 := Vector2(c.x, c.z)
	var t0 := Time.get_ticks_msec()
	var n := _materials(L, Rect2(c2.x - 80, c2.y - 60, 160, 160))
	G1030.ring(L.find_child("StageRing", true, false) as MeshInstance3D)
	_floor(L, c)
	_fx(L, c)
	_dress(L, c)
	_cover_bales(L, c)
	_lights(L, c)
	print("[arena-look] %d pieces repainted, built in %d ms" % [n, Time.get_ticks_msec() - t0])

# ------------------------------------------------------------------ materials
static var _steel := {}       # key|unit -> ShaderMaterial

static func steel_mat(key: String, unit: bool) -> ShaderMaterial:
	var k := key + ("|u" if unit else "")
	if _steel.has(k): return _steel[k]
	var p: Array = PAINTS[key]
	var m := ShaderMaterial.new(); m.shader = preload("res://scripts/level/compat_slots.gd").shader(STEEL_SHADER)
	m.set_shader_parameter("paint", p[0]); m.set_shader_parameter("paint_metal", p[1]); m.set_shader_parameter("paint_rough", p[2])
	m.set_shader_parameter("chip", p[3]); m.set_shader_parameter("rust", p[4]); m.set_shader_parameter("streaks", p[5])
	m.set_shader_parameter("hazard", p[6])
	if preload("res://scripts/level/g967/g967.gd").ON: m.set_shader_parameter("slim", 0.4)      # g967: thin bars keep their paint
	m.set_shader_parameter("unit_half", 0.5 if unit else 0.0)
	if preload("res://scripts/level/g812/g812.gd").on(): m.set_shader_parameter("g812", 1.0)
	if not OS.get_cmdline_user_args().has("--no-g876"): m.set_shader_parameter("g876", 1.0)
	m.set_shader_parameter("pit_nrm", JK._pit_tex())
	_steel[k] = m
	return m

## Swap the yard kit's flat paints for the weathered steel shader on everything in the region (the whole
## Crane Yard north half: the Row, the arena, the foundry). Returns how many pieces changed.
static func _materials(L: Node3D, region: Rect2) -> int:
	var by_mat := {}
	for key in PAINTS: by_mat[K.mat(key)] = key
	var count := 0
	for gi in L.find_children("*", "GeometryInstance3D", true, false):
		var g := gi as GeometryInstance3D
		var m: Material = g.material_override
		if m == null or not by_mat.has(m): continue
		var gp := g.global_position
		if not region.has_point(Vector2(gp.x, gp.z)): continue
		var key: String = by_mat[m]
		if g is MultiMeshInstance3D:
			var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
			var unit := mm != null and mm.mesh is BoxMesh and (mm.mesh as BoxMesh).size.is_equal_approx(Vector3.ONE)
			g.material_override = steel_mat(key, unit)
		elif g is MeshInstance3D:
			g.material_override = steel_mat(key, false)
			var mesh: Mesh = (g as MeshInstance3D).mesh
			if mesh is BoxMesh: preload("res://scripts/level/compat_slots.gd").set_box_half(g, (mesh as BoxMesh).size * 0.5)
		else: continue
		count += 1
	return count

# ------------------------------------------------------------------ the stage floor
## Darker, oilier concrete on the arena and foundry floors (a copy of the Crane Yard floor material).
static func _floor(L: Node3D, c: Vector3) -> void:
	# the stage and foundry decks get their own copy of the Crane Yard concrete (ground.gd): darker, oil-soaked
	# and grimy
	var gnd: Node = null
	for ch in L.get_children():
		if ch.get_script() == preload("res://scripts/level/ground/ground.gd"): gnd = ch
	if gnd == null or not ("mats" in gnd) or not (gnd.mats as Dictionary).has(7): return
	var d := (gnd.mats[7] as ShaderMaterial).duplicate() as ShaderMaterial
	d.set_shader_parameter("tint", Color(0.52, 0.48, 0.45))
	d.set_shader_parameter("side_tint", Color(0.5, 0.46, 0.43))
	d.set_shader_parameter("oil", 1.0)
	d.set_shader_parameter("puddles", 0.3)
	d.set_shader_parameter("edge_grime", 0.9)
	d.set_shader_parameter("grime_col", Color(0.18, 0.14, 0.1))
	d.set_shader_parameter("moss", 0.0)
	var swapped := 0
	for probe in [c + Vector3(3, -0.05, 3), c + Vector3(-6, -1.05, -38), c + Vector3(6, -1.05, -30)]:
		for gi in L.find_children("*", "MeshInstance3D", true, false):
			var g := gi as MeshInstance3D
			if g.mesh == null or g.material_override == d: continue
			var om := g.material_override as ShaderMaterial
			if om == null or om.shader == null or not om.shader.resource_path.ends_with("ground.gdshader"): continue
			var ab: AABB = g.global_transform * g.mesh.get_aabb()
			if not ab.grow(0.02).has_point(probe) or ab.size.x < 10.0 or ab.size.z < 10.0: continue
			g.material_override = d
			g.set_instance_shader_parameter("rect", Vector4(ab.position.x, ab.position.z, ab.end.x, ab.end.z))
			g.set_instance_shader_parameter("seed", fposmod(ab.get_center().x * 0.137 + ab.get_center().z * 0.291, 10.0))
			swapped += 1
	print("[arena-look] floors restyled: %d" % swapped)
	# soot fans and scorch where the boss's magnet slams land, and around the grates
	var C: Node3D = Chaos.make(L, "arena_floor")
	C.center = c; C.radius = 90.0
	var rng := RandomNumberGenerator.new(); rng.seed = 9707
	for i in 9:
		var p := c + Vector3(rng.randf_range(-16, 16), 0.0, rng.randf_range(-14, 14))
		C.scorch(p, rng.randf_range(0.8, 1.6))

# ------------------------------------------------------------------ fire, smoke, embers
static func _fx(L: Node3D, c: Vector3) -> void:
	var C: Node3D = Chaos.make(L, "arena_fx")
	C.center = c + Vector3(0, 0, -20); C.radius = 90.0
	# the foundry's three stacks flare and pour smoke columns into the sky (they replace the old puffs)
	var y0 := -1.0
	var stacks := [Vector3(-22.0, y0, -43.0), Vector3(-17.0, y0, -46.0), Vector3(22.0, y0, -44.0)]
	for s in stacks:
		var top: Vector3 = c + s + Vector3(0, 22.6, 0)
		_drop_particles_near(L, top + Vector3(0, 0.4, 0), 2.0)
		C.column(top, 1.5, 50.0, 0.26)
		print("[arena-look] stack column at ", top)
	# the big heap burning behind the Foreman's Box sends up its own column
	C.column(c + Vector3(-3.0, y0 + 1.6, -44.0), 1.5, 40.0, 0.3)
	# burning scrap at the foundry and the stage's back corners
	for f in [[Vector3(-19.5, y0, -28.0), 1.3], [Vector3(21.0, y0, -30.0), 1.1],
			[Vector3(-23.5, 0.0, -14.5) if not G1077.ON else Vector3(-21.1, y0, -24.7), 0.9], [Vector3(31.5, 0.0, 15.5), 0.8]]:
		C.fire(c + f[0] + Vector3(0, 0.9, 0), f[1])
	# a slow drift of embers over the whole stage, blown off the foundry
	_ember_field(C, c + Vector3(0, 6, -6), Vector3(52, 12, 56))
	# heat shimmer over the pour and the smelters' mouths
	for h in [Vector3(17.0, y0 + 1.0, -29.0), Vector3(-10.0, 2.0, -32.5), Vector3(13.0, 1.0, -35.0)]:
		C.haze(c + h, 1.6)

static func _drop_particles_near(L: Node3D, p: Vector3, r: float) -> void:
	for n in L.find_children("*", "CPUParticles3D", true, false):
		if (n as Node3D).global_position.distance_to(p) < r: (n as Node3D).visible = false; (n as CPUParticles3D).emitting = false

static func _ember_field(parent: Node3D, pos: Vector3, box: Vector3) -> void:
	var p := GPUParticles3D.new()
	p.amount = 260; p.lifetime = 7.0; p.preprocess = 7.0
	p.set_meta(&"o741_field", true)     # o741: rests when seen from too far off
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = box * 0.5
	pm.direction = Vector3(0.2, 1, 0.4); pm.spread = 40.0
	pm.initial_velocity_min = 0.3; pm.initial_velocity_max = 1.2
	pm.gravity = Vector3(0.5, 0.35, 0.8)
	pm.turbulence_enabled = true; pm.turbulence_noise_strength = 1.5; pm.turbulence_noise_scale = 6.0
	pm.turbulence_influence_min = 0.05; pm.turbulence_influence_max = 0.2
	pm.scale_min = 0.5; pm.scale_max = 1.4
	var ramp := GradientTexture1D.new(); var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.1, 0.75, 1.0])
	gr.colors = PackedColorArray([Color(1, 0.6, 0.2, 0), Color(1, 0.7, 0.3, 1), Color(1, 0.35, 0.08, 0.9), Color(0.6, 0.1, 0.02, 0)])
	ramp.gradient = gr; pm.color_ramp = ramp
	p.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(0.06, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true; m.albedo_color = Color(4.0, 2.8, 1.8)
	C94.soften(m)
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(-box * 0.5 - Vector3(4, 4, 4), box + Vector3(8, 14, 8))
	p.position = pos - parent.global_position
	parent.add_child(p)

# ------------------------------------------------------------------ set dressing
static func _dress(L: Node3D, c: Vector3) -> void:
	var B := JK.Batch.new()
	var rng := RandomNumberGenerator.new(); rng.seed = 4411
	var y0 := -1.0
	# scrap heaps on the foundry floor (off the patrol lanes)
	for h in [[Vector3(-19.5, y0, -28.0), 3.0, 2.4, 46], [Vector3(21.0, y0, -30.0), 2.6, 2.0, 38], [Vector3(-3.0, y0, -44.0), 3.4, 2.6, 52],
			[Vector3(-25.0, y0, -40.0), 2.4, 2.0, 30], [Vector3(24.0, y0, -40.0), 2.4, 1.8, 30]]:
		JK.pile(B, rng, c + h[0], h[1], h[2], h[3])
	# bale walls: crushed scrap waiting for the smelters
	for s in [[Vector3(-14.0, y0, -46.5), 4, 2], [Vector3(6.0, y0, -46.5), 3, 2], [Vector3(-24.5, y0, -33.0), 2, 3]]:
		var base: Vector3 = c + s[0]
		for i in s[1]:
			for k in s[2]:
				var p := base + Vector3(i * 1.55 + rng.randf_range(-0.06, 0.06), 0.62 + k * 1.22, rng.randf_range(-0.08, 0.08))
				B.add("bale", "bale", JK.xform(p, Vector3(0, rng.randf_range(-0.06, 0.06) + (k % 2) * PI / 2, 0), Vector3(1.5, 1.2, 1.4)),
					JK.PALETTE[rng.randi() % JK.PALETTE.size()])
	# drums by the stage edges (outside the fighting floor)
	for d in [Vector3(-23.6, 0, -12.6), Vector3(-23.2, 0, -11.2), Vector3(-24.0, 0, 13.2), Vector3(23.8, 0, -15.0), Vector3(23.4, 0, -16.2)] if not G1077.ON \
			else [Vector3(-22.1, y0, -24.0), Vector3(-20.2, y0, -24.1), Vector3(-22.0, y0, -25.4), Vector3(23.8, y0, -24.6), Vector3(23.0, y0, -25.6)]:
		var turn := rng.randf() * TAU; var paint = JK.PALETTE[rng.randi() % JK.PALETTE.size()]
		if G1026.ON and not G1077.ON: continue      # g1026: the deck ends at 22.0, they hung in the air (g1077 stands them on the floor)
		B.add("drum", "scrap", JK.xform(c + d + Vector3(0, 0.45, 0), Vector3(0, turn, 0), Vector3.ONE * 0.9), paint)
	# chains and hooks hanging from the crane runways (they sway nothing; visual only)
	for x in [-24.5, 24.5]:
		for z in [-12.0, -4.0, 6.0, 12.5]:
			var top := c + Vector3(x + (0.7 if x < 0 else -0.7), 12.6, z)
			var bot: Vector3 = JK.chain(B, top, rng.randf_range(3.0, 6.5))
			B.add("gear", "scrap", JK.xform(bot + Vector3(0, -0.2, 0), Vector3(PI / 2, 0, 0), Vector3.ONE * 0.45), Color(0.3, 0.3, 0.32))
	# litter on the foundry floor, and debris blown against the stage's rails (the middle stays clear)
	JK.litter(B, rng, Rect2(c.x - 24, c.z - 48, 48, 22), y0, 90)
	for r in [Rect2(c.x - 20.5, c.z - 16.6, 41, 1.6), Rect2(c.x - 20.5, c.z + 15.0, 41, 1.6), Rect2(c.x + 19.8, c.z - 15, 1.6, 30)]:
		var had := G1170.count(B)
		JK.litter(B, rng, r, 0.0, 26)
		G1170.tuck(B, had, Rect2(r.position.x, c.z - 16.25, r.size.x, 1.6) if r.position.y < c.z - 16.0 else r, JK.mesh)
	var host := Node3D.new(); host.name = "ArenaDress"; L.add_child(host)
	B.flush(host, JK)
	for mi in host.get_children():
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.visibility_range_end = 140.0

# ------------------------------------------------------------------ lights
## The floodlights become shadowed volumetric spots raking the stage; the foundry's molten glow lights the haze.
static func _lights(L: Node3D, c: Vector3) -> void:
	var stage := Rect2(c.x - 30, c.z - 55, 60, 75)
	for l in L.find_children("*", "OmniLight3D", true, false):
		var o := l as OmniLight3D
		var p := o.global_position
		if not stage.has_point(Vector2(p.x, p.z)): continue
		var warm := o.light_color.g < 0.6
		o.light_volumetric_fog_energy = 2.5 if warm else 0.8
		if warm and p.z < c.z - 25: o.light_energy *= 1.4; o.omni_range = minf(o.omni_range * 1.3, 16.0)
	for s in [-1.0, 1.0]:
		var base := c + Vector3(17.0 * s, 9.5, -16.2)
		var sp := SpotLight3D.new()
		sp.light_color = Color(1.0, 0.86, 0.66); sp.light_energy = 6.0; sp.spot_range = 34.0; sp.spot_angle = 26.0
		sp.spot_attenuation = 0.9; sp.light_volumetric_fog_energy = 3.0
		sp.shadow_enabled = false            # the sun already shadows the stage; beams are for the haze
		L.add_child(sp)
		sp.global_position = base
		sp.look_at(c + Vector3(-5.0 * s, 0, 6.0), Vector3.UP)

## The four cover blocks on the stage (level_skyharbor.gd builds them as plain rust boxes) become stacks of
## crushed-scrap bales, like the Junkyard's Sorting Works. The boxes stay as the colliders.
static func _cover_bales(L: Node3D, c: Vector3) -> void:
	if not JK.hd_on(): return
	var want := []
	for o in [Vector2(-10, -9), Vector2(10, -9), Vector2(-10, 9), Vector2(10, 9)]: want.append(Vector3(c.x + o.x, 0, c.z + o.y))
	var B := JK.Batch.new()
	var rng := RandomNumberGenerator.new(); rng.seed = 3203
	var hid := 0
	for mi in L.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if not (g.mesh is BoxMesh) or not g.visible: continue
		var sz := (g.mesh as BoxMesh).size
		if absf(sz.x - 2.4) > 0.05 or absf(sz.z - 2.4) > 0.05 or absf(sz.y - 1.6) > 0.05: continue
		var gp := g.global_position
		var hit := false
		for w in want:
			if Vector2(gp.x - w.x, gp.z - w.z).length() < 0.6: hit = true
		if not hit: continue
		g.visible = false
		hid += 1
		G1030.lid(preload("res://scripts/level/yard501/yard501.gd").lip_of(g) as MeshInstance3D)
		var base := Vector3(gp.x, gp.y - sz.y * 0.5, gp.z)
		for k in 2:
			var rot := (k % 2) * PI / 2 + rng.randf_range(-0.05, 0.05)
			var bas := Basis(Vector3.UP, rot)
			for j in 2:
				var off := bas * Vector3((j - 0.5) * 1.2, 0, 0)
				var p := base + off + Vector3(0, 0.4 + k * 0.8, 0)
				B.add("bale", "bale", JK.xform(p, Vector3(rng.randf_range(-0.02, 0.02), rot, 0), Vector3(1.17, 0.78, 2.36)),
					JK.PALETTE[rng.randi() % JK.PALETTE.size()])
	var host := Node3D.new(); host.name = "ArenaCoverBales"; L.add_child(host)
	B.flush(host, JK)
	print("[arena-look] cover blocks baled: %d" % hid)
