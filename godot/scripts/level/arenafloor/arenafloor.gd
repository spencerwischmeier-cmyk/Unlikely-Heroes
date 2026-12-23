extends RefCounted
## arenafloor (audit168 #13): the Crane Bot stage floor (44 x 34 m) read flat and dull. Visual only, no props,
## colliders or boss changes:
##   - the stage slab gets arenafloor_ground.gdshader (a copy of the ground shader plus af_* params): every slab
##     its own shade and warmth, a few replaced/oil-soaked slabs, darker grime bands along the joints, worn
##     pale arrises, slab edges rolled into the joints so the light picks them out, long drag/tyre grime lanes
##     and heavier wear round the boss's drop spot
##   - bold dark structural crack decals round the drop spot (under look52's glowing slag cracks)
## Built by areas/zzz_arenafloor.gd (zzz_ = late, final coords) after the arena look passes.
##   --no-arenafloor           off (before shots)
##   --no-arenafloor-cracks    shader only

const Kit := preload("res://scripts/level/yard/look52_kit.gd")
const Tex := preload("res://scripts/level/arenafloor/arenafloor_tex.gd")
const SHADER := "res://scripts/level/arenafloor/arenafloor_ground.gdshader"

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-arenafloor")

static func build(L: Node3D) -> void:
	var br: Node3D = L.find_child("ArenaBridge", true, false)
	if br == null: return
	var c := Vector3(br.global_position.x, 0, br.global_position.z)
	var spot := c + Vector3(0, 0, -5)          # the boss's drop point (as in yard/arena_look52.gd)
	var t0 := Time.get_ticks_msec()
	var top := [c.y]
	var n := _floor(L, c, spot, top)
	var k := 0
	if not OS.get_cmdline_user_args().has("--no-arenafloor-cracks"):
		var host := Node3D.new(); host.name = "ArenaFloorCracks"; L.add_child(host)
		k = _cracks(host, Vector3(c.x, top[0], c.z), Vector3(spot.x, top[0], spot.z))
	print("[arenafloor] slabs restyled: %d, crack decals: %d, floor top %.2f, %d ms" % [n, k, top[0], Time.get_ticks_msec() - t0])

# ------------------------------------------------------------------ the stage slab's material
static func _floor(L: Node3D, c: Vector3, spot: Vector3, top: Array) -> int:
	var probe := c + Vector3(3, -0.05, 3)
	var made := {}     # old material -> new material
	var n := 0
	for gi in L.find_children("*", "MeshInstance3D", true, false):
		var g := gi as MeshInstance3D
		if g.mesh == null: continue
		var om := g.material_override as ShaderMaterial
		if om == null or om.shader == null or not om.shader.resource_path.ends_with("/ground.gdshader"): continue
		var ab: AABB = g.global_transform * g.mesh.get_aabb()
		if not ab.grow(0.02).has_point(probe) or ab.size.x < 10.0 or ab.size.z < 10.0: continue
		if not made.has(om): made[om] = _mat(om, spot)
		g.material_override = made[om]
		top[0] = ab.end.y
		# instance uniforms live on the instance; set them again for the new shader
		g.set_instance_shader_parameter("rect", Vector4(ab.position.x, ab.position.z, ab.end.x, ab.end.z))
		g.set_instance_shader_parameter("seed", fposmod(ab.get_center().x * 0.137 + ab.get_center().z * 0.291, 10.0))
		n += 1
	return n

static func _mat(old: ShaderMaterial, spot: Vector3) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	for u in old.shader.get_shader_uniform_list():
		m.set_shader_parameter(u.name, old.get_shader_parameter(u.name))
	# a warmer, more neutral base (the old one went brown-purple under the dusk grade), more grain contrast
	m.set_shader_parameter("tint", Color(0.6, 0.55, 0.48))
	m.set_shader_parameter("grime_col", Color(0.2, 0.16, 0.12))
	m.set_shader_parameter("edge_grime", 0.7)
	m.set_shader_parameter("variation", 1.25)
	m.set_shader_parameter("nrm_depth", 1.35)
	m.set_shader_parameter("af_spot", spot)
	m.set_shader_parameter("af_slab_shade", 0.2)
	m.set_shader_parameter("af_slab_hue", 0.8)
	m.set_shader_parameter("af_seam", 0.6)
	m.set_shader_parameter("af_seam_w", 0.24)
	m.set_shader_parameter("af_bevel", 0.3)
	m.set_shader_parameter("af_lanes", 0.4)
	m.set_shader_parameter("af_spot_k", 0.3)
	return m

# ------------------------------------------------------------------ crack decals
## Big dark structural cracks round the drop spot: a heavy impact star right under it, then long runs out
## across the slabs. Alpha-blended, flat quads 2-3 cm above the floor (below look52's soot at 3 cm).
static func _cracks(host: Node3D, c: Vector3, spot: Vector3) -> int:
	var B := Kit.Batch.new()
	var rng := RandomNumberGenerator.new(); rng.seed = 18413
	# the impact star
	var star: Texture2D = preload("res://scripts/level/g745/g745.gd").tex("afc_star")   # g745: the same star, sharp
	if star == null: star = Tex.crack(0, true)
	B.add("afc_star", Kit.uquad(), _mat_crack("afc_star", star), Kit.floor_tf(spot + Vector3(0, 0.021, 0), 11.0, 11.0, 0.4))
	B.add("afc_star", Kit.uquad(), _mat_crack("afc_star", star), Kit.floor_tf(spot + Vector3(1.6, 0.022, -1.2), 7.0, 7.0, 2.1))
	# runs out from the star across the stage (kept off the cover blocks at (+-10, +-9))
	var n := 2
	for i in 12:
		var a := TAU * i / 12.0 + rng.randf_range(-0.25, 0.25)
		var r := rng.randf_range(4.5, 11.0)
		var p := spot + Vector3(cos(a), 0, sin(a)) * r
		if absf(absf(p.x - c.x) - 10.0) < 3.0 and absf(absf(p.z - c.z) - 9.0) < 3.0: continue
		if absf(p.x - c.x) > 19.0 or absf(p.z - c.z) > 14.5: continue
		var v := 1 + i % 3
		var s := rng.randf_range(4.5, 7.0)
		B.add("afc%d" % v, Kit.uquad(), _mat_crack("afc%d" % v, _run(v)), Kit.floor_tf(p + Vector3(0, 0.02 + 0.0005 * i, 0), s, s, -a + PI * 0.5))
		n += 1
	B.flush(host, false, 140.0)
	return n


## a long crack's picture (g783: the same crack, sharp)
static func _run(v: int) -> Texture2D:
	var hd := preload("res://scripts/level/g783/g783.gd").tex("afc%d" % v)
	return hd if hd else Tex.crack(v, false)

static func _mat_crack(key: String, tex: Texture2D) -> StandardMaterial3D:
	var m := Kit.decal_mat(key, tex, Color(1, 1, 1, 1), false, 0.95)
	m.render_priority = 1
	return m

