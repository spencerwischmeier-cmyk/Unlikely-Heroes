extends RefCounted
## warm307 (2026-12-12): the first use of every effect is as smooth as the second. `--no-warm307` = off.
## Measured with warm307_tour.gd (`--w307-tour` under xvfb + GL compatibility, the level hidden so a frame is ~70 ms and
## a shader build stands out): the first explosion, death burst, big kill moment, lancer bolt, ring, warn ring, enemy
## shot, smoke wisp, bot hit pop and puff each cost one long frame (+40 ms to +2.2 s on llvmpipe) that the second
## never did. They are all built from a handful of shader looks: FX's particle billboards (add / mix), FX's ring and
## warn ring, the lit scrap chunks, fx59's glow quads (billboard or not, ring texture, scorch), the shot capsules and
## the omni light every blast and bolt carries.
## add(root): spawn304's off-screen warm view (PC renderer, while the level loads) also draws those looks for its few
## frames, with the effects' OWN cached material objects where they are cached (FX._bill, fx59._glow, combat's bolt and
## shot materials, the chunk material) and same-flag copies where an effect makes a fresh one each time (rings, warn
## rings): the engine keys its shaders by the material's switches, so the copy builds the same one. Nothing is added to
## any pool and no effect function is called (no sounds, no shakes, no counters).
static var ON := not OS.get_cmdline_user_args().has("--no-warm307")

## The off-screen view draws with the main window's 3D settings (anti-aliasing, HDR, scaling), so the shader and
## pipeline variants it builds are the ones the game view will ask for.
static func match_view(vp: SubViewport) -> void:
	if vp == null: return
	var w: Window = (Engine.get_main_loop() as SceneTree).root
	vp.msaa_3d = w.msaa_3d; vp.screen_space_aa = w.screen_space_aa; vp.use_taa = w.use_taa
	vp.use_debanding = w.use_debanding; vp.use_hdr_2d = w.use_hdr_2d
	vp.scaling_3d_mode = w.scaling_3d_mode; vp.scaling_3d_scale = w.scaling_3d_scale

static func add(root: Node3D) -> int:
	if not ON: return 0
	var n := 0
	var x := -1.65
	var y := -1.6
	var holder := Node3D.new(); holder.name = "Warm307"; holder.position = Vector3(0, 0, 1.5); root.add_child(holder)
	match_view(root.get_viewport() as SubViewport)
	# a lit corner: an omni light like the explosion / bolt lights, over the lit chunk material
	var l := OmniLight3D.new(); l.light_color = Color(1, 0.6, 0.25); l.light_energy = 4.0; l.omni_range = 9.0; l.position = Vector3(0, -1.0, 2.0)
	holder.add_child(l)
	var quad := QuadMesh.new(); quad.size = Vector2(0.4, 0.4)
	var mats: Array = []   # [mesh, material, particles?]
	var fx: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("FX")
	if fx:
		var spark: Mesh = fx.get("_spark_mesh"); var fire: Mesh = fx.get("_fire_mesh"); var chunk: Mesh = fx.get("_chunk_mesh")
		mats.append([spark, fx._bill(Color(0.7, 0.98, 1.0), 3.0), true])                       # sparks / embers / hit sparks (add)
		mats.append([fire, fx._bill(Color(1.0, 0.55, 0.16), 3.0), true])                       # fireballs (add)
		mats.append([fire, fx._bill(Color(0.42, 0.44, 0.5), 1.0, false, true, 0.55), true])   # smoke / puff / wisp / dust (mix)
		mats.append([chunk, fx.load_chunk_mat(), true])                                       # lit scrap chunks
		var rm := StandardMaterial3D.new(); rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; rm.albedo_color = Color(2, 1.4, 0.6)              # FX.ring's look
		var torus := TorusMesh.new(); torus.inner_radius = 0.9; torus.outer_radius = 1.0
		mats.append([torus, rm, false])
		var wm := StandardMaterial3D.new(); wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; wm.albedo_color = Color(1, 0.2, 0.12, 0.85); wm.cull_mode = BaseMaterial3D.CULL_DISABLED   # FX.warn_ring's ring and disc
		mats.append([torus, wm, false])
		var disc := CylinderMesh.new(); disc.height = 0.02
		mats.append([disc, wm, false])
	var X59 := preload("res://scripts/systems/fx59.gd")
	if X59.I != null and not X59.off:
		var I: Node = X59.I
		mats.append([quad, I._glow(Color(1.0, 0.92, 0.65), 3.0, I._soft, true), false])     # hit pops (billboard)
		mats.append([quad, I._glow(Color(1.0, 0.72, 0.35), 1.3, I._ringtex), false])        # ground shock rings
		mats.append([quad, I.get("_scorch_mat"), false])                                     # scorch marks
		mats.append([I.get("_cap"), I.get("_shell_mat"), false])                              # enemy shot dress: shell, core, tail
		mats.append([I.get("_cap"), I.get("_core_mat"), false])
		mats.append([I.get("_cone"), I._glow(Color(1.0, 0.38, 0.12), 2.6, I._tailtex), false])
	var cb: Node = Game.combat if Game.combat else null
	if cb:
		for k in ["bolt_mat", "gold_mat", "shot_mat"]:
			if cb.get(k) is Material: mats.append([cb.get("bolt_mesh"), cb.get(k), false])
		if preload("res://scripts/level/g997/g997.gd").ON: mats.append([cb.get("bolt_mesh"), preload("res://scripts/level/g997/g997.gd").arc(), false])     # g997: the jumping spark
		var lc: Color = cb.weapon_color("arc_lancer") if cb.has_method("weapon_color") else Color(0.6, 0.98, 1.0)
		var W138 = load("res://scripts/level/weapon138/weapon138.gd")
		if W138.I != null: mats.append([W138.I.get("_quad"), W138.I._glow(lc, 1.0), false])          # the lancer bolt's head glow
		var feel: Node = cb.get("feel")
		if feel and feel.get("_cone") and feel.get("_trail_tex"):
			mats.append([feel.get("_cone"), feel._mat(lc, 2.0, false, feel.get("_trail_tex")), false])    # its trail
	if RenderingServer.get_current_rendering_method() == "gl_compatibility": n += _lit_copies(holder)
	for e in mats:
		if e[0] == null or e[1] == null: continue
		var g: GeometryInstance3D
		if e[2]:
			var p := CPUParticles3D.new(); p.mesh = e[0]; p.amount = 4; p.lifetime = 0.5; p.explosiveness = 0.0
			p.initial_velocity_min = 0.2; p.initial_velocity_max = 0.5; p.gravity = Vector3.ZERO; p.local_coords = false
			p.emitting = true
			g = p
		else:
			var mi := MeshInstance3D.new(); mi.mesh = e[0]
			if e[0] is TorusMesh or e[0] is CylinderMesh: mi.scale = Vector3.ONE * 0.4; mi.transparency = 0.3   # rings fade by instance transparency
			g = mi
		g.material_override = e[1]
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.position = Vector3(x, y, 0)
		holder.add_child(g)
		n += 1
		x += 1.1
		if x > 1.7: x = -1.65; y += 1.0
	return n

## Under the GL compatibility renderer a lit material builds a second shader the first time an omni light reaches it
## (the explosion's and the lancer bolt's flash lights): measured alone, the first omni light by Vesk cost +1.8 s on
## llvmpipe. So Vesk's and Dodger's meshes, with their own materials, also stand in the warm view next to the light.
## (Forward+ on a PC lights through clusters and needs no such variant; this is for the GL path, kept cheap.)
static func _lit_copies(holder: Node3D) -> int:
	var n := 0
	var srcs: Array = [Game.player]
	if Game.main: srcs.append(Game.main.get_node_or_null("Dodger"))
	var x := -2.4
	for s in srcs:
		if s == null: continue
		var grp := Node3D.new(); grp.position = Vector3(x, -1.0, -0.5); grp.scale = Vector3.ONE * 0.5; holder.add_child(grp); x += 4.8
		for mi in (s as Node).find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null or not m.is_visible_in_tree() or m.has_meta("_prewarm"): continue
			var c := MeshInstance3D.new(); c.mesh = m.mesh
			for i in m.mesh.get_surface_count():
				var mt := m.get_active_material(i)
				if mt: c.set_surface_override_material(i, mt)
			if m.material_override: c.material_override = m.material_override
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c.transform = (s as Node3D).global_transform.affine_inverse() * m.global_transform
			grp.add_child(c)
			n += 1
	return n
